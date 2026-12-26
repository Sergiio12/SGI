# SGI · lista de verificación para publicación de release (APK directa)

Esta lista cubre la distribución actual: **repositorio público en GitHub y APK firmadas en la sección Releases**. No equivale a una certificación, pentest ni aprobación de terceros. Para revisar la apertura del repositorio usa la [checklist de publicación pública](PUBLIC_RELEASE_CHECKLIST.md).

Los textos legales vigentes son la [Política de privacidad](PRIVACY_POLICY.md) ([EN](PRIVACY_POLICY_EN.md)), el [Aviso legal](LEGAL_NOTICE.md) ([EN](LEGAL_NOTICE_EN.md)) y los [Términos de uso del binario oficial](EULA_BINARIOS.md) ([EN](EULA_BINARIOS_EN.md)), versión 2.2 (24 de diciembre de 2026), incluidos en la app y legibles desde **Ajustes → Acerca de → Legal** (español auténtico y traducciones al inglés de cortesía).

## Decisiones y datos del titular

- [x] Identidad de los textos: `Sergio Asensio Rodríguez`, persona física no empresaria; proyecto personal gratuito y sin ánimo de lucro. Los textos de privacidad solo incluyen su nombre y el correo de contacto.
- [x] Correo público de soporte y privacidad: `sergiioar@protonmail.com`.
- [x] Política de conservación del correo de soporte (máximo 12 meses), bases jurídicas y papel del titular respecto a los datos locales (Política de privacidad v2.2).
- [x] Textos legales v2.2 aprobados por el titular, incluidos en la app y enlazados en **Ajustes → Acerca de → Legal**.
- [x] Decisión de distribución: **solo APK directa desde GitHub Releases del repositorio oficial**.
- [x] Política de privacidad publicada en el propio repositorio público: https://github.com/Sergiio12/SGI/blob/main/docs/PRIVACY_POLICY.md
- [ ] Revisión recomendada por un abogado de privacidad, consumo y propiedad intelectual antes de difundir ampliamente las APK (no bloquea técnicamente).
- [ ] Resolver los riesgos de proveedores revisados en [PROVIDER_TERMS_REVIEW.md](PROVIDER_TERMS_REVIEW.md): crédito por imagen de Wikimedia Commons, endpoint no oficial de IMDb, caché/endpoint configurable de teselas OSM y atribución literal/logo de TMDB.
- [ ] Decidir la estrategia de marca «SGI» (búsqueda formal OEPM/EUIPO/TMview y registro, convivencia o cambio de nombre).
- [ ] Revocar la credencial histórica de Google Custom Search en Google Cloud, revisar su uso/cuota/facturación y restringir cualquier clave nueva (intervención manual del titular).

## Controles incluidos en el código (verificados)

- [x] Cifrado local AES-256-GCM (`SGIENC03`), clave de 256 bits en almacén seguro, migración autenticada desde formatos antiguos y fallo cerrado.
- [x] Copia portable con PBKDF2-HMAC-SHA256 (600.000 iteraciones) + AES-GCM, inventario autenticado v3 y compatibilidad v1/v2; copias internas cifradas (7 máx., 256 MiB); exportación legible ZIP con confirmación.
- [x] Importación CSV/XLSX local (8 MiB, 5.000 filas, preflight ZIP 64 MiB/4.096 entradas) con rollback atómico; Finanzas con presupuestos, recurrencias y patrimonio.
- [x] Canal oficial firmado Ed25519 (schema 2; serial de schema 1 ignorado), caché cifrada, control remoto y política de actualización; el manifiesto APK solo se aplica en Android.
- [x] **Actualización directa APK:** la app descarga la APK del manifiesto firmado, verifica tamaño, SHA-256, paquete, `versionCode` y certificado (Dart y Kotlin) y, en Android 8+, pide autorizar la instalación de apps desconocidas antes de abrir el instalador del sistema. Declara `REQUEST_INSTALL_PACKAGES`; nunca instala en silencio ni borra datos.
- [x] Notificaciones locales sin permiso al arrancar; permisos opcionales pedidos en contexto; Android declara `INTERNET`, notificaciones, alarmas exactas, arranque, vibración, biometría, ubicación y `REQUEST_INSTALL_PACKAGES`, documentados en [PRIVACY_DATA_INVENTORY.md](PRIVACY_DATA_INVENTORY.md).
- [x] Backups Android excluidos (`allowBackup="false"`), red solo HTTPS, manifiesto de privacidad iOS sin seguimiento.
- [x] Licencia PolyForm Noncommercial 1.0.0, cabeceras SPDX, procedencia embebida (`SGI_BUILD_COMMIT`/`SGI_BUILD_VERSION`), SBOM CycloneDX y símbolos fuera de Git.
- [x] Build directo: `scripts/build_release_apk.sh` genera APK firmadas y ofuscadas por ABI (arm64-v8a, armeabi-v7a, x86_64), SBOM y `build/SHA256SUMS`.
- [x] Legal v2.2 y visor de licencias externas incluidos en la app; capturas de ayuda regeneradas con la UI actual.
- [x] Suite local: `flutter gen-l10n`, `flutter analyze --no-fatal-infos` (0 errores/warnings; 367 avisos informativos), `flutter test --no-pub` (1.670 tests en verde) y `bash scripts/checks/run_all.sh` completos.

## Bloqueantes antes de difundir una release

### Seguridad, legal y privacidad

- [ ] Revocar la clave histórica de Google Custom Search en Google Cloud (historial de Git ya limpio; la limpieza no invalida la credencial).
- [x] Sin secretos, keystores, `key.properties`, `.env`, símbolos ni binarios en el árbol versionado; `git status` limpio y `check_secrets.py` con 0 patrones en árbol e historial.
- [x] Política de privacidad (ES/EN), aviso legal y términos del binario v2.2 publicados en el repositorio y enlazados en la app.
- [ ] Revisar los riesgos de proveedores externos (Wikimedia, IMDb, OSM/Nominatim, TMDB) antes de promocionar la APK fuera del repositorio.
- [ ] Revisión de marca «SGI» OEPM/EUIPO/TMview y decisión de nombre.

### Validación técnica y de dispositivos

- [x] Verificación local sobre el árbol de release: `flutter gen-l10n`, `flutter analyze --no-fatal-infos`, `flutter test --no-pub` (1.670 tests), `run_all.sh` completo con parser tree-sitter, OSV sin vulnerabilidades conocidas y `check_secrets.py` limpio.
- [x] `CI` y `Branch check` en verde sobre el commit publicado (`static-checks`, `analyze`, `test`, `build-android`, `build-windows` y `build-ios`, con `build-ios` en `macos-15-intel`); consultar los runs en la pestaña Actions.
- [x] APK firmadas y ofuscadas compiladas con `scripts/build_release_apk.sh` desde el commit `85430b2` (8.0.3+1798138926); `apksigner verify` v2+v3 correcto, huella `fd0e402e…`, minSdk 24, targetSdk 36, versionCodes `1798140926` (arm64-v8a), `1798139926` (armeabi-v7a) y `1798142926` (x86_64); APK, `.sha256`, SBOM y `SHA256SUMS` en `05-entregables/release-8.0.3/`.
- [x] Manifiesto fusionado final de las APK revisado: permisos esperados, `allowBackup=false`, `usesCleartextTraffic=false`, sin claves de API ni secretos embebidos.
- [ ] Probar instalación y arranque en dispositivo Android real (API 31+ y, si es posible, 24): abrir APK desde el navegador, autorizar apps desconocidas, conservar datos al actualizar sobre una versión anterior y comprobar la huella de firma.
- [ ] Probar la actualización directa: descarga de una APK nueva desde el manifiesto firmado, verificación de integridad, apertura del ajuste de apps desconocidas en Android 8+ e instalación tras conceder permiso; rechazo de una APK manipulada.
- [ ] Probar notificaciones, alarmas exactas/inexactas, permisos, backups internos/portables y restauración, importación CSV/XLSX, exportación legible ZIP, recordatorio de copia portable y bloqueo/biometría en dispositivo real.
- [ ] Publicar los cuatro archivos firmados de `channel/` (`notifications.json`, `announcement.json`, `update-manifest.json`, `app-config.json`) con la herramienta privada del mantenedor para activar avisos, control remoto y actualizaciones firmadas; hasta entonces esas funciones permanecen inertes y las actualizaciones son descargas manuales desde Releases.
- [x] Release `v8.0.2` publicada previamente con assets estables (`sgi-android-<abi>.apk`, `.apk.sha256`) y SBOM; los enlaces `/releases/latest/download/` del README son los mismos nombres estables para `v8.0.3`.
- [ ] Publicar la release `v8.0.3`: subir las APK estables, sus `.sha256`, `sbom-8.0.3.cdx.json` y `SHA256SUMS` de `05-entregables/release-8.0.3/` a GitHub Releases y comprobar la descarga sin autenticación.

## Publicación de la release en GitHub

- [x] Versión estable en `pubspec.yaml`: `8.0.3+1798138926`, `assets/changelog.json` actualizado y árbol limpio tras el commit `85430b2`.
- [x] Ejecutar `bash scripts/build_release_apk.sh` desde el commit `85430b2` y guardar en privado los símbolos de ofuscación en `08-copias-seguridad/2026-12-24_simbolos-ofuscacion-android-8.0.3-85430b2-apk/`.
- [ ] Crear el tag `v8.0.3` sobre el commit `85430b2` y subir las APK a GitHub Releases con nombres estables (`sgi-android-<abi>.apk`, su `.sha256`, `sbom-8.0.3.cdx.json` y `SHA256SUMS`).
- [ ] Notas de release con novedades, requisitos (Android 7.0+, API 24), huella SHA-256 del certificado (`fd0e402e72acae31a1e7683a327107888865aee84b6c1670afd073e67f35deed`), hashes, fingerprint de procedencia `e7d53df5521aea33`, enlace a la política de privacidad y aviso source-available (PolyForm Noncommercial, no open source).
- [ ] Enlaces de descarga del README comprobados tras publicar `v8.0.3` y `.sha256` disponibles.
- [ ] Mientras no se rote la clave de firma, mantener el keystore fuera de Git y con copia offline cifrada; perderlo impide publicar actualizaciones instalables sobre la misma app.

## Condición de salida

No anunciar una release como estable hasta completar los controles de seguridad y las pruebas en dispositivo, verificar las APK publicadas y mantener los riesgos externos (clave histórica, marca y proveedores) bajo seguimiento documentado.