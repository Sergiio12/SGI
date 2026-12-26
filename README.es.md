<p align="center">
  <img src="docs/images/banner.png" alt="SGI · Sistema de Gestión Integral — tu segundo cerebro digital, cifrado y offline-first" width="100%">
</p>

<h1 align="center">SGI · Sistema de Gestión Integral</h1>

<p align="center">
  <strong>Tus datos personales siguen siendo tuyos.</strong><br>
  Un segundo cerebro cifrado y offline-first para tareas, proyectos, notas, diario, finanzas, salud, aprendizaje y vida diaria — local por diseño, sin cuenta, sin nube y sin rastreo.
</p>

<p align="center">
  <img src="https://img.shields.io/badge/Flutter-3.50.1-02569B?logo=flutter&logoColor=white" alt="Flutter 3.50.1">
  <img src="https://img.shields.io/badge/Dart-3.13%2B-0175C2?logo=dart&logoColor=white" alt="Dart 3.13+">
  <img src="https://img.shields.io/badge/versi%C3%B3n-8.0.3-2563EB" alt="Versión 8.0.3">
  <img src="https://img.shields.io/badge/licencia-PolyForm%20Noncommercial%201.0.0-orange" alt="Licencia: PolyForm Noncommercial 1.0.0 (source-available)">
  <img src="https://img.shields.io/badge/plataformas-Android%20%7C%20iOS%20%7C%20macOS%20%7C%20Windows%20%7C%20Linux-lightgrey" alt="Plataformas compatibles">
  <a href="https://github.com/Sergiio12/SGI/actions/workflows/ci.yml"><img src="https://github.com/Sergiio12/SGI/actions/workflows/ci.yml/badge.svg?branch=main" alt="Estado de CI"></a>
  <img src="https://img.shields.io/badge/tests-1%2C676%20en%20verde-brightgreen" alt="1.676 tests automatizados">
  <img src="https://img.shields.io/badge/seguridad-AES--256--GCM%20%C2%B7%20Ed25519%20%C2%B7%20fail--closed-blue" alt="AES-256-GCM, firmas Ed25519 y almacén fail-closed">
  <a href="https://github.com/Sergiio12/SGI/releases/latest"><img src="https://img.shields.io/badge/%E2%AC%87%20Descargar-APK-2ea043?logo=android&logoColor=white" alt="Descargar APK desde GitHub Releases"></a>
</p>

<p align="center">
  <a href="README.md">English</a> · <strong>Español</strong>
</p>

<p align="center">
  <a href="#-qué-es-sgi"><strong>¿Qué es SGI?</strong></a> ·
  <a href="#-descargar-apk"><strong>Descargar APK</strong></a> ·
  <a href="#-capturas-de-pantalla"><strong>Capturas</strong></a> ·
  <a href="#-funciones"><strong>Funciones</strong></a> ·
  <a href="#-privacidad-y-seguridad"><strong>Privacidad y seguridad</strong></a> ·
  <a href="#-arquitectura-en-un-vistazo"><strong>Arquitectura</strong></a> ·
  <a href="#-inicio-rápido"><strong>Inicio rápido</strong></a> ·
  <a href="#-documentación"><strong>Docs</strong></a> ·
  <a href="#-estado-del-proyecto-y-hoja-de-ruta"><strong>Estado</strong></a>
</p>

> [!IMPORTANT]
> **SGI es source-available, no open source OSI.** El código y la documentación se publican bajo [PolyForm Noncommercial 1.0.0](LICENSE): puedes usarlos, estudiarlos, modificarlos y redistribuirlos con fines no comerciales conservando los avisos exigidos; el uso comercial requiere autorización escrita. Lee [Licencias](docs/LICENSING.md) antes de reutilizar cualquier parte del proyecto.

> [!NOTE]
> **Proyecto independiente.** SGI **no está afiliado a Silicon Graphics International (HPE)** ni a ninguna otra empresa, organización o aplicación que use el mismo acrónimo. «SGI» y «Sistema de Gestión Integral» se utilizan como nombres propios del proyecto; la licencia no concede derechos de marca.

> [!WARNING]
> **Software en fase beta — úsalo bajo tu responsabilidad.** SGI se encuentra todavía en **fase beta**. El desarrollador no se hace responsable de la pérdida de información ni de un uso indebido de la aplicación. Mantén tus propias copias de seguridad. Consulta el [Aviso legal](docs/LEGAL_NOTICE.md) ([English](docs/LEGAL_NOTICE_EN.md)) y los [Términos de uso del binario oficial](docs/EULA_BINARIOS.md) ([English](docs/EULA_BINARIOS_EN.md)) para conocer las condiciones completas.

## ✨ ¿Qué es SGI?

**SGI (Sistema de Gestión Integral)** es una aplicación Flutter construida alrededor de una idea: **tus datos personales deben seguir siendo tuyos — en tu dispositivo, cifrados en reposo y utilizables sin conexión a internet**.

En lugar de combinar una docena de apps en la nube que recopilan y sincronizan tu vida, SGI reúne **quince módulos** en un único segundo cerebro local-first con interfaz bilingüe (español / inglés), un sistema de diseño coherente, recordatorios opcionales del sistema operativo, copias cifradas y un canal de actualización firmado.

| SGI es | SGI no es |
|---|---|
| Un organizador personal y base de conocimiento local-first y cifrado | Un servicio en la nube, red social o plataforma de sincronización |
| Source-available bajo una licencia no comercial | Open source aprobado por OSI |
| Multiplataforma: Android, iOS, macOS, Windows y Linux | Un producto de telemetría, publicidad o recopilación de datos |
| Un proyecto individual e independiente | Un producto afiliado a Silicon Graphics International ni a otra «SGI» |

**En resumen**

- **Versión actual:** la declaración actual es `8.0.3+1798138926` en `pubspec.yaml`. Consulta [Versionado y releases](docs/VERSIONADO.md) y [CHANGELOG.md](CHANGELOG.md).
- **Objetivos principales:** Android e iOS, con runners de escritorio para macOS, Windows y Linux. Existe un shell web en el repositorio, pero Web **no es un objetivo soportado** mientras el almacenamiento dependa de `dart:io` y del almacén seguro de la plataforma.
- **Almacenamiento:** un documento JSON cifrado por registro, adjuntos cifrados, índice, ajustes y planes diarios bajo el directorio privado `brain/` de la app. Todos los archivos persistidos usan **AES-256-GCM** (`SGIENC03`) con una clave aleatoria de 256 bits guardada en el almacén seguro de la plataforma.
- **Sin cuentas, sin nube y sin telemetría:** sin registro, sin backend propio, sin analítica, sin reporte de fallos, sin SDK de publicidad, sin rastreo y sin sincronización entre dispositivos. Tampoco se incluye **reproductor de vídeo**.
- **Idiomas:** español e inglés para la interfaz, onboarding, ayuda, tour con capturas y textos legales.
- **Calidad:** 1.676 tests automatizados, 0 errores/avisos del analizador (367 avisos informativos de deprecación de `package:flutter/material.dart`), auditoría de dependencias con OSV sobre 198 paquetes bloqueados (Pub + npm) y una suite de comprobaciones estáticas propia en [`scripts/checks/`](scripts/checks/README.md).

## ⬇️ Descargar APK

SGI se distribuye **solo a través de este repositorio**. Las APK firmadas y ofuscadas se publican en las [GitHub Releases](https://github.com/Sergiio12/SGI/releases/latest) de este repositorio. Android es la única plataforma con binarios precompilados; el resto se compila desde el código fuente.

| Dispositivo | Descarga directa | Requisitos |
|---|---|---|
| **Móviles Android actuales (64 bits, recomendado)** | [sgi-android-arm64-v8a.apk](https://github.com/Sergiio12/SGI/releases/latest/download/sgi-android-arm64-v8a.apk) · [SHA-256](https://github.com/Sergiio12/SGI/releases/latest/download/sgi-android-arm64-v8a.apk.sha256) | Android 7.0+ (API 24), arm64-v8a |
| **Dispositivos Android antiguos de 32 bits** | [sgi-android-armeabi-v7a.apk](https://github.com/Sergiio12/SGI/releases/latest/download/sgi-android-armeabi-v7a.apk) · [SHA-256](https://github.com/Sergiio12/SGI/releases/latest/download/sgi-android-armeabi-v7a.apk.sha256) | Android 7.0+ (API 24), armeabi-v7a |
| **Emuladores / dispositivos x86_64** | [sgi-android-x86_64.apk](https://github.com/Sergiio12/SGI/releases/latest/download/sgi-android-x86_64.apk) · [SHA-256](https://github.com/Sergiio12/SGI/releases/latest/download/sgi-android-x86_64.apk.sha256) | Android 7.0+ (API 24), x86_64 |

**Instalación**

1. Descarga la APK que corresponda a tu dispositivo (o abre la [última release](https://github.com/Sergiio12/SGI/releases/latest) para ver todos los recursos, notas, SBOM y `SHA256SUMS`).
2. Opcional pero recomendado — verifica la suma de comprobación antes de instalar:

```bash
sha256sum -c sgi-android-arm64-v8a.apk.sha256
```

3. Abre la APK en Android. Si Android lo pide, autoriza la instalación de apps desconocidas para tu navegador o gestor de archivos. El instalador del sistema siempre pide confirmación; SGI nunca instala nada en silencio.
4. Las actualizaciones se instalan sobre la versión anterior con la misma clave de firma y conservan tus datos cifrados.

**Verificar la firma**

La huella SHA-256 del certificado oficial de firma Android es:

```text
fd0e402e72acae31a1e7683a327107888865aee84b6c1670afd073e67f35deed
```

Comprueba cualquier APK descargada con `apksigner verify --print-certs sgi-android-arm64-v8a.apk`. La app también fija este certificado en su validador de manifiesto firmado de actualización, de modo que un manifiesto que declare otro firmante se rechaza antes de descargar nada. Consulta [Autenticidad](docs/AUTHENTICITY.md) para detalles de firma, procedencia y verificación de actualizaciones.

## 📸 Capturas de pantalla

<p align="center">
  <img src="docs/images/screenshots/dashboard.png" width="170" alt="Panel">
  <img src="docs/images/screenshots/tasks.png" width="170" alt="Tareas">
  <img src="docs/images/screenshots/calendar.png" width="170" alt="Calendario">
  <img src="docs/images/screenshots/finance.png" width="170" alt="Finanzas">
</p>
<p align="center">
  <img src="docs/images/screenshots/projects.png" width="170" alt="Proyectos">
  <img src="docs/images/screenshots/notes.png" width="170" alt="Notas">
  <img src="docs/images/screenshots/trips.png" width="170" alt="Viajes">
  <img src="docs/images/screenshots/medications.png" width="170" alt="Medicamentos">
</p>

<p align="center"><em>Renders reales de la app con datos de demostración — sin registros reales de usuarios. El <strong>tour guiado de Ayuda</strong> incluye los quince módulos y Ajustes dentro de la app.</em></p>

## 🧩 Funciones

### Planificar y organizar

| Módulo | Qué hace |
|---|---|
| **Panel y planificación diaria** | Saludo y perfil, intención y reflexión del día, tareas planificadas, bloques horarios, tarjetas de resumen por módulo, tira semanal del calendario y secciones configurables que se pueden mostrar, ocultar y reordenar. |
| **Tareas y agenda** | Prioridades, estados, vencimientos con hora opcional, recordatorios locales, subtareas, recurrencias, vínculos con proyectos/notas/metas, etiquetas y color de tarjeta. Vistas de lista y agenda (día / semana / mes), acciones por lote, deshacer y captura rápida en lenguaje natural: `Llamar al gestor mañana a las 18:30 #trabajo !alta @lanzamiento`. |
| **Calendario** | Vistas de mes, semana, día y agenda de próximos eventos, con tipos de evento configurables, eventos de todo el día o con horario, recordatorios, creación rápida al pulsar o arrastrar y festivos opcionales mediante Nager.Date para el país y, en España, la comunidad autónoma seleccionados. |
| **Proyectos y metas** | Estado, prioridad, fechas, progreso, hitos y tareas vinculadas; metas medibles mensuales, trimestrales o anuales con ritmo. Tres plantillas de proyecto integradas crean el proyecto y sus tareas iniciales como una transacción recuperable. |

### Capturar, escribir y reflexionar

| Módulo | Qué hace |
|---|---|
| **Inbox y notas** | Avisos oficiales del desarrollador firmados y cacheados para leer sin conexión; notas enriquecidas con libretas, etiquetas, favoritos, adjuntos cifrados, acciones por lote y vínculos con tareas, proyectos y metas. |
| **Diario** | Entradas por fecha con estado de ánimo, valoración, plantillas de escritura, etiquetas y adjuntos; exportación a PDF, Markdown o JSON con aviso de texto plano y limpieza best-effort de temporales. |
| **Búsqueda global** | Busca en tareas, proyectos, metas, notas, diario, eventos, libros, media, viajes, aparcamiento, medicamentos, gimnasio, finanzas y más con operadores `type:`, `tag:`, `status:`, de elementos vinculados y de fecha. El corpus se construye en memoria; hasta 10 búsquedas recientes se guardan cifradas. |
| **Captura rápida** | El botón `+` interpreta tareas de una línea en lenguaje natural (fechas, horas, prioridad, etiquetas y proyecto) y ofrece accesos directos a notas, proyectos, metas, diario, finanzas y viajes. |

### Dinero y vida diaria

| Módulo | Qué hace |
|---|---|
| **Finanzas** | Ingresos y gastos con modelo monetario en céntimos enteros, categorías, presupuestos mensuales con límites por categoría, transacciones recurrentes, activos y patrimonio estimado con histórico de 12 meses. Exporta una selección filtrada o todos los movimientos a XLSX; importa CSV/XLSX localmente con vista previa, filas omitidas, categorías automáticas y rollback atómico si falla el guardado. |
| **Viajes y aparcamiento** | Planifica viajes con destino, fechas, estado, portada y coordenadas; guarda una plaza de aparcamiento con foto cifrada opcional. Los mapas usan teselas de OpenStreetMap cuando los abres. |
| **Libros, TV/Cine y videojuegos** | Bibliotecas personales con estados, valoraciones, etiquetas, notas y portadas. Búsqueda de libros con Open Library (predeterminado) o Google Books; series con TVmaze, películas con sugerencias de IMDb (predeterminado) o TMDB con tu propia clave; juegos con CheapShark (predeterminado) o RAWG con tu propia clave. El alta manual funciona sin conexión. |
| **Medicamentos y gimnasio** | Pautas de medicación con varias horas y días de la semana, marcado diario de tomas, repetición de tomas recientes y pausa sin perder el historial; entrenamientos con ejercicios, series, repeticiones y peso, repetición de sesiones, vistas de progreso y récords personales. Ambos son solo locales. |

### Hazlo tuyo

- **Diseño y accesibilidad:** temas claro, oscuro y sistema, color de acento, color dinámico cuando la plataforma lo admite, radio de esquinas, velocidad de animación, negro puro OLED, reducir transparencias, modo compacto, reducir movimiento, escala tipográfica, vibración, paleta con contraste comprobado, etiquetas de lector de pantalla y objetivos táctiles de 48 px.
- **Navegación:** reordena u oculta destinos, elige la pestaña de inicio o reanuda la última, y configura la barra inferior y la barra lateral redimensionable de escritorio.
- **Regional:** idioma (español / inglés), país/región, primer día de la semana, formato de fecha, reloj de 24 h, divisa, posición del símbolo y decimales.
- **Notificaciones:** recordatorios locales de tareas, eventos y vencimientos, resumen diario, horas de silencio y recordatorio opcional de copia portable 30 días después de una exportación correcta. Android usa alarmas exactas si se concede el acceso y vuelve a inexactas si no; iOS respeta su límite de notificaciones pendientes.
- **Ayuda y Acerca de:** FAQ con buscador, tour de onboarding con capturas reales, ayuda para copiar diagnósticos, borrador de correo de soporte, visor de licencias, navegador de licencias de terceros, huella de procedencia y los textos legales incluidos.

## 🔐 Privacidad y seguridad

### ¿Qué sale de tu dispositivo?

| Cuándo | Datos | A dónde va |
|---|---|---|
| **Automático** — arranque, reanudación, apertura del inbox | GET de solo lectura de archivos públicos (`notifications.json`, `announcement.json`, `update-manifest.json`, `app-config.json`) y metadatos de commits públicos | GitHub o el canal HTTPS que configures. Sin contenido de registros; solo tu dirección IP y metadatos HTTP habituales, con un agente de usuario genérico `SGI`. |
| **Bajo demanda** — solo cuando usas una función | Texto de búsqueda, coordenadas, país/año, título, idioma, páginas/IDs de portada o coordenadas de teselas | El proveedor de terceros que elijas: OpenStreetMap/Nominatim o Google Places/Geocoding, teselas de OpenStreetMap, Nager.Date, TVmaze, IMDb, TMDB, CheapShark, RAWG, Open Library, Google Books, Wikipedia/Wikimedia Commons, Google Custom Search o Google Maps. Las claves de API opcionales permanecen cifradas en el dispositivo. |
| **Acción explícita tuya** — copiar diagnóstico o enviar correo de soporte | El texto que escribes más metadatos públicos del build (versión, build, paquete, plataforma/versión del SO, commit, fingerprint, código `SGI-AUTH-1`) y, en un informe de error, el error y la pila saneados mantenidos en memoria | Solo tú decides copiarlo o enviarlo desde tu propia app de correo. Los diagnósticos copiados redactan rutas locales, credenciales, tokens Bearer, términos de búsqueda, direcciones y coordenadas. |
| **Nunca** | Tus tareas, notas, diario, registros financieros, datos de salud, adjuntos, ajustes o copias | No existe servidor propio. Sin analítica, publicidad, telemetría ni SDK de rastreo; sin reporte de fallos. |

### Cómo se protegen tus datos

- **Cifrado autenticado en reposo:** todos los documentos, adjuntos, índice, ajustes, planes diarios, copias y papelera se cifran con **AES-256-GCM** en bloques de 64 KiB. `SGIENC03` vincula cada ciphertext con su ruta relativa mediante datos asociados y usa un prefijo aleatorio nuevo de 96 bits por escritura; los archivos legacy `SGIENC01`/`SGIENC02` se migran al arrancar sin escribir texto plano a disco.
- **Manejo de claves fail-closed:** la clave aleatoria de 256 bits vive en el almacén seguro de la plataforma (`flutter_secure_storage`; Keychain iOS `unlocked_this_device`, no sincronizable). Si existe ciphertext pero falta o no se puede leer la clave, SGI se niega a inventar una clave nueva o mostrar un almacén vacío y ofrece recuperación desde una copia. El ciphertext dañado se conserva, nunca se reescribe como texto plano.
- **Bloqueo de la app:** PIN opcional (verificador PBKDF2-HMAC-SHA256 con sal en el almacén seguro y bloqueo exponencial persistido) y biometría opcional del sistema operativo para proteger la interfaz. El PIN no deriva la clave de cifrado. La protección de pantalla Android (`FLAG_SECURE`) es opcional y está desactivada por defecto.
- **Copias que tú controlas:** copias internas cifradas para la misma instalación (hasta 7, presupuesto de 256 MiB), copias portables protegidas con frase de paso (PBKDF2-HMAC-SHA256 con 600.000 iteraciones + AES-256-GCM, inventario autenticado v3 y MAC de manifiesto; límites del ZIP portable: 128 MiB comprimido/expandido, 65 MiB por entrada y 10.000 entradas) y exportaciones **legibles** explícitas con aviso de texto plano. El ZIP legible excluye adjuntos, ajustes/claves de API, papelera y copias; no está cifrado por diseño y sus temporales se limpian best-effort.
- **Endurecimiento de importaciones:** la importación CSV/XLSX de Finanzas es local y está limitada a 8 MiB, 5.000 filas y 4.096 entradas ZIP. En XLSX, cada entrada se infla en un sink acotado y su tamaño real debe coincidir con el declarado antes de decodificar la hoja, rechazando cabeceras ZIP falsificadas (zip bombs) y enlaces simbólicos; el total expandido real está acotado a 64 MiB. La importación muestra una vista previa de filas válidas/omitidas y se guarda de forma atómica con rollback.
- **Red:** todas las peticiones de red que inicia la propia app usan **HTTPS** (exigido centralmente en `SgiHttp` y en la caché de imágenes), con timeouts explícitos, cuerpos JSON acotados, previews de error de 64 KiB y cancelación de streams sobredimensionados. Los hosts están documentados y comprobados contra el inventario de privacidad; los enlaces externos que abres tú quedan restringidos a `http`, `https` y `mailto`. Android usa `usesCleartextTraffic="false"` y `allowBackup="false"` con exclusiones explícitas de copia en nube y transferencia entre dispositivos.
- **Actualizaciones verificadas:** el manifiesto firmado de actualización se valida con una clave pública Ed25519 embebida, serial monótono anti-replay y comprobaciones de esquema/URL/versión, y debe declarar el **certificado oficial de firma Android fijado**. Las APK descargadas se verifican en Dart y de nuevo en Kotlin (tamaño, SHA-256, paquete `es.sgi.system`, `versionCode` y único certificado de firma) antes de abrir el instalador del sistema; nada se instala en silencio y nunca se borran datos locales.
- **Canal oficial:** avisos, anuncios, política de actualización y control remoto de mantenimiento/módulos usan sobres firmados Ed25519 con seriales monótonos, copias cifradas reverificadas al cargar y un límite de caducidad de 72 h para el control remoto. Sin clave pública de confianza configurada la app falla cerrada; solo builds de depuración con un define explícito pueden activar feeds de migración sin firma.
- **Diagnósticos y logs:** las builds release solo mantienen un buffer acotado de errores en memoria. Las builds de depuración (o con `SGI_INTERNAL_DIAGNOSTICS=true`) pueden escribir un log legible local y rotado; nunca en releases distribuidas. Ningún diagnóstico se envía automáticamente a un backend.
- **Cadena de suministro:** las dependencias están bloqueadas en `pubspec.lock`, auditadas contra OSV (Pub y npm), documentadas con SBOM CycloneDX y el código propio lleva cabeceras SPDX. Las actions de CI están fijadas por SHA de commit y los checkouts no persisten credenciales.

Lee la [Política de privacidad](docs/PRIVACY_POLICY.md) ([English](docs/PRIVACY_POLICY_EN.md)) completa, el [Inventario técnico de privacidad](docs/PRIVACY_DATA_INVENTORY.md) y el [Modelo de seguridad](docs/SECURITY_MODEL.md). Los documentos legales se incluyen en la app desde los archivos `docs/` del repositorio (originales en español con traducciones al inglés de cortesía): **Ajustes → Acerca de → Legal** los presenta sin conexión con Markdown formateado y un enlace directo **Ver en el repositorio** al archivo exacto de GitHub.

### Actualizaciones y canal firmado

- **Canal oficial:** por defecto SGI lee archivos firmados de `Sergiio12/SGI` en GitHub; puedes configurar tu propio canal HTTPS en **Ajustes → Notificaciones**. Cambiar el canal limpia las cachés y seriales del canal anterior.
- **Control remoto:** `app-config.json` puede activar una pantalla de mantenimiento o desactivar módulos concretos (el panel siempre permanece disponible).
- **Políticas:** `update-manifest.json` admite políticas `optional`, `recommended` (ventana de gracia de 24 h) y `mandatory`, builds mínimos soportados, builds revocados y fechas límite `mandatoryFrom`. El manifiesto se aplica solo en Android; iOS y escritorio no quedan bloqueados por él.
- **Recordatorios:** todos los recordatorios son notificaciones locales programadas por el SO. Android puede usar alarmas inexactas si no se concede acceso a alarmas exactas. **No uses los recordatorios de SGI para asuntos críticos, médicos ni de emergencia.**

### Permisos

Todos los permisos son opcionales y se piden en contexto: `INTERNET` · `POST_NOTIFICATIONS` · `SCHEDULE_EXACT_ALARM` · `RECEIVE_BOOT_COMPLETED` · `VIBRATE` · `USE_BIOMETRIC` · `ACCESS_FINE_LOCATION` · `ACCESS_COARSE_LOCATION` · `REQUEST_INSTALL_PACKAGES` (solo para abrir el instalador de una actualización verificada; Android 8+ te pide permitir la instalación de apps desconocidas). El selector del sistema de archivos/fotos se usa para adjuntos y copias seleccionadas. SGI no lee ni escribe el calendario del SO. Los plugins pueden añadir el permiso heredado `USE_FINGERPRINT` y el permiso propio de receptor dinámico no exportado al manifiesto fusionado; consulta el [Inventario técnico de privacidad](docs/PRIVACY_DATA_INVENTORY.md).

## 🏗️ Arquitectura en un vistazo

```text
Pantallas y widgets Flutter  (Material 3, tokens de tema propios)
          │ acciones del usuario
          ▼
Providers ChangeNotifier    (estado, vistas derivadas, guardado con debounce)
          │ IStorageService
          ▼
FileStorageService / StorageEngine / BackupManager / SecureDataCipher
          │ AES-256-GCM (SGIENC03, AAD por ruta) antes de escribir
          ▼
Almacenamiento privado de la app: brain/{documents, attachments, metadata, backups, trash, temp}
          │
          ├── Almacén seguro de la plataforma (clave de datos de 256 bits, verificador del PIN)
          ├── Canal oficial firmado (Ed25519, seriales monótonos, caché cifrada)
          └── Notificaciones locales · proveedores HTTPS opcionales · selectores del sistema
```

- **Puntos de entrada:** `lib/main.dart`, `lib/app_bootstrap.dart`, `lib/app.dart`, `lib/providers/`.
- **Capas:** modelos en `lib/models/`, UI en `lib/screen/` y `lib/widgets/`, la feature de Finanzas por capas en `lib/features/finance/`, servicios compartidos en `lib/services/` y utilidades en `lib/utils/`.
- **Persistencia:** un documento JSON por registro, ajustes cifrados, índice de metadatos, planes diarios por fecha, adjuntos cifrados y copias cifradas. Una transacción de restauración recuperable prepara, autentica e intercambia los directorios gestionados solo cuando el nuevo árbol está completo. Los runners de escritorio impiden abrir dos instancias.
- **Exportaciones e importaciones:** la exportación ZIP legible se ejecuta en un isolate; el parser CSV/XLSX de Finanzas es Dart puro y escribe de forma atómica con rollback.
- **Estructura del repositorio:** `lib/` código de la app, `test/` 1.676 tests automatizados, `test/stress/` y `tool/` utilidades, `docs/` documentación legal, funcional, de seguridad y release, `scripts/` herramientas de release/versionado/procedencia, `scripts/checks/` checks estáticos, `assets/` fuentes/ayuda/changelog, `android/`, `ios/`, `macos/`, `linux/`, `windows/` runners nativos, `.github/workflows/` CI.

Consulta [Arquitectura](docs/ARCHITECTURE.md), [Mapa del código](docs/CODE_MAP.md) y [Decisiones](docs/DECISIONS.md) para más detalle.

## ⚡ Inicio rápido

### Requisitos

- **Flutter 3.50.1** (fijado en `.fvmrc` y en todos los workflows de CI)
- **Dart 3.13+** (incluido con Flutter 3.50.1; ver `pubspec.lock`)
- **Node 26** y **Python 3** para los checks estáticos del repositorio
- **Android SDK** (para builds de Android) con un JDK compatible con el toolchain fijado de Gradle/AGP

### Ejecutar en local

```bash
git clone https://github.com/Sergiio12/SGI.git
cd SGI
flutter pub get
flutter gen-l10n
flutter run
```

### Tests y checks estáticos

```bash
# Checks estáticos propios del repositorio (sin SDK de Flutter; Node 26 + Python 3)
npm ci --prefix scripts/checks --no-audit --no-fund   # parser tree-sitter opcional
bash scripts/checks/run_all.sh

# Checks de Flutter
flutter gen-l10n
flutter analyze --no-fatal-infos
flutter test --coverage
```

La suite estática incluye escaneo de secretos (árbol e historial alcanzable), allowlist de hosts de red, divulgación de permisos, límites de backup/ZIP, checks de almacén fail-closed, sustitución atómica, auditoría ARB/localización, enlaces de documentación, cabeceras SPDX, fronteras de arquitectura y más. Consulta [Testing](docs/TESTING.md), [Contribuir](CONTRIBUTING.md) y los [checks estáticos](scripts/checks/README.md).

### Build de release (APK directa)

```bash
# APK Android firmadas y ofuscadas (por ABI) para GitHub Releases
bash scripts/build_release_apk.sh
```

El script inyecta `SGI_BUILD_COMMIT` y `SGI_BUILD_VERSION`, escribe APK versionadas en `dist/`, genera el SBOM CycloneDX y `build/SHA256SUMS`, y mantiene los símbolos Dart fuera de Git. Los secretos de firma nunca se confirman en el repositorio; consulta [Versionado y releases](docs/VERSIONADO.md) y la [Lista de verificación de release](docs/RELEASE_CHECKLIST.md).

## 📚 Documentación

| Empieza por aquí | Qué encontrarás |
|---|---|
| [Índice de documentación](docs/README.md) | El mapa completo de todos los documentos |
| [Guía funcional](docs/FUNCTIONAL_GUIDE.md) | Cada módulo, pantalla de ajustes, límite y comportamiento |
| [Módulo de Finanzas](docs/FINANCE_MODULE.md) | Modelo monetario, presupuestos, recurrencias, importación/exportación y tests |
| [Arquitectura](docs/ARCHITECTURE.md) · [Mapa del código](docs/CODE_MAP.md) · [Decisiones](docs/DECISIONS.md) | Cómo está construida la app y dónde vive cada responsabilidad |
| [Modelo de seguridad](docs/SECURITY_MODEL.md) · [Diseño SGIENC03](docs/SGIENC03_DESIGN.md) | Modelo de amenazas, formatos criptográficos, claves, copias y riesgos residuales |
| [Inventario técnico de privacidad](docs/PRIVACY_DATA_INVENTORY.md) | Cada archivo local, host, permiso y flujo de red |
| [Política de privacidad](docs/PRIVACY_POLICY.md) / [EN](docs/PRIVACY_POLICY_EN.md) · [Aviso legal](docs/LEGAL_NOTICE.md) / [EN](docs/LEGAL_NOTICE_EN.md) · [Términos del binario](docs/EULA_BINARIOS.md) / [EN](docs/EULA_BINARIOS_EN.md) | Los textos legales incluidos en la app (originales en español; traducciones al inglés de cortesía; v2.2, 24 de diciembre de 2026) |
| [Licencias](docs/LICENSING.md) · [Procedencia](docs/PROVENANCE.md) · [Changelog](CHANGELOG.md) | PolyForm Noncommercial 1.0.0, avisos de terceros, huella de autoría e historial de versiones |
| [Revisión de proveedores](docs/PROVIDER_TERMS_REVIEW.md) · [Revisión de marca](docs/TRADEMARK_REVIEW.md) · [Revisión legal](docs/LEGAL_ES.md) | Obligaciones de servicios externos, riesgo de nombre y acciones de cumplimiento abiertas |
| [Testing](docs/TESTING.md) · [Resolución de problemas](docs/TROUBLESHOOTING.md) | Estrategia de calidad, FAQ y recuperación |
| [Checklist de release](docs/RELEASE_CHECKLIST.md) · [Checklist de publicación pública](docs/PUBLIC_RELEASE_CHECKLIST.md) | Releases APK directas, pruebas en dispositivo y publicación del repositorio |
| [Avisos oficiales](docs/OFFICIAL_NOTIFICATIONS.md) · [Autenticidad](docs/AUTHENTICITY.md) · [Versionado](docs/VERSIONADO.md) | Canal firmado, anti-manipulación y proceso de release |

## 🧭 Estado del proyecto y hoja de ruta

SGI se encuentra en **fase beta** y se desarrolla de forma activa como proyecto personal source-available. La línea actual es **8.0.3**; las APK firmadas de Android se publican como recursos en la sección GitHub Releases de este repositorio (ver [Descargar APK](#-descargar-apk)). Este repositorio es el único canal oficial de distribución y los textos legales v2.2 están incluidos en la app y en el repositorio.

**Fuera de alcance por ahora:** cuentas de usuario, backend propio, sincronización en la nube, API REST, funciones de IA, mapas offline, widgets nativos de pantalla de inicio (la pantalla Widgets de Ajustes es una vista previa) y una build Web soportada. La app es local-first por decisión de diseño.

Las siguientes tareas siguen requiriendo acciones manuales fuera del código:

- publicación de los archivos firmados del canal oficial (`channel/`) con la herramienta privada del mantenedor (avisos, política de actualización y control remoto permanecen inertes hasta entonces);
- pruebas finales en dispositivo real según la checklist de release (instalación, permisos, recordatorios, copias, restauración, canal firmado y actualización APK directa);
- revisión de condiciones de proveedores (Wikimedia, IMDb, OpenStreetMap, TMDB) y revisión de marca del nombre «SGI»;
- mantenimiento externo de seguridad: revocar la credencial histórica de Google Custom Search (ver [Checklist de publicación pública](docs/PUBLIC_RELEASE_CHECKLIST.md)).

Consulta la [Lista de verificación de release](docs/RELEASE_CHECKLIST.md) para la lista completa.

## 🤝 Contribuir, soporte y seguridad

- **Contribuciones:** lee [CONTRIBUTING.md](CONTRIBUTING.md) (licencia de contribuciones, checks y estilo) y [CODE_OF_CONDUCT.md](CODE_OF_CONDUCT.md).
- **Soporte:** [SUPPORT.md](SUPPORT.md) y [Resolución de problemas](docs/TROUBLESHOOTING.md); la **Ayuda** de la app incluye una FAQ con buscador y un tour guiado.
- **Seguridad:** comunica vulnerabilidades en privado según [SECURITY.md](SECURITY.md). Nunca publiques detalles explotables, registros personales, contraseñas de copias ni claves de API en una issue pública.

## 📄 Licencia y reconocimientos

- **Código y documentación de SGI:** © 2026 Sergio Asensio Rodríguez — [PolyForm Noncommercial 1.0.0](LICENSE) (**source-available, no open source OSI**). El uso comercial requiere autorización escrita. Ver [NOTICE](NOTICE), [AUTHORS](AUTHORS) y [Licencias](docs/LICENSING.md).
- **Fuentes incluidas:** Inter, Roboto, Nunito, Lora y Poppins bajo SIL Open Font License 1.1 (`assets/fonts/OFL.txt`).
- **Paquetes de terceros:** la licencia de cada dependencia está disponible sin conexión en **Ajustes → Acerca de → Licencias externas**.
- **Proveedores de datos:** TVmaze (atribución CC BY-SA), TMDB (si se activa), colaboradores de OpenStreetMap (© colaboradores de OpenStreetMap) y el resto de proveedores listados en el [inventario de privacidad](docs/PRIVACY_DATA_INVENTORY.md).
- **Marcas:** todos los nombres y marcas de terceros pertenecen a sus respectivos titulares. SGI no está afiliado a Silicon Graphics International (HPE) ni a ninguna otra organización que use el mismo acrónimo.
