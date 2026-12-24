# Política de privacidad de SGI

**Versión:** 2.2 · **Última actualización:** 24 de diciembre de 2026
**Entrada en vigor:** desde la publicación de esta versión en el repositorio oficial de GitHub del proyecto. La versión aplicable es la incluida en la versión de SGI instalada en tu dispositivo.
**Idioma auténtico:** español. La [versión en inglés](PRIVACY_POLICY_EN.md) es una traducción de cortesía; en caso de discrepancia, prevalece este texto.
**Ubicación oficial:** https://github.com/Sergiio12/SGI/blob/main/docs/PRIVACY_POLICY.md

## 1. Responsable del tratamiento

- **Sergio Asensio Rodríguez**
- Correo de contacto y privacidad: **sergiioar@protonmail.com**

SGI es un proyecto personal, gratuito y sin ánimo de lucro. No existe una sociedad mercantil, un servidor propio ni una cuenta de usuario en SGI, y el titular no obtiene ingresos por la aplicación (sin publicidad, compras integradas ni suscripciones). La distribución oficial se realiza mediante APK firmadas publicadas en la sección **Releases** de https://github.com/Sergiio12/SGI.

## 2. Resumen

SGI es una aplicación de organización personal **offline-first**. Tareas, proyectos, metas, notas, diario, finanzas, calendario, viajes, aparcamiento, bibliotecas, videojuegos, medicamentos y gimnasio se guardan **solo en tu dispositivo**, cifrados con AES-256-GCM. La clave se guarda en el almacén seguro del sistema operativo.

- **No hay cuentas, registro, analítica, telemetría, publicidad ni rastreo.**
- **Tus registros no se envían a servidores del desarrollador** y este no puede acceder a ellos ni recuperarlos.
- La app comprueba automáticamente el canal oficial firmado (el repositorio de GitHub del proyecto o un canal HTTPS que configures) para avisos, novedades, manifiesto de actualización y control remoto. Son lecturas de archivos públicos: no incluyen el contenido de tus registros, solo tu dirección IP y metadatos HTTP habituales.
- Además de esas comprobaciones automáticas, solo salen datos cuando **tú** usas una función que necesita un servicio externo (buscar una película, un lugar, una imagen o los festivos). En ese momento se envía únicamente la consulta y los metadatos técnicos de la conexión al proveedor elegido.
- Puedes usar la app sin conexión para casi todo. Las funciones externas son opcionales.
- La importación de movimientos CSV/XLSX, la exportación legible ZIP y el recordatorio de copia portable se procesan en tu dispositivo: el archivo elegido para importar no se sube a ningún servidor y el ZIP solo sale si tú lo compartes o guardas.
- **No se venden datos personales ni se ceden a terceros con fines publicitarios.**
- **La app no incorpora SDK de analítica, publicidad, atribución ni rastreo.** Las dependencias de terceros incluidas son librerías funcionales de interfaz, almacenamiento, red, cifrado, mapas y documentos; sus licencias están en `NOTICE` y en el visor de licencias de la app.

## 3. Qué datos se guardan y dónde

| Dato | Finalidad | Dónde y cómo |
|---|---|---|
| Tareas, proyectos, metas, notas, etiquetas, eventos, diario, finanzas, viajes, aparcamiento, libros, media, juegos, medicamentos y gimnasio | Funciones de organización que tú eliges | Documentos JSON cifrados (AES-256-GCM) en el almacenamiento privado de la app |
| Papelera | Recuperación temporal de registros borrados | Misma zona cifrada; hasta 30 días |
| Preferencias, perfil, idioma, tema, región, navegación, accesibilidad, notificaciones, bloqueo y claves de API opcionales | Recordar tu configuración | `brain/metadata/settings.json`, cifrado |
| Índice global y planificación diaria | Acelerar la carga y guardar tu plan del día | `brain/metadata/`, cifrado |
| Adjuntos que elijas (notas, diario, aparcamiento) | Asociarlos a tus registros | `brain/attachments/`, cifrado |
| Copias de seguridad internas | Recuperación en el mismo dispositivo | `brain/backups/`, cifradas y limitadas (hasta 7, presupuesto 256 MiB; intento diario al arrancar, pasar a segundo plano o cambiar de día) |
| Copia portable (ZIP) | Migración o recuperación en otro dispositivo | La creas tú bajo demanda; contiene documentos, adjuntos, ajustes (incluidas claves de API opcionales), índice y papelera cifrados con AES-256-GCM y la clave envuelta con PBKDF2/AES-GCM usando tu frase de paso. Solo sale del dispositivo si tú la compartes o guardas; nombres y tamaños del ZIP son visibles |
| Fecha de la última copia portable y preferencia de recordatorio | Avisar de la antigüedad de la copia y programar un recordatorio local | `brain/metadata/settings.json`, cifrado; el recordatorio se programa en el sistema operativo sin red |
| Archivo CSV/XLSX importado en Finanzas | Cargar movimientos | Se lee en memoria durante la importación; no se copia al almacén ni se envía; el selector del sistema puede gestionar su propia copia temporal de servicio |
| Exportaciones legibles que tú pidas (PDF, Markdown, JSON, XLSX o ZIP legible) | Compartir o guardar datos | Temporal del sistema y destino que elijas; **sin cifrar por diseño**; SGI borra su temporal best-effort |
| Portadas y fotos remotas | Mostrar catálogos y destinos | URL guardada en el documento cifrado; la imagen se descarga desde su proveedor y se cachea fuera del almacén cifrado |
| Diagnóstico local | Fallos de la app y soporte | Buffers acotados en memoria (hasta 2.000 entradas y 500 errores); no se envían automáticamente. Los builds de depuración o con `SGI_INTERNAL_DIAGNOSTICS` pueden escribir un log legible local y rotado (2 MiB + 3 rotaciones), nunca en las releases distribuidas. Los textos de error persistidos redactan rutas locales, credenciales de URL y términos de búsqueda. Solo sale lo que tú copies o envíes desde tu app de correo |

Los archivos del almacén viven en el directorio `brain/` dentro del espacio privado de la app. El sistema de archivos puede ver nombres y tamaños aproximados del contenido cifrado. El cifrado en reposo no protege frente a malware o accesos con el dispositivo desbloqueado, capturas de pantalla ni datos que compartas con otra app.

El desarrollador no recibe, conserva ni puede consultar los datos de la tabla anterior. Si la normativa aplicable considerara al titular responsable de algún tratamiento local, este se limitaría a ejecutar la funcionalidad que solicitas en tu propio dispositivo y no se comunicaría a terceros salvo en las transmisiones descritas en la sección 5.

## 4. Permisos del dispositivo

Todos son opcionales y se piden en contexto:

- **Notificaciones:** recordatorios de tareas, eventos, resumen diario, avisos oficiales y recordatorio de copia portable. El contenido puede aparecer en la pantalla de bloqueo según tu sistema y los canales configurados.
- **Archivos y compartición:** los selectores del sistema se usan para importar CSV/XLSX, elegir copias portables y compartir exportaciones. SGI no sube esos archivos a servidores del desarrollador; si compartes una exportación legible, el archivo no está cifrado y lo recibe la app o servicio que elijas.
- **Alarmas exactas (Android):** para que los recordatorios lleguen a la hora. Si no se concede, Android usa alarmas inexactas.
- **Instalación de actualizaciones (Android):** si descargas una actualización desde el canal oficial firmado o desde GitHub Releases, Android puede pedir autorizar la instalación de apps desconocidas para SGI. La app solo abre el instalador tras verificar tamaño, SHA-256, paquete, versión y certificado de la APK, y exigir que el certificado declarado coincida con el certificado oficial de firma de SGI fijado en la aplicación. Nunca instala en silencio.
- **Ubicación (solo en uso):** guardar una ubicación de aparcamiento o buscar lugares cercanos.
- **Cámara y fotos:** adjuntar una imagen a un registro mediante el selector o la cámara del sistema.
- **Biometría:** desbloquear la app. La verificación la hace el sistema operativo; SGI no recibe ni almacena la plantilla biométrica.

Puedes revocar los permisos desde los ajustes del sistema. Las funciones que dependan de ellos dejarán de estar disponibles, pero tus datos locales no se borran.

## 5. Servicios externos y transmisiones de datos

### 5.1. Comprobaciones automáticas del canal oficial

Al arrancar la app y al volver del segundo plano (y al abrir determinadas pantallas), SGI solicita mediante peticiones GET de solo lectura archivos públicos del canal oficial: `notifications.json` (avisos), `announcement.json` (novedades), `update-manifest.json` (política de actualización, solo Android) y `app-config.json` (mantenimiento y módulos desactivados). Por defecto se leen desde el repositorio público `Sergiio12/SGI` en GitHub (incluida la API de commits públicos para avisos de versión); también puedes configurar un canal HTTPS propio en Ajustes. El host recibe tu IP, la hora y metadatos HTTP habituales (incluido un agente de usuario genérico `SGI`); **no se envía contenido de tus registros**.

La app verifica la firma Ed25519 y el serial antes de aplicar esos archivos y guarda cifrada la última copia válida para funcionar sin conexión. Si el canal no responde o la verificación falla, se conserva la última copia válida.

### 5.2. Funciones opcionales iniciadas por ti

Las funciones de la siguiente tabla contactan con el proveedor indicado solo cuando las usas. El proveedor recibe la consulta necesaria, tu dirección IP y metadatos HTTP normales (hora, agente de usuario, idioma). No se envía el contenido de tus registros.

| Función | Proveedor | Qué se envía |
|---|---|---|
| Buscar lugares o convertir coordenadas en dirección | OpenStreetMap/Nominatim (por defecto) o Google Places/Geocoding si lo configuras | Texto de búsqueda o latitud/longitud; con Google, tu clave de API si la has introducido |
| Ver mapas | Servidor de teselas de OpenStreetMap | Zona del mapa que visualizas (nivel de zoom, columna y fila) |
| Festivos | Nager.Date / nagerholidays.com | País y año |
| Buscar películas y series | TVmaze, IMDb o TMDB (opcional, con tu clave) | Título buscado; en TMDB, idioma de la app; las portadas se descargan de su CDN |
| Buscar libros | Open Library o Google Books (opcional) | Texto de búsqueda e idioma; al cargar cubiertas, ID o ISBN; clave opcional de Google Books si la has introducido |
| Buscar videojuegos | CheapShark o RAWG (opcional, con tu clave) | Título buscado; portadas desde el CDN correspondiente |
| Fotos de destinos | Wikipedia/Wikimedia Commons o Google Custom Search (opcional) | Término del lugar e identificadores de página; con Google CSE, tu clave y el ID del motor si los has introducido |
| Abrir una ubicación en mapas | Google Maps, mediante el sistema operativo | Coordenadas incluidas en la URL |
| Cargar portadas y fotos | CDN del proveedor correspondiente (TVmaze, Amazon, TMDB, Open Library, Google Books, Wikimedia u otros devueltos por Google CSE) | Petición de la imagen |
| Importar CSV/XLSX, exportar datos legibles, copia portable y recordatorio de copia | Ninguno (procesamiento local; el recordatorio usa notificaciones locales) | No se envía nada a terceros; la exportación solo se comparte si tú lo decides |

Las claves de API que introduzcas opcionalmente (TMDB, RAWG, Google Books, Google Places/Geocoding y Google Custom Search) se guardan cifradas en los ajustes del dispositivo y viajan directamente al proveedor correspondiente; no se envían al desarrollador ni se incluyen en las exportaciones legibles. La app no compila ninguna clave de API propia.

**No hay cookies** propias ni tecnologías de seguimiento en la app. Los sitios de los proveedores pueden usar sus propias cookies fuera de SGI.

Políticas de privacidad de los proveedores principales:

- OpenStreetMap: https://osmfoundation.org/wiki/Privacy_Policy
- Nominatim: https://operations.osmfoundation.org/policies/nominatim/
- Google: https://policies.google.com/privacy
- TVmaze: https://www.tvmaze.com/privacy
- IMDb: https://www.imdb.com/privacy
- TMDB: https://www.themoviedb.org/privacy-policy
- Open Library / Internet Archive: https://archive.org/about/terms.php
- Nager.Date: https://nagerholidays.com/
- CheapShark: https://www.cheapshark.com/
- RAWG: https://rawg.io/privacy
- Wikimedia: https://foundation.wikimedia.org/wiki/Policy:Privacy_policy
- GitHub: https://docs.github.com/site-policy/privacy-policies/github-privacy-statement

### 5.3. Transferencias internacionales

Algunos proveedores están fuera del Espacio Económico Europeo, principalmente en Estados Unidos (Google, GitHub/Microsoft, IMDb/Amazon, TVmaze, TMDB, Open Library/Internet Archive, RAWG, CheapShark y Wikimedia), Reino Unido (OpenStreetMap/Nominatim) y Suiza (Nager.Date). Las conexiones con los proveedores de búsquedas y catálogos se inician cuando tú usas la función; las lecturas del canal oficial en GitHub pueden ser automáticas al arrancar o reanudar, sin contenido de tus registros. El desarrollador no recibe ni almacena esas consultas. Los proveedores aplican sus propias garantías (por ejemplo, cláusulas contractuales tipo, decisiones de adecuación o marcos de privacidad aplicables) y sus políticas de privacidad.

Si configuras un canal HTTPS propio, las peticiones del canal se dirigirán al host que elijas, que puede estar en cualquier país.

### 5.4. Enlaces externos

La app puede abrir enlaces a sitios de terceros (GitHub, mapas, catálogos de videojuegos, redes de soporte o el texto de la licencia PolyForm). Esas visitas las inicias tú mediante el sistema operativo y se rigen por las condiciones y políticas de cada sitio; SGI no les envía datos adicionales. SGI solo permite a su lanzador externo los esquemas `http`, `https` y `mailto`; las peticiones de red que realiza la propia app usan siempre HTTPS. El navegador o la app que elijas puede aplicar sus propias protecciones al abrir un enlace `http`.

### 5.5. Soporte, correo y diagnóstico compartido

Las acciones de soporte de la app (**Contactar con el desarrollador** y el informe de error) solo abren un borrador en tu aplicación de correo; SGI no envía nada por sí sola. El borrador puede incluir, si decides enviarlo, los datos técnicos públicos que la app muestra en **Ajustes → Acerca de** (versión, número de build, paquete, plataforma y versión del sistema, commit y fingerprint de procedencia) y, en el informe de error, la descripción del error y la pila saneada que la app haya conservado en memoria. El correo lo transmite y almacena tu proveedor de correo hasta el destinatario de soporte, cuyo buzón está alojado en Proton Mail (Proton AG, Suiza; https://proton.me/legal/privacy); el desarrollador lo usa solo para atender tu consulta y lo conserva como máximo 12 meses desde el último contacto, salvo obligación legal o reclamación en curso (sección 7). No incluyas en el correo registros personales, contraseñas, claves de API ni copias de seguridad si no son necesarios para la incidencia.

## 6. Base jurídica

- **Funciones locales:** ejecución de la funcionalidad que solicitas (art. 6.1.b RGPD) y tu propio uso de la app. El contenido lo aportas y lo conservas tú; el desarrollador no accede a él.
- **Servicios externos opcionales:** tu consentimiento al activar y usar cada función o la ejecución de la función que solicitas (art. 6.1.a y 6.1.b RGPD).
- **Comprobaciones automáticas del canal oficial:** interés legítimo en mantener la app actualizada, informar de incidencias y proteger la seguridad (art. 6.1.f RGPD); son lecturas de archivos públicos sin datos personales del usuario.
- **Soporte:** tu consentimiento al escribirme e interés legítimo en responder y resolver incidencias (art. 6.1.a y 6.1.f RGPD).
- **Seguridad:** interés legítimo en proteger la app, prevenir abusos y corregir vulnerabilidades (art. 6.1.f RGPD).

No se tratan categorías especiales de datos (salud, finanzas) en servidores del desarrollador. Si decides guardar esos datos en SGI, permanecen cifrados en tu dispositivo y bajo tu control. No se realiza elaboración de perfiles ni decisiones automatizadas que produzcan efectos jurídicos.

## 7. Conservación

- **Datos locales:** hasta que los borres desde la app, borres sus datos o desinstales SGI.
- **Papelera:** los elementos borrados se conservan hasta 30 días para permitir su recuperación.
- **Copias internas:** hasta siete copias cifradas en el dispositivo (presupuesto 256 MiB), una por día como máximo; se rotan automáticamente y puedes borrarlas desde Gestión de datos.
- **Fecha de última copia portable y recordatorio:** se conservan en ajustes cifrados hasta que borres los datos o restablezcas ajustes; el recordatorio local depende del sistema operativo y puedes desactivarlo en Ajustes.
- **Archivos importados:** el CSV/XLSX elegido se procesa en memoria y no se conserva en el almacén de SGI; la copia temporal del selector pertenece al sistema o plugin.
- **Exportaciones y copias portables:** se guardan donde tú decidas compartirlas o guardarlas. Las exportaciones legibles no están cifradas por diseño; SGI borra su copia temporal de forma best-effort (y limpia restos abandonados al arrancar), no como borrado seguro.
- **Caché del canal y metadatos:** se conservan cifrados en ajustes hasta que se sustituyen por una versión más reciente o se borran los datos.
- **Correo de soporte:** el tiempo necesario para atender la consulta y, como máximo, **12 meses** desde el último contacto, salvo obligación legal o reclamación en curso.
- **Registros de seguridad:** no hay un servidor central que conserve registros de la app. Los diagnósticos locales se mantienen en memoria acotada; solo los builds de depuración o con la define interna de diagnóstico escriben un log local rotado que nunca se publica. El correo de soporte enviado por ti se conserva como máximo 12 meses desde el último contacto, salvo obligación legal o reclamación en curso.

## 8. Tus derechos

Puedes ejercer los derechos de acceso, rectificación, supresión, limitación, portabilidad y oposición, así como retirar tu consentimiento sin que afecte a la licitud del tratamiento previo:

- **Acceso y portabilidad:** usa las exportaciones de la app (PDF, Markdown, JSON, XLSX y el ZIP legible de Gestión de datos) y las copias portables.
- **Rectificación:** edita los registros en la app.
- **Supresión:** borra los datos desde **Ajustes → Gestión de datos** o desinstala la app.
- **Limitación u oposición:** escribe a **sergiioar@protonmail.com**. Como los datos están en tu dispositivo y no en servidores del desarrollador, es posible que no pueda acceder a ellos; te explicaré cómo ejercer el derecho localmente.

Responderé a tu solicitud en el plazo máximo de un mes, ampliable conforme al RGPD. También puedes presentar una reclamación ante la autoridad de control de protección de datos competente de tu lugar de residencia (por ejemplo, la Agencia Española de Protección de Datos: https://www.aepd.es).

## 9. Seguridad

- Cifrado autenticado **AES-256-GCM** de los archivos persistidos, con clave aleatoria de 256 bits en el almacén seguro del sistema.
- En iOS, la clave usa Keychain `unlocked_this_device` y no se sincroniza entre dispositivos.
- PIN opcional y biometría opcional para bloquear la interfaz; el PIN no deriva la clave de cifrado.
- Copias internas cifradas y copia portátil protegida con una frase de paso que tú eliges (PBKDF2-HMAC-SHA256 con 600.000 iteraciones en exportaciones nuevas y AES-GCM; la frase no se puede recuperar).
- Exportación legible ZIP bajo confirmación explícita con aviso de que el archivo no está cifrado; importación CSV/XLSX procesada localmente con límites de tamaño y guardada de forma atómica con rollback.
- Todas las peticiones de red que inicia la propia app usan **HTTPS** con límites de tiempo y tamaño; los enlaces externos que decides abrir en el navegador pueden usar `http` o `https` según el destino. Las notificaciones y recordatorios son locales. Las actualizaciones Android exigen HTTPS y un manifiesto firmado, y comparan el certificado de firma de la APK con el certificado oficial fijado en el binario.
- No hay servidor propio que pueda sufrir una brecha central. Si se detecta una vulnerabilidad que afecte a usuarios, se publicará un aviso de seguridad y una actualización; si implicara datos personales bajo control del responsable, se valorará la notificación a la autoridad de control y a las personas afectadas conforme al RGPD.

Ningún sistema es infalible: el cifrado en reposo no protege frente a malware con el dispositivo desbloqueado, capturas de pantalla ni datos que compartas con otra app. Los recordatorios y notificaciones dependen del sistema operativo, la batería y los ajustes del dispositivo, por lo que no deben usarse para asuntos críticos o de emergencia.

## 10. Menores

SGI no está dirigida a menores de 14 años y no recopila conscientemente datos de menores. No hay cuentas ni funciones sociales. Si un menor usa la app, debe hacerlo con la supervisión de su padre, madre o tutor.

## 11. Aviso importante sobre salud y finanzas

SGI es una herramienta de organización personal. **No sustituye asesoramiento médico, financiero, jurídico ni de ningún otro profesional.** No es un dispositivo médico, no diagnostica, no prescribe y no ejecuta operaciones financieras. Comprueba siempre la información antes de tomar decisiones importantes.

## 12. Cambios en esta política

Esta política puede actualizarse si cambia la app, sus proveedores o la normativa aplicable. La versión y la fecha de última actualización aparecen al inicio. Los cambios sustanciales se anunciarán en el repositorio, en las notas de la release y en la app antes de publicar la versión que los introduzca. La versión aplicable es la incluida en la versión de SGI que tengas instalada.

**Cambios de la versión 2.2 (24-12-2026):** aclaraciones detalladas sobre diagnóstico local y log de depuración, soporte por correo y datos técnicos del borrador, redacción de rutas/credenciales/términos de búsqueda, HTTPS en las peticiones propias frente a enlaces externos, y fijación del certificado oficial de firma Android. No cambian los fines, las bases jurídicas, los proveedores ni la ausencia de envío automático de registros personales.

## 13. Contacto

Para cualquier duda sobre privacidad o protección de datos:

**Sergio Asensio Rodríguez** · **sergiioar@protonmail.com**

También puedes abrir una consulta en https://github.com/Sergiio12/SGI/issues sin incluir datos personales.