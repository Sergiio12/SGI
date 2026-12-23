# SGI · revisión de condiciones de proveedores externos

> **Auditoría documental (actualizada 22-12-2026).** Cada ficha contrasta el uso real de
> SGI con la condición verificada en fuente primaria en la fecha indicada. No es
> una declaración aprobada por plataformas ni sustituye a la política de privacidad
> (v2.1, aprobada y publicada en el repositorio). Los cambios de condiciones de terceros pueden
> invalidar cualquier punto: releer la fuente primaria y anotar fecha antes de
> cada release (tarea en `RELEASE_CHECKLIST.md`). Si una fuente no se pudo
> consultar, se indica como pendiente en vez de dar la obligación por confirmada.

## Resumen de cumplimiento y acciones

| Proveedor | Obligación principal | Estado en SGI |
|---|---|---|
| OSM tiles | Atribución visible «© OpenStreetMap contributors» + UA identificativo | **Cumplido en código** (atribución en ambos mapas y UA `es.sgi.system`); re-verificar política antes de release |
| Nominatim | ≤1 req/s, UA identificativo, atribución, poder cambiar de servicio a petición | Parcial (ver N2/N3/N4) |
| TVmaze | **Atribución CC BY-SA con enlace a TVmaze** | **Cumplido en código** (Ajustes > Fuentes de datos y pie de resultados de media con enlace); fuente leída el 17-11-2026, re-verificar antes de release |
| TMDB | Atribución exigida en pantallas con datos TMDB | **Parcial**: texto exacto en Ajustes y bajo resultados cuando TMDB está activo; re-verificación de términos T-2 pendiente |
| Open Library | UA con nombre+contacto; 1 req/s sin identificar, 3 identificadas; no como backend masivo | **Parcial**: el código envía el UA genérico `SGI` sin contacto; volumen interactivo bajo; añadir contacto público/registro (O-1/O-2) y re-verificar guía |
| Wikipedia/Commons | UA significativo con contacto (etiquette); crédito por imagen según licencia | **Parcial**: UA `SGI (+repo)` en las llamadas; atribución global «Imágenes: Wikimedia Commons» en Ajustes, sin enlace/crédito por imagen en la tira de fotos (ver §7) |
| Nager.Date | Sin cuota declarada; **dominio canónico** nagerholidays.com (v3 conserva localName) | **Cumplido en código**: host canónico con fallback al antiguo; re-verificar fuente antes de release |
| IMDb | El endpoint de sugerencias **no es una API pública documentada** | **Riesgo** (I-1, decisión pendiente) |
| Google (CSE, Places, Books, Maps) | Términos por producto; claves de cliente extractables | Feature opcional; revisar antes de distribuir (G-1) |
| Operaciones locales (CSV/XLSX de Finanzas, exportación legible, copias, notificaciones) | Sin proveedor externo de datos | **Sin transferencia a terceros**; solo interviene el selector/hoja de compartir del sistema si el usuario lo usa |

## 1. OSM — teselas (`tile.openstreetmap.org`)

- **Fuente:** Tile Usage Policy de OSMF (operations.osmfoundation.org/policies/tiles), leída el 17-11-2026.
- **Uso en SGI:** mapas interactivos de Viajes y Aparcamiento, solo cuando el usuario abre la pantalla. Sin prefetch, sin offline, sin bulk download.
- **Obligaciones verificadas:** URL exacta `https://tile.openstreetmap.org/{z}/{x}/{y}.png` (✓ igual al literal del código); **atribución de licencia visible en el mapa** («típicamente abajo a la derecha»); UA claro y estable que nombre la app (**no** el default de la librería); no usar el URL http; cachear según cabeceras o ≥7 días; prohibido scrape/offline.
- **Estado:** la atribución faltaba y se **añadió hoy** con `RichAttributionWidget` en ambos mapas; el UA de las teselas declaraba `com.secondbrain.app` (identificador inexistente) y se **corrigió a `es.sgi.system`**.
- **Recomendaciones no obligatorias aún sin hacer:** caché persistente de teselas ≥7 días (FMTC), enlace «Report a map issue», email de contacto publicado. Sin SLA: el servicio puede retirar acceso sin aviso — riesgo operacional aceptable para una función de mapa.
- **Recomendación de la política que SGI no puede cumplir tal cual:** evitar el URL hardcodeado / poder cambiar de proveedor sin actualizar la app. Con arquitectura offline-first sin backend, un cambio forzado exigiría una actualización de la app. Documentado como limitación (N4).

## 2. OSM — Nominatim (`nominatim.openstreetmap.org`)

- **Fuente:** Nominatim Usage Policy de OSMF (operations.osmfoundation.org/policies/nominatim), leída el 17-11-2026.
- **Uso en SGI:** búsqueda de lugares y geocodificación inversa disparada por el usuario; sin autocomplete, sin consultas periódicas, sin bulk.
- **Obligaciones verificadas:**
  - N1. Máximo absoluto **1 request/segundo** por aplicación (suma de todos los usuarios). El uso interactivo de SGI cumple; cualquier función futura de «buscar al escribir» está **prohibida** (el policy prohíbe implementar autocomplete sobre la API pública).
  - N2. UA/Referer identificativo (los stock de librerías no valen). SGI envía `SGI (+https://github.com/Sergiio12/SGI)` — identificativo y con contacto.
  - N3. **Atribución clara según el medio.** La pantalla de ajustes ya nombra «Nominatim / OpenStreetMap» como fuente de datos; para el resultado de una búsqueda, un aviso en la propia hoja de resultados reforzaría el cumplimiento (acción sugerida, no implementada).
  - N4. «Apps must make sure that they can switch the service at our request at any time (in particular, switching should be possible without requiring a software update)». SGI no puede conmutar el backend sin una actualización (offline-first, sin backend). **Limitación honesta:** si OSMF lo exige, el tiempo de respuesta es una release de la app. Registrar el riesgo; no hay remedio técnico inmediato.
  - N5. Datos bajo **ODbL** con share-alike («extracciones pequeñas probablemente cubiertas por fair usage»). SGI guarda direcciones resueltas en documentos personales del usuario: extracción pequeña, uso personal — compatible.
  - N6. Privacidad: «no envíes datos personales o confidenciales a nuestros servicios». Las búsquedas de SGI contienen lo que el usuario escribe (texto libre). Es la finalidad esperada; la política de privacidad lo documenta.
- **Riesgo:** cambio de política sin aviso; capacidad donada. Aceptable en la escala de uso; revisar en cada release.

## 3. TVmaze (`api.tvmaze.com`, CDN `static.tvmaze.com`)

- **Fuente:** TVmaze API docs (tvmaze.com/api), sección «Licensing», leída el 17-11-2026.
- **Obligación verificada:** «Use of the TVmaze API is licensed by **CC BY-SA** … as long as **TVmaze is properly credited as source** and your usage complies with the ShareAlike provision. You can satisfy the attribution requirement by **linking back to TVmaze** from within your application».
- **Estado SGI:** el código usa `/search/shows?q=` (≤120 car.) y hotlinka posters del CDN (la política lo permite explícitamente, con recomendación de cachear). **La atribución con enlace está en Ajustes > Fuentes de datos y en el pie de los resultados de media** (enlace a TVmaze); T-1 está cumplida.
- **Rate limit:** ≥20 llamadas/10 s por IP — el uso interactivo está lejos del límite.
- **Nota ShareAlike:** almacenar título/puntuación devueltos por TVmaze en documentos del usuario es un uso mínimo; si alguna versión futura republicara la base de datos de TVmaze (no es el caso), aplicaría la cláusula share-alike.

## 4. TMDB (`api.themoviedb.org`, `image.tmdb.org`) — opcional

- **Fuente:** términos de la API en developer.themoviedb.org. **El fetch directo fue bloqueado (HTTP 403) el 17-11-2026**; el requisito recogido abajo procede de la documentación pública conocida de TMDB y **debe re-verificarse** (acción T-2) antes de distribuir la integración.
- **Requisito conocido:** mostrar la atribución «This product uses the TMDB API but is not endorsed or certified by TMDB.» en las pantallas donde se muestran datos TMDB; la clave v3 viaja como parámetro de la URL (diseño de TMDB).
- **Estado SGI:** la integración es opcional, con clave que introduce el usuario (cifrada en settings.json), sin clave en el código. La clave es del usuario, no del mantenedor.
- **Estado SGI:** el texto exacto de atribución se muestra en Ajustes > Fuentes de datos y bajo los resultados de media cuando TMDB está activo. **T-2 sigue pendiente**: la fuente primaria no se pudo leer (HTTP 403 el 17-11-2026); antes de distribuir hay que abrir la fuente oficial accesible, anotar fecha y confirmar el texto y las condiciones vigentes. No se da por confirmada una obligación no releída.

## 5. IMDb (`v2.sg.media-imdb.com`) — buscador de películas por defecto

- **Estado:** el endpoint de sugerencias **no está documentado como API pública para terceros** en ninguna condición que este análisis haya podido localizar (los términos generales de IMDb prohíben usos no autorizados; el fetch de sus páginas fue innecesario para demostrarlo: la carga de la prueba es que *no existe* una licencia documentada de uso).
- **Riesgo I-1 (decisión del titular):** es un uso generalizado pero **sin licencia documentada**. Amazon puede cambiarlo, bloquearlo o reclamarlo en cualquier momento. Mitigaciones posibles, sin implementar hasta que el titular decida: (a) usar por defecto un catálogo con API pública y términos documentados —por ejemplo TMDB, con clave del usuario y términos que deben re-verificarse (T-2), u otro proveedor equivalente verificado— dejando IMDb como alternativa explícita no garantizada; (b) mantener el status quo documentando el riesgo; (c) retirar la integración. No es bloqueante para el desarrollo, pero sí un riesgo legal/operacional a asumir conscientemente antes de la distribución.
- **Datos enviados:** el título buscado (≤120 car.) en la URL del endpoint + metadatos HTTP. Los posters hotlinkeados desde `m.media-amazon.com` heredan el mismo riesgo.

## 6. Open Library / Internet Archive (`openlibrary.org`, `covers.openlibrary.org`)

- **Fuente:** Open Library APIs (openlibrary.org/developers/api), leída el 17-11-2026.
- **Obligaciones verificadas:**
  - Peticiones puntuales en nombre de un humano ✓ (búsqueda al usar la app).
  - Cachear respuestas ✓ (provider en memoria durante la sesión).
  - UA con **nombre + contacto** para uso frecuente: 1 req/s por defecto, 3 req/s identificadas. En el código actual `OpenLibraryService` usa `SgiHttp`, que envía el UA genérico `SGI` (sin contacto ni URL del repositorio); no es el UA reforzado de Nominatim/Wikimedia. Con el volumen interactivo actual se mantiene el nivel por defecto, pero conviene añadir el correo público al UA y registrar el caso de uso (O-1/O-2) antes de una distribución amplia; re-verificar la guía vigente.
  - No usar la API como backend masivo ✓; no scrapear HTML ✓ (usa `search.json`).
  - No hay cláusula de atribución exigida para los metadatos; las cubiertas sirven como identificadores de obra (uso estándar del Covers API).
- **Registro de aplicación:** la página pide registrar el caso de uso (formulario). Opcional pero recomendable antes de distribuir (O-2).

## 7. Wikipedia / Wikimedia Commons (`{en,es}.wikipedia.org`, `commons.wikimedia.org`, `upload.wikimedia.org`)

- **Fuente:** MediaWiki API:Etiquette y User-Agent policy (mediawiki.org), leídos el 17-11-2026.
- **Obligación verificada:** «API requests to Wikimedia wikis **must include a meaningful User-Agent header** … or you may be IP-blocked without notice»; formato recomendado `clientname/version (contact) framework/version`. SGI envía `SGI (+repo)` en todas las llamadas a `/w/api.php` ✓.
- **Imágenes de Commons:** los ficheros de `upload.wikimedia.org` son obras individuales bajo licencias CC (mayoritariamente CC BY-SA) cuyo crédito y condiciones corresponden al autor y a la licencia de cada imagen. **Estado real del código:** la app muestra la atribución global «Imágenes: Wikimedia Commons» en Ajustes > Fuentes de datos, pero la tira de fotos de viajes no muestra enlace de origen ni crédito/licencia por imagen. La obligación concreta por imagen no se ha re-verificado en esta revisión; antes de distribuir hay que comprobar las condiciones vigentes y, si procede, añadir crédito/enlace de origen o limitar el uso. Si una versión futura permitiera exportar o redistribuir esas imágenes fuera del visor, habría que resolver la atribución por imagen.
- Sin clave, sin cuota estricta para lecturas; peticiones en serie ✓.

## 8. Nager.Date / nagerholidays.com

- **Fuente:** date.nager.at/Api (redirige a nagerholidays.com), leída el 17-11-2026.
- **Observación N-1 (actualizada el 1-12-2026):** el servicio migró de dominio (`date.nager.at` → `nagerholidays.com`) y su API documentada v4 (`/api/v4/Holidays/{CC}/{Year}`) pierde el campo `localName` (nombre local del festivo). El host canónico **sigue sirviendo v3** en `/api/v3/PublicHolidays/{year}/{CC}`, que conserva `localName`; SGI lo usa primero y mantiene `date.nager.at` como fallback. El modelo muestra `localName` en el calendario para usuarios en español. **Decisión: mantener v3** mientras responda; migrar a v4 solo si deja de servir v3, y compensar la pérdida de `localName`. Sin datos personales.
- Datos enviados: código de país y año; sin datos personales.

## 9. Google (Custom Search JSON API, Places/Geocoding, Books, Maps enlazado)

- **Fuente:** condiciones por producto en developers.google.com. **Pendiente de leer completo** (G-1) — páginas extensas; todas las funciones son **opcionales** y con claves del usuario, salvo los enlaces externos a Google Maps (no usan API).
- **Puntos ya verificados en código:** Places/Geocoding usan el header `X-Goog-Api-Key` (no query param) ✓; Custom Search usa `key`+`cx` en query (diseño de la API); Books usa `langRestrict` y `key` opcional.
- **Obligaciones típicas a comprobar al activar:** atribución/branding exigido por Google para resultados de búsqueda, restricciones de la clave por API/aplicación/cuota, y facturación si se supera la cuota gratuita. La clave del binario de CSE es de cliente y extraíble (documentado).
- El abierto de Google Maps por URL no consume API: Google recibe las coordenadas como cualquier enlace web.

## 10. Operaciones que no contactan con proveedores

- **Importación CSV/XLSX de Finanzas:** el archivo se lee en memoria en el dispositivo; no hay petición de red ni servicio de terceros. El selector de archivos pertenece al sistema operativo/plugin.
- **Exportación legible ZIP, PDF, XLSX, Markdown y JSON:** la generación es local (el ZIP legible usa un isolate local). El archivo solo se comparte/guarda mediante el sistema si el usuario lo decide; en ese caso el receptor o servicio elegido aplica sus propias condiciones.
- **Copias internas y portables:** cifradas localmente; la portable solo sale por el selector de compartir/guardado del usuario.
- **Recordatorio de copia portable y notificaciones locales:** los programa el sistema operativo; no hay push, FCM ni servidor de SGI.
- **Canal firmado:** las lecturas de `channel/` y de la API pública de GitHub están cubiertas en las filas de GitHub de este documento y de [PRIVACY_DATA_INVENTORY.md](PRIVACY_DATA_INVENTORY.md); no reciben contenido del usuario.

## Acciones consolidadas

| ID | Acción | Prioridad |
|---|---|---|
| T-1 | Atribución con enlace a TVmaze en la app (obligación CC BY-SA) | **Hecho** |
| T-2 | Verificar en fuente primaria accesible los términos y la atribución TMDB antes de distribuir (fetch directo bloqueado con HTTP 403 el 17-11-2026) | **Pendiente**: texto de atribución implementado en Ajustes y resultados; falta re-verificar fuente y fecha |
| I-1 | Decidir la posición sobre IMDb (sin licencia documentada) y evaluar alternativa con API/términos documentados | **Abierto**: se mantiene con TVmaze como fallback; decisión del titular antes de distribuir ampliamente |
| N-1 | Migrar Nager.Date al host canónico nagerholidays.com con su gate de hosts | **Hecho** (v3 por localName; fallback al host antiguo) |
| W-1 | Revisar la atribución de imágenes Wikimedia/Commons en la tira de fotos de viajes (sin enlace/crédito por imagen) | **Abierto**: verificar licencias y añadir crédito/enlace si procede antes de distribuir |
| G-2 | Aviso `#MAJOR`/`#MINOR`: sobre firmado `channel/announcement.json` publicado con la herramienta privada del mantenedor en el repositorio público | **Hecho**: solo se publica el texto del aviso; revisar que el mensaje no contenga datos sensibles |
| N4 | Documentar que el cambio de backend de mapas/geocoding exige release (limitación offline-first) | Documental |
| O-1/O-2 | Añadir contacto público al UA de Open Library, registrar el caso de uso y re-verificar la guía vigente | Baja / antes de distribución amplia |
| G-1 | Leer las condiciones de los productos Google si se activan | Antes de activar |

Última actualización: 2026-12-22 · Titular: Sergio Asensio Rodriguez. Las fechas de lectura de cada fuente (principalmente 17-11-2026) indican cuándo se consultaron; no certifican que sigan vigentes.
