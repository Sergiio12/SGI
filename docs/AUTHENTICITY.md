# Autenticidad de la app, actualizaciones y firma

**Estado:** controles de cliente y cadena de firma implementados en el repositorio. La distribución actual es **APK directa desde la sección Releases de este repositorio**. **Revisión:** 24 de diciembre de 2026. Para el modelo de amenazas completo, ver [SECURITY_MODEL.md](SECURITY_MODEL.md).

## 1. Qué prueba cada capa

| Capa | Mecanismo | Qué demuestra |
|---|---|---|
| Código fuente | Licencia PolyForm Noncommercial 1.0.0, cabeceras SPDX, procedencia en `lib/core/provenance.dart` | Autoría declarada y términos de uso del código |
| Binario APK | Firma APK Signature Scheme v2 + v3 con la clave de release del proyecto | Integridad del paquete y continuidad entre versiones |
| Canal oficial firmado | Sobres Ed25519 (`SignedEnvelope` schema 2) para avisos, anuncios, política de actualización y control remoto | Que el contenido lo firmó el mantenedor y no se ha alterado ni reproducido |
| Descarga de actualización | Verificación de tamaño, SHA-256, paquete, `versionCode` y certificado antes de abrir el instalador | Que solo una APK legítima del proyecto llega al instalador del sistema |
| Procedencia de build | `SGI_BUILD_COMMIT` y `SGI_BUILD_VERSION` inyectados por `scripts/build_release_apk.sh`; fingerprint SHA-256 reproducible | Relación entre un commit y un binario publicados |

## 2. Canal oficial firmado

Archivos en `channel/` del repositorio público `Sergiio12/SGI` (o en un canal HTTPS propio configurado en Ajustes):

- `notifications.json`: avisos oficiales del desarrollador.
- `announcement.json`: avisos `#MAJOR`/`#MINOR` de cambios importantes.
- `update-manifest.json`: política de actualización para Android (`optional`, `recommended` o `mandatory`, mínimo soportado, revocados y `mandatoryFrom`).
- `app-config.json`: mantenimiento global y módulos desactivados (`dashboard` siempre disponible).

La app verifica la firma Ed25519 con la clave pública de `lib/config/official_feed_keys.dart`, exige `issuedAt` válido, serial positivo y monótono en schema 2, y rechaza claves desconocidas, firmas inválidas o reutilización de serial con contenido distinto. Los sobres schema 1 heredados solo se aceptan por su `payload` y su serial no autenticado se ignora; los feeds que exigen serial (control remoto y manifiesto de actualización) rechazan schema 1. La caché local se guarda cifrada y se vuelve a verificar al cargar; sin clave configurada la app falla cerrada y las builds release ignoran el escape hatch de feeds sin firma.

La herramienta privada de firma **no forma parte de este repositorio**; el repositorio solo incluye la clave pública.

## 3. Actualizaciones directas y verificación de APK

- **Política:** `update-manifest.json` declara `latestBuild`, `latestVersion`, `minSupportedBuild`, `sizeBytes`, `sha256`, URL HTTPS de descarga, `signerSha256`, política y lista de versiones revocadas. Las políticas `optional`/`recommended` muestran un aviso descartable durante 24 h desde la primera detección y después bloquean; `mandatory`, build revocado, build por debajo del mínimo o vencimiento de `mandatoryFrom` bloquean de inmediato.
- **Descarga y verificación:** la app descarga la APK por HTTPS con límites de tamaño y de cuerpos de error, comprueba tamaño y SHA-256 en Dart, exige que el manifiesto firmado declare el certificado oficial de firma Android fijado en el binario (`UpdatePolicyService.officialSignerSha256`) y repite la verificación nativa en Kotlin (tamaño, SHA-256, paquete `es.sgi.system`, `versionCode` y certificado de firma) antes de abrir el instalador del sistema. En Android 8 o superior, si el sistema exige autorizar la instalación de apps desconocidas para SGI, la app abre ese ajuste y solo continúa tras concederlo.
- **Sin instalación silenciosa:** la app nunca instala una APK por su cuenta ni borra datos locales durante la actualización; el usuario confirma siempre en el instalador del sistema.
- **Alternativa manual:** las APK también pueden descargarse manualmente desde GitHub Releases; los enlaces estables y los `.sha256` están en el README.
- **iOS y escritorio:** no aplican el manifiesto APK de Android; si se compilan, se actualizan por su propio canal de distribución.

## 4. Firma de la APK

- Esquema: APK Signature Scheme v2 y v3, un único firmante, clave RSA 4096.
- Certificado de firma del proyecto (SHA-256): `fd0e402e72acae31a1e7683a327107888865aee84b6c1670afd073e67f35deed`. El cliente Android fija esta huella en `lib/services/update_policy_service.dart` (`officialSignerSha256`) y rechaza cualquier manifiesto firmado que declare otra; cambiar de certificado exige publicar antes una app con la nueva huella.
- Paquete `es.sgi.system`; todas las APK publicadas (cualquier ABI) usan la misma clave para que las actualizaciones se instalen sobre la versión anterior conservando los datos.
- Verificación recomendada por el usuario antes de instalar: `apksigner verify --print-certs sgi-android-arm64-v8a.apk` y comprobar que coincide con la huella publicada en las notas de la release.

## 5. Procedencia y SBOM

- `scripts/build_release_apk.sh` inyecta `SGI_BUILD_COMMIT` (commit completo) y `SGI_BUILD_VERSION` (`pubspec.yaml`), ofusca Dart con `--obfuscate` y separa símbolos con `--split-debug-info`.
- El fingerprint de autoría se calcula en la app y puede reproducirse con `python3 scripts/verify_provenance.py`; se incluye en las notas de la release.
- El SBOM CycloneDX se genera al compilar cada release y se adjunta a la GitHub Release junto con `SHA256SUMS`.
- Los símbolos de ofuscación se conservan en almacenamiento privado del mantenedor y nunca se publican.

## 6. Verificación práctica antes de publicar

1. **Build limpio:** ejecutar `bash scripts/build_release_apk.sh` sobre el commit etiquetado y comprobar `apksigner verify` y `aapt2 dump badging`/`permissions`.
2. **Manifiesto fusionado:** permisos esperados, `allowBackup=false`, `usesCleartextTraffic=false`, `extractNativeLibs=false` y `REQUEST_INSTALL_PACKAGES` presente; sin claves de API ni secretos. Comprobar que `officialSignerSha256` coincide con la huella real de la APK publicada.
3. **Canal firmado:** los cuatro archivos de `channel/` validan firma, serial creciente y coherencia entre sí (cuando estén publicados).
4. **Actualización directa:** descarga de una APK nueva, rechazo de una APK manipulada y flujo de autorización de apps desconocidas en Android 8+.
5. **Procedencia y hashes:** guardar fingerprint, digests SHA-256 y SBOM en las notas de la release; no adjuntar símbolos privados.

## 7. Acciones externas pendientes

- Crear el tag `v8.0.3` y publicar en GitHub Releases las APK firmadas de `05-entregables/release-8.0.3/` con sus `.sha256`, `sbom-8.0.3.cdx.json` y `SHA256SUMS` (build local ya verificada).
- Publicar los cuatro archivos firmados de `channel/` con la herramienta privada del mantenedor para activar avisos, control remoto y actualizaciones firmadas.
- Completar las pruebas en dispositivo real descritas en [RELEASE_CHECKLIST.md](RELEASE_CHECKLIST.md).
- Revocar la credencial histórica de Google Custom Search descrita en [PUBLIC_RELEASE_CHECKLIST.md](PUBLIC_RELEASE_CHECKLIST.md); el historial de Git se mantiene limpio.