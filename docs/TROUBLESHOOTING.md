# SGI · preguntas frecuentes y resolución de problemas

**Corte de revisión:** 23 de diciembre de 2026. Guía práctica para usuarios y para quien da soporte. No sustituye a la [Política de privacidad](PRIVACY_POLICY.md), [EULA_BINARIOS.md](EULA_BINARIOS.md) ni a [SECURITY.md](../SECURITY.md) para reportar vulnerabilidades.

## 1. Primer arranque, bloqueo y recuperación

### «No se pudo desbloquear el almacén» o clave no disponible

SGI falla cerrado cuando detecta datos cifrados sin una clave válida; no crea una clave nueva que ocultaría los datos. Opciones:

1. Reintentar el arranque.
2. Si la clave local sigue disponible, restaurar una **copia interna** desde la pantalla de recuperación (misma instalación).
3. Si no, restaurar una **copia portable** y su frase de paso. Si el dispositivo cambió o se reinstaló la app, la clave local no migra sola: la copia portable es la vía de recuperación.

### «Datos dañados» o documentos ilegibles

SGI enumera los documentos que no pudo deserializar y los omite para que el resto de la app siga usable; no los borra durante el arranque. Restaura una copia interna/portable anterior o exporta los datos legibles que aún se lean. Un ciphertext dañado no se re-cifra como plaintext.

### Olvidé el PIN o la biometría

El PIN es un bloqueo de interfaz, no la clave de cifrado. Si se pierde el PIN, se necesita recuperar/restablecer el acceso según el flujo de bloqueo; la clave de datos no se puede derivar del PIN. La biometría se gestiona en el sistema operativo.

### Olvidé la frase de paso de la copia portable

No se puede recuperar. La frase protege la clave de datos mediante PBKDF2 y no hay escrow ni servidor del desarrollador. Conserva la frase en un gestor de contraseñas o lugar seguro.

## 2. Copias de seguridad y exportaciones

### ¿Qué diferencia hay entre copia interna, copia portable y exportación legible?

| Tipo | Cifrado | Sirve para | Dónde |
|---|---|---|---|
| Copia interna | Sí, con la clave local | Recuperar la misma instalación | `brain/backups/`, retención 7 |
| Copia portable | Sí, con frase de paso | Migrar o recuperar en otro dispositivo | Archivo que comparte/guarda el usuario |
| Exportación legible | **No** (JSON/ZIP/PDF/XLSX) | Leer o procesar los datos fuera de SGI | Archivo que comparte/guarda el usuario |

### ¿Por qué la copia interna no aparece o falla?

Se intenta una copia automática al día tras el flush de providers (arranque, paso a segundo plano o cambio de día). Gestión de datos muestra la última copia, cuántas se conservan y si la automática falló. Si el almacén supera el presupuesto de 104 MiB (por ejemplo por adjuntos antiguos), reduce datos o adjuntos antes de reintentar.

### «Exportar datos legibles» avisa de que no está cifrado

Es intencionado: crea un ZIP con documentos activos y planes diarios en JSON formateado y un `manifest.json`. No incluye adjuntos, ajustes/claves API, papelera ni copias; omite ilegibles y lo indica en el manifiesto. Compártelo solo por un canal seguro. Las copias temporales se borran best-effort, pero la app receptora puede conservar el archivo.

### ¿Cómo se mide la antigüedad de la última copia portable?

Al compartir correctamente una copia portable se guarda la fecha cifrada en ajustes. Gestión de datos avisa si no hay ninguna o tiene más de 30 días. Si las notificaciones y el recordatorio de copia portable están activos, se programa una notificación local a los 30 días (09:00 en la zona configurada). Si el aviso ya venció, no se repite a diario: se muestra el aviso en la app.

### La restauración no acepta mi archivo

Comprueba que sea un `.zip` de copia de SGI (v1, v2 o v3), que la contraseña sea la de esa copia y que el archivo no esté truncado. Los límites actuales son 128 MiB comprimido/expandido, 65 MiB por entrada y 10.000 entradas. Un ZIP ajeno o manipulado se rechaza sin reemplazar los datos.

### ¿Borrar datos elimina mis copias?

No. Borrar en la app elimina el almacén local y la papelera (no es un borrado criptográfico certificado), pero no elimina copias portables, exportaciones legibles, capturas ni cachés de terceros que ya existan fuera de SGI.

## 3. Finanzas

### Importar CSV/XLSX: columnas y formatos aceptados

- CSV con separador coma, punto y coma o tabulador; UTF-8 o Latin-1; admite BOM y campos entrecomillados.
- XLSX: se lee la primera hoja.
- Cabeceras ES/EN: `Fecha/Date`, `Tipo/Type` e `Importe/Amount` (obligatorias); `Categoría/Category`, `Descripción/Description`, `Notas/Notes` (opcionales).
- Tipos: `Ingreso(s)/Income` o `Gasto(s)/Expense`; el importe se toma en valor absoluto.
- Fechas ISO (`yyyy-MM-dd` con hora opcional) o `dd/MM/yyyy`; importes con coma o punto decimal y separadores de miles.

Límites: 8 MiB y 5.000 filas; el archivo entero se rechaza si faltan columnas obligatorias. Las filas inválidas se omiten y se cuentan en la confirmación. Las categorías desconocidas se crean automáticamente y la importación es atómica (rollback si falla el guardado). **No hay detección de duplicados**: importar dos veces el mismo archivo duplica los movimientos.

### Reutilizar el presupuesto del mes anterior

Si el mes seleccionado no tiene presupuesto y el anterior sí, aparece «Reutilizar mes anterior». Abre el formulario precargado con ingresos, gastos y límites del mes anterior; al guardar se crea un presupuesto nuevo para el mes actual sin modificar el anterior. No es un arrastre automático de saldos sobrantes.

### Exportar movimientos

El menú de exportación de Finanzas genera PDF individual o XLSX del mes, filtro, selección o todos los movimientos; las hojas incluyen totales/resumen y el XLSX puede editarse e importarse de vuelta si mantiene las columnas esperadas.

## 4. Notificaciones

- **No llegan recordatorios:** revisa el interruptor maestro de Ajustes → Notificaciones, el permiso del sistema y, en Android, el acceso a alarmas exactas. Sin alarmas exactas se usan alarmas inexactas (pueden retrasarse). El ahorro de batería del fabricante también puede retrasarlas.
- **Horas de silencio:** los recordatorios que caen dentro se mueven al final de la ventana cuando la función lo permite; el resumen diario se reprograma según la ventana.
- **Resumen diario:** hasta 30 días en Android y 14 en iOS (límite de notificaciones pendientes); se renueva al abrir la app.
- **Recordatorio de copia portable:** es un aviso local adicional tras exportar una copia portable; se controla en Ajustes → Notificaciones → Copia de seguridad. No requiere red.
- **Avisos oficiales:** se consultan al arrancar, reanudar o abrir la bandeja (mínimo 30 min; deslizar fuerza). La primera descarga solo rellena la bandeja; no notifica avisos antiguos. No hay push mientras la app está cerrada.
- **Contenido en pantalla de bloqueo:** depende del sistema operativo; algunas notificaciones usan visibilidad privada para reducir detalle en lockscreen, pero el ajuste del SO manda.

## 5. Canal firmado, mantenimiento y actualizaciones

- **Sin conexión:** se conserva la última caché firmada válida; si no existe copia o está caducada, el control remoto deja de bloquear (fail-open). Un fallo de red no renueva la caducidad de 72 h.
- **«Servicio en mantenimiento» o módulo desactivado:** proviene de `app-config.json` firmado. Cuando el canal deja de indicarlo o caduca la copia, se restaura el acceso. `dashboard` siempre queda disponible.
- **Aviso de actualización:** en Android, opcional/recomendada se puede posponer durante 24 h desde la primera detección; obligatoria, build revocado, por debajo del mínimo o `mandatoryFrom` bloquean antes. iOS y escritorio ignoran el manifiesto APK.
- **Página de novedades:** se abre una vez por build nuevo; las notas son los mensajes de commit de la release.
- **Canal propio HTTPS no carga:** la URL debe ser `https://`, sin credenciales, query, fragmento ni `..`. Al cambiarla se limpian cachés y seriales. Si la URL vuelve al valor por defecto/inválida, la app usa el canal del repositorio; una URL vacía explícita conserva el respaldo Gist heredado.
- **APK descargada rechazada:** la verificación exige HTTPS, tamaño, SHA-256, paquete `es.sgi.system`, `versionCode`, certificado del manifiesto y ruta canónica; un archivo manipulado no se abre.

## 6. Búsqueda, módulos y ajustes

- **Búsqueda global:** el corpus se construye en memoria; si faltan resultados recientes o acabas de cargar muchas colecciones, vuelve a abrir la búsqueda. Las últimas 10 consultas se guardan cifradas y se pueden borrar.
- **Widgets:** la pantalla de Ajustes es una vista previa informativa; los widgets nativos Android/iOS no están implementados todavía.
- **Plantillas de proyecto:** solo existen las tres integradas; no hay editor de plantillas personalizadas.
- **Sincronización:** no existe sync entre dispositivos ni backend; usa copia portable para trasladar datos.
- **Idioma:** solo EN/ES; los textos deben modificarse en ambos ARB y regenerarse con `flutter gen-l10n`.

## 7. Almacenamiento y rendimiento

- **Límite de adjuntos:** 96 MiB totales y el alta se rechaza si el almacén superaría 104 MiB para garantizar que quepa una copia de 128 MiB. Borra adjuntos antiguos o registros con archivos para liberar espacio.
- **Backups internos:** hasta 7 y 256 MiB totales; se conserva siempre el más reciente.
- **App lenta con muchos datos:** la búsqueda y algunas vistas construyen derivados en memoria; reduce filtros o archivos grandes y consulta [TESTING.md](TESTING.md) para el estado de rendimiento.

## 8. Seguridad, soporte y diagnóstico

- **¿Dónde veo versión, commit y fingerprint?** Ajustes → Acerca de → detalles técnicos (y botón de copiar diagnóstico). Incluye la línea `SGI-AUTH-1` para soporte.
- **¿SGI puede recuperar mis datos?** No: no hay servidor ni acceso a tus registros. Soporte no pide contenido personal ni frases de paso.
- **¿Cómo reporto una vulnerabilidad?** Usa el canal privado de [SECURITY.md](../SECURITY.md), no un issue público.
- **¿Puedo usar claves de API propias?** Sí, se guardan cifradas en `settings.json` y se envían solo al proveedor correspondiente cuando usas esa función. No son secretos de servidor.
- **¿Dónde están las condiciones legales?** En la app, **Ajustes → Acerca de → Legal** (sin conexión), y en el repositorio: [PRIVACY_POLICY.md](PRIVACY_POLICY.md) ([EN](PRIVACY_POLICY_EN.md)), [LEGAL_NOTICE.md](LEGAL_NOTICE.md) ([EN](LEGAL_NOTICE_EN.md)), [EULA_BINARIOS.md](EULA_BINARIOS.md) ([EN](EULA_BINARIOS_EN.md)) y [LICENSING.md](LICENSING.md).

Más detalle técnico: [FUNCTIONAL_GUIDE.md](FUNCTIONAL_GUIDE.md), [ARCHITECTURE.md](ARCHITECTURE.md), [PRIVACY_DATA_INVENTORY.md](PRIVACY_DATA_INVENTORY.md), [SECURITY_MODEL.md](SECURITY_MODEL.md) y [SUPPORT.md](../SUPPORT.md).
