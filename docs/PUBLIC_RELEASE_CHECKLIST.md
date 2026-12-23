# SGI · checklist para hacer público el repositorio

**Uso:** comprobar cada punto antes de cambiar la visibilidad a público y conservar la fecha. La distribución de la app es **solo APK firmada desde GitHub Releases de este repositorio**. Estado de referencia: 23 de diciembre de 2026.

## 1. Seguridad e historial

- [x] Historial reescrito a un único commit raíz limpio (23-12-2026), sin la clave histórica de Google, correos personales, datos personales de más, `.aiagents/`, `dist/`, referencias a tiendas ni herramientas internas.
- [x] Escaneo de secretos en árbol, historial y referencias remotas/PRs: 0 patrones (23-12-2026).
- [x] Sin `.jks/.keystore/.p12/.pfx/.env/key.properties/.apk/.ipa/.mobileprovision` versionados ni `channel/` inventado.
- [x] Purga previa en GitHub antes de publicar: runs, artifacts, cachés, secrets, variables y environments antiguos eliminados (23-12-2026).
- [ ] Revocación de la clave histórica de Google Custom Search en Google Cloud (acción externa del titular). No bloquea técnicamente la apertura de un repositorio ya limpio, pero debe cerrarse cuanto antes y documentarse.
- [x] Configurado en GitHub: secret scanning y push protection activos, Dependabot security updates y vulnerability alerts activos, protección de `main` (historial lineal, sin force-push ni borrado para el mantenimiento ordinario) y ramas/PRs de Dependabot obsoletos retirados.

## 2. Contenido y licencia

- [x] Licencia [PolyForm Noncommercial 1.0.0](../LICENSE) source-available (no OSI open source), explicada en README/ES, NOTICE, AUTHORS y LICENSING.
- [x] Aviso de no afiliación con Silicon Graphics International (HPE) en README/ES, Aviso legal y Términos del binario.
- [x] Textos legales v2.1 (política de privacidad ES/EN, aviso legal, términos del binario) aprobados, con solo nombre y correo del titular, incluidos en la app y enlazados desde **Ajustes → Acerca de → Legal**; URL pública: `https://github.com/Sergiio12/SGI/blob/main/docs/PRIVACY_POLICY.md`.
- [x] README.md y README.es.md renovados con banner, capturas reales, sección de descarga de APK, privacidad, arquitectura, inicio rápido y mapa de documentación.
- [x] Documentación revisada y enlazada; `check_doc_links.py` y el resto de `scripts/checks/run_all.sh` en verde.
- [x] Retirada la ruta de distribución en tiendas: código y dependencias de actualización de tienda, scripts de publicación, checks y referencias documentales eliminados; la app solo se distribuye como APK directa.
- [x] Material obsoleto eliminado del árbol (`assets/onboarding/`, borrador ECC/licencias y referencias sin uso).
- [ ] Revisar los riesgos de marca «SGI» y de proveedores (Wikimedia, IMDb, OSM/Nominatim, TMDB) antes de difundir el repositorio fuera de GitHub.

## 3. GitHub Release con APK

- [x] APK firmadas y ofuscadas por ABI generadas con `scripts/build_release_apk.sh` desde el commit raíz limpio y verificadas con `apksigner`/`aapt2`: v2+v3, un firmante `fd0e402e…`, minSdk 24, targetSdk 36, `REQUEST_INSTALL_PACKAGES` presente, `allowBackup=false`, `usesCleartextTraffic=false`; tamaños y SHA-256 en las notas de la release `v8.0.2`.
- [x] Tag `v8.0.2` y GitHub Release con assets estables: `sgi-android-arm64-v8a.apk`, `sgi-android-armeabi-v7a.apk`, `sgi-android-x86_64.apk`, sus tres `.sha256` y `sbom-8.0.2.cdx.json`. Retirados el tag, release y assets `v8.0.1`.
- [x] README con enlaces `/releases/latest/download/` comprobados sin autenticación.
- [x] Símbolos de ofuscación conservados solo en el workspace privado del mantenedor, fuera del repositorio y de Releases.
- [x] Notas de release con requisitos (Android 7.0+, API 24), hashes, huella del certificado `fd0e402e…`, fingerprint de procedencia, enlace a la política de privacidad y licencia source-available.

## 4. Configuración final del repositorio

- [x] `main` y `develop` apuntan al mismo commit raíz limpio; ramas y PRs de Dependabot antiguos cerrados y eliminados.
- [x] Visibilidad pública verificada sin autenticación: `https://api.github.com/repos/Sergiio12/SGI` devuelve 200, `private:false`, `visibility:public`.
- [x] Purga previa en GitHub: 0 runs, artifacts y cachés heredados; sin secrets/variables/environments antiguos. Los runs nuevos de CI generan sus propios artifacts (SBOM, cobertura y builds).
- [x] Topics configurados (`android`, `dart`, `encryption`, `flutter`, `local-first`, `offline-first`, `personal-organizer`, `privacy`).
- [x] `Branch check` en verde (run `51446763397`, commit `bb6a995`). `CI` (run `51446760919`, commit `bb6a995`): `static-checks`, `analyze`, `test`, `build-android` y `build-windows` en verde.
- [ ] `build-ios` en CI: el job quedó 15 min en cola sin runner macOS y fue cancelado en dos intentos; validar el build iOS cuando haya runner disponible.

## 5. Comprobaciones rápidas antes de pulsar «Make public»

```bash
git status --porcelain                   # vacío
python scripts/checks/check_secrets.py   # 0 patrones en árbol
python scripts/checks/check_secrets.py --history --baseline scripts/checks/known_secret_fingerprints.txt
bash scripts/checks/run_all.sh
```

Y, fuera del repositorio: purga de artifacts/cachés/runs en GitHub, ajustes de seguridad activados, release con APK publicado y enlaces del README comprobados.