# SGI · revisión legal para publicación pública (UE)

**Fecha:** 1 de diciembre de 2026 · **Última revisión:** 24 de diciembre de 2026
**Alcance:** revisión técnica y documental del repositorio y de la app antes de distribuir la APK directamente desde GitHub Releases. **No es un dictamen jurídico ni sustituye a un abogado.** Los textos legales publicados en `docs/` están en versión 2.2 (24-12-2026): [Política de privacidad](PRIVACY_POLICY.md) ([EN](PRIVACY_POLICY_EN.md)), [Aviso legal](LEGAL_NOTICE.md) ([EN](LEGAL_NOTICE_EN.md)) y [Términos del binario](EULA_BINARIOS.md) ([EN](EULA_BINARIOS_EN.md)); las versiones en inglés son traducciones de cortesía y prevalece el texto español.

## 1. Conclusión ejecutiva

SGI es una app **offline-first**, sin cuentas, sin backend propio, sin analítica y sin publicidad. La distribución es una **APK firmada en GitHub Releases** del propio repositorio. El desarrollador no recibe los registros del usuario. Los riesgos restantes son:

1. **Clave histórica de Google Custom Search pendiente de revocación** en Google Cloud (el historial de Git publicado está limpio y no la contiene; borrar la credencial del historial no la invalida).
2. **Proveedores externos:** atribución por imagen en Wikimedia Commons, endpoint no oficial de IMDb como opción por defecto, caché/atribución de teselas OSM/Nominatim y atribución TMDB.
3. **Marca «SGI»** frente a Silicon Graphics/HPE y otras apps; falta búsqueda formal y decisión.
4. **Autoría y licencia del icono** nuevo (procede de un diseño aportado por el titular; conservar fuente y licencia).
5. **Revisión profesional recomendada** de los textos legales, privacidad y consumo antes de una difusión amplia.

## 2. Identificación del responsable

- **Titular:** Sergio Asensio Rodríguez.
- **Contacto:** sergiioar@protonmail.com.
- **Naturaleza:** proyecto personal gratuito, sin ánimo de lucro, sin sociedad mercantil, sin establecimiento ni web propia con formularios, suscripciones, publicidad ni pagos dentro de la app.
- **Datos fiscales/NIF:** no procede mientras sea un proyecto personal no empresarial; si se monetizara o se distribuyera profesionalmente habría que añadirlos y actualizar los textos.

## 3. RGPD y LOPDGDD

### 3.1. Papel del titular

El contenido lo aporta el usuario y permanece cifrado en su dispositivo; el desarrollador no tiene acceso, no recibe copia y no puede consultarlo. No hay encargado ni subencargado del tratamiento. Los proveedores externos de búsquedas actúan como responsables independientes de sus propios servicios. Esta calificación debe confirmarla un abogado, especialmente por los datos de salud y financieros que el usuario puede guardar localmente.

### 3.2. Categorías y bases jurídicas

| Tratamiento | Base | Notas |
|---|---|---|
| Funciones locales y almacenamiento cifrado | Ejecución de la funcionalidad solicitada (art. 6.1.b) y uso personal del software | El usuario aporta y conserva el contenido |
| Servicios externos opcionales (mapas, catálogos, festivos, imágenes) | Consentimiento/ejecución al usar la función (art. 6.1.a y 6.1.b) | Solo se envían consulta y metadatos HTTP al proveedor elegido |
| Comprobaciones automáticas del canal oficial firmado | Interés legítimo (art. 6.1.f) | GET de archivos públicos sin contenido del usuario; solo IP y metadatos |
| Soporte por correo | Consentimiento e interés legítimo (art. 6.1.a y 6.1.f) | Conservación máxima de 12 meses |
| Seguridad y prevención de abuso | Interés legítimo (art. 6.1.f) | Sin perfilado ni decisiones automatizadas |

No se venden datos ni se comparten con fines publicitarios.

### 3.3. Transparencia, conservación y derechos

- La [Política de privacidad](PRIVACY_POLICY.md) v2.2 describe responsable, fines, bases jurídicas, destinatarios/proveedores, transferencias internacionales, conservación, derechos y reclamación ante la autoridad de control. Está incluida en la app y enlazada desde **Ajustes → Acerca de → Legal** y desde el README.
- Conservación: datos locales hasta borrado/desinstalación; papelera 30 días; copias internas hasta 7 (256 MiB); copia portable y exportaciones legales una vez compartidas fuera del control del desarrollador; correo de soporte máximo 12 meses; sin logs remotos.
- Derechos: la app ofrece exportación y borrado local; el correo de privacidad permite ejercer los derechos. No hay datos en servidores del desarrollador.
- Ante una brecha de datos bajo control del responsable se notificará a la autoridad de control y a los afectados conforme al RGPD; no hay servidor central propio.

### 3.4. Menores

SGI no está dirigida a menores de 14 años y no tiene funciones sociales ni cuentas; en la normativa española el consentimiento digital del menor es a partir de 14 años (art. 7 LOPDGDD). No se recopilan datos de menores en servidores.

## 4. LSSI y aviso legal

La Ley 34/2002 (LSSI) exige información al prestador de servicios de la sociedad de la información. El [Aviso legal](LEGAL_NOTICE.md) v2.2 incluye titular, contacto, objeto, propiedad intelectual y licencia, enlaces de terceros, responsabilidad, privacidad, legislación aplicable y contacto, limitando los datos personales al nombre y correo por minimización y porque no hay actividad empresarial. Si la app se distribuyera como actividad profesional habría que añadir los datos del prestador.

No hay cookies propias, newsletters, formularios web ni comunicaciones comerciales.

## 5. Consumidores y distribución directa

- La app es gratuita, sin compras, suscripciones ni publicidad. La distribución es una APK firmada publicada en GitHub Releases del propio repositorio. En la revisión del 24-12-2026 se actualizaron los textos a la versión 2.2 para detallar el diagnóstico local y el soporte por correo, la distinción entre peticiones HTTPS de la app y enlaces externos, y la fijación del certificado oficial de firma Android; no cambian los fines, las bases jurídicas ni los proveedores. El mismo día se corrigieron hallazgos técnicos de la revisión de seguridad (validación real del tamaño descomprimido de XLSX, límites de descarga y redacción de consultas en diagnósticos) sin alterar el tratamiento descrito.
- Los [Términos de uso del binario oficial](EULA_BINARIOS.md) v2.2 preservan los derechos imperativos de consumidores y usuarios; la app no muestra ni registra una aceptación expresa adicional.
- Al distribuirse solo desde GitHub Releases no hay obligaciones propias de plataformas de aplicaciones.
- El canal de actualización firmado y la verificación de la APK se describen en [AUTHENTICITY.md](AUTHENTICITY.md) y [SECURITY_MODEL.md](SECURITY_MODEL.md).

## 6. Propiedad intelectual y licencias

- **Código:** PolyForm Noncommercial 1.0.0, source-available, **no OSI open source**; uso no comercial, estudio, cambios y distribución no comercial con avisos; uso comercial requiere autorización escrita. Está explicado en README/ES, LICENSE, NOTICE y [LICENSING.md](LICENSING.md).
- **Contribuciones:** [CONTRIBUTING.md](../CONTRIBUTING.md) concede al titular licencia para integrar y relicenciar contribuciones bajo la licencia del proyecto.
- **Dependencias y tipografías:** conservan sus licencias (MIT, BSD, Apache-2.0, OFL); el visor de licencias de la app las muestra sin conexión y `NOTICE` las enumera.
- **TVmaze y TMDB:** se mantienen sus atribuciones y enlaces en la app.
- **IMDb:** endpoint de sugerencias **no documentado**; conviene sustituirlo por un catálogo con API pública y términos documentados (TMDB con clave de usuario u otro equivalente) o retirarlo como valor por defecto.
- **OpenStreetMap/Nominatim y Wikimedia:** cumplir atribución y condiciones de uso; el crédito por imagen de Wikimedia Commons y la caché/endpoint de teselas OSM están pendientes de mejora.
- **Marca «SGI»:** coincidencia conocida con Silicon Graphics/HPE y otras entidades; la licencia no cede marca. Hacer búsqueda formal en OEPM/EUIPO/TMview y decidir si se mantiene o cambia el nombre.
- **Icono:** documentar autoría y licencia del diseño aportado por el titular y conservar su archivo fuente.

## 7. Riesgos de publicación y acciones pendientes

| Riesgo | Estado | Acción |
|---|---|---|
| Credencial histórica de Google Custom Search | Historial público limpio; **revocación externa pendiente** | Revocar/rotar en Google Cloud, revisar cuota/facturación y restringir claves nuevas |
| Historial con datos personales antiguos | Eliminado del repositorio público (historial recreado); el archivo privado anterior no se publica | No publicar copias privadas del historial anterior |
| Correos personales en commits nuevos | Usar correo noreply de GitHub | Revisar configuración local antes de futuros commits |
| Secretos futuros | `check_secrets.py` en CI, secret scanning y push protection | No añadir `.env`, keystores ni claves |
| Fugas en issues/PRs | Plantillas que piden no incluir datos personales; SECURITY.md | No publicar datos médicos/financieros ni capturas privadas |
| Licencia confusa | README y LICENSING explican source-available no open source | Mantener avisos y no usar la expresión «open source» |
| Exportaciones legibles sin cifrar | Aviso y confirmación explícita en la app | Educar al usuario: el ZIP legible no está cifrado |

## 8. Plan de acción recomendado

1. **Revocar la clave histórica de Google Custom Search** en Google Cloud y guardar evidencia.
2. **Publicar la Política de privacidad v2.2** en la URL pública del repositorio y mantenerla enlazada en el README y en la app (ya incluida en **Ajustes → Acerca de → Legal**).
3. **Resolver los riesgos de proveedores** (Wikimedia, IMDb, OSM/Nominatim, TMDB) y documentar las decisiones.
4. **Búsqueda formal de marca «SGI»** y decisión sobre registro o cambio de nombre.
5. **Revisión recomendada por un abogado** de privacidad, consumo y propiedad intelectual antes de una difusión amplia.
6. **Completar las pruebas en dispositivo real** de la checklist de release y publicar los archivos firmados de `channel/` con la herramienta privada.

## 9. Advertencia final

Esta revisión **no garantiza la ausencia de sanciones ni sustituye asesoramiento jurídico**. La protección de datos, el consumo y la propiedad intelectual dependen de los hechos concretos y de cambios normativos. Antes de difundir ampliamente las APK o de monetizar, confirma los textos con un abogado y conserva evidencia de las decisiones (fechas, versiones, capturas y notas de release).