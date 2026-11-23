# Datos del Censo 2007 (INEI, REDATAM) — nivel distrito

Esta carpeta es **independiente** de `datos/crudos/` y `datos/procesados/`, que son
del Censo 2017. Nada de aquí se mezcla con los archivos de 2017.

## Limitación principal: no hay manzana en 2007

La base pública REDATAM del Censo 2007
(<https://censos.inei.gob.pe/Censos2007/Redatam/>) solo tiene tres niveles
geográficos: **Departamento → Provincia → Distrito** (se verificó en su diccionario
de "Variables geográficas"). No existen zona, centro poblado ni manzana. Por eso no
se pudo replicar la extracción por manzana de 2017 ni se pueden obtener datos de
Bocanegra para 2007 por esta vía. Lo extraído es a **nivel de distrito** para el
mismo universo de comparación de los scripts 04 y 05: provincia del Callao (6
distritos en 2007) y provincia de Lima (43 distritos).

## Estructura

```text
datos/2007/
├── crudos/        Respuesta cruda de REDATAM (un .html por variable y ámbito:
│                  *_callao.html = provincia de Callao, *_lima.html = departamento
│                  de Lima completo)
├── procesados/
│   ├── diccionario_variables_2007.csv   Lista de variables, código REDATAM y su
│   │                                    equivalente de 2017
│   ├── censo2007_distritos_largo.csv    Tabla larga: distrito × variable × categoría
│   └── pct_alquiler_distritos_2007.csv  % de alquiler por distrito y por provincia
└── README.md
scripts/2007/01_Extraer_REDATAM_2007.R   Reproduce todo lo anterior (consulta a INEI)
```

Para regenerar: abrir el proyecto y correr `scripts/2007/01_Extraer_REDATAM_2007.R`
(hace 24 consultas al portal del INEI, ~3 min).

## Variables extraídas

**Núcleo (las 6 de 2017):**

| Variable | Código REDATAM 2007 | Equivalente 2017 |
|---|---|---|
| `sexo` | `Poblacio.P02SEXO` | `sexo_callao.xlsx` |
| `tipo_vivienda` | `Vivienda.V01TIPOVIV` | `tipo_vivienda_callao.xlsx` |
| `condicion_ocupacion` | `Vivienda.V02CONDIOC` | `condicion_ocupacion_vivienda_callao.xlsx` |
| `tenencia` | `Vivienda.V09OCUPA` | `tenencia_vivienda_callao.xlsx` |
| `habitaciones` | `Vivienda.V08NROHABI` | `nro_habitaciones_callao.xlsx` |
| `personas_hogar` | `Hogar.RETTOTAL` | `personas_por_hogar_callao.xlsx` |

**Complementarias (no se extrajeron en 2017):** `material_paredes`
(`V03APARED`), `material_pisos` (`V03BPISOS`), `agua` (`V04ABASAGU`),
`servicio_higienico` (`V06SERVHIG`), `alumbrado` (`V07ALUMBRA`) y
`edad_quinquenal` (`Poblacio.EDQUINQ`). REDATAM 2007 tiene más variables (empleo,
educación, migración, etc.); basta agregarlas al `tribble` del script.

## Formato de `censo2007_distritos_largo.csv`

Columnas: `censo` (2007), `ambito`, `ubigeo` (6 dígitos, p. ej. `070101`),
`provincia`, `distrito`, `variable`, `categoria`, `casos`, `pct`, `tipo_fila`.

`tipo_fila` puede ser `categoria`, `total` (suma de las categorías) o `no_aplica`
(fila "NSA" de REDATAM: casos fuera del universo de la pregunta; no está incluida
en el `total`). Los `ubigeo` de 2007 se pueden unir con los primeros 6 dígitos del
código de manzana de 2017 (`070101…`).

## Cuidados al comparar 2007 con 2017

- **Ventanilla / Mi Perú.** Mi Perú se creó en 2011; en 2007 era parte de
  Ventanilla. Para comparar, sumar Ventanilla + Mi Perú de 2017.
- **Tenencia.** Las categorías cambian: 2007 separa "propia pagando a plazos" y
  "propia totalmente pagada"; 2017 separa propia con y sin título. Solo
  "alquilada" es comparable directamente. El % de alquiler se calcula como en 2017:
  alquiladas ÷ viviendas con dato de tenencia (fila `total`, sin `NSA`).
- **Otras variables.** Revisar que las categorías de tipo de vivienda y condición de
  ocupación coincidan antes de comparar; pueden requerir reagrupar.
- **Rarezas del origen (no son errores de extracción).** En `personas_hogar`
  REDATAM trae filas con etiquetas numéricas sueltas ("26", "28"…) y, en Ate,
  "25-30 personas" aparece dos veces con 1 hogar cada una; el `total` las cuenta a
  ambas, por eso se conservaron. Los nombres de distrito vienen tal cual del INEI
  (p. ej. "La victoria", "San isidro").

## Controles realizados

- 0 valores NA; suma de categorías = `total` en los 588 bloques (12 variables ×
  49 distritos).
- Para cada distrito, `total` + `NSA` de tenencia, habitaciones y condición de
  ocupación = total de viviendas de `tipo_vivienda`.
- La suma de los 6 distritos de Callao = bloque `RESUMEN` de REDATAM en las 12
  variables (el script falla si no coincide).
- Población 2007 (variable `sexo`): provincia de Callao 876,877; provincia de Lima
  7,605,742.
- El distrito de Callao coincide con lo consultado a mano en el portal (20,608
  viviendas alquiladas de 87,668).

## Resultado preliminar: % de alquiler

| Ámbito | 2007 | 2017 (README principal) |
|---|---|---|
| Distrito de Callao | 23.5% | 26.3% |
| Provincia de Callao | 17.7% | 21.1% |
| Provincia de Lima | 21.5% | 23.9% |

La provincia de Callao de 2007 no incluye Mi Perú como distrito aparte (ver arriba).

## Fuente

Instituto Nacional de Estadística e Informática (INEI) — Censos Nacionales 2007:
XI de Población y VI de Vivienda, vía REDATAM.
