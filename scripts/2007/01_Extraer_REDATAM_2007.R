# ==============================================================================
# 01_Extraer_REDATAM_2007.R
# Caracterizacion Callao - Bocanegra  |  Censo 2007 (subcarpeta aparte de 2017)
#
# Objetivo: extraer del REDATAM web del INEI (Censos Nacionales 2007: XI de
# Poblacion y VI de Vivienda) tablas de frecuencia de las mismas variables que
# se usaron del Censo 2017, y guardarlas en datos/2007/ para que NO se mezclen
# con los datos de 2017.
#
# IMPORTANTE - nivel geografico: la base publica REDATAM 2007 solo tiene tres
# niveles: Departamento > Provincia > Distrito (verificado en el diccionario de
# "Variables geograficas" del portal). NO existe zona, centro poblado ni
# manzana, por lo que no se puede replicar la extraccion por manzana de 2017.
# Aqui se extrae a nivel de DISTRITO para:
#   - Provincia Constitucional del Callao (7 distritos)
#   - Provincia de Lima (43 distritos)
# que es el mismo universo de comparacion de los scripts 04 y 05 (2017).
#
# Portal: https://censos.inei.gob.pe/Censos2007/Redatam/
# Salidas:
#   datos/2007/crudos/*.html                       respuesta cruda de REDATAM
#   datos/2007/procesados/diccionario_variables_2007.csv
#   datos/2007/procesados/censo2007_distritos_largo.csv
#   datos/2007/procesados/pct_alquiler_distritos_2007.csv
# ==============================================================================

library(httr)
library(rvest)
library(xml2)
library(dplyr)
library(readr)

# setwd("C:/Caracterizacion_Callao_Bocanegra")   # si no se abre el .Rproj

dir_crudos     <- file.path("datos", "2007", "crudos")
dir_procesados <- file.path("datos", "2007", "procesados")
dir.create(dir_crudos,     recursive = TRUE, showWarnings = FALSE)
dir.create(dir_procesados, recursive = TRUE, showWarnings = FALSE)

url_base <- "https://censos.inei.gob.pe/cgibin/RpWebEngine.exe/Frequency"

# ------------------------------------------------------------------------------
# 1. Lista de variables a extraer ----------------------------------------------
# ------------------------------------------------------------------------------
# modulo: ITEM del formulario REDATAM (FREQVIV = vivienda, FREQHOG = hogar,
#         FREQPOB = poblacion). nucleo = TRUE: las 6 variables de 2017.
variables <- tibble::tribble(
  ~nombre,              ~modulo,   ~codigo_redatam,       ~etiqueta_2007,                                            ~nucleo, ~equivalente_2017,
  "sexo",               "FREQPOB", "Poblacio.P02SEXO",    "P: Segun sexo",                                           TRUE,  "sexo_callao.xlsx",
  "tipo_vivienda",      "FREQVIV", "Vivienda.V01TIPOVIV", "V: Tipo de vivienda",                                     TRUE,  "tipo_vivienda_callao.xlsx",
  "condicion_ocupacion","FREQVIV", "Vivienda.V02CONDIOC", "V: Condicion de ocupacion de la vivienda",                TRUE,  "condicion_ocupacion_vivienda_callao.xlsx",
  "tenencia",           "FREQVIV", "Vivienda.V09OCUPA",   "V: Tenencia de la vivienda - La vivienda que ocupa es:",  TRUE,  "tenencia_vivienda_callao.xlsx",
  "habitaciones",       "FREQVIV", "Vivienda.V08NROHABI", "V: Nro. de habitaciones o piezas que tiene la vivienda",  TRUE,  "nro_habitaciones_callao.xlsx",
  "personas_hogar",     "FREQHOG", "Hogar.RETTOTAL",      "H: Nro. total de personas censadas (por hogar)",          TRUE,  "personas_por_hogar_callao.xlsx",
  # Complementarias (no se extrajeron en 2017; utiles para caracterizar)
  "material_paredes",   "FREQVIV", "Vivienda.V03APARED",  "V: Material predominante en las paredes",                 FALSE, NA,
  "material_pisos",     "FREQVIV", "Vivienda.V03BPISOS",  "V: Material predominante en los pisos",                   FALSE, NA,
  "agua",               "FREQVIV", "Vivienda.V04ABASAGU", "V: Abastecimiento de agua en la vivienda",                FALSE, NA,
  "servicio_higienico", "FREQVIV", "Vivienda.V06SERVHIG", "V: Servicio higienico que tiene la vivienda",             FALSE, NA,
  "alumbrado",          "FREQVIV", "Vivienda.V07ALUMBRA", "V: La vivienda tiene alumbrado electrico",                FALSE, NA,
  "edad_quinquenal",    "FREQPOB", "Poblacio.EDQUINQ",    "P: Edad en grupos quinquenales",                          FALSE, NA
)

# Selecciones geograficas (archivos .sel de REDATAM). "Lima.sel" es el
# DEPARTAMENTO de Lima (incluye otras provincias); se filtra despues a la
# provincia de Lima (ubigeo 1501xx).
ambitos <- c(callao = "Callao.sel", lima = "Lima.sel")

write_csv(variables, file.path(dir_procesados, "diccionario_variables_2007.csv"))

# ------------------------------------------------------------------------------
# 2. Consulta a REDATAM --------------------------------------------------------
# ------------------------------------------------------------------------------
# El POST devuelve una pagina con un iframe; la tabla esta en la URL del iframe.
consultar <- function(modulo, codigo, seleccion) {
  r <- POST(url_base, encode = "form", body = list(
    MAIN = "WebServerMain.inl", BASE = "CPV2007", CODIGO = "xxUsuarioxx",
    ITEM = modulo, MODE = "RUN", TITLE = "", VARIABLE = codigo,
    AREABREAK = "Distrito", SELECT = seleccion, INLINESELECTION = "",
    FORMAT = "HTML", SUBMIT = "Ejecutar"))
  stop_for_status(r)
  pagina <- content(r, as = "text", encoding = "latin1")
  src <- regmatches(pagina, regexpr('src="[^"]+"', pagina))
  if (length(src) == 0) stop("REDATAM no devolvio tabla para ", codigo, " / ", seleccion)
  u <- gsub('^src="|"$', "", src)
  u <- sub("^http://", "https://", u)
  u <- gsub("\\s+&", "&", u)
  rr <- GET(u)
  stop_for_status(rr)
  content(rr, as = "raw")
}

# ------------------------------------------------------------------------------
# 3. Parser de la tabla --------------------------------------------------------
# ------------------------------------------------------------------------------
# Un bloque por distrito:
#   AREA # 070101 | Prov. Constitucional del Callao Dist. Callao
#   Categorias | Casos | % | Acumulado %
#   <categoria> | n | % | % acum   ... Total | n | 100 | 100
#   NSA : | n            (No Sabe / No aplica; no siempre aparece)
a_numero <- function(x) as.numeric(gsub(",", "", x))

parsear <- function(raw) {
  h <- read_html(raw, encoding = "latin1")
  filas <- html_elements(h, "tr") |>
    lapply(function(x) trimws(gsub("\\s+", " ", html_text(html_elements(x, "td")))))
  filas <- filas[lengths(filas) > 0 & vapply(filas, function(f) any(nzchar(f)), logical(1))]

  salida <- list(); ubigeo <- provincia <- distrito <- NA_character_
  for (f in filas) {
    if (grepl("^AREA #", f[1])) {
      ubigeo <- trimws(sub("^AREA #", "", f[1]))
      # Callao: "Prov. X Dist. Y"  |  Lima: "Dpto. Lima Prov. X Dist. Y"
      m <- regmatches(f[2], regexec("Prov\\. (.*) Dist\\. (.*)$", f[2]))[[1]]
      if (length(m) != 3) stop("Encabezado de area no reconocido: ", f[2])
      provincia <- m[2]; distrito <- m[3]
    } else if (f[1] == "RESUMEN") {
      # Bloque final con el total de TODA la seleccion (sin fila "AREA #"):
      # Callao.sel = provincia de Callao; Lima.sel = departamento de Lima.
      # Se marca aparte para que no se pegue al ultimo distrito.
      ubigeo <- provincia <- distrito <- "RESUMEN"
    } else if (grepl("^Categor", f[1])) {
      next
    } else if (grepl("^NSA", f[1])) {
      salida[[length(salida) + 1]] <- data.frame(ubigeo, provincia, distrito,
        categoria = "NSA (no aplica)", casos = a_numero(f[2]), pct = NA_real_,
        tipo_fila = "no_aplica")
    } else if (length(f) >= 3 && grepl("^[0-9,]+$", f[2]) && grepl("^[0-9.]+$", f[3])) {
      salida[[length(salida) + 1]] <- data.frame(ubigeo, provincia, distrito,
        categoria = f[1], casos = a_numero(f[2]), pct = as.numeric(f[3]),
        tipo_fila = ifelse(f[1] == "Total", "total", "categoria"))
    }
  }
  bind_rows(salida)
}

# ------------------------------------------------------------------------------
# 4. Ejecutar todas las consultas ----------------------------------------------
# ------------------------------------------------------------------------------
resultados <- list()
for (i in seq_len(nrow(variables))) {
  v <- variables[i, ]
  for (a in names(ambitos)) {
    cat(sprintf("[%s] %-20s %s\n", format(Sys.time(), "%H:%M:%S"), v$nombre, a))
    raw <- consultar(v$modulo, v$codigo_redatam, ambitos[[a]])
    writeBin(raw, file.path(dir_crudos, sprintf("%s_%s.html", v$nombre, a)))
    tab <- parsear(raw)
    if (nrow(tab) == 0) stop("Tabla vacia o no reconocida: ", v$nombre, " / ", a)
    resultados[[length(resultados) + 1]] <- tab |>
      mutate(variable = v$nombre, ambito_consulta = a, .before = 1)
    Sys.sleep(1)   # no saturar el servidor del INEI
  }
}

# ------------------------------------------------------------------------------
# 5. Tabla larga (solo provincias Callao y Lima) -------------------------------
# ------------------------------------------------------------------------------
largo <- bind_rows(resultados) |>
  filter(grepl("^0701", ubigeo) | grepl("^1501", ubigeo)) |>
  mutate(ambito = ifelse(grepl("^0701", ubigeo), "Provincia Callao", "Provincia Lima"),
         censo = 2007L) |>
  select(censo, ambito, ubigeo, provincia, distrito, variable, categoria,
         casos, pct, tipo_fila) |>
  arrange(ambito, ubigeo, variable)
# Ojo: NO usar distinct(). REDATAM a veces repite una categoria con el mismo
# nombre y casos (p. ej. "25-30 personas" x2 en Ate) y el Total las cuenta a ambas.

# Control: el bloque RESUMEN de Callao debe ser igual a la suma de sus 6 distritos
resumen_callao <- bind_rows(resultados) |>
  filter(ubigeo == "RESUMEN", ambito_consulta == "callao", tipo_fila == "total") |>
  select(variable, total_resumen = casos)
suma_distritos <- largo |>
  filter(ambito == "Provincia Callao", tipo_fila == "total") |>
  group_by(variable) |> summarise(total_distritos = sum(casos), .groups = "drop")
control <- inner_join(resumen_callao, suma_distritos, by = "variable")
if (any(control$total_resumen != control$total_distritos)) {
  print(control); stop("La suma de distritos de Callao no coincide con RESUMEN")
}
cat("Control OK: suma de los 6 distritos de Callao == RESUMEN en las",
    nrow(control), "variables\n")

write_csv(largo, file.path(dir_procesados, "censo2007_distritos_largo.csv"))

# ------------------------------------------------------------------------------
# 6. % de alquiler por distrito (equivalente a pct_alquiler_*.csv de 2017) -----
# ------------------------------------------------------------------------------
# % alquiler = viviendas alquiladas / viviendas con dato de tenencia (fila Total
# del bloque; excluye NSA), igual que en 2017.
tenencia <- largo |> filter(variable == "tenencia")

por_distrito <- tenencia |>
  group_by(censo, ambito, ubigeo, provincia, distrito) |>
  summarise(alquiladas = sum(casos[categoria == "Alquilada"]),
            total_con_dato = sum(casos[tipo_fila == "total"]),
            .groups = "drop")

# Total de cada provincia = suma de sus distritos (Lima y Callao se mantienen
# como ambitos independientes, igual que en 2017; no se suman entre si)
por_provincia <- por_distrito |>
  group_by(censo, ambito) |>
  summarise(ubigeo = NA_character_, provincia = first(provincia),
            distrito = "TOTAL PROVINCIA",
            alquiladas = sum(alquiladas), total_con_dato = sum(total_con_dato),
            .groups = "drop")

pct_alquiler <- bind_rows(por_distrito, por_provincia) |>
  mutate(pct_alquiler = round(100 * alquiladas / total_con_dato, 2)) |>
  arrange(ambito, distrito == "TOTAL PROVINCIA", desc(pct_alquiler))

write_csv(pct_alquiler, file.path(dir_procesados, "pct_alquiler_distritos_2007.csv"))

cat("\nListo. Filas en tabla larga:", nrow(largo), "\n")
cat("Distritos Callao:", n_distinct(largo$ubigeo[largo$ambito == "Provincia Callao"]),
    "| Distritos Lima:", n_distinct(largo$ubigeo[largo$ambito == "Provincia Lima"]), "\n")
