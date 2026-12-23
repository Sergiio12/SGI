# Diseño SGIENC03 — espacio de nonces ampliado

> **Implementada el 2026-11-18; revisada el 2026-12-21.** Este documento describe el diseño que se ejecutó; el estado operativo está en [ARCHITECTURE.md](ARCHITECTURE.md), el modelo de amenazas en [SECURITY_MODEL.md](SECURITY_MODEL.md) y el formato vigente en la app es SGIENC03. La migración 01/02→03 corre en el arranque siguiente a actualizar.

## 1. Problema

`SecureDataCipher` (SGIENC01/SGIENC02) construye el nonce de cada bloque GCM
como **prefijo aleatorio de 8 bytes + contador de 32 bits del bloque**
(`lib/services/security/secure_data_cipher.dart:26,140,628`). El prefijo es
aleatorio por escritura bajo una clave maestra de instalación.

Con prefijos de 64 bits la probabilidad de colisión de nonce entre dos
escrituras crece con n²/2⁶⁵. El umbral habitual de análisis (probabilidad de
alguna colisión ≤ 2⁻³²) se cruza alrededor de ~2¹⁶·⁵ ≈ 10⁵ escrituras con la
misma clave. SGI re-cifra un archivo completo en cada guardado, así que las
escrituras acumulan con el uso normal durante años, y migraciones/restauraciones
generan ráfagas adicionales.

La reutilización de un nonce en AES-GCM es una falla grave: revela el XOR de los
textos claros de ambos textos y permite recuperar la clave de autenticación del
canal afectado. Por el resto del diseño (clave maestra en el almacén seguro del
SO), un atacante necesitaría la clave o acceso al contenedor para explotarlo,
pero el margen criptográfico no debería depender de eso.

## 2. Propuesta

**SGIENC03 = misma estructura de cabecera, prefijo de nonce de 12 bytes (96
bits) + contador de 32 bits.**

- Cabecera: magic `SGIENC03` (8 B) + prefijo aleatorio de 12 B + longitud clara (u64) + tamaño de bloque (u32) = **32 bytes** (v1/v2 usan 28 bytes). Los registros siguen siendo de 64 KiB de plaintext con tag GCM de 16 B.
- Cada registro usa como nonce los 12 B de prefijo aleatorio de la escritura + contador de bloque de 32 bits (máx. 1024 bloques por escritura de 64 MiB, por encima del límite real de adjunto de 64 MiB); el prefijo se regenera en cada escritura.
- El AAD incluye la ruta relativa canónica (y contexto lógico en metadata/backups) y los metadatos de longitud/índice, de modo que mover o sustituir ciphertext entre rutas falla la autenticación.
- Con 96 bits de prefijo aleatorio por escritura, el umbral de 2⁻³² de colisión
  se sitúa en torno a 2³² escrituras (≈4·10⁹), muy por encima del ciclo de vida
  de una instalación. El contador de 32 bits garantiza unicidad dentro de una
  escritura (máx. 65 MiB / 64 KiB = 1024 bloques).
- El AAD de SGIENC02 (ruta canónica + índice + longitudes + contexto) se
  conserva sin cambios.
- `encryptPayload` (metadata de backups, hoy en formato genérico SGIENC01) pasa
  al mismo formato v3 con su contexto.

### Alternativa descartada por ahora

Derivar una clave por fichero (HKDF de la maestra con sal = ID del fichero) y
nonce aleatorio completo de 96 bits por bloque. Es lo más sólido, pero duplica
la superficie de migración y complica el backup portátil (la clave envuelta
seguiría siendo la maestra). Se puede adoptar en un futuro SGIENC04 sin romper
el diseño actual.

## 3. Compatibilidad y migración

- El motor ya hace exactamente este ciclo: v1 → v2 en el arranque, streaming, sin plaintext en disco, marcador `storage_format_v2` autenticado. SGIENC03 repite el patrón: acepta 01/02/03 y migra 01/02 → 03; el marcador conserva la ruta histórica `storage_format_v2` (por compatibilidad binaria), pero su contenido se reescribe cifrado con SGIENC03 al completar la migración.
- Backups v2/v1: el inventario (rutas/tamaños/hashes) se mantiene; al restaurar, los archivos se re-guardan en v3 igual que los flujos anteriores. La metadata «secure values» del backup interno distingue payload genérico legacy de SGIENC03 con contexto fijo.
- Riesgo controlado: un corte durante la migración deja el marcador antiguo y la migración se retoma; los bytes dañados siguen fallando cerrado y no se reinterpretan como plaintext.

## 4. Cambios necesarios

1. `secure_data_cipher.dart`: constantes de prefijo y magic, noce v3, aceito de
   prefijos 8 B (v1/v2) y 12 B (v3) al descifrar.
2. `storage_engine.dart`: marcador v3, migración y limpieza de residuos.
3. `backup_manager.dart`: contexto de metadata a v3.
4. Tests: propiedad de no-collision con RNG determinista, migración
   01/02→03, roundtrip backup/restore v1/v2/v3, alteración de prefijos entre
   rutas, límites de longitudes (los ya existentes re-aplicados).
5. Docs: `ARCHITECTURE.md`, `PRIVACY_DATA_INVENTORY.md`,
   `RELEASE_CHECKLIST.md` (validación de migración con datos reales antes de
   publicar).

## 5. Por qué esperar a aprobarse

Es un cambio de formato criptográfico en producción de datos personales: el
propio repositorio exige evaluar consecuencias (migración, rollback, datasets
reales) antes de tocarlo. La migración es automática, pero un error dejaría los
datos ilegibles sin la clave y sin backup portátil: primero pruebas, luego
opción, luego activar.

## 6. Notas de la implementación real (2026-11-18)

- Las cabeceras son de longitud variable: 28 bytes (v1/v2) y 32 bytes (v3).
  Todo el código de cabeceras ahora calcula por versión; el sondeo de
  «cabecera dañada» prueba ambos offsets del tamaño de bloque.
- `reencryptFile` acepta orígenes v1 **y** v2 (con su contexto) hacia v3, y
  rebobina el flujo a la longitud de cabecera del origen.
- La migración v2→v3 reutiliza el mecanismo del marcador: marcador v2 válido ⇒
  barrido de v1/v2 restantes → v3, y el marcador se reescribe como v3 (crash
  seguro: sin marcador nuevo, el arranque re-escanea).
- La reparación del contexto legacy de papelera (`documents/<id>` en vez de
  `trash/<id>`) también corre durante la migración; la prueba existente la
  cubre con un fixture v2 auténtico (`test/helpers/legacy_cipher_fixtures.dart`).
- La metadata «secure values» del backup interno pasa de formato genérico v1 a
  v3 con contexto fijo `SGI internal backup secure values v1`; la restauración
  distingue ambas eras con `isPathBoundPayload`.

## 7. Matriz de compatibilidad y verificación

| Entrada | Lectura | Escritura nueva | Restauración de backup |
|---|---|---|---|
| Plaintext legacy | Detectada y cifrada en migración inicial | SGIENC03 | No aplica |
| SGIENC01 (prefijo 8 B) | Sí, autenticada | Migra a SGIENC03 | Se re-cifra al restaurar |
| SGIENC02 (prefijo 8 B + AAD de ruta) | Sí, autenticada | Migra a SGIENC03 | Se re-cifra al restaurar |
| SGIENC03 (prefijo 12 B + AAD de ruta/contexto) | Sí | Formato por defecto | Se conserva/valida |

Controles existentes: pruebas de ida y vuelta con `SecureDataCipher`, migración 01/02→03, alteración de cabecera/prefijo/ruta y rechazo en lectura, fixtures auténticos legacy, límites de tamaños de backup y fail-closed cuando falta la clave. La validación en dispositivos reales con datasets antiguos sigue en [RELEASE_CHECKLIST.md](RELEASE_CHECKLIST.md).

Última actualización: 2026-12-21.
