# ==============================================================================
# funciones_manzanas_bocanegra.R
# Caracterizacion Callao - Bocanegra
#
# Regla comun para identificar las manzanas de Bocanegra en los censos 2007 y
# 2025 (que no tienen cartografia) a partir de las 215 manzanas de 2017. La
# usan 07_Censo2007.R y 08_Censo2025.R.
#
# Cada manzana de otro censo se identifica por su codigo zona censal (5) +
# manzana (3 digitos + sufijo opcional, p. ej. "02700021A"):
#   1. Si ese codigo existe tal cual en 2017, se usa ese codigo.
#   2. Si no, se busca por zona + numero de manzana (sin sufijo, "02700021").
#      Asi, una manzana que en un censo tiene letra y en otro no se suma a la
#      de 2017 con el mismo numero (031A -> 031).
#   3. Si tampoco coincide, no es de Bocanegra.
# En el caso 2, si el numero corresponde a varias manzanas de 2017 (021 en
# 2007 frente a 021A y 021C en 2017), el id es el numero y agrupa a todas.
# ==============================================================================

mz2017 <- read.csv(file.path("datos", "procesados", "resumen_manzanas_bocanegra.csv"),
                   colClasses = c(LLAVE_MZS = "character"))["LLAVE_MZS"]
mz2017$codigo <- substr(mz2017$LLAVE_MZS, 11, 19)   # zona + manzana con sufijo
mz2017$numero <- substr(mz2017$LLAVE_MZS, 11, 18)   # zona + numero de manzana

# Devuelve el id de Bocanegra de cada codigo (NA si no es de Bocanegra)
asignar_id <- function(codigo) {
  codigo <- trimws(codigo)
  numero <- substr(codigo, 1, 8)
  ifelse(codigo %in% mz2017$codigo, codigo,
         ifelse(numero %in% mz2017$numero, numero, NA_character_))
}

# Manzanas de 2017 que cubre cada id (una, o varias si el id es un numero)
llaves_2017 <- function(id) {
  vapply(id, function(x) {
    k <- mz2017$LLAVE_MZS[mz2017$codigo == x | (nchar(x) == 8 & mz2017$numero == x)]
    paste(sort(unique(k)), collapse = " + ")
  }, character(1), USE.NAMES = FALSE)
}

# Manzanas de 2017 que no quedaron cubiertas por ningun id
no_cubiertas <- function(ids) {
  cubiertas <- unlist(strsplit(llaves_2017(unique(ids)), " \\+ "))
  setdiff(mz2017$LLAVE_MZS, cubiertas)
}
