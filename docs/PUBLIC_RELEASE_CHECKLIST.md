# SGI · checklist de publicación pública del repositorio

**Estado de referencia:** 24 de diciembre de 2026. La distribución de la app es **solo APK firmada desde GitHub Releases de este repositorio**.

## 1. Seguridad e historial

- [x] Repositorio público creado desde un historial limpio con un único commit raíz (`bb6a995`, 23-12-2026) y los commits posteriores de documentación; sin historial anterior, PRs, ramas, tags ni objetos de releases retiradas.
- [x] El archivo de trabajo anterior queda en un repositorio privado fuera de la vista pública.
- [x] Escaneo de secretos en árbol e historial alcanzable: 0 patrones.
- [x] Sin `.jks/.keystore/.p12/.pfx/.env/key.properties/.apk/.ipa/.mobileprovision` versionados ni `channel/` inventado.
- [x] Cero runs, artifacts, cachés, secrets, variables, environments, PRs y ramas heredados en el repositorio público.
- [ ] Revocación de la clave histórica de Google Custom Search en Google Cloud (acción externa del titular). El historial público no la contiene, pero la credencial debe invalidarse externamente.
- [x] Configurado en GitHub: secret scanning y push protection, Dependabot alerts y security updates, reporte privado de vulnerabilidades y protección de `main` (historial lineal, sin force-push ni borrado para el mantenimiento ordinario).

## 2. Contenido y licencia

- [x] Licencia [PolyForm Noncommercial 1.0.0](../LICENSE) source-available (no OSI open source), explicada en README/ES, NOTICE, AUTHORS y LICENSING.
- [x] Aviso de no afiliación con Silicon Graphics International (HPE) en README/ES, Aviso legal y Términos del binario.
- [x] Textos legales v2.2 (política de privacidad ES/EN, aviso legal, términos del binario) aprobados, con solo nombre y correo del titular, incluidos en la app y enlazados desde **Ajustes → Acerca de → Legal**; URL pública: `https://github.com/Sergiio12/SGI/blob/main/docs/PRIVACY_POLICY.md`.
- [x] README.md y README.es.md renovados con banner, capturas reales, descarga de APK, privacidad, arquitectura, inicio rápido, mapa de documentación y badge de CI.
- [x] Documentación revisada y enlazada; `check_doc_links.py` y el resto de `scripts/checks/run_all.sh` en verde.
- [x] Retirada la ruta de distribución en tiendas: código y dependencias de actualización de tienda, scripts de publicación, checks y referencias documentales eliminados; la app solo se distribuye como APK directa.
- [x] Material obsoleto eliminado del árbol (`assets/onboarding/`, borrador ECC/licencias y referencias sin uso).
- [ ] Revisar los riesgos de marca «SGI» y de proveedores (Wikimedia, IMDb, OSM/Nominatim, TMDB) antes de difundir el repositorio fuera de GitHub.

## 3. GitHub Release con APK

- [x] APK firmadas y ofuscadas por ABI generadas con `scripts/build_release_apk.sh` desde el commit `85430b2` (8.0.3+1798138926) y verificadas con `apksigner`/`aapt2`: v2+v3, un firmante `fd0e402e…`, minSdk 24, targetSdk 36, `REQUEST_INSTALL_PACKAGES` presente, `allowBackup=false`, `usesCleartextTraffic=false`; hashes y SBOM en `05-entregables/release-8.0.3/`.
- [ ] Tag `v8.0.3` y GitHub Release con assets estables: `sgi-android-arm64-v8a.apk`, `sgi-android-armeabi-v7a.apk`, `sgi-android-x86_64.apk`, sus tres `.sha256`, `sbom-8.0.3.cdx.json` y `SHA256SUMS` (pendiente de subida).
- [x] README con enlaces `/releases/latest/download/` estables (verificados con `v8.0.2`; apuntan automáticamente a `v8.0.3` al publicar la release).
- [x] Símbolos de ofuscación conservados solo en almacenamiento privado del mantenedor, fuera del repositorio y de Releases.
- [x] Notas de release con requisitos (Android 7.0+, API 24), hashes, huella del certificado `fd0e402e…`, fingerprint de procedencia, enlace a la política de privacidad y licencia source-available.

## 4. Configuración final del repositorio

- [x] `main` y `develop` apuntan al mismo commit; 0 PRs abiertas y 0 ramas antiguas.
- [x] Visibilidad pública verificada sin autenticación: `https://api.github.com/repos/Sergiio12/SGI` devuelve 200, `private:false`, `visibility:public`.
- [x] Topics configurados (`android`, `dart`, `encryption`, `flutter`, `local-first`, `offline-first`, `personal-organizer`, `privacy`) y descripción del repositorio.
- [x] `CI` (static-checks, analyze, test, build-android, build-windows, build-ios) y `Branch check` en verde sobre el commit publicado; consultar los runs en la pestaña Actions.

## 5. Comprobaciones rápidas

```bash
git status --porcelain                   # vacío
python scripts/checks/check_secrets.py   # 0 patrones en árbol
python scripts/checks/check_secrets.py --history --baseline scripts/checks/known_secret_fingerprints.txt
bash scripts/checks/run_all.sh
```

Fuera del repositorio: descargas de la release comprobadas sin autenticación, ajustes de seguridad activados y enlaces del README verificados.
