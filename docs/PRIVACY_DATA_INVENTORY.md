# SGI · inventario técnico de datos y privacidad

> **Corte de código:** 24 de diciembre de 2026. Documento técnico de apoyo para la revisión legal. La política vigente es [PRIVACY_POLICY.md](PRIVACY_POLICY.md) (v2.2, 24 de diciembre de 2026; [traducción al inglés](PRIVACY_POLICY_EN.md)), incluida en la app. Este inventario explica el detalle de ingeniería. Los permisos y requests finales deben contrastarse con artefactos firmados y dispositivos reales.

## Resumen del comportamiento observado

- No se encontró cuenta de usuario, backend propio, sincronización entre dispositivos, SDK de anuncios ni SDK de analítica de primera parte en el código/dependencias revisados.
- Los registros del usuario se guardan en el contenedor privado local de la app. Los archivos persistidos se cifran con AES-256-GCM; la clave aleatoria se guarda en el almacenamiento seguro del sistema. El PIN opcional es un bloqueo de interfaz, no la clave de cifrado.
- La mayoría de las funciones de organización operan localmente. Búsquedas opcionales de lugares, mapas, festivos, libros, media e imágenes contactan terceros y pueden transmitir la consulta o coordenadas necesarias para esa función. El proveedor se elige en **Ajustes > Fuentes de datos**; las claves, cuando existen, se guardan cifradas en `settings.json` y no se envían a servidores de SGI.
- Además de esas búsquedas, la app consulta automáticamente el canal oficial firmado al arrancar y/o reanudar (ver «Servicios externos»): son lecturas de archivos públicos sin contenido del usuario, pero el host de GitHub o el canal HTTPS configurado recibe la IP y metadatos HTTP normales.
- La importación CSV/XLSX de Finanzas y la exportación legible ZIP se procesan localmente: el archivo importado no se sube a red y el ZIP exportado solo sale si el usuario lo comparte/guarda. El recordatorio de copia portable es una notificación local basada en la fecha cifrada de la última exportación; no consulta red.

## Datos que SGI mantiene localmente

| Datos/categoría | Uso | Ubicación y protección observadas |
|---|---|---|
| Tareas, subtareas, proyectos, metas, notas, etiquetas, eventos, diario, finanzas, viajes, aparcamiento, libros, media, recurrencias y papelera | Funciones principales de organización | Documentos JSON bajo `brain/documents/` o `brain/trash/`, cifrados por `StorageEngine` con AES-256-GCM. Se descifran en memoria mientras se usan. |
| Preferencias y perfil | Nombre visible, avatar emoji, idioma, tema, color, región/divisa, navegación, accesibilidad, notificaciones (incluido el recordatorio de copia portable), PIN/bloqueo, ajustes de módulos, última exportación portable y claves de APIs externas | `brain/metadata/settings.json`, JSON cifrado (claves como `last_portable_backup_at_ms`, `portable_backup_reminder_enabled`, `recent_searches`, cachés/seriales del canal). La clave de datos y el verificador del PIN se gestionan aparte en almacenamiento seguro del sistema. Las claves de TMDB, RAWG, Google Books, Google Places/Geocoding y Google CSE quedan cifradas con el resto de preferencias. |
| Índice global | Acelerar la carga por ID/tipo y llevar título, tipo, fechas y etiquetas/resumen disponibles | `brain/metadata/index.json`, cifrado. No contiene un índice persistente de texto completo. Se repara comparándolo con los documentos al cargar. |
| Planificación diaria | Intención, reflexión, tareas planificadas y bloques horarios de cada día | `brain/metadata/daily_plans/<fecha>.json`, cifrado. Los antiguos cuatro documentos monolíticos se siguen leyendo y se migran al abrir cada día. |
| Adjuntos elegidos para notas/diario/aparcamiento | Asociar archivos/fotos a registros | SGI copia los bytes a `brain/attachments/` y los cifra. La foto seleccionada no se envía a un servidor de SGI. |
| Portadas/fotos remotas de viajes, libros y media | Presentación visual de catálogos y destinos | SGI puede guardar URLs en documentos cifrados y cargar imágenes desde su host de origen. Las cachés de `CachedNetworkImage`/red son independientes de los adjuntos cifrados; no deben describirse como cifradas por SGI. |
| Consultas recientes de búsqueda | Acceso rápido a consultas con resultados | Hasta 10 consultas sin duplicados guardadas en `brain/metadata/settings.json` (`recent_searches`), cifradas con el resto de ajustes; se pueden quitar o limpiar y se borran con los datos. El corpus de búsqueda completo se construye en memoria y no se persiste. |
| Logs e informes de errores | Diagnóstico local y soporte | Buffers acotados en memoria (2.000 entradas / 500 errores); no se envían a backend ni se escriben automáticamente a disco. El gestor global evita guardar/mostrar el texto de excepciones y guarda tipo/referencia; stacks saneados solo en debug. Los textos persistidos redactan rutas locales, credenciales y tokens Bearer, coordenadas y términos de búsqueda (`q`, `query`, `search`, `text`, `address`, `latlng`). Los builds de depuración o con `SGI_INTERNAL_DIAGNOSTICS` pueden escribir un log legible local rotado con `FileLogSink` (2 MiB + 3 rotaciones); nunca en release distribuido. El usuario decide si copia un diagnóstico o envía un correo de soporte; el borrador incluye datos técnicos públicos del build. |
| Notificaciones | Recordatorios de tareas/eventos, resumen diario, avisos oficiales y recordatorio de copia portable | Programadas localmente por el SO en canales separados. Título y contenido pueden aparecer en la pantalla de bloqueo según los ajustes del usuario/dispositivo. La programación del recordatorio de copia usa la fecha cifrada de última exportación portable. |
| Archivo CSV/XLSX elegido para importar en Finanzas | Cargar movimientos | Se lee en memoria con el selector del sistema o `PlatformFile.readAsBytes()`; no se copia al almacén cifrado ni se envía a red. El selector/plugin del SO puede gestionar temporalmente su propia copia de servicio; SGI no la conserva tras el parseo. |

Los archivos del almacén se guardan en el directorio `brain/` bajo la sandbox privada de la plataforma. Los nombres y tamaños aproximados del ciphertext siguen siendo visibles al sistema de archivos. El cifrado en reposo no protege contra malware/lectura con el dispositivo desbloqueado, capturas de pantalla o datos que el usuario comparta a otra app.

## Claves, PIN y recuperación

- La clave de datos es aleatoria y de 256 bits; se protege mediante `flutter_secure_storage`/almacenamiento del SO, no se deriva del PIN.
- En iOS, Keychain usa `unlocked_this_device` y `synchronizable: false`. La clave no migra automáticamente al restaurar en otro dispositivo. Para trasladar datos hace falta el backup portable y su frase de paso.
- El PIN solo bloquea la interfaz. Su verificador salado y estirado se conserva en el almacenamiento seguro; SGI no guarda el PIN en claro ni recibe la plantilla biométrica.
- La frase de paso del backup portátil debe tener al menos 12 caracteres al crearlo. Si se pierde, SGI no puede recuperarla.

## Backups, exportaciones y borrado

- Las copias internas son cifradas con la clave local, se intentan best-effort después del flush de los providers al arrancar, al pasar a segundo plano y en el cambio de día (como máximo una por día en la ruta normal) y se conservan hasta siete con un presupuesto total de 256 MiB, conservando siempre la más reciente. Son útiles para recuperación en la misma instalación.
- La copia portable mantiene los archivos cifrados y envuelve la clave de datos con la frase de paso (PBKDF2-HMAC-SHA256, 600.000 iteraciones en exportaciones nuevas; AES-GCM). Se comparte fuera del árbol `brain/`; ZIP, nombres de entradas y tamaños no quedan ocultos. Los límites actuales son 128 MiB comprimidos, 128 MiB expandido, 65 MiB por entrada y 10.000 entradas. Los adjuntos nuevos se limitan a 96 MiB en total y el alta se rechaza si el almacén supera 104 MiB para que siempre quepa una copia. Los sobres v1/v2 antiguos conservan sus parámetros y se re-cifran al restaurar.
- Android declara `allowBackup="false"` y reglas de exclusión para cloud backup, transferencia dispositivo-a-dispositivo y cross-platform. Esto pasa un chequeo estático, pero requiere prueba en API 31+ y fabricantes reales.
- En iOS los archivos de app podrían estar incluidos como ciphertext en backups del sistema; la clave Keychain es device-only/no sincronizable. El resultado real de iCloud/iTunes y la restauración en otro dispositivo requieren prueba nativa.
- Exportaciones pedidas por el usuario (por ejemplo diario PDF/Markdown/JSON, transacciones XLSX o el ZIP legible de datos) son legibles por diseño. La exportación legible de Gestión de datos incluye documentos activos y planes diarios descifrados en JSON, y excluye adjuntos, ajustes/claves de API, papelera y copias. Se escriben en temporales del sistema, se comparten mediante el sheet de la plataforma y se borran best-effort; un receptor puede retener su copia y no se garantiza borrado seguro. No hay exportación JSON de ajustes; las claves de API viven cifradas en `settings.json` y no se incluyen en las exportaciones legibles.
- La gestión de datos permite exportar/restaurar una copia portable, borrar todos los datos y ver tamaños por documentos, adjuntos, metadatos, backups, papelera y temporales. Muestra la fecha y el tamaño del último backup interno, cuántos se conservan, si la copia automática falló y la fecha de la última copia portable exportada (guardada cifrada en `settings.json`). Si las notificaciones y el recordatorio de copia portable están activos (interruptor por defecto activo), programa una notificación local 30 días después de esa exportación (09:00 en la zona configurada, fuera de horas de silencio si procede), sin conexión de red. La exportación legible ZIP (`ReadableExportService`) es una acción explícita, pide confirmación, excluye adjuntos/ajustes/claves/papelera/copias, tiene límite de 128 MiB y deja un manifiesto con recuentos/omisiones; los nombres de staging/ZIP usan prefijos gestionados por la limpieza de temporales. No hay exportación JSON de ajustes ni exportación selectiva por módulo/proyecto.
- Borrar datos o limpiar un directorio SGI no elimina copias previamente exportadas, cache de terceros ni archivos que retenga otra app. Borrar un archivo no equivale a borrado criptográfico certificado.

### Retención y destino por tipo

| Elemento | Retención / límite | Destino si el usuario lo comparte |
|---|---|---|
| Registros y ajustes locales | Hasta borrado o desinstalación | No aplica |
| Papelera | 30 días (adjuntos referenciados se conservan) | No aplica |
| Copias internas | Hasta 7, 256 MiB, una al día | Solo recuperación en la misma instalación |
| Copia portable | La conserva quien reciba el archivo | Archivo cifrado; el receptor decide cuánto lo guarda |
| Exportaciones legibles | La conserva quien reciba el archivo | Sin cifrar por diseño; SGI borra su temporal best-effort |
| Recientes de búsqueda | Máximo 10 en ajustes cifrados; se borran con datos | No aplica |
| Fecha/recordatorio de copia portable | En ajustes cifrados hasta borrar datos/reset | No sale del dispositivo |
| Notificaciones locales | Las gestiona el SO | Pueden quedar visibles en pantalla de bloqueo |

## Servicios externos y datos que pueden recibir

Las peticiones se realizan desde el cliente; el operador del servicio puede recibir la IP, metadatos HTTP y el contenido del parámetro de consulta. El User-Agent común de `SgiHttp` es el identificador genérico `SGI` (sin correo personal ni URL del repositorio); solo Nominatim y Wikimedia reciben `SGI (+https://github.com/Sergiio12/SGI)` como identificador exigido por sus políticas, también sin correo personal. El sistema puede cachear recursos de imagen. Esta tabla refleja endpoints hallados en el código, no sustituye la revisión de términos, regiones y retención de cada proveedor.

Las lecturas del canal oficial firmado (`notifications.json`, `announcement.json`, `update-manifest.json` y `app-config.json`) son automáticas al arrancar y/o reanudar la app, no solo iniciadas por el usuario: `app-config.json` se refresca en cada arranque en frío (con intervalo de 10 min al reanudar), los avisos respetan 30 min, los anuncios `#MAJOR/#MINOR` 1 h y el manifiesto de actualización 6 h (solo Android). Son peticiones GET de archivos públicos; no llevan contenido del usuario y la app verifica firma y serial antes de aplicarlas.

| Función | Host/endpoints revisados | Datos de función transmitidos |
|---|---|---|
| Buscar y geocodificar lugares | `nominatim.openstreetmap.org/search` y `/reverse` (predeterminado); alternativa `places.googleapis.com/v1/places:searchText` y `maps.googleapis.com/maps/api/geocode/json` | Texto del lugar/búsqueda; o latitud y longitud al convertir coordenadas en dirección. Nominatim recibe el User-Agent de la app; Google recibe además la API key elegida por el usuario. |
| Ver mapas en Viajes/Aparcamiento | `tile.openstreetmap.org/{z}/{x}/{y}.png` | Solicitudes de mosaicos identificados por nivel de zoom/columna/fila, que revelan al host la zona del mapa visualizada, además de metadatos de red. |
| Consultar festivos | `nagerholidays.com/api/v3/PublicHolidays/{year}/{countryCode}` (canónico) con fallback a `date.nager.at/api/v3/...` | Año y código de país guardados/seleccionados; el provider conserva resultados en memoria durante el proceso, no como base persistente de SGI. Se mantiene v3 porque v4 pierde el nombre local del festivo. |
| Buscar cine/TV | `api.tvmaze.com/search/shows?q=…` para series y `v2.sg.media-imdb.com/suggestion/x/{título}.json` para películas (predeterminado); TVmaze se usa como respaldo de películas si IMDb falla o no devuelve resultados; alternativa `api.themoviedb.org/3/search/{movie,tv}` | Texto del título buscado y, en TMDB, el idioma de la app (`language`); las imágenes de portada se descargan desde URLs devueltas por el proveedor. Los campos del modelo se llaman `externalId` / `externalRating` (catálogo de origen). La API key v3 de TMDB viaja como parámetro de la URL y se guarda cifrada en `settings.json`. Las claves JSON antiguas `tmdbId` / `tmdbRating` solo se leen, nunca se escriben. La atribución TMDB se muestra en Ajustes y bajo los resultados cuando esa fuente está activa. |
| Buscar videojuegos | `www.cheapshark.com/api/1.0/games?title=…` (predeterminado); alternativa `api.rawg.io/api/games?key=…&search=…` si la fuente RAWG está activada con clave | Título del videojuego buscado. CheapShark no usa clave; la clave de RAWG viaja como parámetro de la URL y se guarda cifrada en `settings.json`. |
| Portadas de videojuegos | `media.rawg.io` (con RAWG) y los CDN de Steam (`shared.fastly.steamstatic.com`, `shared.cloudflare.steamstatic.com`, `shared.akamai.steamstatic.com`, `cdn.cloudflare.steamstatic.com`, `cdn.akamai.steamstatic.com`, `cdn.fastly.steamstatic.com`, `steamcdn-a.akamaihd.net`) descargados desde URLs devueltas por el catálogo | Solo la descarga de la imagen; sin clave ni datos de la app. |
| Buscar libros/cubiertas | `openlibrary.org/search.json` y `covers.openlibrary.org` (predeterminado); alternativa `www.googleapis.com/books/v1/volumes` | Texto de búsqueda, idioma de la app (`language` en Open Library, `langRestrict` en Google Books), página/IDs y, al cargar una cubierta, ID de cubierta o ISBN en la URL. La clave de Google Books es opcional y se guarda cifrada si se configura. |
| Buscar imágenes de destinos | `en.wikipedia.org/w/api.php`, `es.wikipedia.org/w/api.php` y `commons.wikimedia.org/w/api.php` | Término de lugar y, en una segunda consulta, identificadores de páginas de Wikipedia/Commons para obtener miniaturas. **El host observado es Wikipedia/Commons, no Wikidata. No se encontró llamada directa a `wikidata.org`.** |
| Búsqueda opcional de imágenes | `www.googleapis.com/customsearch/v1` | Término de búsqueda, ID del motor y API key propia de Google Custom Search introducidos por el usuario en **Ajustes > Fuentes de datos**; si faltan, se usa Wikimedia. La app no compila ninguna clave de API y la clave del usuario queda cifrada en `settings.json`. |
| Abrir búsqueda/ruta en Maps | URL de Google Maps abierta mediante integración del SO | Latitud/longitud de origen y destino incluidos en la URL; Google u otra app elegida recibe la consulta. |
| Avisos de novedades #MAJOR/#MINOR | `raw.githubusercontent.com/Sergiio12/SGI/HEAD/channel/announcement.json` y `api.github.com/repos/Sergiio12/SGI/compare/...` | Petición de lectura de archivos/commits públicos del repositorio original; no se envía contenido del usuario. El sobre lo firma Ed25519 una herramienta local privada del mantenedor (no incluida en este repositorio). |
| Avisos oficiales del desarrollador | `raw.githubusercontent.com/Sergiio12/SGI/HEAD/channel/notifications.json` | Petición de lectura del archivo público; no se envía contenido del usuario. El sobre firmado lo publica la herramienta local privada del mantenedor (fuera de este repositorio); la app verifica la firma Ed25519 y el serial, y guarda cifrada la última copia válida (reverificada al cargarla) para funcionar sin conexión. |
| Manifiesto firmado de actualización (Android) | `raw.githubusercontent.com/Sergiio12/SGI/HEAD/channel/update-manifest.json` y la URL HTTPS de descarga de la release | Petición de lectura del archivo público solo en la app Android; descarga de la APK solo en canal directo; no se envía contenido del usuario. El manifiesto lo firma Ed25519 la herramienta privada del mantenedor; la app verifica firma, clave, serial, coherencia, paquete, certificado de firma oficial fijado en el binario (`fd0e402e…deed`), builds revocados, SHA-256 y política (opcional/recomendada con 24 h de gracia; obligatoria/revocada/mínimo/`mandatoryFrom` bloquean). La descarga exige HTTPS, acota cuerpo y errores y cancela streams sobredimensionados. Guarda cifrada la última copia verificada y el serial aceptado. |
| Control remoto de la aplicación | `raw.githubusercontent.com/Sergiio12/SGI/HEAD/channel/app-config.json` | Petición de lectura del archivo público; no se envía contenido del usuario. El sobre Ed25519 firmado por la herramienta privada del mantenedor declara mantenimiento y módulos desactivados (`dashboard` siempre disponible). La app verifica firma, clave, serial y esquema, y guarda cifrada la última copia válida; ante error de red/validación conserva esa copia o permite todo (fail-open), con una caducidad máxima de 72 h sin refresco correcto. |
| Cargar tipografías | Sin host: las familias Inter, Roboto, Nunito, Lora y Poppins van embebidas en `assets/fonts` | Sin transmisión: la app no descarga fuentes en tiempo de ejecución ni contacta con un proveedor tipográfico. |

Si el usuario configura un canal propio HTTPS en Ajustes > Notificaciones, las lecturas de `notifications.json`, `announcement.json`, `update-manifest.json` y `app-config.json` y la descarga firmada de la APK se dirigen al host configurado por el usuario. No se envía contenido personal y la verificación de firma Ed25519, serial y coherencia de la APK es idéntica a la del canal del repositorio.

La auditoría de seguridad local encontró una antigua clave de Google Custom Search en blobs históricos de Git; el valor se omite. El árbol actual no compila claves de API: solo usa claves introducidas por el usuario y guardadas cifradas en `settings.json`. El repositorio público usa un historial limpio sin esa clave, sin datos personales de ubicación, sin `.aiagents/` y sin `dist/`; el material anterior queda en un archivo privado fuera de la vista pública. `check_secrets.py` informa 0 patrones en el árbol y `--history` no encuentra coincidencias en el historial alcanzable. **La credencial histórica sigue pendiente de revocación** en Google Cloud y de revisar su uso/cuota (intervención manual del titular); retirarla del historial no la invalida. Las claves de cliente pueden extraerse de un binario o de un dispositivo comprometido; no son secretos de servidor y deben restringirse. Véase [`PUBLIC_RELEASE_CHECKLIST.md`](PUBLIC_RELEASE_CHECKLIST.md), [`AUTHENTICITY.md`](AUTHENTICITY.md) y la [lista de release](RELEASE_CHECKLIST.md).

Las condiciones de uso de cada proveedor (OSM, Nominatim, TVmaze, TMDB, Open Library, Wikimedia, Nager, IMDb, Google) se revisan en [`PROVIDER_TERMS_REVIEW.md`](PROVIDER_TERMS_REVIEW.md), con sus obligaciones de atribución y los puntos pendientes.

### Imágenes remotas: hosts observados y política

Las portadas, carteles y fotos de destino **no se cifran localmente**: se guarda la URL y el sistema de caché de la plataforma conserva el archivo. Hosts observados en el código:

| Host | Origen de la URL |
|---|---|
| `static.tvmaze.com` | campo `image` devuelto por TVmaze |
| `m.media-amazon.com` | pósteres devueltos por el buscador de IMDb |
| `image.tmdb.org` | pósteres y fondos devueltos por TMDB |
| `covers.openlibrary.org` | construido por SGI a partir de `cover_i`/ISBN |
| `books.google.com` / `books.googleusercontent.com` | miniaturas devueltas por Google Books |
| `upload.wikimedia.org` | miniaturas devueltas por la API de Wikipedia/Commons |
| hosts arbitrarios | resultados de Google Custom Search opcional |

**Política aplicada:** solo se aceptan URLs `https://` (una imagen en HTTP claro puede ser interceptada o modificada en tránsito); las URLs que SGI construye se sanizan (ID numérico de cubierta, ISBN con caracteres filtrados, clave de obra validada con expresión regular) y los parámetros de búsqueda se acotan. Las URLs devueltas por proveedores **no** pasan por una allowlist de hosts porque los CDN legítimos varían por proveedor y restringirlos rompería la funcionalidad; el riesgo se mitiene con HTTPS obligatorio y con que el contenido remoto nunca se escribe en el almacén cifrado como dato propio.

### Modo de diagnostico interno (solo builds de depuracion)

`SGI_INTERNAL_DIAGNOSTICS=true` habilita en un build **no debug** un log legible
en disco (la app no tiene ya ninguna seccion de herramientas de desarrollador en
Ajustes). En un build de release **sin** esa flag (y sin `kDebugMode`) el log
legible no existe y los fallos muestran un mensaje generico sin texto tecnico ni
pila.

Esta documentado aqui y en el README a proposito: una flag de compilacion no
declarada que activa funciones ocultas es exactamente lo que un revisor busca.
No se usa en ningun build distribuible y no envia nada a ningun servidor.

### Enlaces externos que abre SGI

Estos hosts no reciben datos de la app: se abren mediante integración del sistema operativo cuando la persona usuaria toca una acción explícita (valorar la app, compartir, escribir al soporte, abrir el repositorio). El proveedor recibe la visita, no el contenido de SGI.

| Acción | Destino |
|---|---|
| Escribir al soporte | `mail.google.com` o `outlook.live.com` (redacta un correo vacío; SGI no adjunta datos) |
| Repositorio del código | `github.com/Sergiio12/SGI` |
| Crédito de datos de series | `www.tvmaze.com` (atribución exigida por la licencia CC BY-SA de TVmaze; se abre, no recibe datos de la app) |
| Atribución de TMDB | `www.themoviedb.org` (se abre desde Ajustes; no recibe datos de la app) |
| Avisos #MAJOR y oficiales | `raw.githubusercontent.com/Sergiio12/SGI` y `api.github.com/repos/Sergiio12/SGI` (lectura de archivos y commits públicos del repositorio original; no se envía contenido del usuario). Respaldo legado en formato Gist: `gist.githubusercontent.com` (lectura del archivo público) y `gist.github.com` (enlace público `html_url`) |
| Ficha de un juego | `store.steampowered.com` (se abre desde la ficha del juego; no recibe datos de la app) |
| Texto de la licencia | `polyformproject.org` (URL del texto oficial de PolyForm Noncommercial mostrada en Ajustes > Acerca de > Licencia; es informativa y no recibe datos de la app) |
| Búsqueda y rutas en mapas | `www.google.com/maps` con las coordenadas en la URL (ver tabla anterior) |

### Endurecimiento de red aplicado (2026-10-16)

Todas las peticiones HTTP tienen timeout explícito y validación de entrada antes de construir la URL:

| Servicio | Timeout | Validación de entrada |
|---|---|---|
| Nominatim / Google Places / Geocoding | 12 s | texto recortado a 200 caracteres; coordenadas finitas y dentro de ±90 |
| Nager.Date | 12 s | `countryCode` debe coincidir con `^[A-Z]{2}$`; año entre 1900 y 2100; rango máximo de 5 años |
| TVmaze / IMDb / TMDB | 15 s | consulta no vacía y como máximo 120 caracteres |
| Open Library / Google Books | 15 s / 10 s | consulta ≤ 200 caracteres, página acotada (Open Library 1..100; Google Books 1..25), `key` de Open Library debe cumplir `^/(works\|books)/OL[0-9]+[WM]$` |
| Wikipedia / Commons | 12 s | término recortado a 200 caracteres; offsets numéricos acotados |
| Google CSE | 12 s | `num` acotado a 1..10 y `start` a 1..91 (límites reales de la API) |

La búsqueda de fotos de destino usa el proveedor elegido (Google CSE o Wikimedia) con un **presupuesto total de 12 s**; si Google no está configurado o devuelve pocos resultados, continúa con Wikimedia. Un proveedor lento no deja la interfaz esperando indefinidamente. Los errores se registran por zonas (`LogCategory.network`) sin incluir contenido de datos del usuario.

## Permisos e integraciones de plataforma

### Android

El manifiesto fuente declara exactamente estos nueve permisos, todos ellos con finalidad descrita más abajo:

| Permiso Android | Para qué se usa |
|---|---|
| `INTERNET` | Consultas opcionales a catálogos, mapas, festivos y fotos remotas. Sin este permiso la build de release no puede usar ninguna de esas funciones, aunque debug sí. |
| `POST_NOTIFICATIONS` | Recordatorios de tareas, eventos y vencimientos, resumen diario, avisos oficiales y recordatorio de copia portable. Se pide en onboarding, Ajustes > Permisos o al activar recordatorios. |
| `SCHEDULE_EXACT_ALARM` | Avisar a la hora exacta de un recordatorio. Opcional: sin él las alarmas pasan a inexactas. `USE_EXACT_ALARM` no se declara. |
| `RECEIVE_BOOT_COMPLETED` | Reprogramar los recordatorios pendientes tras reiniciar el dispositivo. |
| `REQUEST_INSTALL_PACKAGES` | Abrir el instalador del sistema con una actualización APK verificada descargada del canal oficial firmado (canal directo). En Android 8+ la app lleva a Ajustes para autorizar la instalación de apps desconocidas para SGI y solo abre el instalador tras verificar tamaño, SHA-256, paquete, versión y certificado. Nada se instala en silencio. |
| `VIBRATE` | Vibración al dispararse un recordatorio. |
| `USE_BIOMETRIC` | Desbloqueo de la app con huella/Face ID. |
| `ACCESS_COARSE_LOCATION` | Ubicación aproximada para el mapa y el registro de aparcamiento. |
| `ACCESS_FINE_LOCATION` | Ubicación precisa cuando el usuario elige una ubicación concreta en el mapa. |

Los plugins pueden añadir permisos al manifest fusionado (cámara, biblioteca de fotos/media y el alias heredado `USE_FINGERPRINT` de biometría); esos permisos finales deben confirmarse en el artefacto firmado y en dispositivos reales, no en el manifiesto fuente.

La tabla anterior y las descripciones de `Info.plist` se verifican solas:
`scripts/checks/check_permission_disclosure.py` (dentro de `run_all.sh`) falla si se
añade un permiso al manifiesto sin documentarlo aquí. Es el mismo contrato que
`check_network_hosts.py` mantiene con los hosts.

### iOS

`Info.plist` y `InfoPlist.strings` EN/ES incluyen propósito de Cámara, Fotos, Face ID y ubicación mientras se usa la app. No se declara permiso de ubicación en segundo plano; validar la redacción en un archive de iOS real.

`ios/Runner/PrivacyInfo.xcprivacy` declara el manifest de privacidad de Apple: sin seguimiento, sin dominios de seguimiento, sin tipos de datos recopilados y una única *required reason API* (`FileTimestamp`, razón `3B52.1` por leer marcas de tiempo de ficheros del propio contenedor en el barrido de exportes temporales y el inventario de backups). Plugins nativos como `flutter_secure_storage` usan Keychain, que no es categoría de motivo requerido. El manifest debe validarse contra el binario firmado y las versiones de plugins en cada release; si un plugin futuro toca otra categoría (por ejemplo UserDefaults), hay que añadirla aquí.

### Operaciones sin red

| Operación | Dónde se procesa | Datos que salen |
|---|---|---|
| Importar CSV/XLSX en Finanzas | Memoria del dispositivo; parser puro y provider | Ninguno (salvo que el usuario comparta después el resultado). Límites: 8 MiB comprimidos, 5.000 filas y, en XLSX, preflight del ZIP con 4.096 entradas, 64 MiB expandidos reales y validación por entrada en un sink acotado que rechaza cabeceras falsificadas y symlinks (ver [SECURITY_MODEL.md](SECURITY_MODEL.md)). |
| Exportar datos legibles ZIP | Almacén cifrado local → ZIP temporal sin cifrar | Solo si el usuario lo comparte/guarda |
| Recordatorio de copia portable | Fecha cifrada local + notificación local del SO | Ninguno |
| Búsqueda global y recientes | Corpus en memoria; recientes cifradas | Ninguno |
| Copias internas/portables | Almacén local | Copia portable solo si el usuario la comparte/guarda |

### Notificaciones, ubicación y biometría

- Notificaciones: SGI inicializa el plugin sin solicitar permiso al arrancar. El permiso se puede pedir desde la página de permisos del onboarding, desde **Ajustes > Permisos** o al activar recordatorios en Ajustes; un aviso fijo en el inicio recuerda los pendientes. Confirmar este orden en builds Android/iOS y la alternativa inexacta de alarmas.
- Alarmas exactas: solo Android. Se ofrecen en la misma página de permisos y en Ajustes de notificaciones; no se solicitan automáticamente al arrancar. Sin acceso, las alarmas pasan a inexactas.
- Ubicación: puede solicitarse en la página de permisos del onboarding, en **Ajustes > Permisos** o en contexto al pedir posición para un mapa/aparcamiento. Las coordenadas pueden enviarse a Nominatim si se convierten en una dirección. La app no solicita ubicación en segundo plano.
- Biometría: la comprobación se delega en API local del SO; SGI no accede ni almacena huella/rostro.

## Validación pendiente en dispositivo

1. Probar el manifest Android fusionado y los permisos nativos reales en Android API objetivo; probar permiso denegado/aceptado y transferencia, incluida la página de permisos del onboarding, la pantalla **Ajustes > Permisos**, el banner de permisos pendientes y la entrega real de notificaciones (incluido el recordatorio de copia portable).
2. Probar en iOS cámara/fotos/ubicación/Face ID, strings EN/ES del archive, iCloud/iTunes y restauración de Keychain.
3. Re-verificar con fuente primaria y fecha las condiciones vigentes de TVmaze, TMDB (fetch primario bloqueado el 17-11-2026), Open Library, OSM/Nominatim, servidor de mosaicos, Nager.Date, Wikipedia/Wikimedia Commons (atribución por imagen pendiente en la tira de fotos), Google Custom Search/Places/Books/Maps, CheapShark, RAWG e IMDb; registrar la fecha de lectura.
4. Revocar la credencial antigua de Google Custom Search en Google Cloud, revisar su uso/cuota/facturación y restringir cualquier clave nueva por API, app y cuota. El árbol actual y el historial limpio no contienen la clave; la revocación externa sigue pendiente.
5. Los textos legales v2.2 (política de privacidad, aviso legal y términos del binario) están aprobados e incluidos en la app. La distribución es APK directa desde GitHub Releases.
6. Probar exportación legible ZIP, importación CSV/XLSX de Finanzas (incluido selector de archivos nativo), exportación/compartición, recuperación y borrado en dispositivos reales; explicar que exportaciones temporales y copias de receptores no se borran de manera garantizada.
7. Probar en un build firmado el canal oficial completo (avisos, `#MAJOR/#MINOR`, manifiesto de actualización y control remoto), su caché offline, la ventana de gracia de 24 h, los bloqueos obligatorios y la verificación de la APK descargada.
