# ==============================================================================
# 09_Comparacion_censos.R
# Caracterizacion Callao - Bocanegra
#
# Objetivo: comparar el % de alquiler de Bocanegra en los censos 2007, 2017 y
# 2025, en total y por zona de Bocanegra (ZONA 1 a 5), y frente al distrito de
# Callao, la provincia de Callao y la provincia de Lima.
#
# Entradas (datos/procesados/):
#   - 2017: base_acondicionada_final.csv, pct_alquiler_distritos_callao.csv,
#           pct_alquiler_provincia_lima.csv
#   - 2007: resumen_manzanas_bocanegra_2007.csv, tenencia_ambitos_2007.csv
#   - 2025: resumen_manzanas_bocanegra_2025.csv, tenencia_ambitos_2025.csv
#   - cruce_zona_censal_zona_bocanegra.csv (zona de Bocanegra de cada manzana)
#
# Unidad del % de alquiler: viviendas ocupadas con personas presentes en 2007
# y 2017; hogares en 2025 (el INEI solo publica la tenencia por hogar).
#
# Salidas:
#   - datos/procesados/comparacion_alquiler_ambitos_censos.csv
#   - datos/procesados/comparacion_alquiler_zonas_censos.csv
#   - datos/procesados/indicadores_bocanegra_censos.csv
#   - datos/procesados/alquiler_manzanas_censos_qgis.csv (+ .csvt): una fila por
#     manzana de 2017, para unir en QGIS por LLAVE_MZS
#   - outputs/comparacion_censos/ (Tablas 12-15 y Graficos 13-15)
# ==============================================================================

library(tidyverse)
library(flextable)
library(officer)
library(webshot2)

dir_procesados <- file.path("datos", "procesados")
ruta_salida    <- file.path("outputs", "comparacion_censos")
leer <- function(archivo, ...) read.csv(file.path(dir_procesados, archivo), encoding = "UTF-8", ...)

# ------------------------------------------------------------------------------
# 1. Zona de Bocanegra de cada manzana comparable ------------------------------
# ------------------------------------------------------------------------------
# Ids de manzana (ver funciones_manzanas_bocanegra.R): el codigo exacto de 2017
# (zona censal + manzana con sufijo) y, para los ids que juntan manzanas por
# numero (p. ej. la 021 de 2007, dividida en 021A y 021C en 2017), la zona de
# Bocanegra con mas lotes entre esas manzanas.
cruce <- leer("cruce_zona_censal_zona_bocanegra.csv", colClasses = c(LLAVE_MZS = "character")) |>
  mutate(zona_bocanegra = sub(".*(ZONA [0-9])$", "\\1", zona_bocanegra))
zonas <- bind_rows(
  cruce |> transmute(id_comparable = substr(LLAVE_MZS, 11, 19), zona_bocanegra),
  cruce |> mutate(id_comparable = substr(LLAVE_MZS, 11, 18)) |>
    group_by(id_comparable, zona_bocanegra) |>
    summarise(n_lotes = sum(n_lotes, na.rm = TRUE), .groups = "drop") |>
    group_by(id_comparable) |>
    slice_max(n_lotes, n = 1, with_ties = FALSE) |>
    ungroup() |>
    select(-n_lotes)
) |>
  distinct(id_comparable, .keep_all = TRUE)
stopifnot(!anyDuplicated(zonas$id_comparable))

# ------------------------------------------------------------------------------
# 2. Bases de Bocanegra de los tres censos -------------------------------------
# ------------------------------------------------------------------------------
b2017 <- leer("base_acondicionada_final.csv", colClasses = c(LLAVE_MZS = "character")) |>
  mutate(id_comparable = substr(LLAVE_MZS, 11, 19), anio = 2017,
         unidades_tenencia = viviendas_con_tenencia)
b2007 <- leer("resumen_manzanas_bocanegra_2007.csv", colClasses = c(id_comparable = "character")) |>
  filter(!is.na(poblacion_total)) |>
  mutate(anio = 2007, unidades_tenencia = viviendas_con_tenencia)
b2025 <- leer("resumen_manzanas_bocanegra_2025.csv", colClasses = c(id_comparable = "character")) |>
  filter(!is.na(poblacion_total)) |>
  mutate(anio = 2025, unidades_tenencia = hogares_con_tenencia)

comunes <- c("id_comparable", "anio", "poblacion_total", "sexo_hombre", "sexo_mujer",
             "tenencia_alquilada", "unidades_tenencia", "tipoviv_casa_independiente",
             "habitaciones_promedio", "viviendas_con_dato_habitaciones",
             "personas_hogar_promedio", "hogares_con_dato")
bocanegra <- bind_rows(
  b2007 |> select(any_of(comunes)),
  b2017 |> select(any_of(comunes)),
  b2025 |> select(any_of(comunes), hogares_total)
) |>
  left_join(zonas, by = "id_comparable")
stopifnot(!any(is.na(bocanegra$zona_bocanegra)))

total_viviendas <- bind_rows(
  b2007 |> transmute(anio, v = rowSums(across(starts_with("tipoviv_")))),
  b2017 |> transmute(anio, v = rowSums(across(starts_with("tipoviv_")))),
  b2025 |> transmute(anio, v = rowSums(across(starts_with("tipoviv_"))))
) |> group_by(anio) |> summarise(total_viviendas = sum(v, na.rm = TRUE))

# ------------------------------------------------------------------------------
# 3. % de alquiler por ambito y censo ------------------------------------------
# ------------------------------------------------------------------------------
amb2017_callao <- leer("pct_alquiler_distritos_callao.csv")
amb2017_lima   <- leer("pct_alquiler_provincia_lima.csv")
amb2007 <- leer("tenencia_ambitos_2007.csv", colClasses = c(ubigeo = "character"))
amb2025 <- leer("tenencia_ambitos_2025.csv", colClasses = c(ubigeo = "character"))

fila <- function(ambito, anio, alq, tot) tibble(ambito, anio, alquiladas = alq, con_tenencia = tot)
de07 <- function(u) amb2007[amb2007$ubigeo == u, ]
de25 <- function(u) amb2025[amb2025$ubigeo == u, ]
de17 <- function(d, x) x[x$distrito == d, ]

bocanegra_total <- bocanegra |> group_by(anio) |>
  summarise(alq = sum(tenencia_alquilada, na.rm = TRUE), tot = sum(unidades_tenencia, na.rm = TRUE))

ambitos <- bind_rows(
  pmap_dfr(bocanegra_total, \(anio, alq, tot) fila("A.H. Bocanegra", anio, alq, tot)),
  fila("Distrito de Callao", 2007, de07("070101")$viviendas_alquiladas, de07("070101")$viviendas_con_tenencia),
  fila("Distrito de Callao", 2017, de17("Callao", amb2017_callao)$viviendas_alquiladas, de17("Callao", amb2017_callao)$viviendas_con_tenencia),
  fila("Distrito de Callao", 2025, de25("070101")$hogares_alquilados, de25("070101")$hogares_con_tenencia),
  fila("Provincia de Callao", 2007, de07("Provincia Callao (total)")$viviendas_alquiladas, de07("Provincia Callao (total)")$viviendas_con_tenencia),
  fila("Provincia de Callao", 2017, de17("Provincia Callao (total)", amb2017_callao)$viviendas_alquiladas, de17("Provincia Callao (total)", amb2017_callao)$viviendas_con_tenencia),
  fila("Provincia de Callao", 2025, de25("Provincia Callao (total)")$hogares_alquilados, de25("Provincia Callao (total)")$hogares_con_tenencia),
  fila("Provincia de Lima", 2007, de07("Provincia de Lima (total)")$viviendas_alquiladas, de07("Provincia de Lima (total)")$viviendas_con_tenencia),
  fila("Provincia de Lima", 2017, de17("Provincia de Lima (total)", amb2017_lima)$viviendas_alquiladas, de17("Provincia de Lima (total)", amb2017_lima)$viviendas_con_tenencia),
  fila("Provincia de Lima", 2025, de25("Provincia de Lima (total)")$hogares_alquilados, de25("Provincia de Lima (total)")$hogares_con_tenencia)
) |>
  mutate(unidad = ifelse(anio == 2025, "hogares", "viviendas"),
         pct_alquiler = round(100 * alquiladas / con_tenencia, 1))

orden_ambitos <- c("A.H. Bocanegra", "Distrito de Callao", "Provincia de Callao", "Provincia de Lima")
ambitos <- ambitos |> mutate(ambito = factor(ambito, levels = orden_ambitos)) |> arrange(ambito, anio)
write.csv(ambitos, file.path(dir_procesados, "comparacion_alquiler_ambitos_censos.csv"),
          row.names = FALSE, fileEncoding = "UTF-8")

# ------------------------------------------------------------------------------
# 4. % de alquiler y poblacion por zona de Bocanegra y censo -------------------
# ------------------------------------------------------------------------------
por_zona <- bocanegra |>
  group_by(zona_bocanegra, anio) |>
  summarise(manzanas = n(), poblacion = sum(poblacion_total, na.rm = TRUE),
            alquiladas = sum(tenencia_alquilada, na.rm = TRUE),
            con_tenencia = sum(unidades_tenencia, na.rm = TRUE), .groups = "drop") |>
  mutate(pct_alquiler = round(100 * alquiladas / con_tenencia, 1))
write.csv(por_zona, file.path(dir_procesados, "comparacion_alquiler_zonas_censos.csv"),
          row.names = FALSE, fileEncoding = "UTF-8")

# ------------------------------------------------------------------------------
# 5. Indicadores generales de Bocanegra por censo ------------------------------
# ------------------------------------------------------------------------------
pond <- function(x, w) { ok <- !is.na(x) & !is.na(w); if (!any(ok)) NA_real_ else sum(x[ok] * w[ok]) / sum(w[ok]) }

indicadores <- bocanegra |>
  group_by(anio) |>
  summarise(manzanas = n(),
            poblacion = sum(poblacion_total, na.rm = TRUE),
            pct_hombres = round(100 * sum(sexo_hombre, na.rm = TRUE) / poblacion, 1),
            casas_independientes = sum(tipoviv_casa_independiente, na.rm = TRUE),
            habitaciones_promedio = round(pond(habitaciones_promedio, viviendas_con_dato_habitaciones), 1),
            personas_por_hogar = round(ifelse(anio[1] == 2025,
                                              sum(poblacion_total, na.rm = TRUE) / sum(hogares_total, na.rm = TRUE),
                                              pond(personas_hogar_promedio, hogares_con_dato)), 2),
            pct_alquiler = round(100 * sum(tenencia_alquilada, na.rm = TRUE) / sum(unidades_tenencia, na.rm = TRUE), 1),
            .groups = "drop") |>
  left_join(total_viviendas, by = "anio") |>
  mutate(pct_casa_independiente = round(100 * casas_independientes / total_viviendas, 1)) |>
  select(anio, manzanas, poblacion, pct_hombres, total_viviendas, pct_casa_independiente,
         habitaciones_promedio, personas_por_hogar, pct_alquiler)
write.csv(indicadores, file.path(dir_procesados, "indicadores_bocanegra_censos.csv"),
          row.names = FALSE, fileEncoding = "UTF-8")

# ------------------------------------------------------------------------------
# 5b. Tabla para QGIS: una fila por manzana de 2017 (LLAVE_MZS) ----------------
# ------------------------------------------------------------------------------
# Los ids que juntan varias manzanas de 2017 (la 021 de 2007 = 021A + 021C) se
# repiten en cada poligono con el valor del conjunto; se marcan en nota_YY.
source(file.path("scripts", "funciones_manzanas_bocanegra.R"))
sufijo <- function(anio) substr(anio, 3, 4)

qgis <- bocanegra |>
  transmute(anio, LLAVE_MZS = llaves_2017(id_comparable),
            pob = poblacion_total, alq = tenencia_alquilada, tot = unidades_tenencia,
            pct_alq = round(100 * alq / tot, 1),
            nota = ifelse(grepl("\\+", LLAVE_MZS), "valor compartido con otra manzana", "")) |>
  separate_rows(LLAVE_MZS, sep = " \\+ ") |>
  mutate(anio = sufijo(anio)) |>
  pivot_wider(names_from = anio, values_from = c(pob, alq, tot, pct_alq, nota),
              names_glue = "{.value}_{anio}")

qgis <- tibble(LLAVE_MZS = mz2017$LLAVE_MZS) |>
  left_join(cruce |> distinct(LLAVE_MZS, zona_bocanegra), by = "LLAVE_MZS") |>
  left_join(qgis, by = "LLAVE_MZS") |>
  select(LLAVE_MZS, zona_bocanegra, starts_with("pct_alq_"), starts_with("alq_"),
         starts_with("tot_"), starts_with("pob_"), starts_with("nota_")) |>
  select(where(~ !all(is.na(.x) | .x == "")))   # quita notas vacias
stopifnot(nrow(qgis) == nrow(mz2017), !anyDuplicated(qgis$LLAVE_MZS))

write.csv(qgis, file.path(dir_procesados, "alquiler_manzanas_censos_qgis.csv"),
          row.names = FALSE, na = "", fileEncoding = "UTF-8")
# .csvt: tipos de columna para que QGIS lea LLAVE_MZS como texto (sin perder ceros)
writeLines(paste0('"', ifelse(sapply(qgis, is.numeric), "Real", "String"), '"', collapse = ","),
           file.path(dir_procesados, "alquiler_manzanas_censos_qgis.csvt"))

print(ambitos); print(por_zona); print(indicadores)

# ==============================================================================
# 6. TABLAS
# ==============================================================================
fuente <- "Fuente: INEI - Censos Nacionales 2007 (microdatos), 2017 (REDATAM) y 2025 (tablas por manzana)."
nota_unidad <- "Nota: en 2007 y 2017 el % es de viviendas ocupadas con personas presentes; en 2025, de hogares (el INEI publica la tenencia de 2025 solo por hogar)."

formato_flextable <- function(tabla, titulo, notas, fuente_tabla = fuente) {
  ft <- flextable(tabla) |>
    add_header_lines(values = titulo) |>
    add_footer_lines(values = c(fuente_tabla, notas)) |>
    autofit() |>
    theme_vanilla() |>
    border_inner_h(part = "body", border = fp_border(width = 0)) |>
    align(align = "center", part = "all") |>
    align(j = 1, align = "left", part = "body") |>
    bold(part = "header") |>
    align(align = "left", part = "footer") |>
    fontsize(size = 8, part = "footer") |>
    hline_bottom(part = "body", border = fp_border(width = 1)) |>
    hline_bottom(part = "footer", border = fp_border(width = 0))
  ft
}

pct <- function(x) ifelse(is.na(x), "-", paste0(format(x, nsmall = 1), "%"))

tabla_ambitos <- ambitos |>
  select(Ambito = ambito, anio, pct_alquiler) |>
  pivot_wider(names_from = anio, values_from = pct_alquiler) |>
  mutate(across(-Ambito, pct))
ft_ambitos <- formato_flextable(tabla_ambitos,
  "Tabla 12. % en alquiler por ambito, Censos 2007, 2017 y 2025",
  c(nota_unidad, "Provincia de Callao = 7 distritos; Provincia de Lima = 43 distritos (sin Callao). Ambitos independientes, no se suman."))

tabla_zonas <- por_zona |>
  select(Zona = zona_bocanegra, anio, pct_alquiler) |>
  pivot_wider(names_from = anio, values_from = pct_alquiler) |>
  mutate(across(-Zona, pct))
ft_zonas <- formato_flextable(tabla_zonas,
  "Tabla 13. % en alquiler por zona de Bocanegra, Censos 2007, 2017 y 2025",
  c(nota_unidad, "Manzanas de 2007 y 2025 identificadas por codigo (zona censal + numero de manzana) con las de 2017."))

tabla_ind <- indicadores |>
  transmute(Censo = as.character(anio),
            Manzanas = manzanas,
            `Poblacion` = scales::comma(poblacion),
            `% hombres` = pct(pct_hombres),
            `Viviendas` = scales::comma(total_viviendas),
            `% casa independiente` = pct(pct_casa_independiente),
            `Habitaciones promedio` = ifelse(is.na(habitaciones_promedio), "-", format(habitaciones_promedio, nsmall = 1)),
            `Personas por hogar` = format(personas_por_hogar, nsmall = 2),
            `% en alquiler` = pct(pct_alquiler))
ft_ind <- formato_flextable(tabla_ind,
  "Tabla 14. Indicadores de Bocanegra, Censos 2007, 2017 y 2025",
  c(nota_unidad, "2025 no publica habitaciones; personas por hogar de 2025 = poblacion / hogares (aproximado)."))

# Tabla 15: hogares segun tenencia de la vivienda, Bocanegra 2025
etiquetas_tenencia <- c(
  tenencia_alquilada                           = "Alquilada",
  tenencia_propia_sin_t_tulo_de_propiedad      = "Propia, sin titulo de propiedad",
  tenencia_propia_con_t_tulo_de_propiedad      = "Propia, con titulo de propiedad",
  tenencia_cedida_por_centro_de_trabajo        = "Cedida por centro de trabajo",
  tenencia_cedida_por_otro_hogar_o_instituci_n = "Cedida por otro hogar o institucion",
  tenencia_otra_forma                          = "Otra forma")
tenencia_2025 <- b2025 |>
  summarise(across(all_of(names(etiquetas_tenencia)), ~ sum(.x, na.rm = TRUE))) |>
  pivot_longer(everything(), names_to = "var", values_to = "hogares") |>
  mutate(Tenencia = etiquetas_tenencia[var], pct = round(100 * hogares / sum(hogares), 1))
tabla_tenencia <- bind_rows(
  tenencia_2025 |> arrange(desc(hogares)) |> select(Tenencia, hogares, pct),
  tibble(Tenencia = "Total", hogares = sum(tenencia_2025$hogares), pct = 100)
) |>
  transmute(`Tenencia de la vivienda` = Tenencia, Hogares = scales::comma(hogares), `%` = pct(pct))
ft_tenencia <- formato_flextable(tabla_tenencia,
  "Tabla 15. Hogares segun tenencia de la vivienda, A.H. Bocanegra, Censo 2025",
  c("Nota: el INEI publica la tenencia de 2025 por hogar, no por vivienda; una vivienda puede tener mas de un hogar.",
    paste0(nrow(b2025), " manzanas de Bocanegra identificadas por codigo con las de 2017.")),
  fuente_tabla = "Fuente: INEI - Censos Nacionales 2025 (tablas por manzana).") |>
  bold(i = nrow(tabla_tenencia), part = "body")

# ==============================================================================
# 7. GRAFICOS
# ==============================================================================
tema_graficos <- theme_minimal() +
  theme(plot.title = element_text(face = "bold", hjust = 0.5, size = 12),
        plot.subtitle = element_text(hjust = 0.5, color = "grey40"),
        plot.caption = element_text(hjust = 0, size = 8, color = "grey50"),
        legend.position = "top")
colores_censo <- c("2007" = "#C9CED8", "2017" = "#8C96A8", "2025" = "#D73027")
leyenda <- paste(fuente, "\n2025: % de hogares; 2007 y 2017: % de viviendas.")

plot_ambitos <- ggplot(ambitos, aes(x = ambito, y = pct_alquiler, fill = factor(anio))) +
  geom_col(position = position_dodge(width = 0.8), width = 0.75) +
  geom_text(aes(label = pct(pct_alquiler)), position = position_dodge(width = 0.8),
            vjust = -0.5, size = 3) +
  scale_fill_manual(values = colores_censo, name = "Censo") +
  scale_y_continuous(labels = function(x) paste0(x, "%"), expand = expansion(mult = c(0, 0.15))) +
  labs(title = "Grafico 13. % en alquiler por ambito, Censos 2007, 2017 y 2025",
       x = "", y = "% en alquiler", caption = leyenda) +
  tema_graficos

plot_zonas <- ggplot(por_zona, aes(x = zona_bocanegra, y = pct_alquiler, fill = factor(anio))) +
  geom_col(position = position_dodge(width = 0.8), width = 0.75) +
  geom_text(aes(label = pct(pct_alquiler)), position = position_dodge(width = 0.8),
            vjust = -0.5, size = 3) +
  scale_fill_manual(values = colores_censo, name = "Censo") +
  scale_y_continuous(labels = function(x) paste0(x, "%"), expand = expansion(mult = c(0, 0.15))) +
  labs(title = "Grafico 14. % en alquiler por zona de Bocanegra, Censos 2007, 2017 y 2025",
       x = "", y = "% en alquiler", caption = leyenda) +
  tema_graficos

# Grafico 15: solo Censo 2025, Bocanegra frente a los otros ambitos
ambitos_2025 <- ambitos |>
  filter(anio == 2025) |>
  mutate(ambito = recode(as.character(ambito),
                         "Provincia de Callao" = "Callao (provincia)",
                         "Distrito de Callao"  = "Callao (distrito)",
                         "Provincia de Lima"   = "Lima Metropolitana"),
         ambito = factor(ambito, levels = c("A.H. Bocanegra", "Callao (provincia)",
                                            "Callao (distrito)", "Lima Metropolitana")),
         es_bocanegra = ambito == "A.H. Bocanegra")

plot_ambitos_2025 <- ggplot(ambitos_2025, aes(x = ambito, y = pct_alquiler, fill = es_bocanegra)) +
  geom_col(width = 0.6) +
  geom_text(aes(label = pct(pct_alquiler)), vjust = -0.5, size = 3.5) +
  scale_fill_manual(values = c("TRUE" = "#D73027", "FALSE" = "#8C96A8"), guide = "none") +
  scale_y_continuous(labels = function(x) paste0(x, "%"), expand = expansion(mult = c(0, 0.15))) +
  labs(title = "Grafico 15. % de hogares en vivienda alquilada por ambito, Censo 2025",
       x = "", y = "% de hogares en alquiler",
       caption = paste("Fuente: INEI - Censos Nacionales 2025 (tablas por manzana).",
                       "\nLima Metropolitana = provincia de Lima (43 distritos, sin Callao). Callao (provincia) = 7 distritos.",
                       "\n% sobre hogares con dato de tenencia; ambitos independientes, no se suman.")) +
  tema_graficos

# ==============================================================================
# 8. EXPORTACION
# ==============================================================================
if (!dir.exists(ruta_salida)) dir.create(ruta_salida, recursive = TRUE)

save_as_image(ft_ambitos, path = file.path(ruta_salida, "Tabla12_AlquilerPorAmbitoCensos.png"))
save_as_image(ft_zonas,   path = file.path(ruta_salida, "Tabla13_AlquilerPorZonaCensos.png"))
save_as_image(ft_ind,     path = file.path(ruta_salida, "Tabla14_IndicadoresBocanegraCensos.png"))
save_as_image(ft_tenencia, path = file.path(ruta_salida, "Tabla15_TenenciaHogaresBocanegra2025.png"))
ggsave(file.path(ruta_salida, "Grafico13_AlquilerPorAmbitoCensos.jpg"), plot = plot_ambitos, width = 9, height = 5.5, bg = "white")
ggsave(file.path(ruta_salida, "Grafico14_AlquilerPorZonaCensos.jpg"),   plot = plot_zonas,   width = 9, height = 5.5, bg = "white")
ggsave(file.path(ruta_salida, "Grafico15_AlquilerPorAmbito2025.jpg"),    plot = plot_ambitos_2025, width = 8, height = 5.5, bg = "white")

cat("\nListo. Tablas y graficos en", ruta_salida, "\n")
