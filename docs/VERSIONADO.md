# Versionado de SGI

> **Canal de distribución actual:** APK firmadas publicadas en la sección **Releases** de este repositorio, generadas con `scripts/build_release_apk.sh`.

## Fuente de verdad y formatos

La versión vive en `pubspec.yaml` y sigue el formato de Flutter:

```text
MAJOR.MINOR.PATCH[-PRERELEASE]+BUILD_NUMBER
```

Versión declarada en este corte: `8.0.3+1798138926`.

- `BUILD_NUMBER` es numérico para Android/iOS, aumenta en cada bump de `scripts/bump_version.py` y debe ser único para cada artefacto publicado.
- El `versionCode` debe ser inferior a `2.100.000.000`; tanto el bumper como el validador de tags bloquean valores fuera de ese límite, y el validador también exige que el build supere releases anteriores.
- La versión de marketing estable usa tres componentes numéricos (`MAJOR.MINOR.PATCH`, por ejemplo `8.0.3`); el validador de tags rechaza prereleases como `-beta`.

Con el estado actual, `python scripts/bump_version.py patch` convertiría `8.0.3+1798138926` en `8.0.4+<timestamp actual>`: aumenta el PATCH y el build number.

## Script y creación de releases

`python scripts/bump_version.py` ofrece `auto`, `beta`, `patch`, `minor` y `major`:

```bash
python scripts/bump_version.py beta --dry-run  # previsualiza una versión beta
python scripts/bump_version.py beta            # incrementa PATCH, fija -beta y aumenta BUILD_NUMBER
python scripts/bump_version.py patch           # estable; desde beta quita -beta y aumenta BUILD_NUMBER
python scripts/bump_version.py minor           # incrementa MINOR, pone PATCH a 0 y aumenta BUILD_NUMBER
python scripts/bump_version.py major           # incrementa MAJOR, pone MINOR/PATCH a 0 y aumenta BUILD_NUMBER
python scripts/bump_version.py auto --dry-run  # usa el último mensaje y la rama actual
```

`auto` interpreta `#MAJOR` y `#MINOR` en el último commit; de lo contrario prepara una beta. En `main` o `master`, ese caso sin etiqueta se convierte en `patch` estable. En otras ramas genera beta.

El script **no se ejecuta automáticamente al hacer push**. Para publicar una versión:

1. Ejecuta el bump apropiado y revisa `pubspec.yaml`; la versión debe ser estable `MAJOR.MINOR.PATCH+BUILD_NUMBER`.
2. Publica y valida primero el código mediante los flujos normales de CI.
3. Crea un tag estable que coincida exactamente, por ejemplo `v8.0.0`, y envíalo a GitHub:

   ```bash
   git tag -a v8.0.0 -m "Release v8.0.0"
   git push origin v8.0.0
   ```

4. Antes de etiquetar, comprueba que el tag sea exactamente `vMAJOR.MINOR.PATCH`, que coincida con `pubspec.yaml`, que el build sea creciente frente a los tags estables anteriores y que el código pase los checks estáticos, `flutter analyze` y `flutter test`.
5. Sigue la [lista de verificación de release](RELEASE_CHECKLIST.md): ejecuta `bash scripts/build_release_apk.sh`, publica las APK por ABI con sus `.sha256` y el SBOM como assets de la GitHub Release `vX.Y.Z` y verifica los enlaces de descarga.

No se cambia automáticamente `pubspec.yaml` ni se publica por cada push a una rama. No reutilices ni muevas tags de release. Si cambias el tag o la versión tras publicar, crea una nueva versión SemVer y un build number mayor.

## Novedades de la versión (changelog)

La app muestra un modal con lo nuevo la primera vez que se abre un build que el usuario no tenía. El contenido **es el mensaje de los commits** de esa versión, para que lo que se lee en la app y lo que se lee en el historial digan lo mismo.

`assets/changelog.json` guarda una entrada por versión publicada (`version`, `build`, `date` y las notas). `scripts/generate_changelog.py` la escribe a partir del historial de Git:

```bash
python scripts/generate_changelog.py             # previsualiza la entrada
python scripts/generate_changelog.py --write     # escribe assets/changelog.json
python scripts/generate_changelog.py --since v2.1.15 --write
```

- Toma la versión y el build number de `pubspec.yaml`, así que el orden es: **primero el bump, después el changelog**.
- Las notas son los asuntos de los commits que entran en la versión (el cuerpo se muestra como detalle). Se descartan los commits que solo tocan el repositorio (`docs`, `chore`, `ci`, `test`).
- La entrada se escribe una sola vez por versión: repetirla la reemplaza, no la duplica.
- El modal solo aparece en una **actualización**: una instalación nueva marca su build como visto durante el onboarding, y a partir de ahí se ofrece el changelog de los builds que el usuario no tenía.

Si el contenido se edita a mano, el script no lo sobrescribe mientras la versión no cambie.

## Canal oficial firmado

El mantenedor administra la identidad Ed25519 y publica los archivos firmados en `channel/` del repositorio original público `Sergiio12/SGI` mediante una herramienta local privada **no incluida en este repositorio**, sin GitHub Actions y con plan gratuito:

| Archivo | Contenido |
|---|---|
| `channel/notifications.json` | Feed de avisos oficiales |
| `channel/announcement.json` | Aviso del último cambio `#MAJOR`/`#MINOR` |
| `channel/update-manifest.json` | Manifiesto firmado de versión y política de actualización |
| `channel/app-config.json` | Control remoto: mantenimiento y módulos desactivados |

La app lee por defecto `https://raw.githubusercontent.com/Sergiio12/SGI/HEAD/channel/` y verifica los sobres `SignedEnvelope` schema 2 (de schema 1 heredado solo acepta el payload y ignora su serial no autenticado) con la clave pública Ed25519 incluida en `lib/config/official_feed_keys.dart` (`sgi-39ec97eb35823b21`), serial monótono anti-replay en schema 2 y caché cifrada reverificada al cargar. El repositorio original debe ser público para lectura/descarga anónima. Los detalles operativos públicos están en [OFFICIAL_NOTIFICATIONS.md](OFFICIAL_NOTIFICATIONS.md), [ARCHITECTURE.md](ARCHITECTURE.md) y [AUTHENTICITY.md](AUTHENTICITY.md).

### Avisos remotos de cambios importantes (#MAJOR/#MINOR)

- Cada commit nuevo posterior al commit instalado con `#MAJOR` o `#MINOR` se detecta con la API pública de GitHub (`/repos/Sergiio12/SGI/compare/...`).
- El proceso de publicación bloquea firmar o publicar un manifiesto/release con política distinta de `mandatory` mientras haya un commit `#MAJOR/#MINOR` pendiente y exige aplicar la política obligatoria al manifiesto.
- La app aplica el bloqueo por commit etiquetado **solo si el manifiesto firmado ya anuncia una actualización disponible**; así un push no deja usuarios atrapados indefinidamente esperando la release. En cuanto existe el manifiesto con la nueva versión, el bloqueo es efectivo.
- El aviso `channel/announcement.json` se publica con la misma firma y serial desde la herramienta privada del mantenedor; contiene el texto del commit, que se publica en un repositorio público. No escribas secretos ni datos privados en el mensaje de un commit etiquetado.
- El aviso no vinculante se puede cerrar o desactivar para siempre en Ajustes → Notificaciones → Novedades de la app. El último aviso visto, la última comprobación y la preferencia se guardan en los ajustes cifrados del dispositivo.

El workflow antiguo `official-notifications.yml` ya no publica: solo valida el JSON fuente. La publicación firmada se realiza fuera de este repositorio con la herramienta privada del mantenedor.

## Manifiesto firmado de actualización y políticas

El manifiesto declara `schema`, `channel`, `latestVersion`, `latestBuild`, `minSupportedVersion`, `minSupportedBuild`, `policy` (`optional`/`recommended`/`mandatory`), `mandatoryFrom`, `downloadUrl`, `sizeBytes`, `sha256`, `notes`, `reason`, `publishedAt`, `apkAssetName`, `packageName`, `signerSha256` y `revokedVersionCodes`. Describe una APK Android y su gate solo se ejecuta en Android; iOS y escritorio no aplican este manifiesto.

- La app verifica firma, clave conocida, serial monótono, coherencia de versiones, `packageName == es.sgi.system`, certificado de firma, URL HTTPS, SHA-256 y nombre de asset seguro; guarda la última copia verificada y la reverifica al cargar.
- **Obligatoria:** bloquea de inmediato con una pantalla no descartable que dirige al instalador oficial cuando `policy == mandatory`, el build está en `revokedVersionCodes`, `installedBuild < minSupportedBuild` o venció `mandatoryFrom`. La app no instala APK silenciosamente ni borra datos locales.
- **Opcional/recomendada:** muestra un aviso descartable. La primera vez que se detecta pendiente se guarda el inicio de una ventana de **24 h**; al agotarse, el aviso pasa a bloqueante y no descartable.
- La caché cifrada y el serial aceptado se conservan ante fallos de red o validación (fail-open con la última copia válida) y no desbloquean una política obligatoria ya conocida.
- Detalles y esquema completo en [AUTHENTICITY.md](AUTHENTICITY.md).

## Release directa y actualización de las instalaciones

- Un push a `main` o a una rama de trabajo activa CI; no publica una versión a usuarios. La distribución se hace publicando las APK firmadas como assets de GitHub Releases.
- Los usuarios descargan la APK de `https://github.com/Sergiio12/SGI/releases/latest` (nombres estables `sgi-android-<abi>.apk` y su `.sha256`). Instalar una versión nueva con la misma clave de firma conserva los datos cifrados.
- La actualización dentro de la app usa el manifiesto firmado (`channel/update-manifest.json`): descarga la APK, verifica tamaño, SHA-256, paquete, `versionCode` y certificado y, en Android 8+, pide autorizar la instalación de apps desconocidas antes de abrir el instalador del sistema. Nunca instala en silencio ni borra datos.
- iOS, macOS, Windows y Linux pueden compilarse desde el código fuente; solo Android se distribuye como APK precompilada.

## Credenciales de firma

La distribución actual es local: `scripts/build_release_apk.sh` lee la firma de `android/key.properties` (ignorado por Git) o de las variables `ANDROID_KEYSTORE_PATH`, `ANDROID_KEYSTORE_PASSWORD`, `ANDROID_KEY_ALIAS` y `ANDROID_KEY_PASSWORD`. No guardes el keystore ni las contraseñas en Git ni en logs; conserva una copia offline cifrada. El build no inyecta claves de API de terceros: cada usuario configura las suyas en Ajustes.

CI (`ci.yml` y `branch-check.yml`) no firma releases ni publica: comprueba estática, análisis, tests y builds de comprobación. Las APK firmadas se compilan localmente con `scripts/build_release_apk.sh` y se publican en GitHub Releases.

## Símbolos y artefactos

Android/iOS se construyen con `--obfuscate` y `--split-debug-info`. Los símbolos se guardan en almacenamiento privado del mantenedor y no se adjuntan a las releases públicas. Respáldalos por versión exacta y prueba la simbolicación de errores antes de depender de ellos.

## EULA y distribución legal

`LICENSE` regula el código fuente y permite distribuir copias (también modificadas) para fines no comerciales conservando la licencia y los avisos. Los [términos del binario](EULA_BINARIOS.md) (v2.2) cubren la app distribuida y preservan los derechos imperativos de consumo; la [política de privacidad](PRIVACY_POLICY.md) (v2.2) describe el tratamiento. Antes de una difusión amplia, revisa ambos textos con un abogado y decide si la app necesita una pantalla de aceptación/registro de términos.

## Procedencia del release en CI

La release directa se prepara localmente: `scripts/build_release_apk.sh` genera las APK por ABI, el SBOM CycloneDX y `build/SHA256SUMS`, y `python3 scripts/verify_provenance.py` calcula el fingerprint de autoría del commit para las notas de la GitHub Release. Ver [PROVENANCE.md](PROVENANCE.md).

## Firma de commits y tags (procedencia)

Para que la autoría sea demostrable ante terceros, cada release debe ir firmado. GitHub muestra "Verified" y el fingerprint queda ligado a una identidad.

```bash
# 1) Clave GPG (o SSH) para firmar
gpg --full-generate-key
gpg --armor --export <KEY_ID>          # súbela a GitHub > Settings > SSH and GPG keys

# 2) Firma automática en este repo
git config commit.gpgsign true
git config user.signingkey <KEY_ID>
git config tag.gpgSign true

# 3) Tag de release firmado (debe coincidir con pubspec.yaml)
python3 scripts/bump_version.py patch
git tag -s v8.1.0 -m "SGI 8.1.0"
git push origin v8.1.0
```

Comprueba y publica el fingerprint del release:

```bash
python3 scripts/verify_provenance.py --commit "$(git rev-parse v8.1.0^{commit})"
python3 scripts/generate_sbom.py --output build/sbom.json
```

Añade ambos valores (fingerprint corto y hash del SBOM) a las notas del release de GitHub. Cualquiera puede reproducirlos sin acceso a tu equipo.

El SBOM y los hashes se generan al compilar la APK de release y se adjuntan a la GitHub Release.

## Flujo de release en una vista

| Paso | Acción | Evidencia / resultado |
|---|---|---|
| 1 | Bump con `python scripts/bump_version.py ...` | `pubspec.yaml` con versión/build nuevos; sin tag aún |
| 2 | Tests, análisis, checks y builds de rama | CI/validación local; corregir antes de etiquetar |
| 3 | Changelog `python scripts/generate_changelog.py --write` | `assets/changelog.json` actualizado para el modal de novedades |
| 4 | Tag firmado `vX.Y.Z` coincidente | `git tag -s vX.Y.Z` sobre el commit verificado |
| 5 | Verificación previa | Cerrar [RELEASE_CHECKLIST.md](RELEASE_CHECKLIST.md) y revisión recomendada |
| 6 | Build/subida de la release | `bash scripts/build_release_apk.sh` y subida de las APK por ABI + `.sha256` + SBOM a GitHub Releases con nombres estables (`sgi-android-<abi>.apk`) |
| 7 | Publicación de canal/manifiesto | Herramienta privada del mantenedor (fuera del repositorio); APK en GitHub Releases; SBOM/fingerprint en notas |
| 8 | Post-release | Verificar descargas/actualización, guardar símbolos privados y registrar decisiones |

## Artefactos, nombres y custodia

- **No se versionan binarios** en Git: APK/IPA/PDF, símbolos, `dist/`, `.env`, keystores y credenciales quedan fuera del árbol. Las APK firmadas se adjuntan a GitHub Releases.
- El paquete de la app es `es.sgi.system`; el manifiesto de actualización se emite para Android y el `applicationId`/certificado deben coincidir con la APK subida al canal directo.
- La APK local de prueba puede residir en `dist/` (ignorado por Git), pero antes de generar una nueva APK conviene confirmar que el árbol/commit corresponde al código real (la build inyecta `SGI_BUILD_COMMIT`/`SGI_BUILD_VERSION`).
- Los símbolos de ofuscación se guardan por versión/build exactos en almacenamiento privado y no se adjuntan a releases públicos.
- El certificado de firma es la clave de firma de release local (SHA-256 `fd0e402e72acae31a1e7683a327107888865aee84b6c1670afd073e67f35deed`); todas las releases y `signerSha256` del manifiesto de actualización deben usar ese mismo certificado.
- Cada release publicada debe conservar SHA-256 de los artefactos, fingerprint de procedencia, digest del SBOM y notas de cambios; la herramienta privada de release registra historial y transacciones recuperables.

## Resolución de problemas de release

- **La APK no se instala o Android la rechaza:** revisa `versionCode` creciente, firma con `apksigner`, certificado coincidente con la versión instalada, permiso de instalación de apps desconocidas y que el paquete sea `es.sgi.system`. `scripts/build_release_apk.sh` valida tamaño, SHA-256, `versionName`/`versionCode` y certificado antes de publicar.
- **No se puede actualizar sobre una instalación anterior:** confirma que ambas APK están firmadas con el mismo certificado (`fd0e402e…`) y que el `versionCode` sube; desinstalar borra los datos locales no copiados.
- **Actualización directa bloqueada o rechazada:** revisa firma/serial del manifiesto, `minSupportedBuild`, `mandatoryFrom`, lista de revocados, URL HTTPS, tamaño, SHA-256 y certificado del APK; la herramienta privada de release permite verificar el manifiesto y su diagnóstico.
- **Canal no se actualiza en la app:** confirma que el repositorio original es público, la ruta `channel/` contiene los cuatro archivos firmados, la URL configurada es HTTPS válida y que la app no está usando una caché caducada; al cambiar de URL se limpian cachés y seriales.
- **Bloqueo de GitHub Actions:** el titular debe resolver facturación/límite; no aprobar releases basándose solo en checks locales.

## Qué NO hace SGI para "marcar" su código

No hay marcas de agua ocultas, claves incrustadas ni telemetría de comprobación. Ver [PROVENANCE.md](PROVENANCE.md): la procedencia se apoya en `LICENSE`/`NOTICE`/SPDX, Git firmado, SBOM y el fingerprint público que muestra la pantalla Ajustes > Acerca de.