# ENAHO 2000–2025: % de hogares que alquilan su vivienda

Serie anual del % de hogares que **alquilan** su vivienda en **Nacional**,
**Lima Metropolitana** y **Callao**, a partir de los microdatos de la Encuesta
Nacional de Hogares (ENAHO) del INEI. Es independiente de los censos: no usa nada
de `datos/crudos/`, `datos/procesados/` ni `datos/2007/`.

## Para qué sirve y para qué no

- **Sí:** contexto de tendencia en el tiempo (¿subió el alquiler en Callao o en
  Lima entre 2000 y 2025?), con margen de error.
- **No:** estimar el % de alquiler de Bocanegra ni de ningún asentamiento humano.
  ENAHO es una encuesta por muestra, sin muestra suficiente a esa escala ni una
  marca de asentamiento humano. Ese dato sigue dependiendo del censo a nivel de
  manzana (ver `datos/2007/README.md`).

## Estructura

```text
datos/enaho/
├── crudos/<año>/      Solo el .sav del módulo 100 de cada año (no se versiona en
│                      git; se regenera con el script)
├── procesados/
│   ├── enaho_pct_alquiler_serie.csv   % de alquiler por año y ámbito, con IC95
│   ├── enaho_tenencia_serie.csv       Todas las categorías de tenencia
│   └── enaho_fuentes.csv              Código INEI, archivo, peso usado y filas por año
└── README.md
scripts/enaho/01_Serie_Alquiler_ENAHO.R   Descarga, procesa y valida (≈2 min)
```

## Definición

- **Fuente:** módulo 100 "Características de la Vivienda y del Hogar", pregunta
  `P105A` ("La vivienda que ocupa su hogar es…"), de
  <https://proyectos.inei.gob.pe/microdatos/>.
- **% de alquiler** = hogares con `P105A` = "Alquilada" ÷ hogares con dato de
  tenencia, ponderado con el factor de expansión del INEI (`factor07` cuando
  existe, que es el basado en el Censo 2007; en 2000 solo hay `factor`).
- **Categorías:** Alquilada · Propia (pagada o a plazos) · Propia por invasión ·
  Cedida · Otra forma. ENAHO trae "propia por invasión" como categoría aparte,
  útil para pensar en asentamientos humanos (en Callao oscila entre ~2% y ~18%
  según el año, con mucho ruido por el tamaño de muestra).
- **Ámbitos:** *Lima Metropolitana* = dominio de ENAHO (incluye la provincia de
  Lima y la provincia del Callao). *Callao* = hogares con ubigeo `07xxxx`, que está
  dentro de Lima Metropolitana.
- **Margen de error:** linearización de Taylor con estratos (`ESTRATO`) y
  conglomerados (`CONGLOME`), usando toda la muestra del año para el diseño y
  restringiendo al ámbito (estimación de dominio). IC95 = p ± 1.96·EE.

## Cuidados al leer la serie

- **Quiebre 2003/2004.** 2000–2003 viene de "ENAHO Metodología ANTERIOR" y
  2004–2025 de "Metodología ACTUALIZADA". No son estrictamente comparables.
- **Períodos distintos.** 2000, 2001 y 2002 son solo el **IV trimestre**; 2003 es
  mayo–diciembre; desde 2004 es el año completo. 2026 no se incluye (el INEI solo
  tiene los trimestres 1 y 2).
- **Callao tiene muestra pequeña.** En 2000 solo hay **50 hogares** en Callao (IC
  de 0 a 17%): no usar ese dato (`muestra_pequena = TRUE`). Entre 2001 y 2006 son
  200–360 hogares y el IC mide unos ±5 puntos. Desde 2013 son ~1,000 hogares por
  año (IC de ±3 puntos). Las diferencias entre años vecinos casi nunca son
  significativas; conviene mirar la tendencia, no cada año.
- **2020 (pandemia).** La encuesta se levantó con restricciones; tratarlo con
  cuidado.
- **Registros sin factor.** Se excluyeron los registros con tenencia pero sin
  factor de expansión (columna `excluidos_sin_peso` de `enaho_fuentes.csv`): 0 en
  todos los años.

## ENAHO no coincide con el censo en el *nivel*

ENAHO da un % de alquiler **bastante más bajo** que el censo en las mismas
geografías y años:

| | Censo | ENAHO |
|---|---|---|
| 2007, Lima | 21.5% (prov. de Lima) | 13.6% (Lima Metropolitana; IC 11.9–15.3) |
| 2007, Callao | 17.7% (prov.) / 23.5% (distrito) | 14.1% (IC 10.2–17.9) |
| 2017, Lima | 23.9% (prov. de Lima) | 15.2% (IC 13.7–16.7) |
| 2017, Callao | 21.1% (prov.) / 26.3% (distrito) | 13.5% (IC 10.5–16.5) |

La brecha (≈8 puntos) es sistemática, no ruido de muestreo. **No se verificó su
causa**; entre las diferencias están la unidad (el censo cuenta viviendas, ENAHO
hogares), el universo y las geografías (Lima Metropolitana incluye el Callao). Por
eso **no se deben mezclar cifras de ENAHO y del censo en un mismo gráfico o
tabla**: usar ENAHO solo para la *tendencia*.

## Resultado: % de alquiler (IC95)

| Año | Callao | Lima Metropolitana | Nacional |
|---|---|---|---|
| 2001 | 12.4% (7.8–16.9) | 13.8% (11.9–15.7) | 8.8% |
| 2007 | 14.1% (10.2–17.9) | 13.6% (11.9–15.3) | 9.9% |
| 2012 | 13.1% (10.3–15.9) | 13.7% (12.0–15.4) | 8.9% |
| 2017 | 13.5% (10.5–16.5) | 15.2% (13.7–16.7) | 9.3% |
| 2025 | 15.8% (12.9–18.7) | 16.1% (14.4–17.8) | 10.3% |

En Lima Metropolitana la tendencia es de subida (≈10–11% en 2003–2005 a 16–17% en
2022–2025). En Callao el nivel se mueve entre 10% y 16% (excluyendo 2000) sin una tendencia
clara dentro del margen de error.

## Controles realizados

- 0 valores NA; las categorías suman 100% en cada año y ámbito.
- Las etiquetas de `P105A` y sus códigos (1–7) son idénticos en los 26 años, y la
  clasificación se hace por etiqueta, no por código.
- Estimaciones y errores estándar **validados contra el paquete `survey`**
  (`svydesign` + `svymean`) en 21 combinaciones año × ámbito (2000, 2003, 2007,
  2012, 2017, 2020, 2025): diferencia máxima ≈ 5e-15.

## Cómo reproducir

Abrir el proyecto y correr `scripts/enaho/01_Serie_Alquiler_ENAHO.R`. Descarga
unos 200 MB de zips del INEI (los .sav quedan en `crudos/`, los zips se borran) y
requiere los paquetes `haven`, `dplyr` y `readr`.

## Fuente

Instituto Nacional de Estadística e Informática (INEI) — Encuesta Nacional de
Hogares (ENAHO), microdatos, módulo 100.
