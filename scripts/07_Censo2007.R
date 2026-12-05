# ==============================================================================
# 07_Censo2007.R
# Caracterizacion Callao - Bocanegra
#
# Objetivo: replicar para el Censo 2007 la base por manzana de Bocanegra de
# 2017 y calcular el % de alquiler de los ambitos de comparacion (distrito de
# Callao, provincia de Callao y provincia de Lima).
#
# Fuente: microdatos del Censo 2007 (INEI), archivo de vivienda-hogar
# "VIVIENDA CPV2007.sav" (un registro por hogar; las viviendas desocupadas o
# con personas ausentes tienen un registro con VHOGAR = 0). Se extrae del
# .rar de datos/crudos/2007/ y no se sube a git (pesa 1.9 GB).
#
# Universos (los mismos que en 2017):
#   - Tipo de vivienda y condicion de ocupacion: todas las viviendas
#     (un registro por vivienda: VHOGAR 0 o 1).
#   - Tenencia y habitaciones: viviendas ocupadas con personas presentes
#     (V09 y V08 solo vienen en el registro del primer hogar, VHOGAR = 1).
#   - Personas por hogar: hogares en viviendas particulares (VHOGAR 1 a 8).
#   - Poblacion y sexo: REH y REM de todos los hogares (suman los 415,888
#     habitantes oficiales del distrito de Callao).
#
# Manzanas de Bocanegra: no hay cartografia de 2007. Se identifican con las
# 215 manzanas de 2017 por codigo (regla en funciones_manzanas_bocanegra.R).
#
# Salidas (datos/procesados/):
#   - resumen_manzanas_bocanegra_2007.csv (una fila por id de Bocanegra:
#                                          codigo de 2017 o zona + numero)
#   - tenencia_ambitos_2007.csv           (% de alquiler por distrito y total
#                                          de las provincias de Callao y Lima)
# ==============================================================================

library(haven)
library(dplyr)

dir_crudos     <- file.path("datos", "crudos", "2007")
dir_procesados <- file.path("datos", "procesados")
archivo_sav    <- file.path(dir_crudos, "VIVIENDA CPV2007.sav")

if (!file.exists(archivo_sav)) {
  stop("Falta ", archivo_sav, ". Extraelo de 'CPV 2007.rar' (solo el archivo de ",
       "VIVIENDA) en la misma carpeta.")
}

# ------------------------------------------------------------------------------
# 1. Leer los microdatos (solo las columnas y provincias que se usan) ---------
# ------------------------------------------------------------------------------
viv <- read_sav(archivo_sav, col_select = c(CCDD, CCPP, CCDI, ZONA, VHOGAR,
                                            MANZANA, MANZANAALF, V01, V02,
                                            V08, V09, RET, REH, REM)) |>
  zap_labels() |>
  filter((CCDD == "07" & CCPP == "01") | (CCDD == "15" & CCPP == "01")) |>
  mutate(ubigeo = paste0(CCDD, CCPP, CCDI),
         VHOGAR = as.integer(VHOGAR))

cat("Registros de las provincias de Callao y Lima:", nrow(viv), "\n")

# ------------------------------------------------------------------------------
# 2. % de alquiler de los ambitos de comparacion -------------------------------
# ------------------------------------------------------------------------------
ubigeos <- read_sav(file.path(dir_crudos, "Tabla de ubicación geográfica.sav")) |>
  zap_labels()

con_tenencia <- viv |> filter(VHOGAR == 1, !is.na(V09))

por_distrito <- con_tenencia |>
  group_by(ubigeo) |>
  summarise(viviendas_alquiladas = sum(V09 == 1),
            viviendas_con_tenencia = n(), .groups = "drop")

por_provincia <- con_tenencia |>
  mutate(ubigeo = ifelse(substr(ubigeo, 1, 2) == "07",
                         "Provincia Callao (total)", "Provincia de Lima (total)")) |>
  group_by(ubigeo) |>
  summarise(viviendas_alquiladas = sum(V09 == 1),
            viviendas_con_tenencia = n(), .groups = "drop")

tenencia_ambitos <- bind_rows(por_distrito, por_provincia) |>
  mutate(pct_alquiler = round(100 * viviendas_alquiladas / viviendas_con_tenencia, 1))

# Nombre del distrito desde la tabla de ubicacion geografica del INEI
nombres <- setNames(tools::toTitleCase(tolower(ubigeos$nomdist07)),
                    paste0(ubigeos$ccdd, ubigeos$ccpp, ubigeos$ccdi))
tenencia_ambitos$distrito <- ifelse(tenencia_ambitos$ubigeo %in% names(nombres),
                                    nombres[tenencia_ambitos$ubigeo], tenencia_ambitos$ubigeo)
tenencia_ambitos <- tenencia_ambitos |>
  select(ubigeo, distrito, viviendas_alquiladas, viviendas_con_tenencia, pct_alquiler)

write.csv(tenencia_ambitos, file.path(dir_procesados, "tenencia_ambitos_2007.csv"),
          row.names = FALSE, fileEncoding = "UTF-8")

cat("\n% de alquiler 2007:\n")
print(tenencia_ambitos |> filter(ubigeo %in% c("070101", "Provincia Callao (total)",
                                                "Provincia de Lima (total)")))

# ------------------------------------------------------------------------------
# 3. Manzanas de Bocanegra (las de 2017, por codigo) --------------------------
# ------------------------------------------------------------------------------
# Regla de identificacion: ver funciones_manzanas_bocanegra.R
source(file.path("scripts", "funciones_manzanas_bocanegra.R"))

callao <- viv |>
  filter(ubigeo == "070101") |>
  mutate(LLAVE_MZS = asignar_id(paste0(ZONA, MANZANA, trimws(MANZANAALF)))) |>
  filter(!is.na(LLAVE_MZS))

viviendas  <- callao |> filter(VHOGAR %in% 0:1)
presentes  <- callao |> filter(VHOGAR == 1)
hogares    <- callao |> filter(VHOGAR %in% 1:8, V01 <= 8)
todos_hog  <- callao |> filter(VHOGAR >= 1)

contar <- function(d, var, codigos, nombres, prefijo) {
  out <- d |>
    group_by(LLAVE_MZS) |>
    summarise(across(all_of(var), list), .groups = "drop")
  for (i in seq_along(codigos)) {
    out[[paste0(prefijo, nombres[i])]] <- sapply(out[[var]], function(x) sum(x %in% codigos[[i]], na.rm = TRUE))
  }
  out[[var]] <- NULL
  out
}

tipoviv <- contar(viviendas, "V01",
  list(1, 2, 4, 6, 9:16, 3, 7, 8, 5),
  c("casa_independiente", "departamento_en_edificio",
    "vivienda_en_casa_de_vecindad_callej_n_solar_o_corral_n_", "vivienda_improvisada",
    "viviendas_colectivas", "vivienda_en_quinta",
    "local_no_destinado_para_habitaci_n_humana", "otro_tipo_de_vivienda_particular",
    "choza_o_caba_a"),
  "tipoviv_")

ocup <- contar(viviendas, "V02",
  list(1, 2, 3, 7, 6, 5, 4),
  c("ocupada_con_personas_presentes", "ocupada_con_personas_ausentes",
    "ocupada_de_uso_ocasional", "desocupada_otra_causa",
    "desocupada_abandonada_o_cerrada", "desocupada_en_construcci_n_o_reparaci_n",
    "desocupada_en_alquiler_o_venta"),
  "ocup_")

tenencia <- contar(presentes |> filter(!is.na(V09)), "V09",
  list(1, 2, 3, 4, 5, 6),
  c("alquilada", "propia_por_invasi_n", "propia_pagando_a_plazos",
    "propia_totalmente_pagada", "cedida", "otra_forma"),
  "tenencia_")

habit <- presentes |>
  filter(!is.na(V08), V08 > 0) |>
  group_by(LLAVE_MZS) |>
  summarise(habitaciones_promedio = round(mean(V08), 0),
            viviendas_con_dato_habitaciones = n(), .groups = "drop")

pph <- hogares |>
  filter(!is.na(RET)) |>
  group_by(LLAVE_MZS) |>
  summarise(personas_hogar_promedio = round(mean(RET), 0),
            hogares_con_dato = n(), .groups = "drop")

pob <- todos_hog |>
  group_by(LLAVE_MZS) |>
  summarise(sexo_hombre = sum(REH, na.rm = TRUE),
            sexo_mujer = sum(REM, na.rm = TRUE), .groups = "drop")

# Una fila por id: manzanas de 2007 que lo forman y manzanas de 2017 que cubre
fusiones <- callao |>
  distinct(LLAVE_MZS, ZONA, mz07 = paste0(MANZANA, trimws(MANZANAALF))) |>
  group_by(LLAVE_MZS, ZONA) |>
  summarise(manzanas_2007 = paste(sort(mz07), collapse = " + "), .groups = "drop") |>
  mutate(LLAVE_MZS_2017 = llaves_2017(LLAVE_MZS))

base <- fusiones |>
  left_join(pob, by = "LLAVE_MZS") |>
  left_join(tipoviv, by = "LLAVE_MZS") |>
  left_join(ocup, by = "LLAVE_MZS") |>
  left_join(tenencia, by = "LLAVE_MZS") |>
  left_join(habit, by = "LLAVE_MZS") |>
  left_join(pph, by = "LLAVE_MZS") |>
  mutate(poblacion_total = sexo_hombre + sexo_mujer,
         pct_hombres = round(100 * sexo_hombre / poblacion_total, 1),
         viviendas_con_tenencia = rowSums(across(starts_with("tenencia_"))),
         pct_alquiler = round(100 * tenencia_alquilada / viviendas_con_tenencia, 1),
         hacinamiento_proxy = round(personas_hogar_promedio / habitaciones_promedio, 2)) |>
  rename(id_comparable = LLAVE_MZS)

write.csv(base, file.path(dir_procesados, "resumen_manzanas_bocanegra_2007.csv"),
          row.names = FALSE, fileEncoding = "UTF-8")

sin_dato <- no_cubiertas(base$id_comparable)
cat("\nManzanas de 2007 en Bocanegra:", nrow(base), "| cubren", nrow(mz2017) - length(sin_dato),
    "de las", nrow(mz2017), "manzanas de 2017\n")
cat("Manzanas de 2017 sin manzana en 2007:", length(sin_dato),
    if (length(sin_dato)) paste0("(", paste(sin_dato, collapse = ", "), ")"), "\n")
cat("Ids que juntan varias manzanas (de 2007 o de 2017):",
    sum(grepl("\\+", base$manzanas_2007) | grepl("\\+", base$LLAVE_MZS_2017)), "\n")
cat("Poblacion de Bocanegra 2007:", sum(base$poblacion_total, na.rm = TRUE), "\n")
cat("% de alquiler de Bocanegra 2007:",
    round(100 * sum(base$tenencia_alquilada, na.rm = TRUE) /
            sum(base$viviendas_con_tenencia, na.rm = TRUE), 1), "\n")
