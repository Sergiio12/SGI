<p align="center">
  <img src="docs/images/banner-es.png" alt="SGI · Sistema de Gestión Integral — tu segundo cerebro digital, offline-first y cifrado" width="100%">
</p>

<p align="center">
  <img src="https://img.shields.io/badge/Flutter-3.50.1-02569B?logo=flutter&logoColor=white" alt="Flutter 3.50.1">
  <img src="https://img.shields.io/badge/Dart-3.13%2B-0175C2?logo=dart&logoColor=white" alt="Dart 3.13+">
  <img src="https://img.shields.io/badge/licencia-PolyForm%20Noncommercial%201.0.0-orange" alt="Licencia: PolyForm Noncommercial 1.0.0 (source-available)">
  <img src="https://img.shields.io/badge/plataformas-Android%20%7C%20iOS%20%7C%20macOS%20%7C%20Windows%20%7C%20Linux-lightgrey" alt="Plataformas compatibles">
  <a href="https://github.com/Sergiio12/SGI/actions/workflows/ci.yml"><img src="https://github.com/Sergiio12/SGI/actions/workflows/ci.yml/badge.svg?branch=main" alt="Estado de CI"></a>
  <img src="https://img.shields.io/badge/estado-offline--first%20%C2%B7%20cifrado%20%C2%B7%20local-success" alt="Offline-first, cifrado, local">
  <a href="https://github.com/Sergiio12/SGI/releases/latest"><img src="https://img.shields.io/badge/%E2%AC%87%20Descargar-APK-2ea043?logo=android&logoColor=white" alt="Descargar APK desde GitHub Releases"></a>
</p>

<p align="center">
  <a href="README.md">English</a> · <strong>Español</strong>
</p>

<p align="center">
  <a href="#-qué-es-sgi"><strong>¿Qué es SGI?</strong></a> ·
  <a href="#-descargar-apk"><strong>Descargar APK</strong></a> ·
  <a href="#-capturas"><strong>Capturas</strong></a> ·
  <a href="#-funciones"><strong>Funciones</strong></a> ·
  <a href="#-privacidad-y-seguridad"><strong>Privacidad y seguridad</strong></a> ·
  <a href="#-inicio-rápido"><strong>Inicio rápido</strong></a> ·
  <a href="#-documentación"><strong>Documentación</strong></a>
</p>

> **SGI es un organizador personal gratuito y offline-first: tareas, proyectos, metas, notas, diario, finanzas, calendario, viajes, aparcamiento, libros, media, videojuegos, medicamentos y gimnasio — todo cifrado en tu dispositivo, sin cuentas, sin analítica y sin anuncios.**
>
> **Source-available, no open source OSI.** El código se publica bajo [PolyForm Noncommercial 1.0.0](LICENSE): se permiten el uso no comercial, el estudio, los cambios y la distribución conservando los avisos; el uso comercial requiere autorización escrita. Lee [Licenciamiento](docs/LICENSING.md) antes de reutilizar el código.
>
> **Proyecto independiente.** SGI **no está afiliada a Silicon Graphics International (HPE)** ni a ninguna otra empresa con el mismo acrónimo. «SGI» y «Sistema de Gestión Integral» se usan como denominaciones propias del proyecto.

## ⬇️ Descargar APK

SGI se distribuye **solo a través de este repositorio**. Las APK firmadas y ofuscadas se adjuntan en la sección [GitHub Releases](https://github.com/Sergiio12/SGI/releases/latest) de este repositorio:

| Dispositivo | Descarga directa | Requisitos |
|---|---|---|
| **Móviles Android actuales (64 bits, recomendado)** | [sgi-android-arm64-v8a.apk](https://github.com/Sergiio12/SGI/releases/latest/download/sgi-android-arm64-v8a.apk) · [SHA-256](https://github.com/Sergiio12/SGI/releases/latest/download/sgi-android-arm64-v8a.apk.sha256) | Android 7.0+ (API 24), arm64-v8a |
| **Dispositivos Android antiguos de 32 bits** | [sgi-android-armeabi-v7a.apk](https://github.com/Sergiio12/SGI/releases/latest/download/sgi-android-armeabi-v7a.apk) · [SHA-256](https://github.com/Sergiio12/SGI/releases/latest/download/sgi-android-armeabi-v7a.apk.sha256) | Android 7.0+ (API 24), armeabi-v7a |
| **Emuladores / dispositivos x86_64** | [sgi-android-x86_64.apk](https://github.com/Sergiio12/SGI/releases/latest/download/sgi-android-x86_64.apk) · [SHA-256](https://github.com/Sergiio12/SGI/releases/latest/download/sgi-android-x86_64.apk.sha256) | Android 7.0+ (API 24), x86_64 |

1. Descarga la APK que corresponda a tu dispositivo (o abre la [última release](https://github.com/Sergiio12/SGI/releases/latest) para ver todos los recursos y notas).
2. Opcional pero recomendado — verifica la suma de comprobación:

```bash
sha256sum -c sgi-android-arm64-v8a.apk.sha256
```
3. Abre la APK en Android. Si el sistema lo pide, permite instalar apps desconocidas para tu navegador o gestor de archivos.
4. Las actualizaciones se instalan sobre la versión anterior con la misma clave de firma y conservan tus datos cifrados. La huella SHA-256 del certificado de firma es `fd0e402e72acae31a1e7683a327107888865aee84b6c1670afd073e67f35deed` (compruébala con `apksigner verify --print-certs`).

iOS, macOS, Windows y Linux pueden compilarse desde el código fuente; solo las APK de Android se publican como descarga ya compilada.

## ✨ ¿Qué es SGI?

**SGI (Sistema de Gestión Integral)** es una aplicación Flutter construida alrededor de una idea: tus datos personales deben quedarse **en tu dispositivo, cifrados en reposo y utilizables sin conexión a internet**.

En lugar de repartir tu vida entre una docena de apps en la nube que recopilan y sincronizan datos, SGI reúne quince módulos en un único segundo cerebro local-first con interfaz bilingüe (español / inglés), un sistema de diseño consistente, recordatorios opcionales del sistema, copias cifradas y un canal de actualizaciones firmado.

| SGI es | SGI no es |
|---|---|
| Un organizador personal y base de conocimiento local-first y cifrada | Un servicio en la nube, red social o plataforma de sincronización |
| Source-available con licencia no comercial | Open source aprobado por OSI |
| Multiplataforma: Android, iOS, macOS, Windows y Linux | Un producto de telemetría, publicidad o recogida de datos |
| Un proyecto único e independiente | Una filial de Silicon Graphics International ni de ninguna otra «SGI» |

- **Almacenamiento:** cifrado autenticado AES-256-GCM (`SGIENC03`) con la clave aleatoria de 256 bits en el almacén seguro del sistema.
- **Objetivos principales:** Android e iOS, con runners de escritorio para macOS, Windows y Linux. Existe un shell web en el repositorio, pero Web **no es un objetivo soportado** porque el almacenamiento depende de `dart:io` y del almacén seguro de la plataforma.
- **Versión actual:** `8.0.3+1798138926` en `pubspec.yaml`. Ver [Versionado y releases](docs/VERSIONADO.md).
- **Idiomas:** español e inglés para la interfaz, el onboarding, la ayuda y los documentos legales.

## 📸 Capturas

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

<p align="center"><em>Renders reales de la app con datos de demostración — sin registros reales de usuarios. La <strong>Ayuda → Tour guiado</strong> integrada incluye los quince módulos y Ajustes.</em></p>

## 🚀 Lo más destacado

- 🔐 **Cifrado por diseño** — cada documento, adjunto, índice y copia persistida se cifra con AES-256-GCM; los archivos nuevos usan el formato `SGIENC03` con datos asociados ligados a la ruta. Un ciphertext dañado se conserva, nunca se reescribe como texto plano; si falta la clave se falla cerrado en lugar de generar una nueva en silencio.
- 📴 **Offline-first** — la gestión de registros, la búsqueda y los ajustes funcionan sin conexión. Las llamadas externas solo ocurren al usar una función online, además de las comprobaciones del canal oficial firmado descritas abajo.
- 🛡️ **Sin cuentas ni rastreo** — sin registro, sin backend propio, sin analítica, sin informes de fallos, sin SDK de publicidad y sin sincronización entre dispositivos.
- 💾 **Copias bajo tu control** — copias internas cifradas (hasta 7, presupuesto de 256 MiB, misma instalación), copias portables protegidas con frase de paso (PBKDF2-HMAC-SHA256 con 600.000 iteraciones + AES-GCM, inventario autenticado v3) y exportaciones legibles explícitas (PDF, Markdown, JSON, XLSX, ZIP) con aviso de texto plano.
- 🔏 **Canal oficial verificado** — avisos, novedades, mantenimiento/control remoto de módulos y política de actualización firmados (Ed25519, seriales monótonos, caché cifrada). Las builds APK de Android verifican tamaño, SHA-256, paquete, versión y certificado de las actualizaciones antes de abrir el instalador del sistema y piden permiso de apps desconocidas cuando Android lo exige.
- 📊 **Módulo de Finanzas serio** — modelo monetario en céntimos enteros, categorías, presupuestos mensuales con límites por categoría, recurrentes, patrimonio y activos, exportación XLSX e importación local CSV/XLSX con vista previa y guardado atómico con rollback.
- 🌍 **Bilingüe y accesible** — localización ARB español/inglés, temas y colores de acento, movimiento reducido, escalado de fuente, paleta con contraste comprobado, etiquetas de lector de pantalla y objetivos táctiles de 48 px.
- 🧾 **Procedencia y licencias transparentes** — cabeceras SPDX por archivo, huella SHA-256 de autoría incrustada, script de verificación offline, SBOM CycloneDX en CI y visor de licencias en la app para la licencia de SGI y cada paquete y fuente de terceros.
- ⚖️ **Documentos legales claros** — [Política de privacidad](docs/PRIVACY_POLICY.md) ([EN](docs/PRIVACY_POLICY_EN.md)), [Aviso legal](docs/LEGAL_NOTICE.md) y [Términos de uso del binario oficial](docs/EULA_BINARIOS.md) incluidos en la app y legibles sin conexión desde **Ajustes → Acerca de → Legal**.

## 🧩 Funciones

### Organiza tu día

| Módulo | Qué hace |
|---|---|
| **Panel** | Saludo personal, intención y reflexión del día, tareas planificadas, tarjetas de resumen por módulo y acceso rápido a todas las áreas. Las secciones se pueden mostrar, ocultar y reordenar. |
| **Tareas y agenda** | Prioridades, estados, fechas con hora opcional, recordatorios, subtareas, recurrencias, enlaces a proyectos/notas/metas y color. Vistas de lista y agenda (día / semana / mes) y captura rápida en lenguaje natural: `Llamar al gestor mañana a las 18:30 #trabajo !alta @lanzamiento`. |
| **Calendario** | Cuadrícula mensual con eventos locales, tareas activas y plazos de proyectos; vistas de mes, semana, día y agenda próxima. Festivos opcionales vía Nager.Date para el país elegido y, en España, comunidad autónoma. |
| **Proyectos y metas** | Seguimiento de tareas y progreso de proyectos y metas medibles mensuales, trimestrales o anuales. Tres plantillas de proyecto crean el proyecto y sus tareas iniciales como una transacción recuperable. |

### Piensa, escribe y planifica

| Módulo | Qué hace |
|---|---|
| **Bandeja y notas** | Notas enriquecidas con cuadernos, etiquetas, favoritos, adjuntos y enlaces; la bandeja muestra los avisos firmados del desarrollador con caché offline. |
| **Diario** | Entradas diarias con estado de ánimo/valoración, plantillas y adjuntos; exportación a PDF, Markdown o JSON. |
| **Búsqueda global** | Busca en tareas, proyectos, notas, metas, diario, eventos, libros, media, viajes, aparcamiento, medicamentos, gimnasio y finanzas con operadores de tipo/estado/etiqueta/enlace/fecha. El corpus se construye en memoria; hasta 10 búsquedas recientes se guardan cifradas. |

### Dinero y vida

| Módulo | Qué hace |
|---|---|
| **Finanzas** | Ingresos y gastos, categorías, presupuestos mensuales con límites opcionales por categoría, recurrentes, activos y patrimonio estimado. La tarjeta de presupuesto resalta categorías excedidas y permite reutilizar el presupuesto del mes anterior. Exporta el mes seleccionado o todo a XLSX; importa CSV/XLSX localmente con confirmación, recuento de omitidos, categorías automáticas y rollback atómico ante fallo. |
| **Viajes y aparcamiento** | Planifica viajes, destinos y portadas; guarda la ubicación del coche con foto cifrada opcional. Los mapas opcionales usan teselas de OpenStreetMap. |
| **Libros, TV y cine, videojuegos** | Bibliotecas personales con estados, valoraciones, etiquetas y portadas. Búsqueda de libros en Open Library (por defecto) o Google Books; series en TVmaze, películas en sugerencias de IMDb (por defecto) o TMDB con tu clave; juegos en CheapShark (por defecto) o RAWG con tu clave. El alta manual funciona sin conexión. |
| **Medicamentos y gimnasio** | Pautas de medicación con varias horas diarias y días de la semana, marcado de tomas, repetición de tomas recientes y pausa sin borrar el historial; entrenamientos con ejercicios, copia de la última sesión, récords personales de peso y vistas de progreso. Ambos módulos son locales. |

### Hazla tuya

- **Diseño:** tema claro, oscuro y del sistema, colores de acento, color dinámico, radio de esquinas, velocidad de animación, negro OLED, transparencia reducida, modo compacto y movimiento reducido.
- **Navegación:** reordena destinos, elige la pestaña inicial o restaura la última, configura la barra inferior o la barra lateral redimensionable de escritorio.
- **Regional:** idioma (español / inglés), país/región, primer día de la semana, formato de fecha, reloj de 24 horas, divisa y posición del símbolo.
- **Notificaciones:** recordatorios locales de tareas, eventos, resumen diario y recordatorio opcional de copia portable (30 días tras exportar); horas silenciosas y acceso a alarmas exactas en Android cuando está disponible.
- **Ayuda y Acerca de:** FAQ con búsqueda, inicio rápido y tour guiado con capturas reales; Acerca de muestra versión, plataforma, compilación, commit, huella de procedencia y diagnóstico de soporte, además de acceso a la licencia de SGI, licencias de terceros y documentos legales.

## 🔐 Privacidad y seguridad

### ¿Qué sale de tu dispositivo?

| Cuándo | Datos | Destino |
|---|---|---|
| **Automático** — arranque, reanudación, abrir la bandeja | GET de solo lectura de archivos públicos (`notifications.json`, `announcement.json`, `update-manifest.json`, `app-config.json`) y commits públicos | GitHub (o el canal HTTPS que configures). Sin contenido de registros, solo tu IP y metadatos HTTP habituales; se usa un agente de usuario genérico `SGI`. |
| **Bajo demanda** — solo al usar la función | Texto de búsqueda, coordenadas, país/año, título, idioma, IDs de página/cubierta o coordenadas de teselas | El proveedor elegido: OpenStreetMap/Nominatim o Google Places/Geocoding, teselas de OpenStreetMap, Nager.Date, TVmaze, IMDb, TMDB, CheapShark, RAWG, Open Library, Google Books, Wikipedia/Wikimedia Commons, Google Custom Search o Google Maps. Tus claves opcionales permanecen cifradas en el dispositivo. |
| **Nunca** | Tareas, notas, diario, finanzas, salud, adjuntos, ajustes o copias | No existe servidor propio. Sin analítica, anuncios, telemetría ni SDK de rastreo. |

- **Cifrado en reposo:** AES-256-GCM en bloques autenticados de 64 KiB. `SGIENC03` liga cada ciphertext a su ruta relativa de almacenamiento con un prefijo aleatorio de 96 bits; los archivos `SGIENC01`/`SGIENC02` antiguos se migran al arrancar.
- **Clave:** clave aleatoria de 256 bits en el almacén seguro de la plataforma (`flutter_secure_storage`); en iOS Keychain usa `unlocked_this_device`, no sincronizable.
- **Bloqueo:** PIN y biometría opcionales protegen la interfaz; el PIN no deriva la clave de cifrado. La protección de pantalla Android es opcional y está desactivada por defecto.
- **Copias:** copias internas cifradas (hasta 7, 256 MiB), copias portables cifradas con frase de paso de ≥12 caracteres y exportación ZIP legible que excluye adjuntos, ajustes/claves, papelera y copias.
- **Importación endurecida:** CSV/XLSX local con límites de 8 MiB, 5.000 filas y comprobación previa del ZIP (64 MiB expandidos, 4.096 entradas), guardado atómico con rollback.
- **Red:** todas las conexiones externas usan HTTPS; `usesCleartextTraffic="false"`; `allowBackup="false"` en Android con exclusiones explícitas de transferencia.

Lee la [Política de privacidad](docs/PRIVACY_POLICY.md) ([English](docs/PRIVACY_POLICY_EN.md)), el [Inventario técnico de privacidad](docs/PRIVACY_DATA_INVENTORY.md) y el [Modelo de seguridad](docs/SECURITY_MODEL.md).

### Notificaciones, actualizaciones y canal firmado

- **Canal oficial:** por defecto SGI lee archivos firmados de `Sergiio12/SGI` en GitHub; puedes configurar un canal HTTPS propio en **Ajustes → Notificaciones**. Los feeds se verifican con la clave pública Ed25519 incrustada, seriales monótonos y validación de esquema, y se cachean cifrados para uso offline.
- **Control remoto:** `app-config.json` puede activar una pantalla de mantenimiento o desactivar módulos individuales (el panel siempre sigue disponible). El estado verificado se conserva como máximo 72 horas si falla el refresco.
- **Actualizaciones:** `update-manifest.json` admite políticas opcional, recomendada (gracia de 24 horas) y obligatoria, builds mínimos, revocaciones y fechas límite. Como SGI se distribuye como APK directas desde este repositorio, las actualizaciones descargadas se verifican (tamaño, SHA-256, paquete, `versionCode` y certificado); en Android 8+ la app pide permiso para instalar apps desconocidas antes de abrir el instalador del sistema. Nunca instala en silencio ni borra datos locales.
- **Recordatorios:** todos son notificaciones locales programadas por el sistema operativo. Android puede usar alarmas inexactas si no se concede el acceso a alarmas exactas. No los uses para asuntos críticos o de emergencia.

### Permisos (todos opcionales, se piden en contexto)

`INTERNET` · `POST_NOTIFICATIONS` · `SCHEDULE_EXACT_ALARM` · `RECEIVE_BOOT_COMPLETED` · `VIBRATE` · `USE_BIOMETRIC` · `ACCESS_FINE_LOCATION` · `ACCESS_COARSE_LOCATION` · `REQUEST_INSTALL_PACKAGES` (solo para abrir el instalador de una actualización verificada; Android 8+ pide autorizar la instalación de apps desconocidas), además del selector del sistema para adjuntos. SGI no lee ni escribe el calendario del sistema operativo.

## 🏗️ Arquitectura de un vistazo

```text
Pantallas y widgets Flutter  (Material 3, tokens de tema propios)
          │ acciones del usuario
          ▼
Providers ChangeNotifier   (estado, vistas derivadas, guardado con debounce)
          │ IStorageService
          ▼
FileStorageService / StorageEngine / BackupManager / SecureDataCipher
          │ AES-256-GCM (SGIENC03) antes de escribir
          ▼
Almacenamiento privado: brain/{documents, attachments, metadata, backups, trash, temp}
          │
          ├── Almacén seguro de plataforma (clave de 256 bits, verificador de PIN)
          └── Canal oficial firmado (Ed25519) · notificaciones locales · APIs HTTPS opcionales
```

- **Puntos de entrada:** `lib/main.dart`, `lib/app_bootstrap.dart`, `lib/app.dart`, `lib/providers/`.
- **Capas:** modelos en `lib/models/`, interfaz en `lib/screen/` y `lib/widgets/`, el módulo de Finanzas por capas en `lib/features/finance/`, servicios compartidos en `lib/services/` y utilidades en `lib/utils/`.
- **Persistencia:** un documento JSON por registro, ajustes cifrados, índice de metadatos, planes diarios y adjuntos cifrados. Los runners de escritorio permiten una sola instancia.
- **Exportaciones e importaciones:** el ZIP legible se genera en un isolate; el parser CSV/XLSX de Finanzas es Dart puro y guarda de forma atómica.
- **Calidad:** 1.670 tests automatizados, 367 avisos informativos del analizador (solo deprecación de `package:flutter/material.dart`) y una suite de checks estáticos propia en `scripts/checks/`.

Ver [Arquitectura](docs/ARCHITECTURE.md), [Mapa del código](docs/CODE_MAP.md) y [Decisiones](docs/DECISIONS.md) para más detalle.

## ⚡ Inicio rápido

### Requisitos

- **Flutter 3.50.1** (fijado en `.fvmrc` y en todos los workflows de CI)
- **Dart 3.13+** (incluido con Flutter 3.50.1; ver `pubspec.lock`)
- **Node 26** y **Python 3** para los checks estáticos del repositorio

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
# Checks estáticos del repositorio (sin SDK de Flutter, Node 26 + Python 3)
npm ci --prefix scripts/checks --no-audit --no-fund   # parser tree-sitter opcional
bash scripts/checks/run_all.sh

# Checks de Flutter
flutter gen-l10n
flutter analyze --no-fatal-infos
flutter test --coverage
```

Ver [Testing](docs/TESTING.md), [Contribuir](CONTRIBUTING.md) y los [checks estáticos](scripts/checks/README.md) para el flujo completo.

### Builds de release (APK directa)

```bash
# APK de Android firmadas y ofuscadas (por ABI) para GitHub Releases
bash scripts/build_release_apk.sh
```

El script inyecta `SGI_BUILD_COMMIT` y `SGI_BUILD_VERSION`, escribe las APK versionadas en `dist/`, genera el SBOM CycloneDX y `build/SHA256SUMS`, y mantiene los símbolos Dart fuera de Git. Los secretos de firma nunca se versionan; ver [Versionado y releases](docs/VERSIONADO.md) y la [Checklist de release](docs/RELEASE_CHECKLIST.md).

## 📚 Documentación

| Empieza por | Qué encontrarás |
|---|---|
| [Índice de documentación](docs/README.md) | El mapa completo de todos los documentos |
| [Guía funcional](docs/FUNCTIONAL_GUIDE.md) | Cada módulo, pantalla de ajustes, límite y comportamiento |
| [Arquitectura](docs/ARCHITECTURE.md) · [Mapa del código](docs/CODE_MAP.md) | Cómo está construida la app y dónde vive cada responsabilidad |
| [Modelo de seguridad](docs/SECURITY_MODEL.md) · [Diseño de SGIENC03](docs/SGIENC03_DESIGN.md) | Modelo de amenazas, formatos criptográficos, claves, copias y riesgos residuales |
| [Inventario técnico de privacidad](docs/PRIVACY_DATA_INVENTORY.md) | Cada archivo local, host, permiso y flujo de red |
| [Política de privacidad](docs/PRIVACY_POLICY.md) / [EN](docs/PRIVACY_POLICY_EN.md) · [Aviso legal](docs/LEGAL_NOTICE.md) · [Términos del binario](docs/EULA_BINARIOS.md) | Textos legales incluidos en la app (v2.2, 24 de diciembre de 2026) |
| [Licenciamiento](docs/LICENSING.md) · [Procedencia](docs/PROVENANCE.md) | PolyForm Noncommercial 1.0.0, avisos de terceros, huella de autoría |
| [Revisión de proveedores](docs/PROVIDER_TERMS_REVIEW.md) · [Revisión de marca](docs/TRADEMARK_REVIEW.md) · [Revisión legal](docs/LEGAL_ES.md) | Obligaciones de servicios externos, riesgo del nombre y acciones de cumplimiento abiertas |
| [Testing](docs/TESTING.md) · [Preguntas frecuentes](docs/TROUBLESHOOTING.md) | Estrategia de calidad, FAQ y recuperación |
| [Checklist de release](docs/RELEASE_CHECKLIST.md) · [Checklist pública](docs/PUBLIC_RELEASE_CHECKLIST.md) | Releases de APK directas, pruebas en dispositivo y apertura del repositorio |
| [Avisos oficiales](docs/OFFICIAL_NOTIFICATIONS.md) · [Autenticidad](docs/AUTHENTICITY.md) · [Versionado](docs/VERSIONADO.md) | Canal firmado, anti-manipulación y proceso de release |

## 🧭 Estado del proyecto y hoja de ruta

SGI se desarrolla de forma activa como proyecto personal source-available. La línea actual es **8.0.3**; las APK firmadas de Android se publican como recursos en la sección GitHub Releases de este repositorio (ver [Descargar APK](#-descargar-apk)). Este repositorio es el único canal oficial de distribución y los textos legales v2.2 están incluidos en la app y en el repositorio.

Estas tareas siguen requiriendo acciones manuales fuera del árbol de código:

- publicar los archivos firmados del canal oficial (`channel/`) con la herramienta privada de firma del mantenedor (avisos, política de actualización y control remoto quedan inertes hasta entonces);
- completar las pruebas en dispositivo real de la checklist de release;
- revisar las condiciones de proveedores (Wikimedia, IMDb, OpenStreetMap, TMDB) y la marca «SGI»;
- acción externa de seguridad: revocar la credencial histórica de Google Custom Search (ver [Checklist pública](docs/PUBLIC_RELEASE_CHECKLIST.md)).

Ver [Checklist de release](docs/RELEASE_CHECKLIST.md) para la lista completa.

## 🤝 Contribuir, soporte y seguridad

- **Contribuir:** lee [CONTRIBUTING.md](CONTRIBUTING.md) (licencia de aportaciones, checks y estilo) y [CODE_OF_CONDUCT.md](CODE_OF_CONDUCT.md).
- **Soporte:** [SUPPORT.md](SUPPORT.md) y [Preguntas frecuentes](docs/TROUBLESHOOTING.md); la **Ayuda** integrada incluye FAQ con búsqueda y tour guiado.
- **Seguridad:** comunica vulnerabilidades en privado según [SECURITY.md](SECURITY.md). No publiques detalles explotables en una issue pública.

## 📄 Licencia y agradecimientos

- **Código y documentación de SGI:** © 2026 Sergio Asensio Rodríguez — [PolyForm Noncommercial 1.0.0](LICENSE) (**source-available, no open source OSI**). El uso comercial requiere autorización escrita. Ver [NOTICE](NOTICE), [AUTHORS](AUTHORS) y [Licenciamiento](docs/LICENSING.md).
- **Tipografías incluidas:** Inter, Roboto, Nunito, Lora y Poppins bajo SIL Open Font License 1.1 (`assets/fonts/OFL.txt`).
- **Paquetes de terceros:** todas las licencias de dependencias están disponibles sin conexión en **Ajustes → Acerca de → Licencias externas**.
- **Proveedores de datos:** TVmaze (atribución CC BY-SA), TMDB (si se activa), colaboradores de OpenStreetMap (© OpenStreetMap contributors) y el resto de proveedores listados en el [inventario de privacidad](docs/PRIVACY_DATA_INVENTORY.md).
- **Marcas:** todas las marcas y nombres de terceros pertenecen a sus titulares. SGI no está afiliada a Silicon Graphics International (HPE) ni a ninguna otra organización con el mismo acrónimo.