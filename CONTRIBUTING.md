# Contribuir — SGI

Gracias por considerar contribuir a SGI. Al participar aceptas estas condiciones y el [Código de conducta](CODE_OF_CONDUCT.md).

## Licencia de las contribuciones

SGI es **Source-Available, PolyForm-Noncommercial-1.0.0** (ver [LICENSE](LICENSE) y [docs/LICENSING.md](docs/LICENSING.md)). No es MIT/Apache/GPL. Al enviar un Pull Request:

1. Declaras que eres autor de tu aportación y que puedes licenciarla.
2. Concedes al titular (Sergio Asensio Rodríguez) una licencia perpetua, mundial, irrevocable, gratuita y sublicenciable para usar, reproducir, modificar, distribuir y relicenciar tu contribución dentro del proyecto.
3. Aceptas que tu contribución se publique bajo `PolyForm-Noncommercial-1.0.0` sin compensación. No hay transferencia de titularidad, pero sí autorización de integración.

Si no estás de acuerdo, no envíes el PR.

## Qué se acepta

- Correcciones de bugs, mejoras de accesibilidad, rendimiento y tests.
- Documentación y traducciones ES/EN.
- Nuevas funcionalidades alineadas con las prioridades abiertas en [docs/README.md](docs/README.md), [docs/FUNCTIONAL_GUIDE.md](docs/FUNCTIONAL_GUIDE.md), [docs/TESTING.md](docs/TESTING.md) y [docs/RELEASE_CHECKLIST.md](docs/RELEASE_CHECKLIST.md).

No se aceptan PRs que:

- Introduzcan dependencias con licencias incompatibles (GPL copyleft fuerte sin excepción, etc.).
- Añadan código ofuscado, minificado sin fuente o binarios sin origen.
- Eludan la licencia (por ejemplo, relicenciar como MIT) o retiren avisos SPDX/Required Notice.
- Añadan red, analítica, permisos o hosts sin actualizar documentación y checks.

## Entorno y preparación

Requisitos fijados por CI: **Flutter 3.50.1**, Dart 3.13+, **Node 26** y Python 3. El detalle de versiones y checks está en [docs/TESTING.md](docs/TESTING.md) y [scripts/checks/README.md](scripts/checks/README.md).

```bash
git clone https://github.com/Sergiio12/SGI.git
cd SGI
flutter pub get
flutter gen-l10n
bash scripts/checks/run_all.sh
flutter analyze --no-fatal-infos
flutter test
```

- Si trabajas en Windows, puedes crear un workspace/cachés local dentro del proyecto y ejecutar los checks individualmente con `python`/`node` si no tienes `bash`. No guardes rutas absolutas ni credenciales en el repo.

## Flujo de trabajo y estilo

1. Haz fork y trabaja en una rama descriptiva. Si redistribuyes código o una versión modificada, conserva `LICENSE`, `NOTICE` y las cabeceras SPDX; el uso comercial sigue requiriendo autorización escrita.
2. Lee los documentos afectados y el código antes de editar. Mantén los cambios pequeños, completos y sin abstracciones innecesarias; no toques código no relacionado.
3. Respeta las capas: `lib/features/finance/domain` no importa Flutter/provider; `data` no importa presentación/providers; `providers` no importa UI; `utils` no importa providers; `services` no importa UI. El detalle está en [docs/CODE_MAP.md](docs/CODE_MAP.md) y lo comprueba `check_architecture.py`.
4. Textos UI: edita **ambos** ARB (`lib/l10n/app_es.arb` y `app_en.arb`), mantén orden/placeholders y ejecuta `flutter gen-l10n`. No escribas literales de UI en widgets; `check_hardcoded_ui_strings.py` y `audit_arb.py` lo vigilan.
5. Añade tests para lógica no trivial: casos felices, límites y fallo/rollback. Sigue las convenciones de [docs/TESTING.md](docs/TESTING.md) (dobles deterministas, sin red real, limpieza de timers/controladores, cabecera SPDX).
6. Si tocas documentación, actualiza el documento relevante y [docs/README.md](docs/README.md); añade documentos nuevos a `DEFAULT_TARGETS` de `scripts/checks/check_doc_links.py` y ejecuta el check.
7. Si cambias permisos, hosts, dependencias o toolchain, actualiza a la vez el inventario de privacidad, los checks correspondientes y el README.
8. Para releases, no hagas bump ni tag sin petición; sigue [docs/VERSIONADO.md](docs/VERSIONADO.md) y [docs/RELEASE_CHECKLIST.md](docs/RELEASE_CHECKLIST.md).

## Pruebas y verificación mínima antes del PR

```bash
flutter gen-l10n
flutter analyze --no-fatal-infos
flutter test
bash scripts/checks/run_all.sh
git diff --check
```

Los checks estáticos son heurísticos y no sustituyen a `flutter analyze`, los tests, la validación en dispositivo ni las builds firmadas. No ocultes warnings/errores ni añadas excepciones sin justificación y sin actualizar la documentación/checks.

## Commits y Pull Requests

- Commits pequeños y con mensaje claro en imperativo o convención del historial (`fix:`, `docs:`, `feat:`, `test:`, `chore:`). No incluyas secretos, binarios, logs ni datos personales.
- Abre el PR contra `main` (rama por defecto) describiendo motivación, cambios, pruebas ejecutadas y riesgos/limitaciones. Usa la plantilla de PR.
- Cabecera SPDX en archivos nuevos de `lib/` y `test/`:
  `// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez`
  `// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0`
- Un PR puede cerrarse si no cumple el código de conducta, la licencia o los checks de seguridad/privacidad.

## Hook local recomendado (pre-commit)

```bash
git config core.hooksPath .githooks
```

O crea manualmente `.git/hooks/pre-commit`:

```bash
#!/usr/bin/env bash
bash scripts/checks/run_all.sh || exit 1
```

```bash
chmod +x .git/hooks/pre-commit
```

## Dudas, soporte y seguridad

- Dudas de uso general: [SUPPORT.md](SUPPORT.md) o Issue con etiqueta `question`. No envíes credenciales ni datos personales.
- Problemas de uso frecuentes: [docs/TROUBLESHOOTING.md](docs/TROUBLESHOOTING.md).
- **Vulnerabilidades no se reportan en Issues públicos:** usa el canal privado de [SECURITY.md](SECURITY.md) (GitHub Security Advisories o correo).
- Las contribuciones se rigen por el [Código de conducta](CODE_OF_CONDUCT.md) (Contributor Covenant 2.1).

SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
