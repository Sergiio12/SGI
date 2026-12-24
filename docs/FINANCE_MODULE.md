# SGI · módulo de Finanzas

## Alcance

Finanzas gestiona ingresos, gastos, categorías, presupuestos mensuales con límite opcional por categoría, transacciones recurrentes, activos y una estimación de patrimonio. Todo se guarda en los documentos cifrados locales; no hay conexión bancaria, servidor ni sincronización. La moneda y el formato regional se heredan de Ajustes → Idioma y región; los importes se almacenan en céntimos para evitar deriva de coma flotante.

**Estado revisado:** 21 de diciembre de 2026. Para el detalle de privacidad de las exportaciones/importaciones, ver [PRIVACY_DATA_INVENTORY.md](PRIVACY_DATA_INVENTORY.md); para problemas de uso, [TROUBLESHOOTING.md](TROUBLESHOOTING.md).

## Capas y archivos

```text
lib/features/finance/
  domain/
    value_objects/money.dart
    value_objects/finance_period.dart
    calculators/finance_metrics.dart
    calculators/budget_evaluator.dart
    calculators/patrimony_calculator.dart
    policies/transaction_query.dart
  data/
    category_defaults.dart
    finance_import_parser.dart
    repositories/finance_repository.dart
    migrations/finance_category_migration.dart
  presentation/
    shell/finance_shell.dart
    overview/finance_overview_view.dart
    transactions/finance_transactions_view.dart
    budget/finance_budget_view.dart
    patrimony/patrimony_screen.dart
    recurring/recurring_transactions_screen.dart
    widgets/...
    shared/...
```

- `FinanceProvider` (`lib/providers/finance_provider.dart`) es la fachada de estado y la única fuente de verdad para la UI. Coordina carga, debounce/guardado, rollback, recurrencias, migración de categorías, importación y derivados.
- `FinanceRepository` delega en `IStorageService`; los widgets no leen ni escriben archivos.
- La presentación usa `FinanceShell`, vistas por destino y componentes compartidos (`MoneyText`, `FinanceFormField`, `FinanceChartFrame`, `FinanceStates`, `FinanceTransactionTile`, `FinanceTransactionActions`). `FinanceImportParser` es Dart puro y no importa Flutter; el diálogo de importación vive en `presentation/shared/finance_import_dialog.dart`.

### Modelos y documentos

| Documento | Modelo | Campos principales |
|---|---|---|
| `finance_transaction` | `FinanceTransaction` | `amount` (céntimos redondeados al guardar), `type`, `category`, `categoryId`, `description`, `date`, `notes`, `recurrenceId`, etiquetas, favorito |
| `finance_category` | `FinanceCategoryModel` | `name`, `type`, `colorValue`, `icon`; semillas localizadas por `FinanceCategoryDefaults` |
| `monthly_budget` | `MonthlyBudget` | `year`, `month`, `plannedIncome`, `plannedExpenses`, `categoryLimitsById` (principal) y `categoryLimits` (legacy por nombre) |
| `finance_recurring` | `RecurringTransaction` | Importe/tipo/categoría, frecuencia, intervalo, inicio, fin opcional, próxima ocurrencia y estado activo |
| `finance_asset` | `FinanceAsset` | Nombre, tipo de activo y valor declarado |
| `finance_patrimony` | `PatrimonySnapshot` | Fecha de valoración e importe declarado para el histórico estimado |

- Los documentos se envuelven en `DocumentEnvelope` y pasan por `StorageEngine`; la papelera de transacciones usa `trash/` con retención general de 30 días.
- La migración `FinanceCategoryMigration` es idempotente y mantiene campos legacy para no perder datos; las incidencias ambiguas se muestran para resolución manual.

## Reglas de dominio

- **Dinero:** `Money` trabaja en céntimos enteros; los importes se redondean al céntimo en cada punto de escritura. No se usan dobles para comparar límites o sumar totales.
- **Periodos:** `FinancePeriod` representa día, mes o año con inicio inclusivo y fin exclusivo; el cálculo de variaciones y balances respeta el periodo seleccionado.
- **Métricas:** `FinanceMetrics` calcula ingresos, gastos, balance, tasa de ahorro (null sin ingresos), variaciones con base válida, totales mensuales y sumas por categoría.
- **Presupuesto:** `BudgetEvaluator` compara el gasto real del mes con los límites por categoría, muestra consumo, restante/exceso y límites heredados sin id cuando quedan sin resolver. Si un mes aún no tiene presupuesto y el anterior sí, la vista ofrece «Reutilizar mes anterior» para abrir el formulario precargado y guardarlo como presupuesto nuevo sin modificar el anterior.
- **Patrimonio:** `PatrimonyCalculator` estima el total declarado más el flujo neto posterior a la fecha de valoración; el histórico de 12 meses se marca como estimado y no duplica movimientos ya incluidos en la valoración.
- **Búsqueda y filtros:** `TransactionQuery` filtra por texto (descripción, categoría, notas, etiquetas e importe con coma o punto), tipo, categoría, rango de fechas y favoritos.

## Persistencia y papelera

Los tipos de documento existentes se conservan:

- `finance_transaction`
- `finance_category`
- `monthly_budget`
- `finance_recurring`
- `finance_asset`
- `finance_patrimony`

Las transacciones eliminadas pasan a la papelera cifrada y comparten la retención general de 30 días. Al restaurar, `FinanceProvider` resuelve la categoría por id o por nombre si el documento es legacy.

Los activos (`finance_asset`) y la valoración del patrimonio (`finance_patrimony`) quedan deliberadamente fuera de la papelera y no usan `isDeleted`: `deleteAsset` elimina el activo tras confirmación (con rollback si falla el guardado) y `setPatrimonyValuationDate` reemplaza la única valoración. `BrainItem.isDeleted` no se serializa en esos dos modelos; `scripts/checks/check_copywith_propagation.py` los declara en `NO_SOFT_DELETE` con este motivo para que no parezca una pérdida accidental si algún día se añade papelera para activos.

## Recurrencias

- Cada regla guarda frecuencia, intervalo, fecha de inicio, fin opcional y próxima ocurrencia.
- La materialización es idempotente por `(regla, fecha)`; también consulta la papelera para no recrear una ocurrencia eliminada.
- Se ejecuta al cargar, al cambiar de día, al volver a primer plano, al crear o actualizar una regla y al reactivarla.
- El backfill está acotado para evitar miles de filas de una regla muy antigua; al superar el tope se conserva la ocurrencia de hoy y se avanza el cursor.
- Al cambiar frecuencia, intervalo o fecha de inicio se recalcula la próxima ocurrencia desde la última ocurrencia real o en papelera.

## Migración de categorías

`FinanceCategoryMigration` añade `categoryId` estable a transacciones y reglas, y límites por id a presupuestos, manteniendo los campos legacy por nombre. Es idempotente. Si hay referencias ambiguas o ausentes se registran como incidencias para resolución manual; no se borran datos.

Antes de escribir la migración, `AppBootstrap` solicita una copia interna cifrada. Si la copia falla, la migración se difiere y los documentos legacy quedan intactos. Cada colección escrita se revierte si falla una posterior.

## Importación CSV/XLSX

- Desde el menú secundario de Finanzas, «Importar movimientos» acepta `.csv` (separador coma, punto y coma o tabulador; UTF-8 o Latin-1) y `.xlsx` (primera hoja). Las cabeceras pueden estar en español o inglés: Fecha/Date, Tipo/Type e Importe/Amount son obligatorias; Categoría/Category, Descripción/Description y Notas/Notes son opcionales.
- El tipo admite Ingreso(s)/Gasto(s)/Income/Expense; el importe se toma en valor absoluto y el signo lo determina el tipo (un ingreso negativo o un importe malformado se rechaza). Se aceptan fechas ISO (`yyyy-MM-dd` con hora opcional) y `dd/MM/yyyy`; los importes admiten coma o punto decimal y separadores de miles válidos (por ejemplo `1.234,56`, `"12,50"` o `1,234.56`).
- Antes de escribir se muestra una confirmación con el número de movimientos válidos y de filas omitidas. Las filas inválidas no abortan la importación; el archivo completo se rechaza si supera 8 MiB comprimidos, 5.000 filas o le faltan las columnas obligatorias. En XLSX se inspecciona el ZIP antes de decodificar: máximo 4.096 entradas, 64 MiB de tamaño expandido real y validación por entrada en un sink acotado al tamaño declarado, que rechaza cabeceras falsificadas y symlinks.
- Las categorías existentes se resuelven por nombre y tipo (con comparación sin mayúsculas); las desconocidas se crean automáticamente. La importación se guarda en una sola escritura y revierte transacciones y categorías si falla. No hay detección de duplicados: importar dos veces el mismo archivo duplica los movimientos.

## Exportaciones

- Hoja XLSX del mes seleccionado o de todas las transacciones, con totales y hoja de resumen.
- PDF individual por transacción mediante el exportador compartido.
- Los temporales se borran best-effort; el archivo compartido con otra app es legible por diseño.

## Límites conocidos y decisiones

- No hay conexión bancaria, importación automática de extractos, sincronización ni multi-divisa por movimiento; la divisa es una preferencia global de formato.
- La importación no detecta duplicados: es responsabilidad del usuario revisar la confirmación y no reimportar el mismo archivo.
- «Reutilizar mes anterior» copia los valores del presupuesto anterior como borrador editable; no es un arrastre automático de saldo sobrante ni de excesos entre meses.
- La importación XLSX aplica un preflight al ZIP (8 MiB comprimidos, 4.096 entradas, 64 MiB expandidos reales) y 5.000 filas. Cada entrada se infla en un sink acotado a su tamaño declarado y se exige que la salida real coincida; una cabecera ZIP manipulada (por ejemplo, un deflate que expande más de lo que declara) se rechaza antes de decodificar la hoja. Ver [SECURITY_MODEL.md](SECURITY_MODEL.md).
- Los límites por categoría se aplican a gastos; una categoría sin límite no se muestra como excedida. Los límites heredados sin `categoryId` se mantienen hasta resolverse.
- La exportación XLSX/PDF y el ZIP legible son archivos sin cifrar por diseño; el usuario decide dónde los guarda o comparte.

## Pruebas

- `test/features/finance/domain/finance_domain_test.dart`: Money, periodos, métricas, presupuestos y patrimonio.
- `test/features/finance/data/finance_category_migration_test.dart`: migración y auditoría de categorías.
- `test/features/finance/data/finance_import_parser_test.dart`: CSV con BOM/comillas/Latin-1, ida y vuelta con el XLSX exportado, cabeceras ES/EN, fechas/importes, límites, cabecera ZIP falsificada, errores tipados.
- `test/features/finance/finance_import_dialog_test.dart`: flujo de widget con selector simulado, confirmación con válidos/omitidos e importación real en el provider.
- `test/providers/finance_import_test.dart`: resolución/creación de categorías, categoría de otro tipo, rollback y lote vacío.
- `test/features/finance/finance_ui_flows_test.dart`: estados de carga/error/vacío, menús, filtros, presupuesto, reutilización del mes anterior, recurrentes, patrimonio, estadísticas y categorías.
- `test/utils/finance_exporter_test.dart`, `finance_pdf_exporter_test.dart`: hojas XLSX y PDF.
- `test/screen/finance/*`: pantallas y rutas de Finanzas.

Ver la estrategia general en [TESTING.md](TESTING.md).
