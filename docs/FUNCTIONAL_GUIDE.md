# SGI · guía funcional

**Estado revisado:** 24 de diciembre de 2026. La guía describe las funciones implementadas en el código. No afirma que estén certificadas en cada sistema operativo: las pruebas nativas, permisos y restauraciones reales figuran como pendientes de validación en la [lista de release](RELEASE_CHECKLIST.md). Para resolver dudas de uso, consulta [TROUBLESHOOTING.md](TROUBLESHOOTING.md); para el detalle técnico, [ARCHITECTURE.md](ARCHITECTURE.md) y [CODE_MAP.md](CODE_MAP.md).

## Cómo leer el estado

- **Implementado:** hay flujo de UI y lógica local en el código del repositorio.
- **Pendiente:** se propone para una versión futura y no debe anunciarse como disponible.
- **Requiere validación:** existe código, pero hace falta comprobarlo con builds/dispositivos o aclarar un comportamiento antes del release.

## Mapa rápido de módulos

| Módulo | Datos principales | Funciona sin red | Notas |
|---|---|---|---|
| Panel y planificación diaria | Intención, reflexión, tareas y bloques del día; secciones configurables | Sí | Agenda y resumen del día en el Panel |
| Calendario | Eventos, tareas y plazos de proyectos; festivos opcionales | Sí (festivos no) | Vistas mes/semana/día/agenda; Nager.Date opcional |
| Tareas, proyectos y metas | Tareas, subtareas, recurrencias, proyectos, hitos, metas y vínculos | Sí | Plantillas de proyecto integradas y creación atómica |
| Notas y diario | Notas, libretas, etiquetas, adjuntos, entradas de diario | Sí | Exportación de diario PDF/Markdown/JSON |
| Finanzas | Movimientos, categorías, presupuestos, recurrentes, activos, patrimonio | Sí | Importar CSV/XLSX, exportar PDF/XLSX |
| Viajes y aparcamiento | Viajes, destinos, coordenadas, fotos de portada, plaza y foto | Sí (mapas/fotos no) | Fotos remotas por URL; foto de plaza cifrada |
| Bibliotecas y juegos | Libros, media, juegos con estados, notas y portadas | Alta manual sí; catálogos no | TVmaze/IMDb/TMDB, Open Library/Google Books, CheapShark/RAWG |
| Medicamentos y gimnasio | Tomas, pautas, ejercicios, series, peso y récords | Sí | Local-only |
| Búsqueda global | Corpus en memoria + recientes cifradas | Sí | Sin índice persistente ni servicio remoto |
| Ajustes, datos y permisos | Perfil, tema, navegación, notificaciones, bloqueo, canal, backups | Sí | Gestión de datos, exportación legible y copias |

## Primer inicio: onboarding

En una instalación sin `onboarding_completed_v2`, SGI presenta un flujo de cuatro páginas antes de cargar la pantalla principal:

1. **Idioma:** español o inglés. La selección actualiza inmediatamente los textos del propio onboarding.
2. **Región:** país y divisa. La selección fija valores iniciales; ambos pueden cambiarse después en Ajustes.
3. **Permisos:** explica notificaciones, alarmas exactas (solo Android) y ubicación, muestra su estado y permite solicitar cada permiso o activarlos todos. Nada se solicita al arrancar: cada permiso se pide al pulsar su botón o «Activar permisos». Los permisos son opcionales y la configuración termina igualmente.
4. **Apariencia:** color de acento y tema claro/oscuro/sistema.

No hay campo de nombre, carrusel de diapositivas ni recorrido guiado. Si existe un almacén anterior, SGI pregunta antes si conservarlo o borrarlo definitivamente. Al terminar guarda las preferencias y el marcador local; no crea cuenta ni envía el perfil a un servidor de SGI.

El onboarding se dibuja con widgets y textos localizados: no carga capturas ni reproductor de vídeo.

Después del onboarding, la app puede mostrar la pantalla de **Permisos** desde Ajustes, desde la ayuda y desde el banner fijo de permisos pendientes (visible en Inicio y Diario hasta concederlos o descartarlo). La pantalla explica el estado de cada permiso, permite solicitarlos de nuevo y refleja los cambios hechos en Ajustes del sistema al volver a la app.

## Novedades de la versión

La primera vez que se abre un build que el usuario no tenía, SGI muestra un modal con lo que trae esa versión: la versión, la fecha y las notas, cuyo texto es el mensaje de los commits de la release (`assets/changelog.json`, generado por `scripts/generate_changelog.py`).

- Solo aparece en una **actualización**: una instalación nueva marca su build como visto al terminar el onboarding y no recibe el modal.
- Se muestra una vez por build; si el usuario pasa varios builds sin abrir la app, ve las notas de todos los que se saltó.
- El texto de las notas es el del commit (el idioma en que se escribió); el marco del modal (título, versión, fecha y botón) está traducido a español e inglés.

## Navegación y captura

- **Implementado:** quince destinos principales: Panel, Calendario, Tareas, Proyectos, Metas, Notas, Diario, Finanzas, Viajes, Aparcamiento, Media, Juegos, Libros, Medicamentos y Gimnasio. Aparcamiento también se alcanza desde Viajes.
- En pantallas estrechas la barra inferior admite entre 3 y 5 destinos, reordenables u ocultables; en ancho mayor de 900 px se usa el panel lateral con destinos principales. Las pantallas se crean al visitarlas por primera vez y mantienen su estado durante la sesión.
- Inbox de novedades oficiales, búsqueda global, ayuda, papelera, estadísticas por módulo, permisos y Ajustes son superficies complementarias; no son pestañas principales. No hay una vista «Hoy» separada: el Panel reúne el resumen y la agenda del día.
- **Captura rápida:** el botón + abre una hoja con una tarea en lenguaje natural como acción principal y el resto de destinos (nota, proyecto, meta, diario, finanzas, viaje) en una rejilla. La tarea entiende fechas (`hoy`, `mañana`, `el viernes`, `en 3 días`, `dd/mm` según el formato elegido e ISO), horas (`18:30`, `6pm`, `7h`), prioridad (`!alta`, `!urgente`, `!!`), etiquetas (`#casa`) y proyecto (`@lanzamiento`). Lo que reconoce se muestra como chips corregibles antes de guardar; lo que no reconoce se conserva en el título. El icono de búsqueda abre la búsqueda global, no una paleta de comandos.
- El idioma disponible en la app es EN/ES. Las preferencias de localización están en `lib/l10n/app_en.arb` y `app_es.arb`.
- **Ayuda:** el icono `?` abre el **Centro de ayuda**, con buscador de preguntas frecuentes (notificaciones, permisos, datos, copias, uso sin conexión, licencia, bloqueo, sincronización, widgets y documentos legales), primeros pasos, un acceso directo a los ajustes de notificaciones y un tour guiado a pantalla completa con capturas reales de los quince módulos (Panel, Calendario, Tareas, Proyectos, Metas, Notas, Diario, Finanzas, Viajes, Aparcamiento, TV/Cine, Videojuegos, Libros, Medicamentos y Gimnasio) y de Ajustes. Las capturas están agrupadas por objetivo; la de Ajustes se desplaza dentro del marco del teléfono.

## Módulos y flujos principales

### Panel y calendario

- **Panel:** saludo/nombre, intención del día, accesos rápidos, resumen de hoy (tareas, vencidas y completadas), visión general de módulos, tira semanal del calendario, agenda con bloques horarios, vencidas, notas recientes y secciones de estadísticas. Las secciones se pueden mostrar, ocultar y reordenar desde Ajustes.
- **Agenda del día:** la tira semanal del Panel selecciona la fecha y la agenda muestra el plan de ese día; marcar un bloque o una tarea actualiza el plan diario persistente.
- **Planificación:** desde la lista de Tareas se puede arrastrar una tarea a la cabecera para añadirla al plan del día. Los bloques horarios se muestran en la agenda del Panel y se marcan como completados desde ella.
- **Calendario:** cuatro vistas conmutables (Mes, Semana, Día y Agenda de próximos eventos) con navegación por periodo, botón Hoy y salto a fecha. Los eventos tienen tipo configurable (color/icono), recordatorios por defecto y adicionales, todo el día o rango horario; los tipos se gestionan desde la UI y sus recordatorios se reprograman al cambiar la configuración. La vista mensual incluye días adyacentes, puntos o títulos de eventos según el ancho, indicadores de tareas/proyectos y detalle del día ordenado (todo el día primero y luego por hora). Semana y Día dibujan una rejilla horaria con fila «Todo el día» para eventos, tareas y plazos de proyectos, bloques solapados en carriles, línea de hora actual y creación rápida al pulsar un hueco (con la hora redondeada a 15 minutos) y creación de rangos arrastrando con pulsación larga con vista previa en vivo. Desde el calendario se pueden crear eventos y tareas (estas con la fecha del día seleccionado); los objetivos y los proyectos no se crean desde aquí. La Agenda agrupa próximos eventos, tareas y proyectos por día. Unos chips muestran u ocultan festivos, tareas y proyectos y la preferencia se conserva; pulsar un día muestra su detalle y una pulsación larga permite crear un elemento. Los festivos dependen de la preferencia de región y de una consulta opcional a Nager.Date.
- **No hay una vista «Hoy» ni una revisión semanal guiada:** ambas funciones se retiraron; el Panel y la agenda cubren el día y Ajustes conserva las preferencias de panel.

### Tareas y hábitos

- Título, descripción, prioridad, estado, fecha de vencimiento con hora opcional, recordatorios, estimaciones, subtareas, etiquetas, relaciones con proyectos/notas/metas, archivado, papelera y color de tarjeta para la agenda (si no se elige, se usa el color de la prioridad).
- Vistas de lista y agenda. La agenda ofrece día, semana y mes: el día agrupa las tareas por hora, las tareas sin hora aparecen en una fila fija «Todo el día» y el mes es una rejilla de calendario con barras de color por tarea que abre la vista diaria al pulsar un día. Se actualiza al eliminar o completar una tarea. En agenda, pulsar una tarea abre su detalle y una pulsación larga la mete en la selección por lote (con marca de check sobre las elegidas y la misma barra de acciones que en lista); ya no hay menú contextual.
- Filtros, reprogramación y acciones de completar/eliminar. Hay selección por lote en tareas; completar no requiere confirmación, el borrado sí y ofrece deshacer.
- Recurrencias de tareas/hábitos y generación del siguiente elemento en los casos configurados.
- Los recordatorios se programan localmente; un recordatorio recurrente respeta la fecha final, el número máximo de repeticiones y el ancla original de la serie. Los avisos de vencimiento y las recurrencias se reprograman al crear/editar tareas, al reanudar la app y al cambiar los ajustes de notificaciones; las horas de silencio pueden retrasar un aviso.
- **Organización:** la papelera conserva elementos 30 días (con restauración y vaciado); proyectos, metas, tareas y notas admiten selección por lote y acciones confirmadas con deshacer. Los filtros de tareas y movimientos se guardan en la sesión y el orden/vista inicial se configura en Ajustes → Comportamiento.

### Proyectos y metas

- **Proyectos:** estado, prioridad, fechas, objetivo, etiquetas, tareas asociadas, progreso y relaciones.
- **Plantillas de proyecto:** solo hay plantillas integradas («Plan de lanzamiento», «Plan de aprendizaje» y «Plan de evento»); no hay editor de plantillas personalizadas de proyecto. Sus tareas iniciales incluyen hitos representados como tareas con `isMilestone`; al aplicar una plantilla se puede revisar/editar el título, objetivo, color y emoji antes de guardar, y las etiquetas de plantilla se crean si faltan.
- La creación desde plantilla escribe proyecto y tareas iniciales como una unidad recuperable: la app confirma los providers después de persistir el bundle; un fallo interrumpido se revierte al iniciar. Este soporte transaccional forma parte del requisito para habilitar el flujo.
- **Metas:** objetivos mensuales, trimestrales o anuales, con valor actual/meta, fecha, emoji/color y vínculos de contexto; la pantalla muestra progreso y ritmo/proyección. Proyectos y metas admiten acciones por lote con borrado confirmado y deshacer. Los vínculos entre notas, tareas, proyectos, metas y diario se muestran en paneles contextuales y se limpian de forma coherente al borrar.

### Inbox de novedades, notas y diario

- **Inbox:** bandeja de avisos oficiales del desarrollador leídos del canal firmado del repositorio original SGI (`channel/notifications.json`), con no leídos, búsqueda, detalle y enlace opcional. La última copia válida se guarda cifrada y funciona sin conexión; un aviso nuevo genera una notificación local, salvo en la primera descarga, que solo rellena la bandeja. No es una bandeja de captura: las ideas se guardan directamente como nota, tarea o proyecto desde la captura rápida. El historial de versiones del changelog sigue siendo un diálogo aparte.
- **Notas:** editor de texto, libretas, etiquetas, favoritos, adjuntos y relaciones con tareas/proyectos/metas. Hay selección por lote para ciertas operaciones.
- **Diario:** entradas por día con plantillas de escritura, estado de ánimo, valoración, etiquetas, adjuntos y relaciones con otros elementos. Las entradas se pueden exportar a PDF, Markdown o JSON desde la pantalla de diario; los temporales se limpian best-effort y el archivo compartido es legible por diseño.
- **Exportaciones de diario:** PDF, Markdown y JSON. Los PDF de elementos y del diario comparten cabecera de marca, resumen, metadatos y aviso de confidencialidad; Markdown incluye el mismo aviso. Son archivos legibles compartidos mediante el sistema; la limpieza posterior es best-effort.

### Finanzas

- Ingresos y gastos, categorías (por defecto localizadas ES/EN y personalizables con color/icono), presupuestos mensuales, activos, resúmenes, análisis por categoría, estimación de patrimonio y transacciones recurrentes idempotentes.
- **Límites por categoría:** el presupuesto mensual admite un límite opcional por categoría de gasto. La tarjeta de presupuesto muestra el gasto real frente al límite, marca con texto y color las categorías excedidas y resume cuántas lo están. Si el mes no tiene presupuesto y el anterior sí, «Reutilizar mes anterior» abre el formulario con esos valores como punto de partida editable; el mes anterior no se modifica.
- **Recurrencias y patrimonio:** las reglas recurrentes se materializan de forma idempotente y respetan la papelera; el patrimonio estima activos declarados más el flujo neto posterior a la fecha de valoración y muestra un histórico de 12 meses marcado como estimado.
- **Exportación actual:** el menú de exportación permite elegir periodo, resultado filtrado, selección o todos los movimientos; genera una hoja `.xlsx` con cabecera de tabla con estilo, importes numéricos, totales, hoja de resumen con periodo/balance/aviso de confidencialidad y, cuando aplica, hojas de gastos por categoría y presupuesto. También hay exportación PDF individual de transacción. Detalle técnico en [`FINANCE_MODULE.md`](FINANCE_MODULE.md).
- **Importación CSV/XLSX:** el menú de Finanzas permite importar movimientos desde un `.csv` (coma, punto y coma o tabulador; UTF-8 o Latin-1) o `.xlsx` (primera hoja) con columnas Fecha, Tipo e Importe (y opcionalmente Categoría, Descripción y Notas, en español o inglés); fechas ISO o `dd/MM/yyyy`, importes con coma/punto y separadores de miles válidos (se rechazan importes malformados y los ingresos negativos); límites de 8 MiB comprimidos, 5.000 filas y, en XLSX, preflight del ZIP (hasta 4.096 entradas, 64 MiB expandidos reales) que infla cada entrada en un sink acotado y exige que el tamaño real coincida con el declarado antes de decodificar la hoja; se rechazan cabeceras ZIP falsificadas y symlinks. Antes de guardar muestra cuántos movimientos son válidos y cuántas filas se omitirán; las categorías nuevas se crean automáticamente y toda la importación se revierte si falla el guardado. No detecta duplicados ni sube el archivo a la red.

### Viajes, aparcamiento, libros, media y juegos

- **Viajes:** destino, fechas, estado, notas y coordenadas; las fotos de portada se buscan en fuentes remotas (Wikimedia Commons por defecto, o Google Custom Search si se configura) y se guardan como URLs, no como adjuntos cifrados locales. La fecha de fin no puede ser anterior a la de inicio; editar un viaje conserva sus etiquetas, favorito y archivo.
- **Aparcamiento:** ubicación/dirección, notas, matrícula/etiqueta del sitio y foto opcional; los bytes de la foto seleccionada se copian al almacén cifrado.
- **Libros:** biblioteca personal con búsqueda/cubiertas de Open Library (predeterminado) o Google Books, y estados de lectura. La clave de Google Books es opcional. El formulario permite corregir a mano título, autor, número de páginas y página actual (también sin conexión); la página actual alimenta la barra de progreso. Los libros en pausa o abandonados no están en ninguna pestaña: el contador junto a «Añadir» abre la lista de los que quedan fuera.
- **Media:** biblioteca personal de cine/televisión con estados; por defecto series vía TVmaze y películas vía el buscador de IMDb (Apple retiró las películas del catálogo de iTunes Search), o TMDB si se elige y se añade su clave v3. El formulario permite corregir título, temporadas y episodios, y conserva la imagen de fondo. Las series en pausa o abandonadas se alcanzan desde el contador junto a «Añadir». Los campos guardados se nombran por el catálogo de origen (`externalId` / `externalRating`), no por un proveedor concreto.
- **Juegos:** biblioteca personal con estados (jugando/completado/lista de deseos/en pausa/abandonado), valoración personal 1–5, nota del catálogo, etiquetas de plataforma y portadas; búsqueda con CheapShark (predeterminado, sin clave) o RAWG con la clave del usuario. El alta manual funciona sin conexión.
- **Fuentes de datos:** Ajustes > Fuentes de datos permite escoger proveedor para media, libros, juegos, ubicaciones y fotos. Si un proveedor de pago no tiene clave, la búsqueda usa la fuente gratuita predeterminada; la selección se conserva y se puede completar después. Las claves se guardan cifradas en el dispositivo.

### Salud

- **Medicamentos:** registro de tomas por día con nombre, tipo, dosis, vía, notas y hora; la pantalla permite navegar por días, consultar el historial, repetir tomas recientes con un toque y gestionar pautas con varias horas y días de la semana. Las tomas previstas del día se marcan directamente y cada pauta puede pausarse sin borrar su historial.
- **Gimnasio:** entrenamientos con actividad, duración y ejercicios (series, repeticiones y peso), con vistas de entrenamiento y progreso, repetición del último entrenamiento, sugerencias de ejercicios recientes y récords personales de peso. Los datos son locales y no se envían a ningún servicio.

## Búsqueda global

La búsqueda arma su corpus en memoria a partir de las colecciones cargadas; no guarda un índice de texto completo persistente. Consulta tareas, proyectos, notas, metas, diario, eventos, libros, media, viajes, aparcamiento, medicamentos, gimnasio y finanzas. Los resultados enseñan contexto/fragmento y pueden abrir el registro.

Operadores documentados en el código:

- Tipo: `type:` / `tipo:`.
- Etiqueta: `tag:` / `etiqueta:`.
- Estado: `status:` / `estado:`.
- Relaciones: `linked:`, `enlace:`, `relacionado:` y alias implementados.
- Fechas: `before:` / `antes:`, `after:` / `después:` y `on:` / `día:`. La fecha se escribe en el formato configurado en Ajustes (por defecto `dd/MM/yyyy`); el formato ISO siempre se acepta.

Las **búsquedas recientes** se guardan en los ajustes cifrados del dispositivo (máximo 10, sin duplicados, la más reciente primero) y se pueden quitar una a una o limpiar todas; también se limpian al borrar datos. El corpus de texto sigue siendo en memoria. La búsqueda ignora mayúsculas y acentos (`cancion` encuentra `canción`) y extrae el texto legible del diario en lugar de indexar su JSON interno. No usa IA ni envía el texto a un servicio de búsqueda remoto; algunas pantallas de catálogo/lugares realizan sus propias consultas externas al proveedor correspondiente.

## Ajustes: personalización y controles

La pantalla de Ajustes incorpora búsqueda por título/subtítulo y agrupa controles por sección:

- **Perfil:** nombre visible y avatar emoji.
- **Apariencia:** tema claro/oscuro/sistema, color de acento, color dinámico si la plataforma lo admite y efectos con vista previa en vivo: radio de esquinas, velocidad de animación, negro puro OLED y reducir transparencias.
- **Inicio y navegación:** mostrar/ocultar y reordenar secciones del Panel, elementos y visibilidad de la barra de navegación, etiquetas de la barra (siempre, solo la activa o nunca), pestaña de inicio o reanudar la última pestaña, y visibilidad de las secciones de la barra lateral en pantallas anchas (su ancho se ajusta arrastrando y se recuerda).
- **Comportamiento:** animaciones de esqueleto (shimmer), duración de los avisos flotantes, encabezados de lista compactos (la búsqueda y los filtros empiezan ocultos) y vista/orden predeterminados de Tareas (lista/agenda y orden), Notas (lista/cuadrícula y orden), Proyectos, Metas, Finanzas (diario/mensual/anual) y Diario (mes/semana/año).
- **Idioma y región:** EN/ES, país, comunidad autónoma para filtrar festivos regionales, divisa, mostrar festivos y color de festivos; formato: primer día de la semana, formato de fecha, reloj de 24 h, posición del símbolo de divisa y decimales.
- **Accesibilidad e interacción:** escala tipográfica 0,8–1,15, modo compacto, reducir movimiento y vibración con intensidad.
- **Productividad:** recordatorios, horas de silencio, resumen diario, recordatorio de copia portable y preferencias de notificación.
- **Notificaciones:** interruptor maestro, avisos de novedades de la app, recordatorio de copia portable a los 30 días de la última exportación (activable), canal oficial autoalojado (URL base HTTPS; vacío/restaurado vuelve al repositorio SGI), pruebas de notificación y permisos.
- **Privacidad:** PIN opcional, biometría del dispositivo y tiempo de bloqueo. El PIN protege la interfaz; el cifrado local funciona por separado.
- **Permisos:** pantalla que explica y solicita notificaciones, alarmas exactas (Android) y ubicación; un aviso fijo bajo la cabecera recuerda los permisos pendientes en Inicio y Diario y se oculta al desplazar.
- **Datos:** tamaño/desglose de almacenamiento, exportación/restauración portable, copias internas y borrado.
- **Widgets:** la pantalla muestra una vista previa del widget previsto y un aviso de que los widgets nativos todavía no están disponibles; no hay pasos de instalación.
- **Diagnóstico:** herramientas para simular fallos y previsualizar avisos; solo se registran desde `kDebugMode` y la pantalla no se muestra en release. En release los diagnósticos quedan en memoria acotada; al copiar un error o redactar un correo de soporte se redactan rutas locales, credenciales de URL, coordenadas y términos de búsqueda.

## Notificaciones y recordatorios

- **Permisos:** SGI inicializa el servicio de notificaciones sin pedir permiso al arrancar. Las notificaciones se solicitan desde la página de permisos del onboarding, **Ajustes → Permisos** o al activar recordatorios; en Android también se ofrece el acceso a alarmas exactas y, sin él, se usan alarmas inexactas. El banner fijo de Inicio/Diario recuerda permisos pendientes.
- **Canales:** tareas/recordatorios, resumen diario, eventos (sonido por defecto, silencioso o vibración) y copia portable tienen canales Android propios; en iOS se respeta el límite de notificaciones pendientes (presupuesto para tareas, resumen de 14 días y eventos).
- **Resumen diario:** se programa a la hora elegida; en Android cubre 30 días y en iOS 14, regenerándose al abrir la app y al cambiar ajustes. Respeta horas de silencio y cuenta tareas de cada día.
- **Copia portable:** si el interruptor de Ajustes → Notificaciones → Copia de seguridad está activo (por defecto sí), exportar una copia portable con éxito programa un aviso local 30 días después a las 09:00 en la zona configurada (desplazado si cae en horas de silencio). Al tocarlo se abre Gestión de datos. Si ya venció, no se repite a diario: queda el aviso visible en la app.
- **Avisos oficiales:** un lote firmado nuevo genera una notificación local del aviso más reciente tras la primera descarga; no hay push con la app cerrada.
- **Privacidad:** el contenido de una notificación puede verse en la pantalla de bloqueo según el ajuste del sistema; algunas notificaciones usan visibilidad privada.

## Actualizaciones firmadas y control remoto

- **Canal oficial:** por defecto la app lee el canal firmado del repositorio original público `Sergiio12/SGI` (`notifications.json`, `announcement.json`, `update-manifest.json`, `app-config.json`). La URL base puede cambiarse en Ajustes > Notificaciones o con `SGI_CHANNEL_BASE_URL` (HTTPS, sin credenciales, query, fragmento ni `..`). Al cambiarla se limpian cachés y seriales del canal anterior.
- **Integridad:** todos los sobres usan Ed25519 (`SignedEnvelope` schema 2 con firma sobre metadatos y payload; de schema 1 heredado solo se acepta el payload y su serial no autenticado se ignora) con clave pública incluida en la app, serial monótono en schema 2 y caché cifrada reverificada al cargar. Sin clave configurada la app falla cerrada; las builds release ignoran el escape hatch de feeds sin firma.
- **Actualizaciones (Android):** el manifiesto firmado declara versión/build nuevos, mínimo soportado, política (`optional`, `recommended`, `mandatory`), fecha obligatoria y builds revocados. Las políticas opcional/recomendada muestran un aviso descartable durante 24 h desde la primera detección pendiente; después la app bloquea hasta actualizar. La política obligatoria, un build revocado, un build por debajo del mínimo o el vencimiento de `mandatoryFrom` bloquean de inmediato con pantalla no descartable. El manifiesto describe una APK Android: el gate se omite en iOS y escritorio.
- **Commits #MAJOR/#MINOR:** en Android la app detecta commits nuevos etiquetados en el repositorio original; el bloqueo se aplica cuando el manifiesto firmado ya anuncia una actualización disponible, evitando dejar la app atrapada antes de que exista release. El proceso de publicación exige política obligatoria mientras detecta un commit etiquetado pendiente.
- **Descarga:** SGI se distribuye como APK directa desde GitHub Releases. La app exige HTTPS, limita el tamaño de descarga y de los cuerpos de error, y verifica tamaño, SHA-256, paquete, `versionCode` y certificado antes de abrir el instalador; además, el manifiesto firmado debe declarar el certificado oficial de firma Android fijado en el binario. En Android 8+ pide autorizar la instalación de apps desconocidas para SGI y solo continúa tras concederlo. iOS y escritorio quedan fuera de este manifiesto APK. La app no instala APK silenciosamente ni borra datos locales.
- **Control remoto:** el canal firmado `app-config.json` puede activar mantenimiento global (pantalla bloqueante) o desactivar módulos concretos (pantalla de módulo desactivado; `dashboard` siempre disponible). Si la red o la validación fallan se conserva la última copia verificada o se permite todo si no existe copia; la copia caduca a las 72 h sin un refresco correcto y un fallo no renueva el plazo.

## Persistencia, backup y exportación

- Los documentos/settings/índice/adjuntos persistidos se cifran con clave del dispositivo; la copia interna es para recuperación de esa instalación. Se intenta una copia automática al día tras el flush de providers al arrancar, al pasar a segundo plano y en el cambio de día; Gestión de datos indica la última copia, la retención (hasta 7, presupuesto 256 MiB) y si falló la automática.
- La papelera cubre tareas, proyectos, notas, metas, transacciones financieras, libros, media y diario; los elementos se purgan a los 30 días y los adjuntos se conservan mientras una nota o entrada viva los referencie.
- El backup portable pide confirmación de frase de paso de al menos 12 caracteres y permite restaurar en otra instalación si se conserva la frase.
- El planificador diario guarda un archivo cifrado por día; los documentos antiguos con todas las intenciones, reflexiones y bloques en cuatro JSON se leen y migran al abrir cada día.
- Los adjuntos nuevos se limitan a 96 MiB en total y el alta se rechaza si el almacén completo superaría 104 MiB, por debajo del presupuesto de 128 MiB del backup.
- La pantalla Gestión de datos no presenta historial de fecha/resultado de backups ni una restauración selectiva por módulo. Sí muestra tamaños por documentos, adjuntos, metadatos, backups, papelera y temporales, la fecha del último backup interno y de la última copia portable exportada, con aviso si nunca se exportó una o han pasado más de 30 días; si las notificaciones y el recordatorio de copia portable están activos, programa un aviso local a los 30 días de la última exportación. También permite gestionar algunos directorios.
- **Exportar datos legibles** (Gestión de datos) pide confirmación, crea un ZIP sin cifrar (`sgi_export_readable_<stamp>.zip`, límite 128 MiB) con los documentos activos y los planes diarios en JSON formateado y lo entrega al selector de compartir. No incluye adjuntos, ajustes/claves de API, papelera ni copias; `manifest.json` indica formato, versión, fecha, recuentos e incluidos/excluidos, y cuántos elementos se omitieron por no poder leerse. El ZIP no está cifrado y cualquiera que lo reciba puede leerlo; el staging y el ZIP temporales usan prefijos limpiados al arrancar.
- Exportar diario o Finanzas produce formatos legibles; el selector de compartir puede entregar el archivo a otras apps. El borrado temporal no puede eliminar la copia que conserve el receptor.

Consulta [`ARCHITECTURE.md`](ARCHITECTURE.md) para los componentes internos y [`PRIVACY_DATA_INVENTORY.md`](PRIVACY_DATA_INVENTORY.md) para ubicación, permisos y red.

## Integraciones y privacidad funcional

- No hay login obligatorio, backend propio ni sync automático entre dispositivos.
- Notificaciones programadas: locales del sistema; sus títulos/detalles pueden quedar visibles en la pantalla de bloqueo según el dispositivo.
- Lugares/mapas, festivos, catálogos, juegos e imágenes consultan proveedores externos opcionales. Los hosts y campos de consulta observados están en el inventario de privacidad. Las peticiones de red propias de la app usan HTTPS; los enlaces que el usuario abre en el navegador pueden usar `http` o `https`.
- Los avisos oficiales, cambios y manifiestos se leen del repositorio público original; la herramienta privada del mantenedor firma los sobres y la app solo contiene la clave pública. No se envía contenido del usuario.

## Autoría y licencia visibles en la app

`Ajustes > Acerca de` muestra primero la identidad de la app, la versión y la plataforma, y deja el resto plegado para no convertir la pantalla en un volcado:

- **Detalles técnicos (plegable):** autoría, compilación, paquete, versión del sistema, commit de origen —o «compilación de desarrollo» si se compiló sin `--dart-define`—, fingerprint SHA-256 corto y licencia. Incluye un botón para copiar el diagnóstico completo, usado por el correo de soporte.
- **Proyecto y licencias:** «Ver licencia completa» abre el visor de la licencia PolyForm; «Ver código fuente» abre el repositorio; **Licencias externas** abre un visor con buscador, agrupación por secciones y detalle por paquete o fuente (con opción de copiar las licencias).
- **Legal:** Política de privacidad, Aviso legal y Términos de uso del binario oficial, en su versión 2.2 (24 de diciembre de 2026), en español o en su traducción de cortesía al inglés según el idioma de la app (el texto auténtico es el español), legibles sin conexión. El visor carga directamente los mismos archivos Markdown de `docs/` que están en el repositorio (no hay copias legales separadas) y los presenta formateados: títulos, párrafos, negritas, código en línea, listas y tablas legibles, sin mostrar los símbolos Markdown crudos. El botón **Ver en el repositorio** abre en GitHub el archivo exacto correspondiente, y los enlaces relativos entre documentos se resuelven a su URL del repositorio.
- **Contacto:** «Contactar con el desarrollador» en Ajustes redacta un correo con asunto localizado, saludo, espacio para describir el problema y un pie con los datos técnicos necesarios, incluida la línea `SGI-AUTH-1` para verificación de autenticidad.
- **Autoría y procedencia:** titular (`Sergio Asensio Rodríguez`), licencia `PolyForm-Noncommercial-1.0.0` (source-available: uso personal y no comercial, cambios y distribución no comercial permitidos conservando la licencia y los avisos; uso comercial no permitido), commit y fingerprint.
- Ese fingerprint se calcula **en el dispositivo**, sin red ni identificadores, y se puede reproducir con `python3 scripts/verify_provenance.py --commit <sha>`. Sirve para comprobar que un binario corresponde a un commit publicado.
- El código es **source-available, no Open Source (OSI)**: consulta, uso privado, cambios y distribución no comercial permitidos conservando la licencia y los avisos; el uso comercial no está permitido. Detalle en [`LICENSING.md`](LICENSING.md) y [`PROVENANCE.md`](PROVENANCE.md).

`Gestión de datos` añade un aviso si algún documento cifrado no pudo leerse: indica cuántos son y que restaurar una copia anterior puede recuperarlos. Los documentos afectados no se borran.

## Seguridad y privacidad para personas que prueban la app

- **Copia portable:** usa una frase de paso de al menos 12 caracteres que no reutilices en otros servicios y guárdala fuera del dispositivo. Sin ella la copia no se puede descifrar; el desarrollador no tiene servidor ni clave de recuperación. Guarda al menos una copia portable fuera del teléfono: las copias internas solo sirven para la misma instalación.
- **Exportaciones legibles:** PDF, Markdown, JSON, XLSX y el ZIP de Gestión de datos **no están cifrados**. El ZIP legible excluye adjuntos, ajustes/claves, papelera y copias, y SGI borra sus temporales best-effort, pero cualquier app o persona que reciba el archivo puede conservarlo.
- **Bloqueo de interfaz:** PIN y biometría protegen la UI, no sustituyen el cifrado en reposo ni la clave de datos. Activa la protección de pantalla en Ajustes → Privacidad si no quieres capturas o miniaturas en la vista de apps recientes.
- **Actualizaciones:** instala APK solo desde la sección Releases del repositorio oficial o desde el canal firmado de la app. La app exige HTTPS, manifiesto firmado Ed25519 con serial, SHA-256 y el certificado oficial de firma Android fijado en el binario; el instalador del sistema siempre pide confirmación. Desconfía de APK reempaquetadas o de canales de terceros.
- **Claves de API:** son opcionales, se guardan cifradas en los ajustes y viajan directamente al proveedor elegido. Restríngelas por API, app o huella cuando el proveedor lo permita y no las compartas en issues, capturas ni correos.
- **Restauración de copias:** restaura solo copias propias o de confianza. Una copia portable incluye ajustes y datos de la app (cifrados con la frase); una copia antigua o ajena puede contener ajustes, marcadores o documentos no deseados y el usuario debe revisarla antes de confirmar.
- **Diagnósticos y soporte:** en release los diagnósticos quedan en memoria acotada y no se envían solos. Al copiar un error o preparar un correo de soporte se redactan rutas locales, credenciales, coordenadas y términos de búsqueda, pero revisa siempre el texto antes de enviarlo y no incluyas registros personales, contraseñas ni claves.
- **Canal oficial y privacidad:** las comprobaciones automáticas del canal solo descargan archivos públicos sin contenido de tus registros. Un canal HTTPS propio en Ajustes → Notificaciones debe ser de confianza: aunque la firma impide falsificar contenido, el host elegido ve tu IP y metadatos HTTP.
- **Permisos:** notificaciones, alarmas exactas, ubicación, cámara/fotos y biometría son opcionales y se pueden revocar en Ajustes del sistema sin borrar los datos locales.

## Glosario rápido

| Término | Significado en SGI |
|---|---|
| **Offline-first** | La app funciona sin conexión; la red solo se usa en funciones opcionales concretas. |
| **SGIENC03** | Formato actual de cifrado en reposo (AES-256-GCM por bloques de 64 KiB, prefijo de nonce de 96 bits y AAD por ruta/contexto). |
| **Copia interna** | Backup cifrado con la clave local en `brain/backups/`, para la misma instalación (hasta 7, presupuesto 256 MiB). |
| **Copia portable** | ZIP con archivos cifrados y clave envuelta con frase de paso (PBKDF2 + AES-GCM); sirve para migrar/restaurar en otro dispositivo. |
| **Exportación legible** | Archivo legible sin cifrar por diseño (PDF/Markdown/JSON/XLSX/ZIP) que el usuario comparte; el ZIP de Gestión de datos excluye adjuntos, ajustes/claves, papelera y copias. |
| **Canal firmado** | Archivos públicos `notifications.json`, `announcement.json`, `update-manifest.json` y `app-config.json` firmados con Ed25519 y verificados con la clave pública embebida. |
| **Serial anti-replay** | Número creciente por canal que impide aceptar versiones antiguas o reutilizadas de un sobre firmado. |
| **Sello/fingerprint de procedencia** | SHA-256 reproducible del commit/versión/licencia mostrado en Ajustes > Acerca de y verificable con `scripts/verify_provenance.py`. |
| **SGI-AUTH-1** | Línea codificada con datos técnicos del build y huella que la app incluye en el correo de soporte para verificación. |
| **Papelera** | Documentos eliminados recuperables durante 30 días; los adjuntos referenciados por registros vivos se conservan. |
| **Bloqueo de interfaz** | PIN/biometría opcional que protege la UI; no deriva ni sustituye la clave de cifrado de datos. |
| **Fail-closed / fail-open** | Fail-closed: ante clave ausente o ciphertext dañado no se inventan datos vacíos. Fail-open del control remoto: ante error de red se conserva la última copia válida o se permite todo si no existe, con caducidad de 72 h. |

## Pendiente y validación necesaria

### No implementado / roadmap

- Cuenta, backend, sync cifrado multi-dispositivo, web clipper, REST API, IA, mapas offline y widgets nativos (la pantalla «Widgets» es solo vista previa).
- Plantillas de proyecto creadas por el usuario; por ahora, solo integradas.
- Exportación legible selectiva por módulo/proyecto o con adjuntos desde Gestión de datos; la exportación legible actual cubre documentos activos y planes diarios, no adjuntos ni ajustes.
- Refresco en segundo plano del canal firmado (WorkManager/BGTaskScheduler): hoy las comprobaciones remotas ocurren al abrir/reanudar o al usar la bandeja.
- Destino externo persistente elegido por el usuario para copias portables: hoy se usa el selector/compartición del sistema y la fecha de la última exportación se registra cuando el sistema confirma el compartido.
- Suite `integration_test` real en dispositivo/emulador en CI; ver [TESTING.md](TESTING.md).

### Requiere validación antes del release

- Probar en Android/iOS el consentimiento in-app antes del prompt del SO, la denegación, el cambio desde Ajustes y la conservación de eventos existentes al desactivar; contrastar los datos escritos con el inventario de privacidad y la política. Incluye la página de permisos del onboarding, la pantalla de permisos y el banner del inicio.
- Probar permisos/denegaciones, restauración portable, límites con datasets reales, migraciones y limpieza de temporales en dispositivos.
- Confirmar qué fuentes remotas/cachés se solicitan en cada flujo, incluidos mapas, festivos y catálogos.
- Probar el canal firmado completo en builds firmados: avisos, mantenimiento, módulos desactivados, actualización opcional/recomendada con 24 h de gracia, actualización obligatoria, build revocado y descarga directa verificada; comprobar que iOS/escritorio ignoran el manifiesto APK y probar también el canal propio HTTPS.
- Ejecutar `flutter gen-l10n`, `flutter analyze`, `flutter test` y builds con la versión Flutter fijada por CI; los checks estáticos locales no equivalen a compilación.
- Probar EN/ES, configuración regional, onboarding con almacén previo y herramientas de debug ausentes en build release.

Ver [RELEASE_CHECKLIST.md](RELEASE_CHECKLIST.md), [AUTHENTICITY.md](AUTHENTICITY.md), [TESTING.md](TESTING.md) y [TROUBLESHOOTING.md](TROUBLESHOOTING.md).