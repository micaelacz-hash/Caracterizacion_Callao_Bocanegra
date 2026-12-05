# ==============================================================================
# 08_Censo2025.R
# Caracterizacion Callao - Bocanegra
#
# Objetivo: replicar para el Censo 2025 la base por manzana de Bocanegra de
# 2017 y calcular el % de alquiler de los ambitos de comparacion (distrito de
# Callao, provincia de Callao y provincia de Lima).
#
# Fuente: INEI, "CPV 2025 - Pob viv hogar - Mz Agrupadas - Lima y Callao.xlsx"
# (tablas ya agregadas por manzana; hojas POBLACION, VIVIENDA y HOGAR). No se
# sube a git (pesa 105 MB).
#
# Diferencias con 2007 y 2017 (ver README):
#   - Tenencia: el INEI la publica por HOGAR (hogares en viviendas particulares
#     con ocupantes presentes), no por vivienda. El % de alquiler de 2025 es
#     % de hogares.
#   - No trae numero de habitaciones ni la distribucion de personas por hogar:
#     habitaciones_promedio y hacinamiento_proxy quedan vacios. Se agrega
#     personas_por_hogar_aprox = poblacion censada / hogares (incluye a la
#     poblacion en viviendas colectivas, por eso es aproximado).
#   - Las manzanas con codigo 9999 agrupan la poblacion dispersa (manzanas de
#     menos de 30 habitantes). Cuentan en los totales de los ambitos, pero no
#     se pueden asignar a una manzana de Bocanegra.
#
# Manzanas de Bocanegra: no hay cartografia de 2025. Se toman las mismas
# manzanas de 2017 por codigo con la regla de funciones_manzanas_bocanegra.R:
# codigo exacto (zona censal + manzana con sufijo) si existe en 2017; si no,
# por numero de manzana (las manzanas con sufijo nuevo se suman a esa).
#
# Salidas (datos/procesados/):
#   - resumen_manzanas_bocanegra_2025.csv (una fila por manzana comparable:
#                                          zona censal + numero de manzana)
#   - tenencia_ambitos_2025.csv           (% de alquiler por distrito y total
#                                          de las provincias de Callao y Lima)
# ==============================================================================

library(readxl)
library(dplyr)

dir_procesados <- file.path("datos", "procesados")
archivo_xlsx   <- file.path("datos", "crudos", "2025",
                            "CPV 2025 - Pob viv hogar - Mz Agrupadas - Lima y Callao.xlsx")

if (!file.exists(archivo_xlsx)) stop("Falta ", archivo_xlsx)

# ------------------------------------------------------------------------------
# 1. Leer las tres hojas ------------------------------------------------------
# ------------------------------------------------------------------------------
# Las 7 primeras filas son encabezados; al final hay notas al pie. Se guardan
# solo las filas de datos (codigo de manzana numerico al inicio) y las columnas
# que se usan, por posicion (ver encabezados en el Excel).
leer_hoja <- function(hoja, columnas) {
  x <- suppressMessages(read_excel(archivo_xlsx, sheet = hoja, col_names = FALSE,
                                   col_types = "text", skip = 7))
  x <- x[grepl("^[0-9]", x[[1]]), ]
  out <- data.frame(id = x[[1]], ubigeo = x[[2]], zona = x[[8]], mz = x[[9]])
  for (nm in names(columnas)) out[[nm]] <- as.numeric(x[[columnas[[nm]]]])
  out
}

pob <- leer_hoja("POBLACION", c(poblacion_total = 10, sexo_hombre = 11, sexo_mujer = 12))

viv <- leer_hoja("VIVIENDA", c(
  total_viviendas = 10, total_particulares = 11,
  tipoviv_casa_independiente = 12, tipoviv_departamento_en_edificio = 13,
  tipoviv_vivienda_en_quinta = 14,
  tipoviv_vivienda_en_casa_de_vecindad_callej_n_solar_o_corral_n_ = 15,
  tipoviv_choza_o_caba_a = 16, tipoviv_vivienda_improvisada = 17,
  tipoviv_local_no_destinado_para_habitaci_n_humana = 18,
  tipoviv_otro_tipo_de_vivienda_particular = 19,
  ocup_ocupada_con_personas_presentes = 22, ocup_ocupada_con_personas_ausentes = 23,
  ocup_ocupada_de_uso_ocasional = 24, ocup_desocupada_en_alquiler_o_venta = 26,
  ocup_desocupada_en_construcci_n_o_reparaci_n = 27,
  ocup_desocupada_abandonada_o_cerrada = 28))
viv$tipoviv_viviendas_colectivas <- viv$total_viviendas - viv$total_particulares

hog <- leer_hoja("HOGAR", c(
  hogares_total = 10, tenencia_alquilada = 11,
  tenencia_propia_sin_t_tulo_de_propiedad = 12,
  tenencia_propia_con_t_tulo_de_propiedad = 13,
  tenencia_cedida_por_centro_de_trabajo = 14,
  tenencia_cedida_por_otro_hogar_o_instituci_n = 15,
  tenencia_otra_forma = 16))

# Las hojas no traen exactamente las mismas filas (p. ej. manzanas solo con
# viviendas desocupadas no tienen hogares): se unen por codigo de manzana.
stopifnot(!anyDuplicated(pob$id), !anyDuplicated(viv$id), !anyDuplicated(hog$id))
cat("Filas de Lima y Callao -> POBLACION:", nrow(pob), "| VIVIENDA:", nrow(viv),
    "| HOGAR:", nrow(hog), "\n")
cat("Manzanas de VIVIENDA que no estan en POBLACION:", sum(!viv$id %in% pob$id), "\n")

hog$hogares_con_tenencia <- rowSums(hog[, grep("^tenencia_", names(hog))], na.rm = TRUE)
dif <- sum(hog$hogares_total != hog$hogares_con_tenencia, na.rm = TRUE)
cat("Filas donde el total de hogares no suma las categorias de tenencia:", dif, "\n")

# ------------------------------------------------------------------------------
# 2. % de alquiler de los ambitos de comparacion -------------------------------
# ------------------------------------------------------------------------------
# Distrito de Callao (070101), provincia de Callao (0701xx) y provincia de
# Lima (1501xx). El archivo trae tambien otras provincias de Lima region
# (1502xx en adelante), que no se usan.
hog_amb <- hog |> filter(substr(ubigeo, 1, 4) %in% c("0701", "1501"))

por_distrito <- hog_amb |>
  group_by(ubigeo) |>
  summarise(hogares_alquilados = sum(tenencia_alquilada, na.rm = TRUE),
            hogares_con_tenencia = sum(hogares_con_tenencia), .groups = "drop")

por_provincia <- hog_amb |>
  mutate(ubigeo = ifelse(substr(ubigeo, 1, 4) == "0701",
                         "Provincia Callao (total)", "Provincia de Lima (total)")) |>
  group_by(ubigeo) |>
  summarise(hogares_alquilados = sum(tenencia_alquilada, na.rm = TRUE),
            hogares_con_tenencia = sum(hogares_con_tenencia), .groups = "drop")

# Nombre de cada distrito: la hoja trae el nombre en la columna 5
nombres <- suppressMessages(read_excel(archivo_xlsx, sheet = "HOGAR", col_names = FALSE,
                                       col_types = "text", skip = 7))
nombres <- nombres[grepl("^[0-9]", nombres[[1]]), c(2, 5)] |> distinct()
nombres <- setNames(tools::toTitleCase(tolower(nombres[[2]])), nombres[[1]])

tenencia_ambitos <- bind_rows(por_distrito, por_provincia) |>
  mutate(distrito = ifelse(ubigeo %in% names(nombres), nombres[ubigeo], ubigeo),
         pct_alquiler = round(100 * hogares_alquilados / hogares_con_tenencia, 1)) |>
  select(ubigeo, distrito, hogares_alquilados, hogares_con_tenencia, pct_alquiler)

write.csv(tenencia_ambitos, file.path(dir_procesados, "tenencia_ambitos_2025.csv"),
          row.names = FALSE, fileEncoding = "UTF-8")

cat("\n% de alquiler 2025 (hogares):\n")
print(tenencia_ambitos |> filter(ubigeo %in% c("070101", "Provincia Callao (total)",
                                                "Provincia de Lima (total)")))

# ------------------------------------------------------------------------------
# 3. Manzanas de Bocanegra (las de 2017, por codigo) --------------------------
# ------------------------------------------------------------------------------
source(file.path("scripts", "funciones_manzanas_bocanegra.R"))

claves <- bind_rows(pob[, 1:4], viv[, 1:4], hog[, 1:4]) |> distinct()
unir <- claves |>
  left_join(pob |> select(-ubigeo, -zona, -mz), by = "id") |>
  left_join(viv |> select(-ubigeo, -zona, -mz), by = "id") |>
  left_join(hog |> select(-ubigeo, -zona, -mz), by = "id") |>
  filter(ubigeo == "070101", grepl("^[0-9]{3}", mz), mz != "9999") |>
  mutate(id_comparable = asignar_id(paste0(zona, mz))) |>
  filter(!is.na(id_comparable))

cols_suma <- setdiff(names(unir), c("id", "ubigeo", "zona", "mz", "id_comparable"))

base <- unir |>
  group_by(id_comparable, ZONA = zona) |>
  summarise(manzanas_2025 = paste(sort(mz), collapse = " + "),
            across(all_of(cols_suma), ~ sum(.x, na.rm = TRUE)), .groups = "drop") |>
  mutate(LLAVE_MZS_2017 = llaves_2017(id_comparable), .after = ZONA) |>
  mutate(pct_hombres = round(100 * sexo_hombre / poblacion_total, 1),
         viviendas_con_tenencia = hogares_con_tenencia,
         pct_alquiler = round(100 * tenencia_alquilada / hogares_con_tenencia, 1),
         habitaciones_promedio = NA_real_,
         personas_hogar_promedio = NA_real_,
         personas_por_hogar_aprox = round(poblacion_total / hogares_total, 2),
         hacinamiento_proxy = NA_real_) |>
  select(-total_viviendas, -total_particulares)

write.csv(base, file.path(dir_procesados, "resumen_manzanas_bocanegra_2025.csv"),
          row.names = FALSE, fileEncoding = "UTF-8")

sin_dato <- no_cubiertas(base$id_comparable)
cat("\nManzanas 2025 asignadas a Bocanegra:", nrow(base), "\n")
cat("Manzanas de 2017 sin equivalente en 2025:", length(sin_dato),
    if (length(sin_dato)) paste0("(", paste(sin_dato, collapse = ", "), ")"), "\n")
cat("Manzanas con sufijos sumados:", sum(grepl("\\+", base$manzanas_2025)), "\n")
cat("Poblacion de Bocanegra 2025:", sum(base$poblacion_total, na.rm = TRUE), "\n")
cat("% de alquiler de Bocanegra 2025 (hogares):",
    round(100 * sum(base$tenencia_alquilada, na.rm = TRUE) /
            sum(base$hogares_con_tenencia, na.rm = TRUE), 1), "\n")

# Manzanas 9999 (dispersas) en las zonas censales de Bocanegra: no se asignan
dispersas <- pob |> filter(ubigeo == "070101", mz == "9999", zona %in% unique(substr(mz2017$codigo, 1, 5)))
cat("Poblacion en manzanas 9999 de esas zonas censales (no asignada):",
    sum(dispersas$poblacion_total, na.rm = TRUE), "\n")
