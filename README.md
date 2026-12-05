# Caracterización A.H. Bocanegra, distrito de Callao

Proyecto de caracterización a nivel de manzana del Asentamiento Humano Bocanegra,
distrito de Callao, a partir de datos del Censo Nacional 2017 (INEI, vía REDATAM)
y cartografía censal. El % de alquiler se compara además con los Censos 2007 y
2025 (sección 4.3). Este documento describe las fuentes de datos, el flujo de
procesamiento y las decisiones metodológicas tomadas a lo largo del proyecto.
El proyecto se está desarrollando tanto en R como QGIS. 

## 1. Fuentes de datos

**REDATAM (INEI — Censos Nacionales 2017).** Se extrajeron tablas de frecuencia a
nivel de manzana para el distrito de Callao, para 6 variables: sexo, tipo de
vivienda, condición de ocupación de la vivienda, tenencia de la vivienda, número
de habitaciones y personas por hogar. Descargadas como archivos Excel
individuales (`datos/crudos/2017/`).

**Cartografía de manzanas - QGIS (GEO GPS PERÚ, producto "Manzanas_Poblacion").** Shapefile
con los polígonos de manzana del distrito de Callao y su población asociada
(campo `T_TOTAL`), derivado de la misma cartografía censal del INEI. Provee el
campo `LLAVE_MZS`, que es la llave que se usó para unir la cartografía con los
datos de REDATAM. **Importante:** este producto solo incluye manzanas con
población registrada (`T_TOTAL >= 1`); manzanas sin población (parques, zonas
industriales, terrenos baldíos) no tienen polígono en esta capa.

**Zonas de Bocanegra (`ZONAS.shp`).** Shapefile propio, previo a este proyecto,
con la división informal del A.H. Bocanegra en 5 zonas (campo `nom_local`: "ZONA
1" a "ZONA 5"). Se usó como referencia espacial para delimitar el área de estudio
dentro del distrito de Callao y para la desagregación por zona.

**Censo 2007 (INEI — XI de Población y VI de Vivienda, microdatos).** Base SPSS
de vivienda y hogar (`datos/crudos/2007/VIVIENDA CPV2007.sav`, un registro por
hogar, con zona censal y número de manzana), más los diccionarios de datos y la
tabla de ubicación geográfica (nombres de distrito). El `.sav` se extrae de
`CPV 2007.rar`; ninguno de los dos se sube al repositorio por su tamaño.

**Censo 2025 (INEI, tablas por manzana).** Excel con población, vivienda y hogar
por manzana para Lima y Callao (`datos/crudos/2025/`, hojas POBLACION, VIVIENDA y
HOGAR). No se sube al repositorio por su tamaño. No trae número de habitaciones
ni personas por hogar, y la tenencia está referida a **hogares**, no a viviendas.

## 2. Flujo de procesamiento (scripts en `scripts/`)

### 2.1 `01_Importar_datos.R` — Importación y consolidación

Lee los 6 Excel de REDATAM (hoja "Output"), consultamos la estructura de bloques
(`AREA # <código>`, categorías, casos, porcentajes) y generamos:

- Una tabla larga (tidy): una fila por manzana × categoría (`datos_largos_manzanas.csv`).
- Una tabla ancha, una fila por manzana, lista para unir con la cartografía
  (`resumen_manzanas_callao.csv`).

**Decisión metodológica clave — llave de unión.** El código que aparece junto al
marcador `AREA #` en el export de REDATAM **no** coincide con `LLAVE_MZS` de la
cartografía (tiene 2 ceros de más al final). El código que sí coincide es el que
aparece antes de la primera coma en la descripción de la manzana, dentro de la
misma fila. Verificado contra la cartografía real: **97.5% de coincidencia exacta**
para el distrito de Callao (2,620 de 2,686 manzanas); la mayoría de las no
coincidencias corresponden al código genérico "8888" que usa REDATAM para
viviendas dispersas sin manzana asignada.

**Promedios de habitaciones y personas por hogar.** Se calculan como promedio
ponderado por manzana (usando el punto medio de cada categoría censal) y se
redondean a números enteros.

**Indicadores derivados por manzana:** `poblacion_total`, `pct_hombres`,
`pct_alquiler` (viviendas alquiladas ÷ viviendas con dato de tenencia, de esa
misma manzana), y `hacinamiento_proxy` (personas por hogar promedio ÷ habitaciones
promedio de la manzana).

### 2.1b `01b_Manzanas_Bocanegra.R` — Selección de las manzanas de Bocanegra

Toma las manzanas del distrito de Callao de GEO GPS PERÚ (9,731 polígonos), se
queda con las que **tocan** algún lote de `ZONAS.shp` (`st_intersects`) y les une
los datos de `resumen_manzanas_callao.csv` por `LLAVE_MZS`. Genera
`resumen_manzanas_bocanegra.csv` (215 manzanas × 38 columnas), la entrada de
`02_Acondicionar.R`.

Este paso se hacía antes a mano en QGIS (la capa resultante es
`manzanas_bocanegra.gpkg`). El script reproduce exactamente las mismas 215
manzanas y los mismos valores. Se usa "toca" y no "centroide dentro" porque con
el centroide se pierden 5 manzanas del borde. Las capas GIS están fuera del
repositorio; sus rutas se ajustan al inicio del script.

### 2.2 `02_Acondicionar.R` — Diagnóstico de valores faltantes y base final

Diagnostica valores `NA` en `resumen_manzanas_bocanegra.csv` (215 manzanas × 38
columnas) y genera un reporte (`outputs/reporte_NA_bocanegra.csv/.txt`).

**Resultado:** 213 manzanas (99.1%) completas; 2 manzanas (0.9%) sin ningún dato
de REDATAM en ninguna de las 36 columnas derivadas — es decir, no es un patrón de
NA disperso por variable, sino de manzanas que nunca tuvieron un bloque de
resultados en REDATAM.

**Investigación de la causa (ver sección 3).** Se decidió **eliminar estas 2
manzanas** de la base para el análisis cuantitativo (no se pueden imputar sin
inventar datos), conservando su geometría en los mapas con la categoría "Sin
dato". El resultado es la base limpia final:
`datos/procesados/base_acondicionada_final.csv` (213 manzanas, 0 valores NA).

### 2.3 `03_Explorar.R` — Exploración descriptiva

A partir de `base_acondicionada_final.csv`, genera tablas y gráficos (guardados
en `outputs/outputs_exploracion_inicial/`) para: población y sexo, habitaciones
promedio, personas por hogar promedio, hacinamiento, tipo de vivienda y tenencia
de la vivienda.

A diferencia de un análisis de encuesta por muestreo (que usaría diseño muestral
con factor de expansión, conglomerado y estrato), esta base proviene del Censo
(universo completo de manzanas, no una muestra), por lo que los conteos se suman
directamente. Los "promedios de promedios" (habitaciones, personas por hogar) se
ponderan por el número de viviendas/hogares con dato en cada manzana, no por un
factor muestral.

Incluye además una comparación del % de alquiler de Bocanegra contra el
distrito de Callao completo (usando `resumen_manzanas_callao.csv`, todas las
manzanas del distrito, no solo Bocanegra).

### 2.4 `04_Provincia_Callao.R` — Comparación con la provincia de Callao

Incorpora un segundo reporte de REDATAM, a nivel de **distrito** (no de
manzana): tenencia de la vivienda para los 7 distritos de la Provincia
Constitucional del Callao (`datos/crudos/2017/tenencia_vivienda_distritos_callao.xlsx`),
con un bloque `RESUMEN` con el total provincial. El formato de este export es
distinto al de los archivos por manzana (el bloque describe un distrito, no
una manzana), por lo que se parsea con un script separado.

Genera `datos/procesados/tenencia_distritos_callao.csv` (tabla larga) y
`pct_alquiler_distritos_callao.csv` (% de alquiler por distrito), y compara:
Bocanegra vs. distrito de Callao vs. provincia de Callao (Tabla 8/Gráfico 9),
y el % de alquiler de cada uno de los 7 distritos de la provincia (Tabla
9/Gráfico 10).

### 2.5 `05_LimaMetropolitana.R` — Comparación con la provincia de Lima

Incorpora un tercer reporte de REDATAM, también a nivel de distrito, para la
**Provincia de Lima** (43 distritos, `datos/crudos/2017/tenencia_vivienda_provincia_lima.xlsx`),
y calcula su % de alquiler (Tabla 10/Gráfico 11), además del desglose por
cada uno de los 43 distritos (Tabla 11/Gráfico 12).

**Importante:** la Provincia de Callao y la Provincia de Lima se tratan como
ámbitos **independientes** — el script no las suma en un solo total de "Lima
Metropolitana"; cada % se calcula con su propio numerador/denominador y se
muestran como categorías separadas, una junto a la otra, en la misma tabla y
gráfico.

### 2.6 `06_Cruce_Zonas.R` — Zona de Bocanegra de cada manzana

Cruza espacialmente `manzanas_bocanegra.gpkg` (215 manzanas) con `ZONAS.shp`
(lotes con su zona en `nom_local`), ambos en UTM 18S, y genera
`cruce_zona_censal_zona_bocanegra.csv` (manzana → ZONA 1 a 5) y
`resumen_zonas_bocanegra.csv` (población, sexo y % de alquiler por zona, sobre las
213 manzanas con datos). Las capas GIS están fuera del repositorio (OneDrive): la
ruta se ajusta en `dir_gis` al inicio del script. Método y resultados en las
secciones 3.2 y 4.2.

### 2.7 `07_Censo2007.R` — Censo 2007

Lee los microdatos de vivienda y hogar de las provincias de Callao y Lima.
(1) Calcula el % de alquiler por distrito y para el total de cada provincia
(`tenencia_ambitos_2007.csv`), sobre viviendas ocupadas con personas presentes,
el mismo universo que la tenencia de 2017. (2) Toma las manzanas de Bocanegra
con la regla de la sección 3.4 y genera `resumen_manzanas_bocanegra_2007.csv`
con las mismas variables que la base de 2017: población por sexo, tipo de
vivienda, condición de ocupación, tenencia, habitaciones y personas por hogar.
La población de Bocanegra 2007 es de 37,222 habitantes. Como control, el total
del distrito de Callao (415,888) coincide con la cifra oficial.

### 2.8 `08_Censo2025.R` — Censo 2025

Mismo procedimiento con las tablas por manzana de 2025: % de alquiler por
ámbito (`tenencia_ambitos_2025.csv`, en **hogares**) y
`resumen_manzanas_bocanegra_2025.csv`. Las columnas de habitaciones,
personas por hogar y hacinamiento quedan vacías porque 2025 no las publica.
En su lugar se da `personas_por_hogar_aprox = población / hogares`.

### 2.9 `09_Comparacion_censos.R` — Comparación 2007, 2017 y 2025

Junta las tres bases de Bocanegra y los ámbitos de comparación y genera:
- `comparacion_alquiler_ambitos_censos.csv`
- `comparacion_alquiler_zonas_censos.csv`, con la zona de Bocanegra tomada del cruce de la sección 2.6
- `indicadores_bocanegra_censos.csv`

En `outputs/comparacion_censos/` exporta las Tablas 12 a 15 y los Gráficos 13 a 15.
Resultados en la sección 4.3.

`funciones_manzanas_bocanegra.R` contiene la regla común de equivalencia de
manzanas que usan los scripts 07 y 08 (sección 3.4).

## 3. Aclaraciones metodológicas importantes

### 3.1 Las 2 manzanas sin datos de REDATAM

Códigos `070101000102500047` (9 habitantes según GEO GPS PERÚ) y
`070101000102600016` (4 habitantes según GEO GPS PERÚ). Se verificó que:

- Ambos códigos **no aparecen en ninguno** de los 6 archivos crudos de REDATAM
  (ni como bloque con datos, ni como "Tabla vacía").
- En la numeración de manzanas de su misma zona censal, ambos códigos son un
  **gap exacto de una unidad** entre manzanas vecinas que sí tienen datos (existen
  ...046 y ...048, pero no ...047; existen ...015 y ...017, pero no ...016).
- Ambas manzanas tienen una población muy pequeña según la cartografía de
  referencia (4 y 9 habitantes).

**Conclusión:** Observamos que no hay evidencia de que el censo no se haya aplicado en estas
manzanas (la cartografía de GEO_GPS sí les asigna población). La explicación más probable es
que REDATAM consolidó estas manzanas de muy baja población dentro de una manzana
vecina al momento de tabular (práctica común en sistemas censales para evitar
unidades estadísticamente muy pequeñas), en vez de generar un bloque de resultados
independiente para cada una. No se puede confirmar la razón administrativa exacta
sin consultar directamente al INEI. Por este motivo se excluyeron del análisis
cuantitativo (no se pueden imputar) y se mantienen en los mapas como "Sin dato".

### 3.2 El campo `ZONA` de la base no son las 5 zonas de Bocanegra

El campo `ZONA` de la base (códigos 1600, 2500, 2600, 2700 y 2800) es la zona
censal del INEI y **no** equivale a las zonas informales "ZONA 1" a "ZONA 5" de
`ZONAS.shp`. Para obtener la zona de Bocanegra de cada manzana se hizo un cruce
espacial entre `manzanas_bocanegra.gpkg` (215 manzanas) y `ZONAS.shp` (5,982 lotes
etiquetados con su zona, ambos en UTM 18S): cada lote se asignó a la manzana que
contiene su centroide, y cada manzana quedó en la zona que cubre más área de
lotes. El cruce lo hace `scripts/06_Cruce_Zonas.R` (con `sf`); la tabla resultante
es `datos/procesados/cruce_zona_censal_zona_bocanegra.csv` (una fila por manzana,
con la zona asignada, nº de lotes y % del área de la zona dominante).

| ZONA censal | Zona de Bocanegra |
|---|---|
| 1600 | ZONA 5 (44 manzanas) |
| 2500 | ZONA 1 (48) |
| 2600 | ZONA 1 (16), ZONA 4 (18), ZONA 5 (17) |
| 2700 | ZONA 2 (20), ZONA 3 (37) |
| 2800 | ZONA 4 (15) |

Solo la zona censal 2600 queda repartida entre varias zonas de Bocanegra. Todas
las manzanas caen en una única zona, salvo `070101000102600035`, que tiene 52 lotes
de ZONA 5 y 1 lote sin etiqueta en `ZONAS.shp` (asignada a ZONA 5, 73.8% del
área). Las 2 manzanas sin dato de REDATAM caen en la ZONA 1. Otros 225 lotes de
`ZONAS.shp` no se usaron porque su centroide cae fuera de las 215 manzanas.

### 3.3 Indicador de hacinamiento (proxy) [en evaluación si realmente usarlo]

`hacinamiento_proxy = personas por hogar promedio / habitaciones promedio` usa el
total de habitaciones de la vivienda (incluye sala, cocina, etc.), no solo
dormitorios. El indicador oficial de hacinamiento del INEI divide entre número de
dormitorios, que normalmente es menor al total de habitaciones. Este proxy,
entonces, probablemente **subestima** el hacinamiento real frente al indicador
oficial, y debe interpretarse como una aproximación, no como el indicador censal
oficial.

### 3.4 Manzanas de Bocanegra en 2007 y 2025

No se tiene la cartografía de 2007 ni la de 2025, así que las manzanas se
identifican por código (zona censal + número de manzana), tomando como
referencia las 215 manzanas de Bocanegra de 2017. La numeración es casi idéntica
en los tres censos. La regla (`funciones_manzanas_bocanegra.R`) es:

1. Si el código exacto, sufijo incluido, existe en 2017, se usa ese.
2. Si no, la manzana se asigna a la de 2017 con el mismo número (sin sufijo).
   El id comparable resultante puede juntar varias manzanas.

El caso relevante es la manzana 021 de la zona censal 02700. En 2007 es una
sola; en 2017 aparece dividida en 021A, que pertenece a la ZONA 2, y 021C, de la
ZONA 3. En 2007 se asigna completa a la ZONA 2, la zona con más lotes (29 frente
a 1).

Resultado:
- 2007: 214 ids que cubren las 215 manzanas de 2017.
- 2025: 214 manzanas. Solo `070101000102600016` no tiene equivalente.
- Las manzanas `9999` de 2025 (población dispersa agrupada) no se asignan. Son
  51 habitantes en las zonas censales de Bocanegra.

### 3.5 Universo de la tenencia: viviendas (2007, 2017) frente a hogares (2025)

En 2007 y 2017 el % de alquiler se calcula sobre **viviendas** ocupadas con
personas presentes. En 2025 se calcula sobre **hogares**, porque así publica el
INEI la tenencia. Una vivienda puede tener más de un hogar, así que el cambio de
unidad debe tenerse en cuenta al leer 2017 → 2025.

Diferencia entre las dos unidades:
- **Vivienda:** el espacio físico (la casa o el departamento).
- **Hogar:** el grupo de personas que comparten la olla, es decir, que cocinan y
  comen juntas.

En 2007 y 2017 la tenencia se registra una vez por vivienda; en 2025, una vez
por cada hogar que vive en ella. Ejemplos:

| Situación | 2007 / 2017 (viviendas) | 2025 (hogares) | Efecto en el % de alquiler de 2025 |
|---|---|---|---|
| Una familia sola en una casa alquilada | 1 vivienda alquilada (100%) | 1 hogar alquilado (100%) | Ninguno |
| Casa propia; los dueños alquilan un cuarto a otra familia que cocina aparte | 1 vivienda propia (0%): el inquilino no aparece | 2 hogares: uno propio y uno alquilado (50%) | Sube |
| Casa alquilada que comparten dos familias que cocinan aparte | 1 vivienda alquilada (100%) | 2 hogares, cada uno con su propia tenencia (por ejemplo, uno alquilado y uno cedido por otro hogar: 50%) | Puede bajar |
| Casa propia donde también vive la familia del hijo, sin pagar | 1 vivienda propia (0%) | 2 hogares: uno propio y uno cedido por otro hogar (0%) | No cambia, pero el total crece y diluye el % |

Estos efectos van en direcciones opuestas y 2025 no publica la tenencia por
vivienda, así que no se puede saber cuál pesa más. Que el cambio pesa se ve en
los números de Bocanegra:
- 2017: 9,314 viviendas con dato de tenencia y 43,708 habitantes.
- 2025: 12,577 hogares con dato de tenencia y 42,985 habitantes.

La población casi no cambió, pero el total sobre el que se calcula el %
aumentó en más de 3,000 unidades. Eso indica que muchas viviendas tienen más de
un hogar.

**Cómo leer las cifras:**
- **2007 → 2017:** la comparación es directa, porque la unidad es la misma.
- **2017 → 2025:** hay que compararlas con cautela. Se puede decir que en 2025
  cerca de 1 de cada 4 o 5 hogares de Bocanegra alquila (22.7%). No conviene
  afirmar que el alquiler bajó 4.5 puntos respecto a 2017, porque las cifras no
  miden lo mismo.
- **Dentro de 2025:** comparar Bocanegra con el distrito de Callao o con las
  provincias de Callao y Lima sí es válido, porque todos los ámbitos están en
  hogares.

Tampoco es igual la categoría
"propia" en los tres censos:
- 2007 distingue "propia por invasión", "pagando a plazos" y "totalmente pagada".
- 2025 distingue "con título" y "sin título".

El alquiler, en cambio, es una categoría directamente comparable.

Además, el `total_viviendas` de 2025 (15,144) incluye todas las viviendas
particulares y colectivas, ocupadas o no. Esa cifra no es comparable con los
hogares con dato de tenencia (12,577).

## 4. Resultados descriptivos (213 manzanas, base acondicionada final)

| Indicador | Valor |
|---|---|
| Población total | 43,708 habitantes |
| % hombres / % mujeres | 48.6% / 51.4% |
| Habitaciones promedio (ponderado) | 3.1 |
| Personas por hogar promedio (ponderado) | 3.83 |
| Hacinamiento (proxy, promedio) | 1.24 personas/habitación |
| Tipo de vivienda predominante | Casa independiente (86.7%) |
| Tenencia — vivienda propia con título | 55.3% |
| Tenencia — vivienda alquilada | 27.2% |

### 4.1 % de alquiler por ámbito geográfico (comparación)

Cifras independientes, sin sumar entre ámbitos — cada % se calcula como suma
de viviendas alquiladas ÷ suma de viviendas con dato de tenencia, dentro de
su propio ámbito.

| Ámbito | % alquiler |
|---|---|
| A.H. Bocanegra | 27.2% |
| Distrito de Callao | 26.3% |
| Provincia de Callao | 21.1% |
| Provincia de Lima | 23.9% |

Bocanegra tiene un % de alquiler más alto que el distrito, la provincia de
Callao y la provincia de Lima. Dentro de la provincia de Callao, La Perla y
La Punta tienen el % más alto (~32%), mientras que Ventanilla y Mi Perú
tienen el más bajo (~10%), lo que arrastra el promedio provincial hacia
abajo (ver `outputs/outputs_exploracion_inicial/Tabla9_AlquilerPorDistrito.png`).

Dentro de la provincia de Lima (43 distritos), el % de alquiler varía mucho
más: desde La Victoria (47%) y Santa Anita (44.2%) hasta Santa Rosa (6.3%) y
Ancón (6.8%) — ver `outputs/outputs_exploracion_inicial/Tabla11_AlquilerPorDistritoLima.png`.
El distrito de Lima (Cercado) está en 36.3%, por encima del promedio
provincial (23.9%).

### 4.2 Población por zona de Bocanegra (213 manzanas con datos)

Según el cruce de la sección 3.2. El total coincide con los 43,708 habitantes de
la base final.

| Zona | Manzanas | Hombres | Mujeres | Total | % de la población | % alquiler |
|---|---|---|---|---|---|---|
| ZONA 1 | 62 | 5,182 | 5,559 | 10,741 | 24.6% | 22.4% |
| ZONA 2 | 20 | 2,185 | 2,354 | 4,539 | 10.4% | 18.9% |
| ZONA 3 | 37 | 3,056 | 3,255 | 6,311 | 14.4% | 25.0% |
| ZONA 4 | 33 | 3,214 | 3,402 | 6,616 | 15.1% | 29.7% |
| ZONA 5 | 61 | 7,621 | 7,880 | 15,501 | 35.5% | 33.7% |

La ZONA 5 es la más poblada y la de mayor % de alquiler (33.7%); la ZONA 2 es la
más pequeña y la de menor % de alquiler (18.9%).

### 4.3 Comparación entre censos: 2007, 2017 y 2025

% de alquiler por ámbito. En 2007 y 2017 se mide sobre viviendas y en 2025 sobre
hogares (sección 3.5).

| Ámbito | 2007 | 2017 | 2025 |
|---|---|---|---|
| A.H. Bocanegra | 16.3% | 27.2% | 22.7% |
| Distrito de Callao | 23.5% | 26.3% | 23.0% |
| Provincia de Callao | 17.7% | 21.1% | 20.0% |
| Provincia de Lima | 21.5% | 23.9% | 24.5% |

% de alquiler por zona de Bocanegra:

| Zona | 2007 | 2017 | 2025 |
|---|---|---|---|
| ZONA 1 | 15.2% | 22.4% | 19.7% |
| ZONA 2 | 9.5% | 18.9% | 18.3% |
| ZONA 3 | 16.3% | 25.0% | 21.1% |
| ZONA 4 | 20.7% | 29.7% | 22.7% |
| ZONA 5 | 17.6% | 33.7% | 27.9% |

Indicadores generales de Bocanegra:

| Indicador | 2007 | 2017 | 2025 |
|---|---|---|---|
| Población | 37,222 | 43,708 | 42,985 |
| % hombres | 49.3% | 48.6% | 48.9% |
| % casa independiente | 95.7% | 86.7% | 88.8% |
| Habitaciones promedio | 3.2 | 3.1 | s.d. |
| Personas por hogar | 4.59 | 3.83 | 3.42 |

**Lectura de los resultados:**
- Bocanegra pasó de tener menos alquiler que el distrito en 2007 a superarlo en
  2017.
- En 2025 baja a 22.7%, cerca del distrito (23.0%). La ZONA 5 sigue siendo la de
  mayor alquiler en 2017 y 2025.
- Parte de la caída 2017 → 2025 puede deberse al cambio de unidad, de viviendas
  a hogares.

## 5. Uso posterior de esta base

La base de datos actualizada (Sin NAs) generada en el script 02_Acondicionar será el insumo de entrada para los mapas temáticos elaborados en QGIS
(por ejemplo, % de alquiler por manzana, diferenciado por las 5 zonas de
Bocanegra). El trabajo de mapeo y sus decisiones de diseño se documentan en un
repositorio aparte, dedicado al proyecto de QGIS.

Para mapear los tres censos, `09_Comparacion_censos.R` genera
`datos/procesados/alquiler_manzanas_censos_qgis.csv`. El archivo tiene una fila
por cada una de las 215 manzanas de 2017 y se une a la capa de manzanas por
`LLAVE_MZS`. Su `.csvt` hace que QGIS lea la llave como texto, sin perder los
ceros iniciales.

Columnas (`_07`, `_17` y `_25` indican el censo):
- `pct_alq_*`: % de alquiler.
- `alq_*`: viviendas u hogares alquilados.
- `tot_*`: viviendas u hogares con dato de tenencia.
- `pob_*`: población.
- `zona_bocanegra`: zona de Bocanegra de la manzana.
- `nota_07`: marca las manzanas cuyo valor de 2007 es compartido.

Al usar el archivo hay que tener en cuenta:
- **Manzanas 021A y 021C (2007):** en 2007 eran una sola manzana, así que las
  dos llevan el mismo valor de ese año. Ese valor no debe sumarse dos veces.
- **Manzanas sin dato:** en 2017 faltan las 2 manzanas sin dato de REDATAM
  (sección 3.1). En 2025 falta `070101000102600016`, que también es una de esas
  dos.
- **Unidad de 2025:** los valores de 2025 están en hogares (sección 3.5).

## 6. Estructura del repositorio
```text
├── datos/
│ ├── crudos/ Datos originales, uno por censo:
│ │ ├── 2007/ Microdatos CPV 2007 (.rar/.sav, no versionados), diccionarios
│ │ │ y tabla de ubicación geográfica
│ │ ├── 2017/ Exports de REDATAM (.xlsx): 6 por manzana (Callao), más
│ │ │ tenencia por distrito (Callao) y por distrito (provincia de Lima)
│ │ └── 2025/ Tablas por manzana CPV 2025, Lima y Callao (.xlsx, no versionado)
│ └── procesados/ Tablas intermedias, base_acondicionada_final.csv,
│ tenencia/pct_alquiler por distrito (Callao y Lima),
│ cruce_zona_censal_zona_bocanegra.csv (manzana → ZONA 1 a 5),
│ resumen_zonas_bocanegra.csv (población y % alquiler por zona),
│ resumen_manzanas_bocanegra_2007/2025.csv, tenencia_ambitos_2007/2025.csv,
│ comparacion_*_censos.csv e indicadores_bocanegra_censos.csv
├── scripts/
│ ├── 01_Importar_datos.R
│ ├── 01b_Manzanas_Bocanegra.R
│ ├── 02_Acondicionar.R
│ ├── 03_Explorar.R
│ ├── 04_Provincia_Callao.R
│ ├── 05_LimaMetropolitana.R
│ ├── 06_Cruce_Zonas.R
│ ├── 07_Censo2007.R
│ ├── 08_Censo2025.R
│ ├── 09_Comparacion_censos.R
│ └── funciones_manzanas_bocanegra.R
├── outputs/
│ ├── reporte_NA_bocanegra.csv / .txt
│ ├── outputs_exploracion_inicial/ Tablas y gráficos exportados (Tabla/Gráfico 1-12)
│ └── comparacion_censos/ Tablas 12-15 y Gráficos 13-15 (2007, 2017 y 2025)
└── docs/
```
## 7. Fuentes
- Instituto Nacional de Estadística e Informática (INEI) — Censos Nacionales
  2017: XII de Población, VII de Viviendas, vía
  REDATAM.
- INEI — Censos Nacionales 2007: XI de Población y VI de Vivienda (microdatos).
- INEI — Censos Nacionales 2025, tablas de población, vivienda y hogar por
  manzana (Lima y Callao).
- GEO GPS PERÚ — cartografía de manzanas con población ("Manzanas_Poblacion"),
  distrito de Callao.
