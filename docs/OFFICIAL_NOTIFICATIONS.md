# Avisos oficiales

La bandeja de **Avisos oficiales** solo muestra anuncios del desarrollador. No es el historial de versiones: las notas de cada release siguen viviendo en el changelog que se abre tras una actualización. **Revisión:** 23 de diciembre de 2026; el modelo de seguridad del canal está en [SECURITY_MODEL.md](SECURITY_MODEL.md) y los problemas frecuentes en [TROUBLESHOOTING.md](TROUBLESHOOTING.md).

El canal oficial por defecto es el repositorio original público `Sergiio12/SGI`:

```text
https://raw.githubusercontent.com/Sergiio12/SGI/HEAD/channel/notifications.json
https://raw.githubusercontent.com/Sergiio12/SGI/HEAD/channel/announcement.json
https://raw.githubusercontent.com/Sergiio12/SGI/HEAD/channel/update-manifest.json
https://raw.githubusercontent.com/Sergiio12/SGI/HEAD/channel/app-config.json
```

`announcement.json`, `update-manifest.json` y `app-config.json` se documentan en [ARCHITECTURE.md](ARCHITECTURE.md), [AUTHENTICITY.md](AUTHENTICITY.md) y [VERSIONADO.md](VERSIONADO.md). Un canal propio HTTPS puede sustituir la URL base en Ajustes → Notificaciones → Canal oficial autoalojado o con `SGI_CHANNEL_BASE_URL`; las cachés y seriales del canal anterior se limpian al cambiarla. El flujo Gist heredado solo se conserva como compatibilidad cuando la URL base se deja vacía.

## Flujo de publicación y lectura

La publicación firmada la realiza el mantenedor con una herramienta local privada que **no forma parte de este repositorio**. Las claves privadas, credenciales y configuración de firma nunca se incluyen en el árbol versionado, en la app ni en GitHub Actions; el repositorio solo publica el resultado firmado en `channel/`.

1. El mantenedor compone y valida el feed de avisos.
2. Firma el feed con Ed25519 usando una clave privada custodiada fuera del repositorio.
3. Publica el sobre firmado en `channel/notifications.json` del repositorio original `Sergiio12/SGI`.
4. La app lee `https://raw.githubusercontent.com/Sergiio12/SGI/HEAD/channel/notifications.json` (o el canal configurado), verifica la firma con la clave pública incluida en el binario, guarda una copia cifrada y muestra los avisos. Si `officialFeedPublicKeys` está vacío, la app falla cerrada y no acepta ningún feed, firmado o sin firma. Solo un build de depuración con `--dart-define=SGI_ALLOW_UNSIGNED_OFFICIAL_FEEDS=true` puede activar el modo migración; los builds release/profile lo ignoran siempre.
5. Si hay avisos nuevos después de la primera descarga, lanza **una** notificación local con el más reciente y actualiza la insignia de la campana.

El archivo `channel/notifications.json` del repositorio público es el único punto público de avisos. No se envía ningún dato del usuario y los avisos son públicos: no incluyas secretos en ellos.

## Formato

El feed que se firma conserva este formato:

```json
{
  "version": 1,
  "notifications": [
    {
      "id": "2026-12-10-pautas-medicacion",
      "title": "Pautas de medicación",
      "body": "Ya puedes crear pautas con varias horas y días de la semana.",
      "publishedAt": "2026-12-10T09:00:00Z",
      "type": "update",
      "url": "https://github.com/Sergiio12/SGI/releases/latest"
    }
  ]
}
```

El archivo contiene un sobre firmado:

```json
{
  "schema": 2,
  "keyId": "sgi-xxxxxxxxxxxxxxxx",
  "issuedAt": "2026-12-11T10:00:00Z",
  "serial": 12,
  "payload": "{...feed JSON exacto...}",
  "signature": "base64(Ed25519(sgi-envelope-v2))"
}
```

La cadena firmada en schema 2 es `sgi-envelope-v2\n{schema}\n{keyId}\n{issuedAt}\n{serial}\n{payload}` en UTF-8, de modo que schema, keyId, issuedAt, serial y payload quedan autenticados. Los sobres schema 1 heredados siguen aceptándose con firma sobre el texto exacto de `payload`, no sobre un JSON reserializado; su serial no está firmado, así que se ignora y los servicios que exigen serial rechazan schema 1. La app verifica antes de parsear y rechaza claves desconocidas, firmas inválidas, `issuedAt` ausente/inválida o demasiado futura, serial ausente o no positivo, un serial menor que el de la copia ya guardada y la reutilización de un mismo serial con contenido distinto. La caché local cifrada se vuelve a verificar al cargarla; si falla se ignora sin borrarla.

El canal `#MAJOR/#MINOR` (`channel/announcement.json`) aplica la misma política de firma y serial, persiste el último serial aceptado y solo considera el archivo más reciente: si ese candidato falla la verificación o está corrupto, no retrocede silenciosamente a un aviso antiguo.

Reglas del feed:

- `id`: obligatorio, estable y único; máximo 64 caracteres.
- `title`: obligatorio; máximo 120.
- `body`: obligatorio; máximo 1200. Se conservan los saltos de línea.
- `publishedAt`: ISO-8601 con zona.
- `type`: `info`, `update` o `warning`.
- `url`: opcional, solo `https://`.
- Máximo 50 avisos.

## Cómo se comporta la app

- Comprueba el feed al arrancar, al volver del segundo plano y al abrir la bandeja. Hay un mínimo de 30 minutos entre peticiones; deslizar hacia abajo en la bandeja fuerza una comprobación. Estas lecturas son automáticas, de solo lectura (GET de archivos públicos) y no envían contenido del usuario: solo la IP y metadatos HTTP al host de GitHub o al canal HTTPS configurado.
- La última copia válida se guarda en los ajustes cifrados y se reverifica al cargarla. Sin red se muestra esa copia y un aviso de «sin conexión»; contenido no verificado nunca sustituye a la copia válida.
- Un lote nuevo genera una notificación local (la del aviso más reciente); la insignia y la lista muestran todos los no leídos. La primera descarga de una instalación solo rellena la bandeja: no notifica avisos anteriores a ella. Los avisos entregados en la bandeja y las notificaciones locales realmente mostradas se registran por separado: si faltan permisos o las notificaciones están desactivadas, el aviso queda pendiente y se reintenta en la siguiente comprobación.
- El interruptor maestro de Ajustes → Notificaciones silencia los avisos locales; la bandeja sigue disponible.
- La pantalla de permisos del onboarding, **Ajustes → Permisos** y el banner de permisos pendientes ofrecen solicitar el permiso de notificaciones; no se pide al arrancar.

### Cambios importantes (#MAJOR/#MINOR)

El canal `channel/announcement.json` es independiente del feed de avisos y se firma con la misma identidad. Además, la app compara su commit de compilación con la rama por defecto del repositorio original mediante la API pública de GitHub. El proceso de publicación exige política `mandatory` en el manifiesto de actualización mientras haya un commit `#MAJOR/#MINOR` pendiente. En la app, el bloqueo por commit etiquetado solo se aplica cuando el manifiesto firmado ya anuncia una actualización disponible, para no dejar la app atrapada antes de que exista una release. Ver [AUTHENTICITY.md](AUTHENTICITY.md) y [VERSIONADO.md](VERSIONADO.md).

### Limitación: no hay push real

Sin un servidor o FCM no existe entrega en segundo plano. Los avisos y las actualizaciones llegan cuando la persona abre la app o vuelve a ella, no mientras está cerrada.

## Validar antes de publicar

La herramienta de firma y publicación es privada y no se distribuye en este repositorio. Antes de firmar o publicar, el mantenedor debe validar el JSON fuente y comprobar que la clave pública embebida coincide con la clave de firma:

```bash
python3 scripts/publish_official_notifications.py --self-test
python3 scripts/publish_official_notifications.py --validate-only
python3 scripts/checks/check_official_feed_keys.py --require-keys
```

El script de validación no publica por defecto. La publicación firmada debe comprobar el serial remoto y la coherencia del sobre antes de sobrescribir `channel/`.

## Resolución de problemas y compatibilidad

- **La bandeja está vacía o muestra «sin conexión»:** la primera descarga correcta rellena la bandeja sin notificar avisos antiguos; sin red se muestra la última copia válida. Un feed corrupto o con firma inválida no borra la copia buena.
- **No llega notificación de aviso nuevo:** revisa permiso de notificaciones, interruptor maestro, horas de silencio y que el aviso sea posterior a la primera descarga. Si faltan permisos, el aviso queda pendiente de notificación y se reintenta en la siguiente comprobación.
- **El canal propio no responde:** debe servir los archivos con HTTPS y sin redirecciones a HTTP; valida URL base (HTTPS, sin credenciales, query, fragmento ni `..`). Al cambiarla se limpian cachés y seriales del canal anterior. Un valor explícitamente vacío conserva el respaldo Gist heredado.
- **Serial rechazado:** el serial entrante debe ser positivo, mayor/igual que el último aceptado y no reutilizar un serial con contenido distinto. El proceso de publicación debe comprobar el serial remoto antes de publicar para no retroceder.
- **Cambios importantes (#MAJOR/#MINOR):** `announcement.json` es un canal aparte con la misma firma/serial; el bloqueo de actualización por commit etiquetado solo se aplica cuando el manifiesto firmado ya anuncia una actualización, y el proceso de publicación exige política `mandatory` mientras haya un commit pendiente. No hay bloqueo por avisos puramente informativos.
- **Idioma y contenido:** los avisos se muestran tal como los publica el desarrollador (normalmente español); los marcos de UI y notificaciones locales están localizados EN/ES. Las plantillas personalizables de notificaciones de tareas/eventos no se aplican al feed oficial.
- **Sin push:** no hay FCM ni entrega con la app cerrada; la comprobación se lanza al arrancar, reanudar o abrir la bandeja y respeta el throttle de 30 min (deslizar fuerza).

## Seguridad y privacidad

- La clave privada de firma se custodia fuera de este repositorio, de la app y de GitHub Actions; el repositorio solo contiene la clave pública embebida en la app.
- Cualquier credencial o token usado para publicar se mantiene fuera del árbol versionado y de la app.
- El feed es público y solo contiene texto del desarrollador; no se envía contenido del usuario.
- La app limita el tamaño, exige HTTPS y descarta entradas inválidas. Un feed vacío o corrupto nunca borra la copia buena.
- La firma protege la autoría; no oculta el contenido. Para información confidencial hace falta un backend autenticado, no un feed público.
- Conserva una copia segura de la clave de firma y recuerda su contraseña. Sin ella no se puede firmar; si se pierde, hay que generar otra identidad y distribuir una app con la nueva clave pública. Los seriales de avisos, `#MAJOR`, manifiesto y control deben custodiarse fuera del repositorio y comprobarse contra el serial remoto antes de publicar para no retroceder.
- Las notificaciones locales de avisos usan el canal de tareas/servicio del sistema; el texto del aviso es público y puede mostrarse en pantalla de bloqueo según el SO. No publiques datos personales en el feed.
- El feed se guarda en `settings.json` cifrado junto con el serial y los ids entregados/notificados; se limpia con los datos/ajustes del canal. Ver `OfficialNotificationService`, `SignedFeedVerifier` y `OfficialChannel` en [CODE_MAP.md](CODE_MAP.md).

## Referencias del código

- `lib/services/official_channel.dart`: URL base, validación HTTPS y compatibilidad Gist.
- `lib/services/signed_feed.dart`: sobre `SignedEnvelope`, firma Ed25519 y seriales.
- `lib/services/official_notification_service.dart`: feed, caché, entrega/notificación e inbox.
- `lib/config/official_feed_keys.dart`: claves públicas embebidas.
- `lib/models/official_notification.dart`: modelo del aviso.
