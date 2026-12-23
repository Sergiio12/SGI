# SGI · mapa del código

**Corte de revisión:** 23 de diciembre de 2026. Guía práctica para localizar responsabilidades, seguir un flujo de extremo a extremo y añadir cambios sin romper las capas. Para el diseño conceptual usa [ARCHITECTURE.md](ARCHITECTURE.md); para seguridad, [SECURITY_MODEL.md](SECURITY_MODEL.md); para pruebas, [TESTING.md](TESTING.md).

## 1. Estructura del repositorio

| Ruta | Contenido |
|---|---|
| `lib/main.dart`, `lib/app.dart`, `lib/app_bootstrap.dart` | Arranque, bootstrap de providers, `SecondBrainApp`, gates de bloqueo/control/actualización y ciclo de vida |
| `lib/config/` | Rutas, pestañas de navegación, tema, tokens de diseño, claves públicas del canal oficial y configuración de distribución |
| `lib/core/` | Resultado, errores globales, boundary de UI, navegación, procedencia, catálogo de licencias (`license_catalog.dart`) y guardas de foco |
| `lib/models/` | Modelos persistidos (documentos JSON) y objetos de dominio |
| `lib/providers/` | Estado `ChangeNotifier`, carga/guardado, derivados y coordinación con servicios |
| `lib/services/` | Almacenamiento cifrado, backups, canal firmado, notificaciones, permisos, exportadores y clientes de catálogos |
| `lib/services/storage/` | `IStorageService`, `FileStorageService`, `StorageEngine`, `BackupManager`, índice global y configuración |
| `lib/services/security/` | Cifrado SGIENC03, PIN, almacén seguro, bloqueo de pantalla y política de frase de paso |
| `lib/features/finance/` | Único módulo con separación explícita `domain/`, `data/` y `presentation/` |
| `lib/screen/` | Pantallas por dominio; `screen/settings/` (incluye `license_screen.dart`, `licenses_screen.dart` y `legal_document_screen.dart`), `screen/data/`, `screen/onboarding/`, etc. |
| `lib/widgets/` | Componentes reutilizables, gates, pickers, estados de carga/error y utilidades visuales |
| `lib/utils/` | Exportadores PDF/XLSX, formato, logging, limpieza temporal, parsers y helpers sin estado de providers |
| `lib/l10n/` | ARB fuente EN/ES y localizaciones generadas (`app_localizations*.dart`) |
| `test/` | Suites unitarias, de providers, storage, UI/widget y estrés; ver [TESTING.md](TESTING.md) |
| `scripts/` | Bump de versión, changelog, SBOM, verificación de procedencia, publicación de avisos y checks estáticos |
| `scripts/checks/` | Suite de comprobaciones sin SDK de Flutter; ver [scripts/checks/README.md](../scripts/checks/README.md) |
| `channel/` | Canal firmado público (si existe en el árbol): avisos, anuncio, manifiesto y control |
| `android/`, `ios/`, `macos/`, `windows/`, `linux/` | Runners nativos, permisos, manifest de privacidad y verificación de APK en Kotlin |
| `assets/` | Icono, tipografías embebidas, capturas de ayuda y changelog |
| `docs/` | Documentación viva (índice en [README.md](README.md)) y recursos del README en `docs/images/` |

## 2. Arranque y navegación

```text
main()
  ├─ GlobalExceptionManager + AppLogger
  ├─ cleanupAbandonedTemporaryExports()
  ├─ NotificationService.init() (sin pedir permiso)
  ├─ StorageEngine/Storage init + onboarding check
  └─ runApp(SecondBrainApp)
        └─ AppBootstrap.build()
              ├─ providers de dominio (Tasks, Notes, Finance, ...)
              ├─ SettingsProvider (cifrado) + configuración de notificaciones
              ├─ LockGate / AppControlGate / UpdatePolicyGate
              └─ rutas (LoadingScreen → HomeScreen → módulos)
```

- Rutas y builders: `lib/config/routes.dart` (`AppRoutes`); alias legacy `/data` y `/widgets` se conservan.
- Destinos principales: `lib/config/navigation_tabs.dart` y `lib/screen/home_screen.dart`. En escritorio se usa barra lateral; en móvil, barra inferior configurable.
- Pantallas cacheadas: `lib/widgets/app_chrome.dart` y `HomeScreen` conservan el estado de los módulos visitados durante la sesión; las rutas de detalle usan `appChromeRoute`.
- Ciclo de vida: `SecondBrainApp` reacciona a `resumed/paused` (flush, backups diarios, recurrencias, permisos de alarmas exactas, refresco de canal).
- Loading secundario: `lib/screen/loading/loading_screen.dart` carga colecciones, crea la copia interna diaria y reprograma notificaciones.

## 3. Providers y estado

| Provider | Responsabilidad principal | Persistencia |
|---|---|---|
| `TasksProvider` | Tareas, subtareas, recurrencias, filtros/orden, recordatorios, selección | `saveTasks`/`saveTrashTasks` |
| `ProjectsProvider` | Proyectos, hitos, progreso, vínculos y plantillas | `saveProjects`, bundles atómicos |
| `GoalsProvider` | Metas mensuales/trimestrales/anuales y seguimiento | `saveGoals` |
| `NotesProvider` | Notas, libretas, etiquetas, adjuntos y vínculos | `saveNotes`, `saveNotebooks` |
| `DiaryProvider` | Entradas de diario, ánimo, etiquetas, exportación | `saveDiaryEntries` |
| `EventsProvider` + `EventTypeConfigsProvider` | Calendario local, tipos de evento y recordatorios | `saveEvents`, `saveEventTypeConfigs` |
| `DailyPlannerProvider` | Intención, reflexión, tareas y bloques por día | `saveDailyPlan` (archivo por fecha) |
| `FinanceProvider` | Transacciones, categorías, presupuestos, recurrentes, activos, patrimonio e importación | Repositorio de Finanzas |
| `TripsProvider`, `ParkingProvider`, `MedicationsProvider`, `GymProvider` | Módulos locales de viajes, aparcamiento, salud y gimnasio | Colecciones propias |
| `BooksProvider`, `MediaProvider`, `GameProvider` | Bibliotecas personales (extienden `LibraryProvider`) | Colecciones propias |
| `TagsProvider` | Etiquetas globales, seed de etiquetas de plantillas y limpieza | `saveTags` |
| `TrashProvider` | Papelera unificada y restauración/borrado definitivo | `loadTrashBundle` + operaciones |
| `SearchProvider` | Corpus en memoria, ranking, filtros y resultados | Recientes en `SettingsProvider` |
| `SettingsProvider` | Preferencias, tema, locks, canal, cachés firmadas, seriales, claves API y backups | `SettingsStorage` cifrado |
| `DashboardProvider` | Secciones derivadas del Panel | En memoria |
| `HolidayProvider` | Festivos opcionales por país/año | Memoria + red opcional |

- `lib/providers/provider_flush.dart` espera los debounces/guardados de todos los providers y del índice antes de un backup/restauración.
- Los providers usan `Debouncer`, `LoadGuard`, `SaveGuard` y `Result<T>` para cargas, escrituras diferidas y errores controlados.

## 4. Modelos

- Base común: `lib/models/brain_item.dart` (ID, etiquetas, favorito, borrado, timestamps) y `DocumentEnvelope` en storage.
- Organización: `task.dart`, `project.dart`, `project_template.dart`, `goal.dart`, `note.dart`, `notebook_info.dart`, `tag.dart`, `diary_entry.dart`, `event.dart`, `event_type_config.dart`, `recurrence_rule.dart`, `time_block.dart`, `dashboard_data.dart`.
- Finanzas: `finance_transaction.dart`, `finance_category_model.dart`, `monthly_budget.dart`, `recurring_transaction.dart`, `finance_asset.dart`, `patrimony_snapshot.dart`.
- Bibliotecas y salud: `trip.dart`, `parking_record.dart`, `media_item.dart`, `book.dart`, `game_item.dart`, `medication.dart`, `gym_entry.dart`, `official_notification.dart`.

Los modelos con `toJson/fromJson` se validan con `check_model_roundtrip.py`; los campos persistidos sin uso se vigilan con `check_dead_model_fields.py`.

## 5. Servicios clave

| Área | Archivos |
|---|---|
| Cifrado y claves | `services/security/secure_data_cipher.dart`, `secure_value_store.dart`, `pin_credential_hasher.dart`, `backup_passphrase_policy.dart`, `secure_screen_service.dart` |
| Almacenamiento | `services/storage/storage_config.dart`, `engine/storage_engine.dart`, `engine/document_envelope.dart`, `file_storage_service.dart`, `index/global_index.dart`, `settings_storage.dart` |
| Copias | `services/storage/backup/backup_manager.dart`, `widgets/backup_restore_picker.dart` |
| Exportación legible | `services/readable_export_service.dart`, `utils/temporary_file_cleanup.dart` |
| Exportadores | `utils/finance_exporter.dart`, `finance_pdf_exporter.dart`, `bulk_excel_exporter.dart`, `bulk_pdf_exporter.dart`, `single_item_pdf_exporter.dart`, `services/diary_export_service.dart` |
| Notificaciones | `services/notification_service.dart`, `services/app_permissions.dart`, `utils/notification_service_v2.dart` |
| Canal firmado | `services/official_channel.dart`, `signed_feed.dart`, `official_notification_service.dart`, `app_update_service.dart`, `update_policy_service.dart`, `app_control_service.dart`, `repository_update_service.dart` |
| Catálogos/red | `services/network/sgi_http.dart`, `media_search_service.dart`, `open_library_service.dart`, `game_search_service.dart`, `places_api_service.dart`, `holiday_service.dart` |
| Proyectos | `services/project_template_service.dart` |
| Bloqueo y soporte | `services/lock_service.dart`, `services/changelog_service.dart`, `utils/support_email.dart` |

## 6. Finanzas en capas

- `domain/value_objects/`: `Money` (céntimos), `FinancePeriod` (día/mes/año).
- `domain/calculators/`: `FinanceMetrics`, `BudgetEvaluator`, `PatrimonyCalculator`.
- `domain/policies/transaction_query.dart`: filtros y búsqueda de movimientos.
- `data/`: `FinanceRepository` sobre `IStorageService`, `category_defaults.dart`, migración de categorías y `finance_import_parser.dart` (CSV/XLSX puro).
- `presentation/`: `finance_screen.dart`, `shell/finance_shell.dart`, vistas de resumen/movimientos/presupuesto/patrimonio/recurrentes/estadísticas, diálogos y `shared/finance_import_dialog.dart`.
- `FinanceProvider` (`lib/providers/finance_provider.dart`) es la fachada; la UI no toca archivos. Detalle en [FINANCE_MODULE.md](FINANCE_MODULE.md).

## 7. Dónde cambiar cada cosa

| Necesidad | Puntos a revisar |
|---|---|
| Nueva preferencia | `SettingsProvider` (`_settingsKeys`, lectura en `load`, `_set`), UI de Ajustes, `check_settings_export.py`, tests de ajustes y docs de privacidad si afecta a datos |
| Nuevo texto de UI | `lib/l10n/app_es.arb` + `app_en.arb` con el mismo orden/metadatos; `flutter gen-l10n`; nunca literales en widgets |
| Nueva pantalla/ruta | `lib/screen/...`, `AppRoutes` en `lib/config/routes.dart`, navegación en `HomeScreen`/Ajustes, pruebas de ruta/widget y `check_safe_area.py` |
| Nuevo modelo persistido | `lib/models/`, serialización JSON, `IStorageService` + `FileStorageService` + `MockStorageService`, provider, índice/trash si aplica y round-trip tests |
| Nuevo host externo | Cliente en `lib/services/`, allowlist en `check_network_hosts.py`, fila en `PRIVACY_DATA_INVENTORY.md` y `README.md` si es visible al usuario |
| Nuevo permiso | Manifest/Info.plist, `PRIVACY_DATA_INVENTORY.md`, `EXPECTED_*` y alias en `check_permission_disclosure.py`, textos de onboarding/permisos y test de flujo |
| Nueva exportación legible | Servicio en `lib/services` o `utils`, confirmación con aviso de plaintext, prefijo temporal gestionado por `cleanupAbandonedTemporaryExports`, prueba de contenido/exclusión y nota en privacidad |
| Cambio en canal firmado | Cliente en `lib/services/`, esquema/validación, herramienta privada de firma del mantenedor, clave pública, tests de firma/serial/caché y docs `AUTHENTICITY`/`OFFICIAL_NOTIFICATIONS` |
| Cambio en Finanzas | Respetar capas: dominio puro sin Flutter; datos sin presentación/providers; providers sin widgets; actualizar [FINANCE_MODULE.md](FINANCE_MODULE.md) y tests |
| Nueva documentación | Enlazarla desde [docs/README.md](README.md); añadir la ruta a `DEFAULT_TARGETS` de `scripts/checks/check_doc_links.py`; ejecutar checks |

## 8. Reglas de dependencia (resumen)

Automatizadas en `scripts/checks/check_architecture.py`:

- `features/<x>/domain` solo importa su dominio y `lib/models`; nada de Flutter/provider.
- `features/<x>/data` no importa presentación, providers, screens ni widgets.
- `features/<x>/presentation` no importa la carpeta legacy `lib/screen/<x>`; las features no se importan entre sí.
- `providers` no importa screens/widgets/presentación; `utils` no importa providers; `core` no importa capas superiores; `services` no importa UI.

## 9. Herramientas y artefactos

- `scripts/checks/`: verificación estática sin Flutter SDK (ver README propio).
- `scripts/bump_version.py`, `generate_changelog.py`, `verify_provenance.py`, `generate_sbom.py`: ciclo de release.
- `tool/visual/`: arnés visual para capturas de ayuda y revisión de pantallas.
