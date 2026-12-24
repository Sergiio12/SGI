# SGI · pruebas y calidad

**Corte de revisión:** 24 de diciembre de 2026. Este documento describe cómo se prueba SGI, qué cubre la suite automática, qué controles son heurísticos y qué validaciones siguen requiriendo dispositivos o revisión humana.

## 1. Estrategia

SGI combina cinco capas de verificación:

1. **Tests unitarios y de dominio** (`test/models`, `test/features/finance/domain`, `test/utils`, `test/services`): cálculos, parsers, cifrado, formatos, reglas puras.
2. **Tests de providers y storage** (`test/providers`, `test/storage`, `test/core`): persistencia, rollback, migraciones, backups, restauración, rondas JSON.
3. **Tests de widgets y pantallas** (`test/screen`, `test/widgets`, `test/features/finance/finance_ui_flows_test.dart`): renderizado, confirmaciones, permisos, accesibilidad, overflow, estados de carga/error y flujos de UI con `MockStorageService`/storage en memoria.
4. **Checks estáticos de repositorio** (`scripts/checks/`): barreras de arquitectura, l10n, hosts, permisos, backups, fail-closed, seguridad, estilos y enlaces de documentación, sin necesitar el SDK de Flutter.
5. **Validación nativa y de release** (manual, [RELEASE_CHECKLIST.md](RELEASE_CHECKLIST.md)): builds firmados, permisos reales, backups del sistema, canal firmado y APK.

A fecha de este corte hay **242 archivos `.dart` bajo `test/`** (incluidos helpers y configuración).

## 2. Estructura de `test/`

| Carpeta | Qué cubre | Ejemplos |
|---|---|---|
| `test/app/`, `test/config/`, `test/core/` | Arranque, tema, rutas, resultado y errores | configuración de tema, guards de navegación |
| `test/models/`, `test/models_test.dart` | Serialización JSON y reglas de modelos | finanzas, tareas, proyectos, eventos |
| `test/providers/` | Carga, guardado con debounce, rollback, papelera, recurrencias, importación y migraciones | `finance_*_test.dart`, `settings_provider_test.dart`, `tasks_provider_test.dart` |
| `test/storage/` | Motor cifrado, migraciones, restauración atómica, partición de backups | `secure_data_cipher_test.dart`, `storage_recovery*` |
| `test/services/` | Canal firmado, notificaciones, política de actualización, control remoto, búsquedas y exportaciones | `official_channel_test.dart`, `notification_*_test.dart`, `readable_export_service_test.dart` |
| `test/features/finance/` | Dominio puro, parser CSV/XLSX, flujos UI de Finanzas | `finance_import_parser_test.dart`, `finance_ui_flows_test.dart` |
| `test/screen/` | Pantallas y flujos por módulo/ajustes | `test/screen/data`, `test/screen/settings`, `test/screen/finance` |
| `test/widgets/`, `test/utils/` | Componentes reutilizables, exportadores, formato y seguridad de URLs | `task_card_test.dart`, `finance_exporter_test.dart` |
| `test/stress/` | Pruebas de volumen y duración acotada | operaciones con muchos registros |
| `test/helpers/` | Dobles deterministas | `mock_storage_service.dart`, `memory_secure_value_store.dart`, `in_memory_storage_engine.dart`, `in_memory_settings_storage.dart` |
| `test/flutter_test_config.dart` | Configuración global de pruebas | inicialización de entorno |

## 3. Comandos locales

Desde la raíz del repositorio:

```bash
flutter pub get
flutter gen-l10n
flutter analyze --no-fatal-infos
flutter test --coverage
flutter test test/features/finance/finance_ui_flows_test.dart
```

- `--no-fatal-infos` mantiene el gate en errores y warnings; Flutter sigue mostrando avisos informativos de deprecación de `package:flutter/material.dart` pendientes de la migración a `material_ui`.
- Para iterar rápido, ejecuta solo el archivo o directorio afectado; la suite completa tarda y en equipos limitados puede superar timeouts amplios.
- En Windows, si ejecutas comandos que generan cachés o temporales, redirige `TEMP`/`TMP` y `APPDATA` a ubicaciones dentro del workspace y usa `--no-pub` cuando las dependencias ya estén resueltas.

### Checks estáticos

```bash
bash scripts/checks/run_all.sh
python3 scripts/checks/check_doc_links.py
python3 scripts/checks/check_secrets.py
python3 scripts/checks/check_permission_disclosure.py
python3 scripts/checks/check_network_hosts.py
python3 scripts/checks/audit_arb.py .
node scripts/checks/check_l10n_keys.js .
```

En Windows sin `bash`, ejecuta los scripts individualmente con `python`/`node`; la lista canónica está en `scripts/checks/run_all.sh` y el detalle en [scripts/checks/README.md](../scripts/checks/README.md).

## 4. Qué cubre la suite crítica

- **Seguridad y almacenamiento:** SGIENC01/02→03, AAD por ruta, manipulación de cabeceras, fallo cerrado sin clave, restauración atómica, límites ZIP, frases de paso y backups v1/v2/v3; HTTPS obligatorio en `SgiHttp` y validación de URL HTTPS en la caché de imágenes; redacción de credenciales, rutas, coordenadas y términos de búsqueda en diagnósticos.
- **Canal firmado y control remoto:** verificación Ed25519, seriales anti-replay, caches cifradas y caducidad de 72 h, caducidad de actualizaciones y gracia de 24 h, verificación de APK y atestaciones.
- **Notificaciones:** cálculo de próxima ejecución diaria en zonas horarias y DST, modo de alarma exacta/inexacta, límites de slots iOS, payloads de navegación y recordatorio de copia portable a 30 días.
- **Datos y exportaciones:** exportación legible (ZIP JSON sin adjuntos/ajustes/papelera/backups, límites, manifiesto, limpieza de staging), importación CSV/XLSX (cabeceras ES/EN, BOM, comillas, Latin-1, fechas, importes, filas omitidas, límites, rollback), importación/exportación XLSX de Finanzas, reutilización del presupuesto anterior.
- **Ajustes:** carga/guardado, sanitización de valores, reset, migración de PIN, cifrado y no pérdida ante fallos de escritura.
- **Textos legales:** carga de los assets `docs/` del repositorio, render Markdown sin marcas crudas (encabezados, listas, enlaces y tablas), mapeo ES/EN de cada documento a su URL exacta de GitHub y subtítulos localizados v2.2.
- **UI/accesibilidad:** contraste WCAG AA, tooltips en iconos, áreas seguras, ausencia de overflow en viewports/temas/idiomas, textos localizados y ARB auditado.

## 5. Convenciones para nuevos tests

- Cabecera SPDX en archivos nuevos de `test/`.
- Usar `TestWidgetsFlutterBinding.ensureInitialized()` cuando se tocan plugins/notificaciones/háptica.
- Aislar el estado y limpiar recursos: `addTearDown`/`tearDown` para providers, controladores, temporizadores y vistas de test; `check_test_isolation.py`, `check_controllers.py` y `check_test_assertions.py` lo vigilan.
- Inyectar reloj (`clock`), fuentes de datos o `TemporaryDirectoryProvider` en lugar de depender de la hora/red/disco reales.
- Usar `MockStorageService`, `MemorySecureValueStore`, `InMemoryStorageEngine`/`InMemorySettingsStorage` y `SgiHttp.setClientForTest` para pruebas deterministas.
- Evitar secretos con formato real en fixtures; `check_secrets.py` también revisa tests.
- No dejar timers pendientes en `testWidgets`: avanzar el reloj o desmontar el árbol antes de terminar.
- Para lógica no trivial nueva (parsers, cálculos, migraciones, seguridad), añadir al menos un test de camino feliz y un caso límite/fallo.

## 6. CI y workflows

| Workflow | Disparo | Qué ejecuta |
|---|---|---|
| `.github/workflows/branch-check.yml` | Push/PR a ramas de trabajo distintas de `main`, `master`, `desarrollo` (y `workflow_dispatch`) | checks estáticos, `flutter gen-l10n`, análisis y tests |
| `.github/workflows/ci.yml` | Push/PR a `main`, `master`, `desarrollo` | gate completo: checks estáticos + escaneo de secretos en historial alcanzable + OSV + SBOM; análisis; tests con `coverage/lcov.info`; builds Android/Windows/iOS obfuscados |
| Release directa | Tag `vX.Y.Z` y publicación manual/API | `bash scripts/build_release_apk.sh` y assets APK + `.sha256` + SBOM en GitHub Releases |
| `.github/workflows/official-notifications.yml` | Push a `main`, `master`, `desarrollo` que cambie el feed fuente/script/workflow, o `workflow_dispatch` | validación del JSON de avisos; no publica |

Los workflows fijan **Flutter 3.50.1**, **Node 26** y Python 3; `check_toolchain_claims.py` compara los pins con README y `scripts/checks/README.md`. El job `build-ios` usa `macos-15-intel` para evitar las colas de los runners macOS arm64.

### Verificación técnica del 23-12-2026

Sobre la versión 8.0.2 (árbol limpio) se ejecutaron y pasaron: `flutter gen-l10n`; `flutter analyze --no-fatal-infos` (0 errores/warnings; 367 avisos informativos de deprecación de `package:flutter/material.dart`); `flutter test --no-pub` (1.670 tests en verde); y `bash scripts/checks/run_all.sh` con `scripts/checks/node_modules` instalado (npm ci, 14 paquetes; el entorno local usa Node 22 y CI fija Node 26): duplicación dentro del límite, `dartparse` 592/592 archivos y los tres checks tree-sitter sin fallos. También pasaron `check_secrets.py` (0 patrones en árbol e historial) y `check_dependency_vulnerabilities.py` (OSV: 184 paquetes Pub y 14 paquetes npm de `scripts/checks` sin vulnerabilidades conocidas; el chequeo cubre ambos lockfiles desde el 24-12-2026). No se ejecutaron builds nativas firmadas ni pruebas en dispositivo real. El detalle y las limitaciones aceptadas están en [SECURITY_MODEL.md](SECURITY_MODEL.md) y [PUBLIC_RELEASE_CHECKLIST.md](PUBLIC_RELEASE_CHECKLIST.md).

### Verificación técnica del 24-12-2026

Sobre el árbol con los endurecimientos de seguridad del 24-12-2026 (versión 8.0.3+1798138926) se ejecutaron con Flutter 3.50.1 y dependencias cacheadas (`--no-pub`): `flutter analyze --no-fatal-infos` (0 errores, 0 warnings, 367 avisos informativos de deprecación preexistentes), `flutter test --no-pub` (**1.676 tests en verde**, incluidos los nuevos de cabecera ZIP falsificada en XLSX, rechazo de URLs no HTTPS en `SgiHttp`/caché de imágenes, certificado de firma Android fijado en el manifiesto, redacción de consultas/coordenadas y visor legal Markdown ES/EN sin marcas crudas) y `python3 scripts/check_dependency_vulnerabilities.py` (OSV: 184 paquetes Pub y 14 paquetes npm de `scripts/checks`, 198 en total, sin vulnerabilidades conocidas). Se ejecutaron además los checks estáticos de Python aplicables sin red. La build final firmada de Android `8.0.3+1798138926` (commit `85430b2`) se compiló con `scripts/build_release_apk.sh` y se verificó con `apksigner` (v2+v3, un firmante, certificado `fd0e402e…deed`) y `aapt2` (paquete `es.sgi.system`, versionCodes `1798140926`/`1798139926`/`1798142926`, minSdk 24, targetSdk 36, permisos esperados); el contenido incluye los textos legales v2.2 y el changelog 8.0.3. No se ejecutaron pruebas en dispositivo real; la CI completa (incluido el parser tree-sitter npm y builds de comprobación) sigue siendo el gate definitivo.

## 7. Cobertura y límites actuales

- **No hay suite `integration_test`/Patrol ejecutada en dispositivo ni job de emulador Android en CI.** Los flujos críticos están cubiertos por tests de widgets/storage con dobles, no por una app instalada.
- **Validación de dispositivo pendiente:** permisos reales, notificaciones y alarmas exactas, backups de plataforma, restauración entre dispositivos, canal firmado contra GitHub/red real, descarga, verificación e instalación de APK y comprobar el manifiesto fusionado.
- **Rendimiento:** no hay benchmark automatizado con datasets reales; existe `test/stress/` y conviene medir arranque, búsqueda, backups y memoria antes de optimizar.
- Los checks estáticos son heurísticos: no sustituyen a `flutter analyze`, tests, revisión de seguridad ni builds firmados.
- **Importación XLSX:** la suite cubre CSV/XLSX válidos, límites de tamaño comprimido/filas, errores de formato, un XLSX cuyo contenido expandido excede el límite (zip bomb) y una cabecera central que declara un tamaño expandido falso; el inflado acotado rechaza ambos antes de decodificar la hoja. Ver [SECURITY_MODEL.md](SECURITY_MODEL.md).

## 8. Checklist de PR de calidad

1. Test dirigido nuevo/actualizado para la lógica tocada.
2. `flutter analyze --no-fatal-infos` sin errores ni warnings.
3. Si cambian textos UI: ARB ES/EN + `flutter gen-l10n` + checks de l10n.
4. Si cambian docs: enlaces comprobados y ruta añadida a `check_doc_links.py` cuando sea un documento nuevo.
5. `git diff --check` limpio y sin secretos/temporales fuera de lugar.
