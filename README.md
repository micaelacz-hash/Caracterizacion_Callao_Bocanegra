# Caracterización A.H. Bocanegra, distrito de Callao

Proyecto de caracterización a nivel de manzana del Asentamiento Humano Bocanegra,
distrito de Callao, a partir de datos del Censo Nacional 2017 (INEI, vía REDATAM)
y cartografía censal. Este documento describe las fuentes de datos, el flujo de
procesamiento y las decisiones metodológicas tomadas a lo largo del proyecto.
El proyecto se está desarrollando tanto en R como QGIS. 

## 1. Fuentes de datos

**REDATAM (INEI — Censos Nacionales 2017).** Se extrajeron tablas de frecuencia a
nivel de manzana para el distrito de Callao, para 6 variables: sexo, tipo de
vivienda, condición de ocupación de la vivienda, tenencia de la vivienda, número
de habitaciones y personas por hogar. Descargadas como archivos Excel
individuales (`datos/crudos/`).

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
Constitucional del Callao (`datos/crudos/tenencia_vivienda_distritos_callao.xlsx`),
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
**Provincia de Lima** (43 distritos, `datos/crudos/tenencia_vivienda_provincia_lima.xlsx`),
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

### 2.7 Censo 2007 (subcarpeta aparte)

Los datos del Censo 2007 viven en `datos/2007/` y su script en
`scripts/2007/`, separados de los de 2017 para que no se mezclen. La base pública
REDATAM 2007 solo llega hasta **distrito** (no hay manzana), por lo que no hay datos
de Bocanegra para 2007 por esta vía. Detalle, lista de variables y cuidados de
comparabilidad en [`datos/2007/README.md`](datos/2007/README.md).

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

## 5. Uso posterior de esta base

La base de datos actualizada (Sin NAs) generada en el script 02_Acondicionar será el insumo de entrada para los mapas temáticos elaborados en QGIS
(por ejemplo, % de alquiler por manzana, diferenciado por las 5 zonas de
Bocanegra). El trabajo de mapeo y sus decisiones de diseño se documentan en un
repositorio aparte, dedicado al proyecto de QGIS.

## 6. Estructura del repositorio
```text
├── datos/
│ ├── crudos/ Exports originales de REDATAM (.xlsx): 6 por manzana (Callao),
│ │ más tenencia por distrito (Callao) y por distrito (provincia de Lima)
│ ├── procesados/ Tablas intermedias, base_acondicionada_final.csv,
│ │ tenencia/pct_alquiler por distrito (Callao y Lima),
│ │ cruce_zona_censal_zona_bocanegra.csv (manzana → ZONA 1 a 5),
│ │ resumen_zonas_bocanegra.csv (población y % alquiler por zona)
│ └── 2007/ Censo 2007 (solo nivel distrito): crudos/, procesados/ y README propio
├── scripts/
│ ├── 2007/01_Extraer_REDATAM_2007.R Extracción del Censo 2007 desde REDATAM
│ ├── 01_Importar_datos.R
│ ├── 01b_Manzanas_Bocanegra.R
│ ├── 02_Acondicionar.R
│ ├── 03_Explorar.R
│ ├── 04_Provincia_Callao.R
│ ├── 05_LimaMetropolitana.R
│ └── 06_Cruce_Zonas.R
├── outputs/
│ ├── reporte_NA_bocanegra.csv / .txt
│ └── outputs_exploracion_inicial/ Tablas y gráficos exportados (Tabla/Gráfico 1-12)
└── docs/
```
## 7. Fuentes
- Instituto Nacional de Estadística e Informática (INEI) — Censos Nacionales
  2017: XII de Población, VII de Viviendas, vía
  REDATAM.
- GEO GPS PERÚ — cartografía de manzanas con población ("Manzanas_Poblacion"),
  distrito de Callao.
