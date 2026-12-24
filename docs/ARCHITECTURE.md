# SGI · arquitectura actual

**Corte de revisión:** 24 de diciembre de 2026. Este documento describe el comportamiento implementado en el código del repositorio; no es una arquitectura futura ni una certificación en todos los dispositivos. Para amenazas y controles de seguridad, ver [SECURITY_MODEL.md](SECURITY_MODEL.md); para localizar archivos, [CODE_MAP.md](CODE_MAP.md); para pruebas, [TESTING.md](TESTING.md).

## Resumen

SGI es una aplicación Flutter local-first. La interfaz llama a providers para mantener el estado en memoria; los providers persisten registros mediante una interfaz de almacenamiento; `FileStorageService` y `StorageEngine` serializan y cifran los archivos del contenedor privado. Los servicios de plataforma cubren notificaciones, biometría, permisos y compartición. Algunas búsquedas de catálogos, lugares, imágenes, mapas y festivos consultan directamente servicios externos solo cuando el usuario usa la función. El canal oficial firmado añade avisos, manifiesto de actualización y control remoto sin backend propio.

```text
┌──────────────────────────────────────────────────────────────┐
│ UI Flutter · lib/screen, lib/widgets, lib/config, features   │
│ Formulario, lista, navegación responsive y accesibilidad     │
└───────────────────────────────┬──────────────────────────────┘
                                │ acciones / ChangeNotifier
┌───────────────────────────────▼──────────────────────────────┐
│ Providers · lib/providers                                    │
│ Estado en memoria, filtros, derivados y coordinación local   │
└───────────────────────────────┬──────────────────────────────┘
                                │ IStorageService
┌───────────────────────────────▼──────────────────────────────┐
│ FileStorageService · StorageEngine · BackupManager           │
│ Documentos JSON, índice de metadatos, adjuntos y recuperación│
└───────────────────────────────┬──────────────────────────────┘
                                │ AES-256-GCM antes de escribir
┌───────────────────────────────▼──────────────────────────────┐
│ Sandbox privada · directorio brain/                          │
│ documents/ attachments/ metadata/ backups/ trash/ temp/      │
└──────────────────────────────────────────────────────────────┘

Servicios del sistema: almacenamiento seguro de claves · notificaciones
locales · calendario local · biometría · selector/compartición de archivos

Servicios externos opcionales: canal firmado de GitHub (repositorio original),
TVmaze · IMDb · TMDB · Open Library · Google Books · CheapShark · RAWG ·
Nominatim · Google Places/Geocoding · mosaicos OpenStreetMap ·
Wikipedia/Commons · Google Custom Search · Nager.Date. El proveedor de cada
módulo se elige en Ajustes > Fuentes de datos.
```

No hay cuenta de usuario, backend propio, sincronización entre dispositivos, analítica de primera parte ni índice persistente de texto completo. La búsqueda global se construye en memoria a partir de los datos cargados por los providers; solo las **búsquedas recientes** (máximo 10) se persisten cifradas en ajustes. Los servicios externos y los datos que reciben se detallan en [`PRIVACY_DATA_INVENTORY.md`](PRIVACY_DATA_INVENTORY.md).

## Capas y responsabilidades

### Presentación y navegación

- `lib/screen/` contiene pantallas por dominio; `lib/widgets/` reúne componentes reutilizables; `lib/config/routes.dart` y `lib/config/navigation_tabs.dart` definen rutas y destinos.
- Hay 15 destinos principales: Panel, Calendario, Tareas, Proyectos, Metas, Notas, Diario, Finanzas, Viajes, Aparcamiento, Media, Juegos, Libros, Medicamentos y Gimnasio. El Inbox de novedades, la búsqueda, la ayuda, la papelera, la pantalla de permisos y Ajustes se abren desde las superficies de la app; las estadísticas por módulo se abren desde cada módulo.
- En ancho superior a 900 px se usa navegación lateral; en pantallas estrechas se ofrece barra inferior. La barra inferior se puede reordenar, ocultar y configurar con entre 3 y 5 destinos. Las pantallas de módulos se crean al visitarlas por primera vez y se conservan en caché durante la sesión para mantener scroll y filtros.
- La búsqueda global se abre desde el icono de búsqueda. No hay una paleta de comandos ni una vista «Hoy» separada: el Panel incluye el resumen y la agenda del día.
- `lib/l10n/app_en.arb` y `app_es.arb` son las fuentes de localización EN/ES; `app_localizations*.dart` son archivos generados/mantenidos en sincronía con esas ARB.
- La pantalla `PermissionsScreen` (`/settings/permissions`) explica y solicita notificaciones, alarmas exactas (Android) y ubicación; se llega desde Ajustes, la ayuda y el banner fijo de permisos pendientes que aparece en Inicio y Diario. El onboarding tiene su propia página de permisos.

### Módulos por feature

Finanzas es el módulo con separación explícita por capas dentro de `lib/features/finance/` (`domain/` puro, `data/` y `presentation/`). Su presentación completa (pantalla de entrada, shell, vistas, patrimonio, recurrentes, presupuestos y diálogos) vive dentro del módulo; los modelos y el provider siguen en `lib/models/` y `lib/providers/` como fachada compatible. El resto de módulos conserva el esquema por capas (`lib/screen/<modulo>`, `lib/providers`, `lib/models`, `lib/services`, `lib/utils`, `lib/widgets`) para no duplicar estado ni romper rutas existentes. El detalle funcional y de pruebas de Finanzas está en [`FINANCE_MODULE.md`](FINANCE_MODULE.md).

### Reglas de dependencia

Las reglas que hacen escalable la estructura están automatizadas en `scripts/checks/check_architecture.py` y se ejecutan en `scripts/checks/run_all.sh`:

- `lib/features/<x>/domain/` es Dart puro: no importa Flutter, provider ni capas superiores; solo su propio dominio y `lib/models/`.
- `lib/features/<x>/data/` no importa presentación, providers, screens ni widgets. La localización de semillas (por ejemplo `FinanceCategoryDefaults`) vive en `data/`, no en `presentation/`.
- `lib/features/<x>/presentation/` no importa la carpeta legacy `lib/screen/<x>/` y cada feature es independiente de los demás.
- `lib/providers/` no importa screens, widgets ni presentación de features. Los helpers de UI sobre estado (por ejemplo colores/iconos de categorías) son extensiones en `presentation/`, no métodos del provider.
- `lib/utils/` no importa providers; los puentes a ajustes usan contratos estrechos (`GlobalSettingsSource`, `HapticSettingsSource`) que `SettingsProvider` implementa. `lib/core/` no importa providers, screens, widgets ni features.
- `lib/services/` no importa screens, widgets ni presentación; puede coordinar providers en los servicios de aplicación (plantillas de proyecto, canal oficial, políticas firmadas y control remoto).
- `lib/models/` puede usar tipos de valor de Flutter (`Color`, `IconData`) pero no importa providers, screens, widgets, services ni features.

### Estado y reglas de aplicación

- Los providers `ChangeNotifier` bajo `lib/providers/` son la fuente de estado activa: tareas, proyectos, notas, metas, finanzas, viajes, calendario, diario, libros, media, juegos, medicamentos, gimnasio, etiquetas, papelera, ajustes, festivos y planificación diaria.
- Las pantallas leen estado y llaman métodos de providers; los providers actualizan memoria y notifican a Flutter. Las escrituras se programan después y, según el provider, pueden agruparse con un debounce. No todas las operaciones son transacciones; las que sí lo son (por ejemplo plantillas de proyecto y el despliegue del panel) usan checkpoints recuperables.
- Los modelos bajo `lib/models/` son los objetos de dominio serializados. `DocumentEnvelope` añade ID, tipo y marcas temporales al JSON de cada documento.
- `IStorageService` separa providers de la implementación de archivos y facilita los doubles/mocks de los tests. El volcado coordinado de todos los providers (`flushAllProviders`) vive en `lib/providers/provider_flush.dart`.

### Persistencia cifrada

`lib/services/storage/storage_config.dart` define `brain/` y sus subdirectorios. El directorio se crea bajo el contenedor privado de datos de la plataforma (Application Support en escritorio, tras migrar una vez el antiguo `~/brain`); el sistema de archivos ve nombres y tamaños aproximados, pero el contenido persistido se cifra.

- `documents/<id>.json`: un documento serializado por registro.
- `attachments/<uuid>.<ext>`: bytes de adjuntos que la app copia a su almacenamiento cifrado.
- `metadata/settings.json`: preferencias serializadas como JSON y cifradas por el mismo motor; incluye perfil, preferencias de UI, claves de proveedores opcionales, cachés firmadas, seriales anti-replay, las últimas 10 búsquedas, `last_portable_backup_at_ms` y el interruptor `portable_backup_reminder_enabled`.
- `metadata/daily_plans/<yyyy-MM-dd>.json`: un archivo cifrado por día de planificación, para que el plan diario no reescriba un documento que crece sin límite. Los cuatro documentos monolíticos anteriores se siguen leyendo y se migran al abrir cada día.
- `metadata/index.json`: índice global cifrado con tipo, ID, título, etiquetas/resumen disponibles y fechas; sirve para localizar documentos, no guarda un corpus de texto completo.
- `trash/`: documentos eliminados recuperables con retención de 30 días (los adjuntos referenciados por vivos se conservan); `backups/`: copias internas cifradas `backup_<timestamp>.zip`; `temp/`: temporales de escritura, journals de restauración, transacciones de proyecto y staging. El barrido de arranque de `cleanupAbandonedTemporaryExports` reconoce los prefijos `sgi_backup_staging_`, `sgi_export_staging_` y los archivos `sgi_export_*/sgi_backup_*/sgi_internal_backup_*/sgi_restore_archive_*` con extensiones gestionadas.

`StorageEngine` en `lib/services/storage/engine/storage_engine.dart` usa `SecureDataCipher` y una clave aleatoria de 256 bits protegida por el almacén seguro del sistema operativo (`flutter_secure_storage`). El formato actual es `SGIENC03`, con AES-256-GCM por bloques de 64 KiB, prefijo aleatorio de 96 bits por escritura y AAD ligado a la ruta relativa canónica del archivo. Los datos legacy `SGIENC01` y `SGIENC02` se autentican y migran a v3 durante el arranque sin escribir plaintext temporal a disco; el marcador de formato (`storage_format_v2`) se reescribe como v3 al terminar. En iOS, la clave usa Keychain `unlocked_this_device` y `synchronizable: false`: no se migra automáticamente al restaurar el Keychain en otro dispositivo. Ver [`SGIENC03_DESIGN.md`](SGIENC03_DESIGN.md).

Las escrituras pasan por un temporal cifrado y una sustitución recuperable. Se validan las rutas relativas, IDs y destinos; las lecturas/escrituras del motor rechazan symlinks y traversal. Las migraciones conservan el original hasta completar el reemplazo. Si hay ciphertext sin una clave válida o ajustes corruptos, el arranque falla cerrado y ofrece el flujo de recuperación cuando corresponde; no crea silenciosamente una clave que oculte los datos anteriores.

Los adjuntos seleccionados para notas, diario y aparcamiento se copian a `attachments/` y se descifran bajo demanda para mostrarlos. Las imágenes de portada remotas de viajes, libros o media son URLs de terceros y su caché de imágenes no forma parte del almacén cifrado de adjuntos de SGI.

### Índice y búsqueda

Hay dos mecanismos distintos que no deben confundirse:

1. `GlobalIndex` persiste metadatos cifrados de documentos para cargar IDs por tipo. Al iniciar, compara las entradas con los archivos: elimina huérfanas y reconstruye las que faltan desde los documentos.
2. `SearchProvider` construye en memoria campos de búsqueda, fragmentos, relaciones y resultados a partir de las colecciones disponibles en los providers. No persiste el texto completo del corpus ni un índice invertido; las consultas recientes sí se guardan cifradas en `SettingsProvider` (`recent_searches`, máximo 10, sin duplicados, orden más reciente primero) y se sincronizan al abrir la pantalla de búsqueda. Se pueden eliminar individualmente, limpiar y se limpian al borrar datos.

La búsqueda cubre tareas, proyectos, notas, metas, diario, eventos, libros, media, viajes, aparcamiento, medicamentos, gimnasio y finanzas. Ofrece consultas libres y operadores/localizaciones documentados en [`FUNCTIONAL_GUIDE.md`](FUNCTIONAL_GUIDE.md). No usa IA ni un servicio de búsqueda remoto.

### Copias, exportación y papelera

`BackupManager` administra:

- Copias internas cifradas con la clave local, como máximo una al día, reteniendo hasta siete, con un presupuesto total de 256 MiB y conservando siempre la más reciente. Se intentan tras el flush de los providers en el arranque (tras cargar las colecciones), al pasar la app a segundo plano y en el cambio de día; `BackupManager` omite la escritura si ya existe la copia de hoy y registra el fallo sin bloquear el uso. Sirven para recuperación de la misma instalación; el selector de recuperación permite elegir una copia disponible por fecha tanto en DataScreen como durante recuperación de inicio, si la clave local está disponible.
- Copias portátiles exportables: mantienen cifrados los archivos y envuelven la clave con una frase de paso mediante PBKDF2-HMAC-SHA256 (600.000 iteraciones) y AES-GCM. Crear una copia portátil exige al menos 12 caracteres; no hay recuperación de una frase perdida. La versión v3 autentica un inventario completo de rutas/tamaños/hashes, liga cada ciphertext a su ruta y añade un MAC al manifiesto. Se siguen aceptando backups v1 y v2 por compatibilidad; al restaurarlos, los archivos vuelven a guardarse en el formato actual.
- Restauración con validación de rutas, inventario autenticado y límites ZIP; se recargan providers tras reemplazar los datos. Para migrar a otro dispositivo se necesita una copia portátil y su frase de paso; no se migra automáticamente la clave iOS.

`DataScreen` informa tamaño total y desglose de documentos, adjuntos, metadatos, backups, papelera y temporales, y muestra la fecha del último backup interno y de la última copia portable exportada (avisa si no existe o supera 30 días). Permite exportar/restaurar copias internas o portátiles y borrar datos; no hay restauración selectiva por módulo. `ReadableExportService` crea, bajo confirmación explícita, un ZIP JSON sin cifrar con los documentos activos y los planes diarios (sin adjuntos, ajustes/claves, papelera ni backups) y un manifiesto con recuentos; se comparte como archivo temporal y se elimina best-effort. Las exportaciones legibles de diario/finanzas son flujos separados.

Los límites actuales del ZIP portable son 128 MiB comprimido, 128 MiB expandido, 65 MiB por entrada y 10.000 entradas. Los adjuntos nuevos se limitan a 96 MiB en total y el alta se rechaza si el almacén completo superaría 104 MiB, por debajo del presupuesto del backup de 128 MiB.

### Servicios del sistema, red y canal oficial

- `NotificationService` programa notificaciones locales con una cola serializada (`_rescheduleQueue`) y presupuesto de slots para iOS: recordatorios de tareas y recurrencias, eventos con canales de sonido/vibración/silencio, resumen diario (30 días Android / 14 iOS) y recordatorio de copia portable (un aviso a 30 días naturales, 09:00 local, 30 días desde `last_portable_backup_at_ms`; no se repite si ya venció). Aplica horas de silencio desplazando avisos al final de la ventana cuando procede y usa alarmas exactas o inexactas en Android. La solicitud de permiso se ofrece en la página de permisos del onboarding, en **Ajustes > Permisos** y al activar recordatorios; `PermissionStatusBanner` avisa de permisos pendientes en Inicio y Diario. `SettingsProvider.setPortableBackupReminderEnabled` y la reprogramación general (`app_bootstrap`, `LoadingScreen`, restauración y exportación portable) mantienen el aviso sincronizado. Ver [PRIVACY_DATA_INVENTORY.md](PRIVACY_DATA_INVENTORY.md) y [SECURITY_MODEL.md](SECURITY_MODEL.md).
- `LockService` coordina el bloqueo opcional de interfaz por PIN/biometría. El PIN no cifra los documentos ni se usa para derivar la clave de datos.
- `HolidayService`, `PlacesApiService`, `MediaSearchService` y `OpenLibraryService` implementan consultas directas opcionales a terceros. No hay un servidor proxy de SGI.
- Las exportaciones/comparticiones escriben temporales plaintext bajo el directorio temporal del sistema y limpian best-effort; el receptor puede retener una copia.

#### Canal firmado, control remoto y actualizaciones

La app consume el canal oficial por defecto en el repositorio original público `Sergiio12/SGI`:

```text
https://raw.githubusercontent.com/Sergiio12/SGI/HEAD/channel/notifications.json
https://raw.githubusercontent.com/Sergiio12/SGI/HEAD/channel/announcement.json
https://raw.githubusercontent.com/Sergiio12/SGI/HEAD/channel/update-manifest.json
https://raw.githubusercontent.com/Sergiio12/SGI/HEAD/channel/app-config.json
```

- `OfficialChannel` (`lib/services/official_channel.dart`) valida la URL base HTTPS (sin credenciales, query, fragmento ni `..`) y construye las URLs de archivo. El valor por defecto es `OfficialChannel.defaultRepositoryBaseUrl`; puede sobrescribirse en Ajustes o con `SGI_CHANNEL_BASE_URL`. Un valor explícitamente vacío conserva el flujo Gist heredado solo por compatibilidad.
- `SignedFeedVerifier` verifica `SignedEnvelope`: acepta schema 2 (clave pública Ed25519 de `lib/config/official_feed_keys.dart`, firma sobre la cadena canónica `sgi-envelope-v2` con schema, keyId, issuedAt, serial y payload) y schema 1 heredado (firma solo sobre el `payload` exacto; su serial no se considera autenticado y se ignora), más `issuedAt`, serial positivo y monotonicidad/anti-replay en schema 2. Sin claves configuradas falla cerrado; la migración sin firma solo existe en builds debug con `SGI_ALLOW_UNSIGNED_OFFICIAL_FEEDS=true`.
- `OfficialNotificationService` lee avisos, los cachea cifrados y se comprueba al arrancar, al reanudar o abrir la bandeja (mínimo 30 min; deslizar fuerza). Un fallo de red/validación conserva la última copia válida sin borrarla. Solo genera notificación local para avisos nuevos posteriores a la primera descarga.
- `AppUpdateService` lee `announcement.json` firmado (con la misma caché y serial); la página de novedades de la app usa el feed firmado para anuncios de cambio.
- `UpdatePolicyService` lee `update-manifest.json` cada 6 h o al reanudar. Verifica firma, serial, versiones, build, `minSupportedBuild <= latestBuild`, `packageName == es.sgi.system`, `signerSha256` fijado al certificado oficial de SGI, `revokedVersionCodes`, SHA-256, URL HTTPS y nombre de asset seguro. `UpdatePolicyService.decide` devuelve `upToDate`, `optional`, `recommended` o `mandatory`; `UpdatePolicyGate` (`lib/widgets/update_policy_gate.dart`) muestra un aviso descartable durante 24 h desde la primera detección pendiente y después bloquea, o bloquea de inmediato si la política es `mandatory`, si el build está revocado o por debajo del mínimo, o si venció `mandatoryFrom`. El manifiesto describe una APK Android, así que el gate solo se ejecuta en Android; iOS y escritorio no muestran ni aplican este manifiesto.
- La comprobación de commits `#MAJOR`/`#MINOR` (`RepositoryUpdateService`) usa la API pública de GitHub para comparar el commit instalado con la rama por defecto. Un commit etiquetado solo se convierte en bloqueo si el manifiesto firmado ya anuncia una actualización disponible; así un push no deja usuarios atrapados antes de publicar la release. El proceso de publicación exige política `mandatory` cuando hay un commit pendiente.
- `AppControlService` lee `app-config.json` en cada arranque en frío (forzado por `AppControlGate`), cada 10 min al reanudar; verifica firma, serial, esquema y lista de módulos permitidos (`dashboard` no se puede desactivar). Las lecturas del canal son automáticas, de solo lectura de archivos públicos y sin contenido del usuario; ver [PRIVACY_DATA_INVENTORY.md](PRIVACY_DATA_INVENTORY.md). `AppControlGate` bloquea toda la app si `maintenance` es verdadero; los módulos desactivados muestran la pantalla de módulo desactivado al abrirse. Ante red/validación fallida conserva la última copia válida o permite todo si no existe, pero la copia caduca a las **72 h** sin un refresco correcto (un fallo no renueva el plazo; se conserva el serial para anti-replay); al cambiar de canal se limpian cachés y seriales.
- Las APK directas descargan la actualización del manifiesto firmado, verifican tamaño y SHA-256 en Dart, repiten la verificación nativa de tamaño, SHA-256, paquete, `versionCode` y certificado y, en Android 8+, piden autorizar apps desconocidas antes de abrir el instalador. La app nunca instala silenciosamente ni borra datos locales por una actualización.
- La publicación y el formato completo se documentan en [`OFFICIAL_NOTIFICATIONS.md`](OFFICIAL_NOTIFICATIONS.md), [`AUTHENTICITY.md`](AUTHENTICITY.md) y [`VERSIONADO.md`](VERSIONADO.md).

### Flujos de datos y escrituras

```text
Acción UI
  → ChangeNotifier.update...
  → debounce/guardado (según provider)
  → FinanceRepository / IStorageService.save*
  → FileStorageService (índice + documentos)
  → StorageEngine (AES-256-GCM + escritura atómica cifrada)
  → disco local; ante fallo se revierte estado o se conserva dirty para reintento
```

- **Arranque:** `StorageEngine` abre/crea el almacén y ejecuta migraciones autenticadas; `GlobalIndex` se reconcilia con los documentos; `SettingsProvider` carga ajustes cifrados; cada provider carga bajo demanda o en `LoadingScreen` según el módulo. Un fallo de carga no se convierte silenciosamente en lista vacía: los providers conservan `loadFailed` para mostrar error/reintento y bloquear escrituras que pisarían el almacén.
- **Guardado:** las listas se guardan completas por colección; los documentos usan `DocumentEnvelope` (ID, tipo, marcas temporales) y `StorageEngine` omite reescrituras si el payload no cambió. Los providers con debounce exponen `flush()`; `flushAllProviders` coordina todos antes de copias, restauración o cierre. Las operaciones críticas (plantilla de proyecto, migración de categorías, importación de Finanzas) hacen rollback o escritura atómica con recuperación.
- **Restauración:** `BackupManager` valida el ZIP (rutas, inventario autenticado, límites), prepara el almacén en staging y sustituye directorios con journal recuperable. En recuperación de clave escribe primero la intención de commit con huella de la clave de destino, instala la clave y solo entonces completa el intercambio; si el proceso muere antes de instalar la clave, el arranque descarta el staging y conserva el almacén antiguo. Tras restaurar se recargan ajustes, índice, providers, notificaciones y cachés; si el bloqueo está activo se vuelve a bloquear.
- **Exportación legible:** `ReadableExportService` filtra IDs seguros, descifra documentos y planes diarios, escribe staging temporal, crea ZIP en un `Isolate` con `manifest.json` y elimina staging en `finally`. Los nombres `sgi_export_staging_readable_*` y `sgi_export_readable_*.zip` encajan en `cleanupAbandonedTemporaryExports`, que se ejecuta al arrancar. No incluye adjuntos, ajustes/claves, papelera ni copias.
- **Importación de Finanzas:** `FinanceImportParser` decodifica CSV (UTF-8/Latin-1, coma/punto y coma/tab, comillas RFC 4180) o XLSX (primera hoja) sin red; valida cabeceras ES/EN, fechas, tipos e importes con límites de 8 MiB comprimidos, 64 MiB expandidos reales (cada entrada se infla en un sink acotado y debe coincidir con el tamaño declarado), 4.096 entradas y 5.000 filas, y rechaza cabeceras ZIP falsificadas, symlinks, importes malformados o con signo incompatible. La UI muestra una confirmación con válidos/omitidos; `FinanceProvider.importTransactions` resuelve/crea categorías y guarda transacciones y categorías juntas con rollback si falla.
- **Recordatorio de copia portable:** al compartir con éxito una copia portable se guarda `last_portable_backup_at_ms` cifrado y se reprograma una notificación local a 30 días naturales (09:00 en la zona configurada, desplazada fuera de horas de silencio si procede). La fecha también alimenta el aviso de Gestión de datos.

### Copias y exportaciones: ciclo de vida

```text
DataScreen / LoadingScreen / App lifecycle
  → flushAllProviders()
  → BackupManager.createDailyInternalBackup()
      → staging + copia cifrada + manifiesto/integridad
      → importFile a brain/backups/backup_<timestamp>.zip
      → retención (7, 256 MiB, conserva la más reciente)
  → SharePlus / selector del sistema para copia portable
```

Para la copia portable se pide frase de paso (≥12 caracteres), se crea un ZIP con archivos cifrados y manifiesto autenticado (v3 con inventario y MAC; v1/v2 compatibles) y se comparte mediante el sistema; `scheduleTemporaryPlaintextDeletion` limpia el temporal tras una ventana de gracia. La exportación legible usa confirmación explícita, manifiesto con recuentos/omisiones y límite de 128 MiB; el borrado de temporales es best-effort tanto al terminar como en el arranque siguiente para restos abandonados.

## Inicio y recuperación

1. `lib/main.dart` instala el gestor global de errores, inicializa logs efímeros, limpia temporales SGI abandonados e inicializa notificaciones sin pedir permiso al arrancar.
2. Se consulta `onboarding_completed_v2` en `SettingsStorage`. El onboarding se presenta una vez hasta completarse (cuatro páginas: idioma, región, permisos y apariencia); las preferencias se guardan localmente.
3. `AppBootstrap.build()` inicializa `FileStorageService` y el cifrado/migración, recupera transacciones de proyecto interrumpidas, carga/rehace el índice, carga ajustes y configura providers. `LoadingScreen` carga las colecciones secundarias, espera el flush de providers e intenta la copia interna diaria antes de reprogramar notificaciones; `SecondBrainApp` repite el intento tras el flush al pasar a segundo plano y en el cambio de día.
4. `SecondBrainApp` construye `LockGate`, `AppControlGate`, `UpdatePolicyGate` y el árbol de rutas/tema. No hay `restorationScopeId` ni API de restauración de estado de Flutter: el estado se reconstruye desde el store cifrado al arrancar (los documentos y ajustes persistidos son la fuente de verdad) y la pestaña activa se restaura desde una caché de sesión en memoria.
5. Si falla el inicio por clave ausente o datos dañados, el armazón conserva reintento y ofrece restaurar una copia interna si la clave sigue disponible, o elegir una copia portable para recuperar la clave; no se convierte el fallo en colecciones vacías.
6. Las comprobaciones remotas se lanzan después del primer frame y se repiten al reanudar; respetan sus intervalos (avisos 30 min, anuncios 1 h, manifiesto 6 h, control 10 min) y nunca bloquean el arranque con una pantalla rota si la red falla.

## Errores y diagnósticos

`GlobalExceptionManager` registra informes acotados en memoria. El usuario ve un fallback localizado que sustituye el subárbol de widget roto o un aviso global descartable, con una referencia; no se muestra el texto de excepción/stack técnico en la interfaz. Las herramientas para provocar errores/ensayar mensajes se limitan a builds `kDebugMode`, y el log legible en disco (`FileLogSink`) solo se activa en debug o con la define `SGI_INTERNAL_DIAGNOSTICS=true` — nunca en un build distribuido. No se envían diagnósticos a un backend. Los logs nuevos son efímeros; se eliminan logs legacy persistentes al iniciar.

Esto no sustituye pruebas de accesibilidad, fallos de almacenamiento ni pruebas de recuperación en dispositivos reales. La estrategia de pruebas y sus límites están en [TESTING.md](TESTING.md); los riesgos y controles de seguridad en [SECURITY_MODEL.md](SECURITY_MODEL.md).

## Límites de soporte y trabajo pendiente

- **Implementado en código:** almacenamiento de archivos cifrados, PIN de interfaz, recuperación portátil, providers locales, búsqueda en memoria con recientes persistidas, navegación responsive, notificaciones locales, canal firmado de avisos/actualizaciones/control y uso opcional de APIs externas.
- **No implementado:** cuenta, sincronización en nube/entre dispositivos, backend de SGI, web clipper, asistente de IA, mapas offline, widgets nativos de pantalla de inicio y plantillas de proyecto personalizadas (solo existen las integradas). La pantalla «Widgets» de Ajustes es una vista previa informativa, no una extensión nativa instalada. No hay suite `integration_test` ejecutada en dispositivo ni emulador en CI.
- **Requiere validación:** builds y permisos nativos; migración/restauración en Android/iOS/escritorio; comportamiento de backups del sistema; rendimiento con datasets reales; peticiones exactas de red y caché de imágenes; la página de permisos del onboarding y el banner de permisos en dispositivos reales; la aplicación de mantenimiento/módulos desactivados y la política de actualización en builds firmados; la entrega real de las notificaciones locales (incluido el recordatorio de copia portable).
- Web no es un objetivo soportado mientras el almacenamiento siga basado en `dart:io` y almacenamiento seguro de claves de plataforma.

## Referencias en el código

- Arranque: `lib/main.dart`, `lib/app_bootstrap.dart`, `lib/app.dart`.
- Navegación: `lib/screen/home_screen.dart`, `lib/config/routes.dart`, `lib/config/navigation_tabs.dart`.
- Cifrado y archivos: `lib/services/security/`, `lib/services/storage/engine/`, `lib/services/storage/file_storage_service.dart`.
- Ajustes: `lib/services/storage/settings_storage.dart`, `lib/providers/settings_provider.dart`.
- Búsqueda: `lib/providers/search_provider.dart`, `lib/services/storage/index/global_index.dart`.
- Canal firmado: `lib/services/official_channel.dart`, `lib/services/signed_feed.dart`, `lib/services/official_notification_service.dart`, `lib/services/app_update_service.dart`, `lib/services/update_policy_service.dart`, `lib/services/app_control_service.dart`.
- Permisos: `lib/services/app_permissions.dart`, `lib/screen/settings/permissions_screen.dart`, `lib/widgets/permission_status_banner.dart`.
- Errores: `lib/core/global_exception_manager.dart`, `lib/core/error_boundary.dart`, `lib/core/safe_error_fallback.dart`.
- Proveedores y permisos: [`PRIVACY_DATA_INVENTORY.md`](PRIVACY_DATA_INVENTORY.md), [`RELEASE_CHECKLIST.md`](RELEASE_CHECKLIST.md).
- Finanzas, exportación legible y notificaciones: `lib/features/finance/data/finance_import_parser.dart`, `lib/features/finance/presentation/shared/finance_import_dialog.dart`, `lib/services/readable_export_service.dart`, `lib/services/notification_service.dart`, `lib/utils/temporary_file_cleanup.dart`.
- Documentación relacionada: [SECURITY_MODEL.md](SECURITY_MODEL.md), [CODE_MAP.md](CODE_MAP.md), [TESTING.md](TESTING.md), [TROUBLESHOOTING.md](TROUBLESHOOTING.md).
- Autoría y licencia: `lib/core/provenance.dart` (fingerprint público), `LICENSE` (`PolyForm-Noncommercial-1.0.0`), `NOTICE`, `AUTHORS`. Ver [`PROVENANCE.md`](PROVENANCE.md) y [`LICENSING.md`](LICENSING.md).
- Comprobaciones estáticas: `scripts/checks/run_all.sh` y [`scripts/checks/README.md`](../scripts/checks/README.md).