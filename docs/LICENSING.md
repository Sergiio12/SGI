# Licenciamiento — SGI

> Resumen informativo. El texto legal vinculante es [`LICENSE`](../LICENSE):
> **PolyForm Noncommercial License 1.0.0** (SPDX: `PolyForm-Noncommercial-1.0.0`).
> Este documento no sustituye asesoramiento juridico.

## Que licencia usa SGI

SGI usa el texto oficial de **PolyForm Noncommercial 1.0.0**, publicado por
[PolyForm Project](https://polyformproject.org/licenses/noncommercial/1.0.0/).
Es una licencia estandar, source-available y **no Open Source** segun la
definicion de la Open Source Initiative. El repositorio conserva el texto
integro; no se le anaden clausulas propias.

```
Source-Available — Noncommercial — Changes and distribution allowed with notices
SPDX: PolyForm-Noncommercial-1.0.0
```

## Que permite

- **Uso no comercial** de la aplicacion y del codigo.
- **Estudio personal**, investigacion, pruebas, entretenimiento privado,
  proyectos de aficionado y practicas religiosas sin finalidad comercial.
- Uso por organizaciones sin animo de lucro, instituciones educativas,
  organizaciones de investigacion publica, seguridad o salud publica,
  proteccion ambiental y administraciones publicas, con independencia de su
  financiacion.
- Los derechos de **fair use** que reconozca la ley aplicable.
- **Hacer cambios y nuevas obras** basadas en el software para fines no
  comerciales.
- **Distribuir copias** del software, tambien modificado, para fines no
  comerciales, siempre que quien las reciba obtenga el texto de la licencia (o
  su URL) y copia de las lineas `Required Notice:` incluidas con el software.

## Que no permite

- **Uso comercial** (venta, suscripcion, publicidad, servicio de pago u otra
  explotacion economica).
- **Sublicenciar o transferir** los derechos concedidos.
- **Eliminar o alterar** los avisos de copyright, las cabeceras SPDX o las
  lineas `Required Notice:`.
- Usar las marcas "SGI" o "Sistema de Gestion Integral" como marca propia: la
  licencia no concede derechos de marca.
- Cualquier uso que no sea un "proposito permitido" segun la licencia.

Para explotar SGI comercialmente hace falta autorizacion escrita del titular.
Abre un Issue en el repositorio describiendo el caso.

## Codigo, binarios y dependencias

- `LICENSE` regula el **codigo fuente** de este repositorio.
- Los **binarios oficiales** (APK firmadas publicadas en GitHub Releases del repositorio)
  se rigen además por los [Términos de uso del binario oficial](EULA_BINARIOS.md)
  (versión 2.1, 23 de diciembre de 2026). Esos términos podrán añadir condiciones sobre el
  binario oficial, pero no reducen los derechos que `LICENSE` concede sobre el
  código fuente.
- Las **dependencias** (Flutter, `cryptography`, etc.) conservan sus licencias
  originales (MIT, BSD, Apache-2.0...). Esta licencia no revoca los derechos que
  esas dependencias conceden sobre ellas mismas.

## Contribuciones

Ver `CONTRIBUTING.md`. Al enviar una contribucion aceptada, el contribuyente
autoriza al titular a usarla, modificarla, distribuirla y relicenciarla dentro
del proyecto. No hay transferencia de titularidad. La licencia ya permite hacer
cambios para fines no comerciales; el acuerdo de contribucion anade la
autorizacion para que el titular mantenga y relicencie el proyecto.

## Avisos de autoria

`LICENSE` incluye la linea `Required Notice:` que PolyForm exige conservar al
distribuir el software. Ademas, todos los ficheros propios llevan cabeceras
SPDX:

```dart
// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
```

`scripts/checks/check_spdx_headers.py` comprueba la presencia y la sintaxis
correcta de esas cabeceras en `lib/`, `test/`, `scripts/`, `.github/workflows/`
y los ficheros nativos con configuracion propia.

### Lo que deliberadamente NO lleva cabecera

- **`lib/l10n/app_localizations*.dart`**: los reescribe `flutter gen-l10n` desde
  los ARB, que no admiten comentarios.
- **Scaffolding nativo de Flutter** (`MainActivity.kt`, `AppDelegate.swift`,
  `windows/runner/*`, `*.pbxproj`, ...): son plantillas de `flutter create` bajo
  BSD-3-Clause y conservan su propio aviso.
- **`scripts/checks/node_modules/`**: codigo de terceros.

## Documentación, capturas y assets

- La documentación de `docs/` y el README describen el proyecto y se publican para transparencia y auditoría bajo el mismo marco PolyForm Noncommercial; no amplían ni recortan `LICENSE`.
- Las capturas de `assets/help/` son renders propios con datos de demostración, sin registros reales; se usan dentro de la app y la documentación.
- Las tipografías embebidas en `assets/fonts/` conservan sus licencias (incluida OFL donde aplica) y deben mantenerse con sus avisos al distribuir el binario o el código.
- `assets/changelog.json` y los textos de los proveedores (TVmaze, TMDB, etc.) pueden tener condiciones propias de atribución; consulta [PROVIDER_TERMS_REVIEW.md](PROVIDER_TERMS_REVIEW.md) y `NOTICE`.

## Cumplimiento al redistribuir una versión modificada

1. Conserva `LICENSE`, `NOTICE`, las líneas `Required Notice:` y las cabeceras SPDX de los ficheros propios.
2. Indica de forma clara que es una versión modificada y no la app oficial ni respaldada por el titular.
3. No uses las marcas «SGI» o «Sistema de Gestión Integral» ni el icono para presentar tu fork.
4. Conserva las licencias de dependencias, tipografías y contenidos de terceros; el visor de licencias de la app y el SBOM ayudan a inventariarlas.
5. Si distribuyes binarios, revisa las condiciones de tu canal de distribución y el cumplimiento de secretos/claves; no incluyas datos personales del usuario ni credenciales del mantenedor.

## Marcas

"SGI" y "Sistema de Gestion Integral" y sus logos son marcas no registradas del titular. La licencia no concede uso de marca. Ver [TRADEMARK_REVIEW.md](TRADEMARK_REVIEW.md) para el riesgo conocido y la búsqueda formal pendiente.

## FAQ

**P: Puedo clonar el repositorio y leer el codigo?**
R: Si. El estudio y la auditoria del codigo son usos no comerciales permitidos.

**P: Puedo compilar y usar la app para mi?**
R: Si, para uso personal y no comercial.

**P: Puedo modificar mi copia?**
R: Si, para fines no comerciales. Si la distribuyes, conserva la licencia y los
avisos, y deja claro que es una version modificada.

**P: Puedo publicar un fork o subir la app a una store?**
R: Puedes distribuir copias y versiones modificadas para fines no comerciales,
conservando la licencia y las lineas `Required Notice:`. No puedes presentarlas
como la app oficial ni usar las marcas del titular. El uso comercial no esta
permitido sin autorizacion escrita.

**P: Puedo usar fragmentos en un proyecto comercial?**
R: No sin permiso escrito. Una reimplementacion limpia e independiente, sin
copia sustancial de la expresion, no queda cubierta por el copyright.

**P: Puedo escribir un articulo explicando como funciona SGI?**
R: Si. Puedes citar fragmentos breves con atribucion conforme al derecho de
cita; no puedes republicar el codigo completo salvo en los terminos de la
licencia.

**P: La licencia prohibe entrenar modelos de IA con el codigo?**
R: La licencia no incluye una reserva expresa de mineria de textos y datos. Si
necesitas ese control, debes negociar una licencia aparte o re-licenciar el
proyecto; no lo des por hecho con el texto actual.

**P: Puedo usar las capturas o la documentación en una web o artículo?**
R: Puedes citar fragmentos breves con atribución y enlazar el repositorio; reutilizar bloques extensos de documentación, capturas o código fuera de los usos permitidos requiere respetar la licencia (no comercial y con avisos) o pedir autorización.

**P: Qué ocurre con las dependencias y tipografías?**
R: Conservan sus propias licencias (MIT, BSD, Apache-2.0, OFL, etc.); PolyForm no las relicencia ni elimina sus obligaciones de aviso y atribución. El SBOM generado en CI y el visor de licencias ayudan a revisarlas antes de distribuir.

**P: ¿La licencia cubre los binarios publicados?**
R: El código fuente se rige por PolyForm; los binarios oficiales distribuidos en GitHub Releases se rigen además por los [Términos de uso del binario oficial](EULA_BINARIOS.md) (v2.1), sin reducir los derechos que `LICENSE` concede sobre el código.

## Decisiones y limites

Publicar el codigo en GitHub permite verlo y hacer fork dentro de la plataforma
conforme a sus terminos de servicio. La licencia permite distribuir copias y
versiones modificadas para fines no comerciales, siempre con la licencia y los
avisos; fuera de ese marco, el uso comercial sigue requiriendo autorizacion. La
proteccion es juridica, no tecnica.

---

Última actualización: 2026-12-21 — Titular: Sergio Asensio Rodriguez.
