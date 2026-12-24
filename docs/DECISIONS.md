# Decisiones de arquitectura y producto (ADR ligero)

Registro de las decisiones que condicionan el código actual. Las decisiones históricas de licencia y las auditorías de cada turno están en el historial de Git y en el [CHANGELOG](../CHANGELOG.md).

## D-01 · Offline-first, sin backend ni cuentas

**Decisión:** los datos viven en el dispositivo; no hay sincronización, cuenta ni servidor propio.

**Motivo:** privacidad por diseño, funcionamiento sin conexión, ausencia de custodia central y menor superficie de brecha. Las funciones que necesitan terceros son opcionales y se documentan en [PRIVACY_DATA_INVENTORY.md](PRIVACY_DATA_INVENTORY.md).

## D-02 · Cifrado autenticado en reposo

**Decisión:** AES-256-GCM por bloques de 64 KiB, formato SGIENC03 con prefijo aleatorio de 96 bits y AAD ligado a la ruta, clave aleatoria de 256 bits en el almacén seguro del sistema; Keychain de iOS no sincronizable.

**Motivo:** proteger el contenido frente a acceso al sistema de archivos y detectar manipulación. El PIN es un bloqueo de interfaz, no la clave de cifrado.

## D-03 · Licencia source-available, no OSI open source

**Decisión:** PolyForm Noncommercial 1.0.0. Se permite estudiar, modificar y distribuir para fines no comerciales conservando licencia y avisos; el uso comercial requiere autorización.

**Motivo:** decisión del titular. El README y [LICENSING.md](LICENSING.md) lo explican para evitar confundir «código público» con «open source».

## D-04 · Sin backdoors ni marcas ocultas

**Decisión:** la autoría se acredita con copyright, SPDX, historial Git, tags firmados opcionales, SBOM y un fingerprint público. No se inserta una «clave oculta».

**Motivo:** una marca oculta es detectable, rompe la confianza y no prueba autoría. Ver [PROVENANCE.md](PROVENANCE.md).

## D-05 · Terceros solo por acción del usuario

**Decisión:** las búsquedas de mapas, festivos, catálogos e imágenes solo se ejecutan cuando el usuario usa la función. No hay precarga ni telemetría.

**Motivo:** minimización de datos y consentimiento por uso. Los endpoints y datos enviados están inventariados y vigilados por los checks de hosts y permisos.

## D-06 · Copias de seguridad explícitas y recuperables

**Decisión:** copias internas cifradas (hasta 7, una al día) y copia portátil cifrada v3 con frase de paso (PBKDF2-HMAC-SHA256, 600.000 iteraciones en exportaciones nuevas; los sobres antiguos conservan sus parámetros). Sin escrow de la frase.

**Motivo:** permitir recuperación sin crear una llave maestra en un servidor. La pérdida de la frase es irreversible por diseño y se avisa en la app.

## D-07 · Catálogos con degradación y atribución

**Decisión:** TVmaze/IMDb por defecto para media, con TVmaze como respaldo de películas; Open Library/Google Books para libros; CheapShark/RAWG para juegos; Nager v3 canónico con fallback; Wikipedia/Wikimedia por defecto para fotos de destinos y Google CSE opcional.

**Motivo:** funcionar sin claves, ofrecer alternativas con clave y mantener atribuciones (TVmaze CC BY-SA, TMDB). Los términos y riesgos están en [PROVIDER_TERMS_REVIEW.md](PROVIDER_TERMS_REVIEW.md).

## D-08 · Repositorio público limpio

**Decisión:** no se versionan binarios de release, artefactos de build, logs, secretos ni la memoria interna de agentes. Los binarios se adjuntan a GitHub Releases.

**Motivo:** tamaño, reproducibilidad, seguridad y claridad para quien audita el código. Ver [PUBLIC_RELEASE_CHECKLIST.md](PUBLIC_RELEASE_CHECKLIST.md).

## D-09 · Canal oficial firmado en el repositorio original

**Decisión:** una herramienta local privada del mantenedor (no incluida en este repositorio) firma con Ed25519 y publica por la API de contenidos de GitHub los archivos de `channel/` en el repositorio original público `Sergiio12/SGI`: `notifications.json`, `announcement.json`, `update-manifest.json` y `app-config.json`. La app usa por defecto `https://raw.githubusercontent.com/Sergiio12/SGI/HEAD/channel` y verifica firma, clave pública incluida en el binario, esquema y serial monótono. Un canal propio HTTPS puede sustituir la URL base; el flujo Gist heredado solo queda como compatibilidad cuando la URL base se deja vacía.

**Motivo:** no incrustar un token de GitHub ni la clave privada en el binario. La firma permite detectar avisos, políticas y controles falsos aunque el repositorio público se comprometa, y la caché cifrada permite operar sin conexión. Ver [OFFICIAL_NOTIFICATIONS.md](OFFICIAL_NOTIFICATIONS.md), [AUTHENTICITY.md](AUTHENTICITY.md) y [VERSIONADO.md](VERSIONADO.md).

## D-10 · Web no soportada

**Decisión:** se mantiene el shell web de Flutter solo como scaffold, pero el almacenamiento depende de `dart:io` y del almacén seguro nativo. Los objetivos soportados son Android, iOS, macOS, Windows y Linux.

**Motivo:** evitar prometer una plataforma que no puede cumplir el modelo de cifrado y backups. Se documenta en el README.

## D-11 · Actualizaciones firmadas con gracia de 24 h y señal de commits subordinada

**Decisión:** el manifiesto firmado de actualización manda y se aplica en Android, donde describe una APK; iOS y escritorio no ejecutan este gate. Las políticas opcional y recomendada son descartables durante una ventana de 24 h desde la primera detección pendiente y después bloquean; la política obligatoria, un build revocado, un build por debajo del mínimo o el vencimiento de `mandatoryFrom` bloquean de inmediato. Los commits nuevos con `#MAJOR`/`#MINOR` detectados por la API pública de GitHub solo bloquean cuando el manifiesto firmado ya anuncia una actualización disponible; el proceso de publicación exige política obligatoria mientras exista un commit pendiente.

**Motivo:** evitar que un push etiquetado deje a los usuarios sin app utilizable antes de publicar el binario, sin renunciar a que la actualización publicada sea obligatoria. La app nunca instala silenciosamente ni borra datos locales. Ver [AUTHENTICITY.md](AUTHENTICITY.md) y [VERSIONADO.md](VERSIONADO.md).

## D-12 · Control remoto firmado y fail-open sobre la última copia válida

**Decisión:** `channel/app-config.json` puede activar mantenimiento o desactivar módulos concretos (`dashboard` siempre disponible). La app verifica firma y serial, cachea cifrado el estado válido y, ante error de red o validación, conserva esa copia o permite todo si no existe; la copia caduca a las 72 h sin un refresco correcto y un fallo no renueva ese plazo (se conserva el serial para anti-replay). Al cambiar la URL del canal se limpian cachés y seriales.

**Motivo:** permitir comunicar mantenimiento o incidencias sin servidor propio ni bloquear la app por una caída de GitHub. Ver [ARCHITECTURE.md](ARCHITECTURE.md).

## D-13 · Búsqueda en memoria con consultas recientes persistidas

**Decisión:** el corpus de búsqueda global se construye en memoria desde los providers; no hay índice de texto completo persistente. Las últimas 10 consultas se guardan cifradas en `settings.json`, se pueden quitar o limpiar y se limpian al borrar datos.

**Motivo:** mantener búsqueda rápida y sencilla sin duplicar el almacén completo, conservando solo la comodidad acotada del historial reciente. Ver [ARCHITECTURE.md](ARCHITECTURE.md) y [FUNCTIONAL_GUIDE.md](FUNCTIONAL_GUIDE.md).

## D-14 · Exportación legible explícita, sin secretos y con limpieza gestionada

**Decisión:** Gestión de datos ofrece un ZIP JSON sin cifrar bajo confirmación explícita con aviso de plaintext. Incluye documentos activos y planes diarios con un `manifest.json` de formato/recuentos/omisiones; excluye adjuntos, ajustes/claves API, papelera y copias; limita el archivo a 128 MiB y usa prefijos temporales gestionados por el barrido de arranque. No hay exportación JSON de ajustes ni selección por módulo/proyecto.

**Motivo:** dar portabilidad legible sin debilitar el modelo de cifrado ni filtrar secretos por defecto. El usuario decide explícitamente compartir un archivo legible; el borrado es best-effort y no un wipe seguro. Ver [PRIVACY_DATA_INVENTORY.md](PRIVACY_DATA_INVENTORY.md) y [ARCHITECTURE.md](ARCHITECTURE.md).

## D-15 · Importación CSV/XLSX local, confirmada y atómica

**Decisión:** Finanzas importa movimientos desde CSV/XLSX con cabeceras ES/EN, límites de 8 MiB comprimidos, 5.000 filas y preflight ZIP (4.096 entradas, 64 MiB expandidos reales validados en un sink acotado), vista previa de válidos/omitidos y parser Dart puro sin red. Las categorías desconocidas se crean automáticamente (respetando el tipo), y la transacción se guarda una sola vez con rollback de transacciones/categorías si falla. No hay detección de duplicados.

**Motivo:** permitir editar/exportar en hoja de cálculo y volver a importar de forma segura y predecible, sin añadir dependencias de red ni riesgo de escrituras parciales. La ausencia de deduplicación evita descartar movimientos legítimamente repetidos; la confirmación muestra el recuento. Ver [FINANCE_MODULE.md](FINANCE_MODULE.md).

## D-16 · Reutilizar el presupuesto anterior como borrador, no arrastrar saldos automáticamente

**Decisión:** si un mes no tiene presupuesto y el anterior sí, la vista ofrece «Reutilizar mes anterior», que precarga importes y límites en el formulario editable y crea un presupuesto nuevo sin modificar el anterior. No se implementa arrastre automático de saldo sobrante/exceso entre meses.

**Motivo:** resolver el caso de uso frecuente con reglas explícitas y sin inventar una política contable ambigua (si los excesos restan, por categoría o global). Un arrastre real exigiría definir y migrar esas reglas. Ver [FINANCE_MODULE.md](FINANCE_MODULE.md).

## D-17 · Recordatorio de copia portable local y con fecha cifrada

**Decisión:** al compartir con éxito una copia portable se guarda `last_portable_backup_at_ms` en ajustes cifrados y Gestión de datos muestra la antigüedad/aviso a los 30 días. Si las notificaciones y `portable_backup_reminder_enabled` (activo por defecto) lo permiten, se programa una notificación local a 30 días naturales a las 09:00 en la zona configurada (desplazada por horas de silencio); no se repite diariamente si vence y el toque abre Gestión de datos.

**Motivo:** fomentar copias fuera del dispositivo sin backend ni push; el aviso es de baja frecuencia y necesita red cero. El estado vencido queda en la app para no generar spam. Ver [FUNCTIONAL_GUIDE.md](FUNCTIONAL_GUIDE.md) y [TROUBLESHOOTING.md](TROUBLESHOOTING.md).

## D-18 · Documentación viva, enlazada y comprobada

**Decisión:** la documentación pública se concentra en `docs/` con índice, guía funcional, arquitectura, mapa de código, modelo de seguridad, testing, troubleshooting y textos legales. Los enlaces relativos se validan con `check_doc_links.py` y cada documento nuevo se añade a `DEFAULT_TARGETS`; los textos legales vigentes son la versión 2.2 (24-12-2026) y cualquier cambio futuro debe reflejarse a la vez en la app y en la documentación.

**Motivo:** que el repositorio sea auditable y que las afirmaciones de privacidad, seguridad y toolchain no se separen del código. Ver [docs/README.md](README.md) y [TESTING.md](TESTING.md).

## D-19 · Textos legales v2.2 y visor de licencias dentro de la app

**Decisión:** la Política de privacidad (ES/EN), el Aviso legal y los Términos de uso del binario oficial se publican como versión 2.2 fechada el 24 de diciembre de 2026 (revisión documental y aclaraciones de diagnóstico, soporte, HTTPS/enlaces y certificado fijado), se empaquetan como assets y se enlazan desde **Ajustes → Acerca de → Legal** para lectura sin conexión. Las licencias de terceros y de fuentes se muestran en un visor propio con buscador, agrupación y detalle, separado del visor de la licencia PolyForm de SGI. El visor legal renderiza el Markdown de esos mismos archivos del repositorio (títulos, listas, énfasis, código y tablas legibles) y ofrece un enlace directo al archivo exacto en GitHub, de modo que no hay copias legales divergentes dentro de la app.

**Motivo:** la app debe mostrar la política y las condiciones aplicables sin depender de que el repositorio o la red estén disponibles, y el cumplimiento de licencias de código abierto exige que el usuario pueda consultar cada paquete y fuente sin conexión. Ver [FUNCTIONAL_GUIDE.md](FUNCTIONAL_GUIDE.md) y [PRIVACY_POLICY.md](PRIVACY_POLICY.md).
