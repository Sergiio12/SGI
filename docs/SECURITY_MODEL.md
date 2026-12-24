# SGI · modelo de seguridad

**Corte de revisión:** 24 de diciembre de 2026. Este documento explica qué protege SGI, con qué mecanismos, qué queda fuera del modelo y qué controles pueden comprobarse en el repositorio. No es una certificación ni un pentest; el estado de validación en dispositivos y publicación está en [RELEASE_CHECKLIST.md](RELEASE_CHECKLIST.md).

## 1. Principios

- **Offline-first y minimización:** los datos del usuario viven en el dispositivo y no hay cuenta, backend propio, sincronización, analítica ni telemetría.
- **Fallo cerrado en lo crítico:** si existe ciphertext pero falta o no es válida la clave, o los ajustes están dañados, la app no crea una clave nueva silenciosa ni convierte el fallo en colecciones vacías; ofrece recuperación con copia.
- **Criptografía estándar auditable:** AES-256-GCM para datos en reposo, PBKDF2-HMAC-SHA256 + AES-GCM para la copia portable y Ed25519 para el canal firmado. No hay criptografía propia ni marcas ocultas.
- **Privilegio mínimo:** permisos opcionales solicitados en contexto, hosts externos declarados y comprobados, sin SDK de publicidad ni analítica.
- **Trazabilidad sin vigilancia:** procedencia por copyright/SPDX/SBOM/fingerprint público; los diagnósticos son locales y acotados.

## 2. Activos y límites de confianza

| Activo | Dónde vive | Quién puede acceder | Protección principal |
|---|---|---|---|
| Registros personales (tareas, notas, diario, salud, finanzas, etc.) | Sandbox privada de la app, `brain/documents/` y `brain/trash/`, cifrados | La app con la clave de datos; el SO mientras la app está desbloqueada | AES-256-GCM con AAD por ruta |
| Ajustes, perfil, claves API opcionales, seriales y cachés firmadas | `brain/metadata/settings.json`, cifrado | La app | Mismo motor de cifrado |
| Adjuntos (notas, diario, aparcamiento) | `brain/attachments/`, cifrado | La app | AES-256-GCM; límites de tamaño |
| Copias internas | `brain/backups/`, cifradas con la clave local | La app; el SO | AES-256-GCM; retención acotada |
| Copia portable | Archivo `.zip` que el usuario comparte/guarda | Quien reciba el archivo y conozca la frase de paso | Archivos cifrados + clave envuelta con PBKDF2/AES-GCM |
| Clave de datos | Almacén seguro del SO (Keychain/Keystore/etc.) | La app en ejecución y el SO | Protección de plataforma; en iOS `unlocked_this_device`, no sincronizable |
| Verificador del PIN | Almacén seguro del SO | La app | Sal + estiramiento; el PIN no deriva la clave de datos |
| Canal firmado (avisos, `#MAJOR/#MINOR`, actualización, control remoto) | GitHub público o canal propio HTTPS | Cualquiera (es público) | Firma Ed25519 con clave pública en el binario, serial monótono y caché cifrada |
| Clave privada de firma del canal | Herramienta local privada del mantenedor, fuera de este repositorio | El mantenedor con su contraseña maestra | Fuera de Git y de la app; no se distribuye en este repositorio |

**Fuera del límite de confianza:** sistema operativo, almacén seguro de plataforma, dispositivo desbloqueado y comprometido, apps con permisos de accesibilidad/root, y los proveedores externos que el usuario decide consultar.

## 3. Modelo de amenazas

| Amenaza | Escenario | Mitigación en SGI | Riesgo residual |
|---|---|---|---|
| Robo o pérdida del dispositivo bloqueado | Acceso al sistema de archivos o a un backup del dispositivo | Cifrado AES-256-GCM; clave en almacén seguro; Keychain iOS no sincronizable; `allowBackup="false"` en Android | El SO o un atacante con la clave pueden leer; el bloqueo de pantalla depende del dispositivo |
| Dispositivo desbloqueado o malware | App con permisos elevados lee memoria/archivos mientras SGI está abierta | Bloqueo de interfaz opcional (PIN/biometría); protección de pantalla opcional y desactivada por defecto (el usuario la activa en Privacidad); sin logs persistentes por defecto | El cifrado en reposo no protege contra malware con sesión desbloqueada ni capturas de pantalla |
| Robo de una copia portable | Tercero obtiene el ZIP exportado | Archivos cifrados; clave envuelta con PBKDF2-HMAC-SHA256 (600.000 iteraciones) y AES-GCM; mínimo 12 caracteres; v3 autentica inventario y manifiesto | Fuerza bruta si la frase es débil; metadatos del ZIP (nombres/tamaños) visibles; sin recuperación de frase |
| Manipulación de una copia portable | ZIP alterado o con rutas maliciosas | Inventario autenticado v3, MAC del manifiesto, validación de rutas, límites ZIP y fallo de restauración sin reemplazar datos | Aceptar backups legacy v1/v2 está soportado por compatibilidad y se re-cifra al restaurar |
| Importación XLSX manipulada | Archivo `.xlsx` pequeño malicioso (zip bomb o cabecera ZIP falsificada) elegido por el usuario en el selector de Finanzas | Límites de 8 MiB de archivo comprimido, 64 MiB expandidos reales, 4.096 entradas y 5.000 filas; cada entrada se infla en un sink acotado a su tamaño declarado y se exige que el tamaño real coincida antes de pasarla al decodificador Excel; se rechazan symlinks y el CSV se corta al superar el límite de filas; parser local sin red; nunca se sube el archivo | Una cabecera falsificada se detecta al superar el tope o por discrepancia de tamaño; queda el consumo acotado por los 64 MiB reales y el parseo local del XLSX |
| Manipulación local de formatos legacy | Atacante con acceso de escritura al almacén inyecta ciphertext `SGIENC01`/`SGIENC02` o un journal v1 en texto plano | Migración a v3 al arrancar; AAD de ruta en v2/v3; rutas validadas, staging confinado a `brain/temp/restore_<n>` y transacción recuperable | El almacén normal aún acepta v1/v2 en lectura (v1 sin binding de ruta) y el journal v1 sin cifrar por compatibilidad; no permite leer datos fuera del almacén ni escapar de rutas, riesgo residual bajo |
| Fuga por exportación legible | Usuario comparte PDF/XLSX/JSON/ZIP sin cifrar | Confirmación explícita para el ZIP legible; aviso de que no está cifrado; temporales gestionados y borrado best-effort | El receptor puede conservar copia; no es un borrado seguro |
| Feed o actualización falsa | Repositorio público o red comprometidos | Firma Ed25519 verificada con clave pública embebida, serial monótono anti-replay, validación de esquema/URL/fechas; builds release sin escape hatch sin firma | Si se filtra la clave privada de firma, hay que rotar y publicar nueva app; el binario parcheado por el usuario queda fuera |
| APK de actualización manipulada | Descarga directa modificada en tránsito o en el host | HTTPS, verificación de tamaño/SHA-256 en Dart, comprobación de que el manifiesto firmado declara el certificado oficial fijado en el binario y comprobación nativa de paquete, `versionCode`, certificado y ruta canónica antes de abrir el instalador | Sigue siendo imprescindible custodiar la clave Ed25519 del canal y la clave de firma de la release; un fork del cliente puede saltarse sus propias comprobaciones |
| Actualización obligatoria o mantenimiento abusivo | Canal mal configurado o comprometido | Políticas firmadas, revocación explícita, caducidad de 72 h para control remoto y fail-open a la última copia válida; `mandatoryFrom` y mínimos se validan | El titular puede bloquear builds intencionadamente mediante el canal firmado; es una capacidad de producto documentada |
| MITM / red insegura | Interceptación de consultas externas | Todas las llamadas propias usan HTTPS (comprobado en `SgiHttp` y en la caché de imágenes), timeout, cuerpos y errores acotados en bytes y validación de entrada; hosts declarados y vigilados por `check_network_hosts.py` | Los proveedores externos reciben la consulta y metadatos; no hay proxy propio. Los enlaces que el usuario abre en el navegador pueden ser `http` |
| Cadena de suministro | Dependencia o secreto comprometido | Dependencias fijadas en `pubspec.lock`, Dependabot, escaneo OSV, SBOM CycloneDX, escaneo de secretos, CI con checks | Riesgo de un paquete malicioso nuevo; revisar advisories y diffs de dependencias |
| Extravío de la clave privada del canal | Pérdida de la clave o de la contraseña maestra | Copias cifradas en custodia privada fuera del repositorio, verificación SHA-256 y restauración documentada | Si no hay copia válida, hay que rotar identidad y publicar una app con la nueva clave pública |

## 4. Cifrado en reposo y gestión de claves

- **Formato actual:** `SGIENC03` (AES-256-GCM, bloques de 64 KiB, prefijo aleatorio de 96 bits por escritura + contador de bloque, AAD con la ruta relativa canónica y contexto). Cabecera de 32 bytes; los formatos legacy `SGIENC01`/`SGIENC02` se autentican, migran a v3 al arrancar y nunca escriben plaintext temporal a disco. Ver [SGIENC03_DESIGN.md](SGIENC03_DESIGN.md).
- **Clave de datos:** 256 bits aleatorios; se guarda en el almacén seguro del sistema mediante `flutter_secure_storage`. No se deriva del PIN ni de la frase de paso portable.
- **Migración y recuperación:** el marcador de formato `storage_format_v2` se reescribe cifrado tras completar la migración; si el proceso se interrumpe, se retoma. Ante clave ausente o ciphertext dañado, la app falla cerrada y ofrece restaurar una copia interna o portable.
- **PIN y biometría:** el PIN es un bloqueo de interfaz; su verificador salado y estirado vive en el almacén seguro y se elimina antes de desactivar el bloqueo. La biometría la valida el sistema operativo; SGI no ve la plantilla.
- **Escritura atómica:** las escrituras pasan por temporales cifrados y sustitución recuperable; se rechazan traversal, symlinks y rutas inválidas. Los journals de restauración y las transacciones de proyecto se recuperan al iniciar.

## 5. Copias, exportaciones y borrado

- **Copias internas:** cifradas con la clave local, hasta una al día, retención de 7 y presupuesto total de 256 MiB conservando siempre la más reciente. Se intentan tras el flush de providers al iniciar, al pasar a segundo plano y en el cambio de día; el fallo no bloquea el uso y se refleja en Gestión de datos.
- **Copia portable:** mantiene los archivos cifrados y envuelve la clave con la frase de paso. El formato v3 incluye inventario autenticado de rutas/tamaños/hashes y MAC del manifiesto; v1/v2 se aceptan por compatibilidad. Límites: 128 MiB comprimido, 128 MiB expandido, 65 MiB por entrada y 10.000 entradas. Adjuntos nuevos limitados a 96 MiB totales y el alta se rechaza si el almacén superaría 104 MiB.
- **Exportación legible:** `ReadableExportService` crea, solo bajo confirmación explícita, un ZIP sin cifrar con documentos activos y planes diarios en JSON formateado + `manifest.json`. Excluye adjuntos, ajustes/claves, papelera y copias; límite de 128 MiB; omite ilegibles y los cuenta; staging y ZIP usan prefijos gestionados por `cleanupAbandonedTemporaryExports` y borrado best-effort.
- **Recordatorios:** se guarda cifrada la fecha de la última copia portable exportada (`last_portable_backup_at_ms`); Gestión de datos avisa si no existe o supera 30 días. Si las notificaciones y `portable_backup_reminder_enabled` están activos, se programa una notificación local a 30 días; el aviso no repite diariamente para evitar ruido.
- **Borrado:** borrar datos o papelera no es un borrado criptográfico certificado ni elimina copias exportadas, cachés de terceros o archivos retenidos por otras apps.

## 6. Canal firmado, control remoto y actualizaciones

- **Comprobaciones automáticas:** la app consulta el canal oficial firmado al arrancar y/o reanudar (`app-config.json` en cada arranque en frío y cada 10 min al reanudar; avisos, anuncios y manifiesto según sus intervalos). Son peticiones GET de archivos públicos, no incluyen contenido del usuario y el host recibe solo IP/metadatos HTTP; ver [PRIVACY_DATA_INVENTORY.md](PRIVACY_DATA_INVENTORY.md).
- **Firma:** la herramienta privada del mantenedor firma con Ed25519 sobres `SignedEnvelope` schema 2 sobre la cadena canónica `sgi-envelope-v2` (schema, keyId, issuedAt, serial y payload); la app sigue aceptando schema 1 heredado (firma sobre el payload exacto) pero ignora su serial porque no está autenticado, y los feeds que exigen serial (control remoto y manifiesto de actualización) rechazan schema 1. La app incrusta la clave pública (`lib/config/official_feed_keys.dart`), exige serial positivo y monótono en schema 2, y verifica `issuedAt`, esquema y contenido. Sin clave configurada falla cerrado; solo debug puede activar feeds sin firma con `SGI_ALLOW_UNSIGNED_OFFICIAL_FEEDS=true`.
- **Caché:** cada feed válido se guarda cifrado en `settings.json` y se reverifica al cargar; un fallo de red o validación no borra la última copia buena ni renueva su caducidad.
- **Control remoto:** `app-config.json` puede activar mantenimiento o desactivar módulos (`dashboard` siempre disponible). La caché caduca a las 72 h sin refresco correcto; al cambiar la URL del canal se limpian cachés y seriales.
- **Actualizaciones Android:** `update-manifest.json` declara política, mínimo, revocados y `mandatoryFrom`. Opcional/recomendada tiene gracia de 24 h; obligatoria/revocada/mínimo/vencimiento bloquean de inmediato. El gate se omite en iOS y escritorio. La APK se verifica en Dart y de nuevo en Kotlin antes de abrir el instalador del sistema. `UpdatePolicyService.officialSignerSha256` fija el certificado oficial de firma Android (`fd0e402e…deed`): un manifiesto válidamente firmado que declare otro certificado se rechaza antes de descargar; rotar el certificado exige publicar una app nueva con el valor actualizado. La descarga limita el cuerpo al tamaño del manifiesto, acota los cuerpos de error a 64 KiB y cancela streams sobredimensionados sin drenarlos.
- **Límites:** la verificación de la APK depende del certificado de firma embebido en la app; el flujo Gist heredado se conserva solo con URL base vacía por compatibilidad.

## 7. Red, permisos y diagnósticos

- **Red:** solo HTTPS en las peticiones propias (`SgiHttp` rechaza cualquier esquema distinto y la caché de imágenes valida la URL); hosts permitidos y documentados en [PRIVACY_DATA_INVENTORY.md](PRIVACY_DATA_INVENTORY.md), comprobados por `check_network_hosts.py`; timeouts explícitos, límites de cuerpo JSON y de error, cancelación de streams sobredimensionados y validación de consultas/coordenadas/longitudes. El User-Agent es `SGI` (con URL del repositorio donde la política del proveedor lo exige).
- **Permisos:** Android declara exactamente `INTERNET`, `POST_NOTIFICATIONS`, `SCHEDULE_EXACT_ALARM`, `RECEIVE_BOOT_COMPLETED`, `REQUEST_INSTALL_PACKAGES`, `VIBRATE`, `USE_BIOMETRIC`, `ACCESS_COARSE_LOCATION` y `ACCESS_FINE_LOCATION`; iOS declara cámara, fotos, Face ID y ubicación en uso. Los permisos son opcionales y se piden en contexto; `check_permission_disclosure.py` falla si cambian sin documentarse.
- **Diagnósticos:** buffers acotados en memoria; sin envío a backend. El log legible solo existe en debug o con `SGI_INTERNAL_DIAGNOSTICS=true` (nunca en release distribuido). Los textos persistidos redactan rutas locales, credenciales de URL, coordenadas y términos de búsqueda, además de tokens Bearer. Los fallbacks de UI no muestran stacks técnicos.
- **Notificaciones:** canales Android separados para tareas, resumen diario, eventos (sonido/vibración/silencioso) y copia portable; el contenido puede verse en pantalla de bloqueo según el SO.

## 8. Cadena de suministro y release

- **Código y licencia:** cabeceras SPDX en código propio, `LICENSE` PolyForm-Noncommercial-1.0.0, `NOTICE`/`AUTHORS`, sin binarios ni secretos versionados.
- **Build:** obfuscación Dart y símbolos separados; `SGI_BUILD_COMMIT`/`SGI_BUILD_VERSION` inyectadas por los scripts/CI; fingerprint reproducible en `lib/core/provenance.dart` y `scripts/verify_provenance.py`; SBOM CycloneDX en CI.
- **Controles automáticos:** `scripts/checks/run_all.sh` (l10n, arquitectura, almacenamiento, fail-closed, backups, secretos, hosts, permisos, contraste, accesibilidad, tests estáticos, enlaces de docs, SPDX, toolchain, dependencias) y workflows de CI.
- **Bloqueante externo conocido:** la clave histórica de Google Custom Search sigue pendiente de revocación en Google Cloud. El historial del repositorio público está limpio y el árbol y el historial alcanzable no contienen la clave; la revocación externa sigue pendiente. Ver [PUBLIC_RELEASE_CHECKLIST.md](PUBLIC_RELEASE_CHECKLIST.md).

## 9. Respuesta a incidentes y reporte

- Vulnerabilidades: canal privado de [SECURITY.md](../SECURITY.md) (GitHub Security Advisory o correo), nunca issue público con datos sensibles.
- Si se sospecha compromiso de la clave privada del canal: rotar la identidad con la herramienta privada de firma, actualizar `officialFeedPublicKeys`, publicar feeds con la nueva clave y distribuir una build; conservar las copias cifradas de las claves.
- Si se expone una credencial de API del usuario: revocarla en el proveedor; las claves de cliente pueden extraerse de un dispositivo comprometido.
- Si se detecta un fallo de cifrado o backup: no publicar detalles explotables hasta que exista mitigación; conservar evidencia y evaluar impacto en datos personales bajo control del desarrollador (normalmente ninguno, porque no hay servidor).

## 10. Verificación rápida

```bash
bash scripts/checks/run_all.sh
python3 scripts/checks/check_network_hosts.py
python3 scripts/checks/check_permission_disclosure.py
python3 scripts/checks/check_storage_fail_closed.py
python3 scripts/checks/check_backup_limits.py
python3 scripts/checks/check_secrets.py
python3 scripts/checks/check_secrets.py --history --baseline scripts/checks/known_secret_fingerprints.txt
python3 scripts/check_dependency_vulnerabilities.py --baseline scripts/checks/known_dependency_advisories.txt
python3 scripts/verify_provenance.py --commit HEAD
```

Evidencia relacionada: [ARCHITECTURE.md](ARCHITECTURE.md), [PRIVACY_DATA_INVENTORY.md](PRIVACY_DATA_INVENTORY.md), [SGIENC03_DESIGN.md](SGIENC03_DESIGN.md), [AUTHENTICITY.md](AUTHENTICITY.md), [OFFICIAL_NOTIFICATIONS.md](OFFICIAL_NOTIFICATIONS.md), [TESTING.md](TESTING.md) y [RELEASE_CHECKLIST.md](RELEASE_CHECKLIST.md).

## 11. Revisión técnica de preparación para publicación (23-12-2026)

Revisión estática del código, configuración nativa, workflows, dependencias bloqueadas, árbol Git y referencias remotas alcanzables:

- **Sin vulnerabilidades críticas explotables identificadas en el código actual.** Los controles de cifrado, backups, ZIP, canal firmado, actualización Android, Keychain/Keystore y red se mantienen según lo descrito en este documento. Verificación local (versión 8.0.3+1798138926): `flutter gen-l10n`, `flutter analyze --no-fatal-infos` (salida 0, solo avisos informativos de deprecación) y `flutter test --no-pub` pasan en verde; `run_all.sh` pasa con el parser tree-sitter instalado y los escaneos de secretos en árbol e historial dan 0 coincidencias. Los detalles de recuento están en [TESTING.md](TESTING.md).
- **Bloqueante crítico externo:** revocación de la clave histórica de Google Custom Search en Google Cloud (el historial alcanzable está limpio; la credencial no se invalida al borrar commits).
- **Riesgos operativos de publicación:** no publicar copias de la carpeta local con archivos ignorados (`private/`, `android/key.properties`, `dist/`, `temp/`). El repositorio público usa un historial limpio con un único commit raíz; no publicar copias privadas de historiales anteriores.
- **Cadena de suministro/CI:** `branch-check.yml` cubre ramas de trabajo y `ci.yml` ejecuta el gate completo (secretos en historial, OSV, SBOM, tests y builds de comprobación) en `main`/`master`/`desarrollo` y PRs.
- **Riesgos residuales bajos documentados:** aceptación de formatos legacy v1/v2 y journal v1 por compatibilidad; el intento de commit de recuperación de clave se registra antes de instalar la clave y se descarta si la clave instalada no coincide; comprobaciones automáticas del canal firmado (lecturas públicas sin contenido del usuario) reflejadas en la política e inventario de privacidad.
- **Endurecimiento aplicado el 24-12-2026:** la importación XLSX deja de confiar en el tamaño expandido declarado en la cabecera ZIP y valida el tamaño real con un sink acotado (con prueba de cabecera falsificada); `SgiHttp` exige HTTPS, limita los cuerpos de error a 64 KiB y cancela streams sobredimensionados en descargas y caché de imágenes; el manifiesto de actualización exige el certificado oficial de firma Android fijado en el binario; los diagnósticos redactan también consultas de búsqueda, coordenadas y direcciones; los checkouts de CI no persisten credenciales; el chequeo OSV cubre Pub y npm.
- **Decisiones manuales pendientes:** validación en dispositivos reales de las APK firmadas, revocación externa de la clave histórica y revisión de marca/proveedores; los textos legales v2.2 están aprobados e incluidos en la app; la distribución es APK directa por GitHub Releases con secret scanning y push protection activos. Ver [PUBLIC_RELEASE_CHECKLIST.md](PUBLIC_RELEASE_CHECKLIST.md) y [RELEASE_CHECKLIST.md](RELEASE_CHECKLIST.md).