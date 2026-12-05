# ==============================================================================
# 01b_Manzanas_Bocanegra.R
# Caracterizacion Callao - Bocanegra
#
# Objetivo: quedarse con las manzanas del A.H. Bocanegra y pegarles los datos
# de REDATAM. Reemplaza el paso que antes se hacia a mano en QGIS (seleccion
# espacial + union de tablas) y produce la entrada de 02_Acondicionar.R.
#
# Metodo:
#   1. Se leen las manzanas del distrito de Callao de GEO GPS PERU
#      ("Manzanas_Poblacion", 9,731 poligonos, EPSG:4326) y se pasan a UTM 18S
#      (EPSG:32718), el sistema de ZONAS.shp.
#   2. Se seleccionan las manzanas que tocan algun lote de ZONAS.shp
#      (st_intersects). Este criterio da exactamente las 215 manzanas de
#      manzanas_bocanegra.gpkg, la capa que se armo antes en QGIS. Con el
#      criterio del centroide salen solo 210 (se pierden 5 manzanas del borde).
#   3. Se unen con resumen_manzanas_callao.csv (salida de 01_Importar_datos.R)
#      por LLAVE_MZS = area_id. Es una union por la izquierda: las manzanas sin
#      bloque en REDATAM se quedan con NA (las trata 02_Acondicionar.R).
#
# Entradas:
#   - Manzanas GEO GPS de Callao y ZONAS.shp (fuera del repositorio; ajustar
#     las rutas de abajo si cambian)
#   - datos/procesados/resumen_manzanas_callao.csv
#
# Salida (datos/procesados/):
#   - resumen_manzanas_bocanegra.csv (215 manzanas, una fila por manzana)
# ==============================================================================

library(sf)

dir_procesados <- file.path("datos", "procesados")
dir_gis        <- "C:/Users/Micaela Cusipuma/OneDrive/BOCANEGRA"

archivo_manzanas_callao <- file.path(
  "C:/Users/Micaela Cusipuma/Downloads",
  "CALLAO_CALLAO_0701_Manzanas_Poblacion_JP_SuyoPomalia_geogpsperu_931381206",
  "CALLAO_CALLAO_0701_Manzanas_Poblacion_JP_SuyoPomalia_geogpsperu_931381206.shp"
)
archivo_zonas <- file.path(dir_gis, "ZONAS", "ZONAS.shp")

# ------------------------------------------------------------------------------
# 1. Leer capas ---------------------------------------------------------------
# ------------------------------------------------------------------------------
manzanas_callao <- st_read(archivo_manzanas_callao, quiet = TRUE) |>
  st_transform(32718)
lotes <- st_read(archivo_zonas, quiet = TRUE)
stopifnot(st_crs(manzanas_callao) == st_crs(lotes))

cat("Manzanas del distrito de Callao (GEO GPS):", nrow(manzanas_callao), "\n")

# ------------------------------------------------------------------------------
# 2. Seleccionar las manzanas que tocan algun lote de Bocanegra ---------------
# ------------------------------------------------------------------------------
area_bocanegra <- st_union(st_make_valid(lotes))
toca <- lengths(st_intersects(manzanas_callao, area_bocanegra)) > 0

manzanas <- st_drop_geometry(manzanas_callao)[toca, c("LLAVE_MZS", "Mz", "CODCCPP", "ZONA", "AREA")]
cat("Manzanas de Bocanegra:", nrow(manzanas), "\n")
stopifnot(!anyDuplicated(manzanas$LLAVE_MZS))

# ------------------------------------------------------------------------------
# 3. Unir con los datos de REDATAM --------------------------------------------
# ------------------------------------------------------------------------------
resumen_callao <- read.csv(file.path(dir_procesados, "resumen_manzanas_callao.csv"),
                           colClasses = c(area_id = "character", mza = "character"),
                           encoding = "UTF-8")

base <- merge(manzanas, resumen_callao, by.x = "LLAVE_MZS", by.y = "area_id",
              all.x = TRUE, sort = FALSE)
base <- base[match(manzanas$LLAVE_MZS, base$LLAVE_MZS), ]  # orden de la capa GEO GPS

# Las etiquetas de texto quedan vacias (no NA) en las manzanas sin REDATAM,
# como en la capa de QGIS: asi el reporte de NA de 02_Acondicionar.R cuenta
# solo las 36 columnas de datos.
for (col in c("manzana_label", "mza")) base[[col]][is.na(base[[col]])] <- ""

sin_dato <- base$LLAVE_MZS[is.na(base$poblacion_total)]
cat("Manzanas sin bloque en REDATAM:", length(sin_dato),
    if (length(sin_dato)) paste0("(", paste(sin_dato, collapse = ", "), ")"), "\n")

write.csv(base, file.path(dir_procesados, "resumen_manzanas_bocanegra.csv"),
          row.names = FALSE, fileEncoding = "UTF-8")

cat("Listo:", file.path(dir_procesados, "resumen_manzanas_bocanegra.csv"),
    "|", nrow(base), "manzanas x", ncol(base), "columnas\n")
