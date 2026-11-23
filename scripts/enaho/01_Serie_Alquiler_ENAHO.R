# ==============================================================================
# 01_Serie_Alquiler_ENAHO.R
# Caracterizacion Callao - Bocanegra  |  ENAHO (carpeta aparte de censos 2007/2017)
#
# Objetivo: serie anual 2000-2025 del % de hogares que ALQUILAN su vivienda
# (pregunta P105A, modulo 100 "Caracteristicas de la Vivienda y del Hogar" de la
# ENAHO del INEI) para tres ambitos: Nacional, Lima Metropolitana y Callao.
#
# LIMITACION IMPORTANTE: ENAHO es una encuesta por MUESTREO. Sirve como contexto
# regional/temporal, NO para estimar el % de alquiler de Bocanegra ni de ningun
# asentamiento humano (no hay muestra suficiente ni marca de asentamiento humano).
# Para Callao la muestra es pequena (sobre todo antes de 2007): leer siempre el
# intervalo de confianza (ic95_inf/ic95_sup) y `n_hogares`.
#
# Fuente: https://proyectos.inei.gob.pe/microdatos/  (SPSS, modulo 01 = p. 100)
#   2000-2003 : "ENAHO Metodologia ANTERIOR"   (IV trimestre / may-dic 2003)
#   2004-2025 : "ENAHO Metodologia ACTUALIZADA" (anual)
# OJO: hay un quiebre de serie entre 2003 y 2004 (cambio de metodologia/muestra).
# 2026 no se incluye: el INEI aun no publica el anual (solo trimestres 1 y 2).
#
# Salidas (datos/enaho/procesados/):
#   enaho_fuentes.csv, enaho_tenencia_serie.csv, enaho_pct_alquiler_serie.csv
# Descargas: datos/enaho/crudos/<anio>/ (solo el .sav del modulo 100; no se
# versiona en git).
# ==============================================================================

library(haven)
library(dplyr)
library(readr)

# setwd("C:/Caracterizacion_Callao_Bocanegra")   # si no se abre el .Rproj

dir_crudos     <- file.path("datos", "enaho", "crudos")
dir_procesados <- file.path("datos", "enaho", "procesados")
dir.create(dir_crudos,     recursive = TRUE, showWarnings = FALSE)
dir.create(dir_procesados, recursive = TRUE, showWarnings = FALSE)
options(timeout = 900)

url_base <- "https://proyectos.inei.gob.pe/iinei/srienaho/descarga/SPSS/"

# ------------------------------------------------------------------------------
# 1. Fuentes: codigo de encuesta del INEI por anio (catalogo de microdatos) -----
# ------------------------------------------------------------------------------
fuentes <- tibble::tribble(
  ~anio, ~codigo, ~serie,        ~periodo,
  2000,   30,     "ANTERIOR",    "IV trimestre",
  2001,   52,     "ANTERIOR",    "IV trimestre",
  2002,   91,     "ANTERIOR",    "IV trimestre",
  2003,   31,     "ANTERIOR",    "May-Dic",
  2004,  280,     "ACTUALIZADA", "Anual",
  2005,  281,     "ACTUALIZADA", "Anual",
  2006,  282,     "ACTUALIZADA", "Anual",
  2007,  283,     "ACTUALIZADA", "Anual",
  2008,  284,     "ACTUALIZADA", "Anual",
  2009,  285,     "ACTUALIZADA", "Anual",
  2010,  279,     "ACTUALIZADA", "Anual",
  2011,  291,     "ACTUALIZADA", "Anual",
  2012,  324,     "ACTUALIZADA", "Anual",
  2013,  404,     "ACTUALIZADA", "Anual",
  2014,  440,     "ACTUALIZADA", "Anual",
  2015,  498,     "ACTUALIZADA", "Anual",
  2016,  546,     "ACTUALIZADA", "Anual",
  2017,  603,     "ACTUALIZADA", "Anual",
  2018,  634,     "ACTUALIZADA", "Anual",
  2019,  687,     "ACTUALIZADA", "Anual",
  2020,  737,     "ACTUALIZADA", "Anual",
  2021,  759,     "ACTUALIZADA", "Anual",
  2022,  784,     "ACTUALIZADA", "Anual",
  2023,  906,     "ACTUALIZADA", "Anual",
  2024,  966,     "ACTUALIZADA", "Anual",
  2025, 1031,     "ACTUALIZADA", "Anual"
)

# ------------------------------------------------------------------------------
# 2. Descargar y extraer SOLO el .sav del modulo 100 ----------------------------
# ------------------------------------------------------------------------------
obtener_sav <- function(anio, codigo) {
  dir_anio <- file.path(dir_crudos, anio)
  dir.create(dir_anio, showWarnings = FALSE)
  sav <- list.files(dir_anio, pattern = "100\\.sav$", ignore.case = TRUE, full.names = TRUE)
  if (length(sav) == 1) return(sav)

  zip_ruta <- file.path(dir_anio, sprintf("%s-Modulo01.zip", codigo))
  if (!file.exists(zip_ruta)) {
    download.file(paste0(url_base, codigo, "-Modulo01.zip"), zip_ruta,
                  mode = "wb", quiet = TRUE)
  }
  contenido <- unzip(zip_ruta, list = TRUE)$Name
  # useBytes: algunos nombres del zip (p. ej. "Ficha Tecnica.pdf") traen tildes
  # en una codificacion antigua y haran fallar la busqueda si se interpretan.
  objetivo  <- contenido[grepl("100\\.sav$", contenido, ignore.case = TRUE, useBytes = TRUE)]
  if (length(objetivo) != 1)
    stop(anio, ": se esperaba un unico *100.sav en el zip y hay ", length(objetivo))
  unzip(zip_ruta, files = objetivo, exdir = dir_anio, junkpaths = TRUE)
  unlink(zip_ruta)   # el zip pesa; el .sav queda
  list.files(dir_anio, pattern = "100\\.sav$", ignore.case = TRUE, full.names = TRUE)
}

# ------------------------------------------------------------------------------
# 3. Leer y estandarizar el modulo 100 ------------------------------------------
# ------------------------------------------------------------------------------
# Clasifica P105A por la ETIQUETA (no por el codigo numerico, que cambia entre
# anios) usando fragmentos sin tildes por los problemas de codificacion.
clasificar_tenencia <- function(codigo, etiquetas) {
  lab <- tolower(names(etiquetas)[match(codigo, etiquetas)])
  out <- ifelse(grepl("alquil", lab), "Alquilada",
         ifelse(grepl("invasi", lab), "Propia por invasion",
         ifelse(grepl("plazos|compr|pagand", lab), "Propia (pagada o a plazos)",
         ifelse(grepl("totalmente", lab), "Propia (pagada o a plazos)",
         ifelse(grepl("cedida", lab), "Cedida",
         ifelse(grepl("otra", lab), "Otra forma", NA_character_))))))
  if (any(is.na(out) & !is.na(codigo)))
    stop("Etiqueta de P105A no reconocida: ",
         paste(unique(lab[is.na(out) & !is.na(codigo)]), collapse = " | "))
  out
}

leer_modulo100 <- function(ruta) {
  x <- read_sav(ruta)
  names(x) <- tolower(names(x))
  req <- c("conglome", "estrato", "dominio", "ubigeo", "p105a")
  if (!all(req %in% names(x))) stop("Faltan variables: ", paste(setdiff(req, names(x)), collapse = ", "))

  peso <- if ("factor07" %in% names(x)) "factor07" else grep("^factor", names(x), value = TRUE)[1]
  if (is.na(peso)) stop("Sin variable de factor de expansion")

  dom_lab <- attr(x$dominio, "labels")
  es_limamet <- if (!is.null(dom_lab)) {
    grepl("lima metrop", tolower(names(dom_lab)[match(x$dominio, dom_lab)]))
  } else x$dominio == 8
  es_limamet[is.na(es_limamet)] <- FALSE

  out <- tibble(
    estrato  = as.character(as.numeric(x$estrato)),
    psu      = as.character(x$conglome),
    w        = as.numeric(x[[peso]]),
    # ubigeo viene como texto con espacio inicial en los anios antiguos (" 10101")
    ubigeo   = sprintf("%06d", as.integer(trimws(as.character(x$ubigeo)))),
    limamet  = es_limamet,
    tenencia = clasificar_tenencia(as.numeric(x$p105a), attr(x$p105a, "labels"))
  ) |> mutate(callao = substr(ubigeo, 1, 2) == "07")

  # Registros con tenencia pero sin factor de expansion (p. ej. 9 en 2003): no se
  # pueden ponderar; se excluyen y se registra cuantos fueron.
  sin_peso <- sum(!is.na(out$tenencia) & (is.na(out$w) | out$w <= 0))
  out$tenencia[is.na(out$w) | out$w <= 0] <- NA
  out$w[is.na(out$w)] <- 0
  structure(out, peso_usado = peso, sin_peso = sin_peso)
}

# ------------------------------------------------------------------------------
# 4. Estimador de proporcion con error estandar (linearizacion de Taylor) ------
# ------------------------------------------------------------------------------
# Diseno: estratos = ESTRATO, conglomerados = CONGLOME. Se usa TODA la muestra
# del anio para el diseno y se restringe al dominio con un indicador, de modo que
# los conglomerados sin casos del dominio entren con valor cero (estimacion de
# dominio correcta). Estratos con un solo conglomerado se omiten de la varianza.
estimar_prop <- function(df, dominio, categoria) {
  v  <- !is.na(df$tenencia)
  d  <- as.numeric(dominio & v)
  y  <- as.numeric(df$tenencia %in% categoria)
  sw <- sum(df$w * d)
  if (sw == 0 || sum(d) == 0) return(c(p = NA, se = NA, n = 0, N = 0))
  p  <- sum(df$w * d * y) / sw
  z  <- df$w * d * (y - p) / sw
  tz <- rowsum(z, paste(df$estrato, df$psu))
  st <- sub(" .*$", "", rownames(tz))
  var_tot <- sum(tapply(tz[, 1], st, function(t) {
    n <- length(t); if (n < 2) 0 else n / (n - 1) * sum((t - mean(t))^2)
  }))
  c(p = p, se = sqrt(var_tot), n = sum(d), N = sw)
}

categorias <- list(
  "Alquilada"                  = "Alquilada",
  "Propia (pagada o a plazos)" = "Propia (pagada o a plazos)",
  "Propia por invasion"        = "Propia por invasion",
  "Cedida"                     = "Cedida",
  "Otra forma"                 = "Otra forma"
)

# ------------------------------------------------------------------------------
# 5. Procesar todos los anios ----------------------------------------------------
# ------------------------------------------------------------------------------
res <- list(); log_fuentes <- list()
for (i in seq_len(nrow(fuentes))) {
  f <- fuentes[i, ]
  cat(sprintf("[%s] %d (codigo %d)\n", format(Sys.time(), "%H:%M:%S"), f$anio, f$codigo))
  ruta <- obtener_sav(f$anio, f$codigo)
  df   <- leer_modulo100(ruta)
  ambitos <- list(Nacional = rep(TRUE, nrow(df)), `Lima Metropolitana` = df$limamet,
                  Callao = df$callao)
  for (a in names(ambitos)) for (cat_n in names(categorias)) {
    e <- estimar_prop(df, ambitos[[a]], categorias[[cat_n]])
    res[[length(res) + 1]] <- tibble(anio = f$anio, periodo = f$periodo, ambito = a,
      categoria = cat_n, pct = 100 * e[["p"]], se = 100 * e[["se"]],
      n_hogares = e[["n"]], hogares_expandidos = e[["N"]])
  }
  log_fuentes[[i]] <- tibble(anio = f$anio, serie = f$serie, periodo = f$periodo,
    codigo_encuesta = f$codigo, archivo = basename(ruta),
    url = paste0(url_base, f$codigo, "-Modulo01.zip"),
    variable_peso = attr(df, "peso_usado"), filas = nrow(df),
    hogares_con_dato = sum(!is.na(df$tenencia)),
    excluidos_sin_peso = attr(df, "sin_peso"))
}

# ------------------------------------------------------------------------------
# 6. Guardar -------------------------------------------------------------------
# ------------------------------------------------------------------------------
tenencia <- bind_rows(res) |>
  mutate(ic95_inf = pmax(0, pct - 1.96 * se), ic95_sup = pmin(100, pct + 1.96 * se),
         muestra_pequena = n_hogares < 150) |>
  arrange(ambito, categoria, anio)

pct_alquiler <- tenencia |> filter(categoria == "Alquilada") |>
  select(anio, periodo, ambito, pct_alquiler = pct, se, ic95_inf, ic95_sup,
         n_hogares, hogares_expandidos, muestra_pequena) |>
  arrange(ambito, anio)

write_csv(bind_rows(log_fuentes),  file.path(dir_procesados, "enaho_fuentes.csv"))
write_csv(tenencia,                file.path(dir_procesados, "enaho_tenencia_serie.csv"))
write_csv(pct_alquiler,            file.path(dir_procesados, "enaho_pct_alquiler_serie.csv"))
cat("\nListo:", nrow(pct_alquiler), "filas en enaho_pct_alquiler_serie.csv\n")
