# Proveniencia y prueba de autoría — SGI

> Cómo demostrar criptográficamente que el código es tuyo, sin backdoors ocultos.

## Principio

Insertar una «clave oculta» o comportamiento encubierto en el código para reclamar autoría es una **mala idea**: es detectable con `grep`, `strings` o análisis de binario, destruye la confianza y no prueba nada legalmente ante un juez. Este proyecto usa **proveniencia verificable y declarada**, no esteganografía.

## Mecanismos existentes

- **Copyright + SPDX** en los archivos propios: `SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez` y `SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0`.
- **`LICENSE`, `NOTICE`, `AUTHORS`:** declaran titularidad y licencia en la raíz.
- **Historial Git:** cada commit es prueba temporal; los tags `vX.Y.Z` marcan las releases.
- **`lib/core/provenance.dart`:** módulo visible y auditable con las constantes de autoría y el fingerprint del build:
  - `SGI_BUILD_COMMIT` y `SGI_BUILD_VERSION` se inyectan al compilar con `scripts/build_release_apk.sh`.
  - `SgiProvenance.fingerprint()` calcula un SHA-256 reproducible de autor, repositorio, licencia, commit y versión.
  - Se muestra en **Ajustes → Acerca de → Detalles técnicos** y puede copiarse con el diagnóstico de soporte.
  - No exfiltra datos, no contacta servidores y no oculta comportamiento.
- **SBOM CycloneDX y `SHA256SUMS`:** se generan al construir cada release y se adjuntan a la GitHub Release junto con las APK.

El fingerprint no es una firma criptográfica del binario: permite reproducir la relación commit↔build, pero no sustituye a Git firmado ni a un depósito de propiedad intelectual. Para el modelo de seguridad completo, ver [SECURITY_MODEL.md](SECURITY_MODEL.md).

## Cómo demostrar autoría ante terceros

1. **Git firmado:** configura `git config commit.gpgsign true` con tu clave GPG/SSH y firma los tags: `git tag -s v8.0.3 -m "release"`. GitHub muestra «Verified».
2. **Registro de la propiedad intelectual:** depósito en Safe Creative, Registro Territorial de la Propiedad Intelectual o notario digital con el hash del repositorio.
3. **Transparencia CI:** las builds de CI publican SBOM y hashes; para releases se pueden añadir attestations de GitHub si se habilitan.
4. **Marca:** revisar y registrar «SGI» o un nombre distintivo si va a ser nombre comercial (ver [TRADEMARK_REVIEW.md](TRADEMARK_REVIEW.md)).
5. **Takedowns:** con lo anterior se pueden enviar reclamaciones de copyright a GitHub y otros servicios contra clones no autorizados.

## Qué NO hacer

- No añadir envíos de datos ocultos (`http.post` a servidores propios, identificadores de dispositivo, etc.).
- No insertar claves privadas en el binario (son extraíbles).
- No usar la ofuscación como prueba de autoría; es solo una medida disuasoria.

## Procedencia en cada release

`scripts/build_release_apk.sh` compila las APK firmadas y ofuscadas por ABI, inyecta `SGI_BUILD_COMMIT` y `SGI_BUILD_VERSION`, genera el SBOM CycloneDX y `SHA256SUMS`, y guarda los símbolos de ofuscación fuera de Git. Antes de publicar:

1. Ejecuta `python3 scripts/verify_provenance.py --commit <tag>` para obtener el fingerprint de autoría.
2. Incluye en las notas de la GitHub Release el fingerprint corto, el digest SHA-256 del SBOM y los SHA-256 de las APK.
3. Conserva los símbolos privados por versión exacta; no los adjuntes a la release.

## Verificación rápida para auditores

```bash
# 1) Fingerprint de autoría de un commit concreto
python3 scripts/verify_provenance.py --commit HEAD

# 2) Cabeceras SPDX en los archivos propios
python3 scripts/checks/check_spdx_headers.py

# 3) Integridad de las APK publicadas
sha256sum -c sgi-android-arm64-v8a.apk.sha256
```

El fingerprint y el SBOM permiten a cualquiera reproducir la relación entre el código publicado, el commit etiquetado y los binarios descargados.