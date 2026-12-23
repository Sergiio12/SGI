# Help screenshots

These PNGs are real renders of the SGI UI (demo data only) and are shown by
`lib/screen/help/help_tour_dialog.dart`.

| File | Screen |
|---|---|
| `dashboard.png` | Dashboard |
| `calendar.png` | Calendar |
| `tasks.png` | Tasks (list view) |
| `projects.png` | Projects |
| `goals.png` | Goals |
| `notes.png` | Notes |
| `diary.png` | Diary |
| `finance.png` | Finance |
| `trips.png` | Trips |
| `parking.png` | Parking |
| `media.png` | TV and movies |
| `games.png` | Games |
| `books.png` | Books |
| `medications.png` | Medications |
| `gym.png` | Gym |
| `settings.png` | Settings (scrollable in the tour) |

The fifteen module images are 780×1688 (390×844 logical at 2x) and
`settings.png` is 780×3900 (390×1950 logical at 2x). The guided tour scrolls
the Settings image inside the phone frame at that exact aspect ratio
(`aspectRatio: 780 / 3900` in `help_tour_dialog.dart`).

They are generated with the app's own UI and contain no real user records. If a
screen changes substantially, regenerate the matching image and keep the same
file name so the guide keeps working.

The current images were captured on 2026-12-23 with the visual harness:

```bash
flutter test tool/visual/render_screens_test.dart --plain-name "help "
```

The harness writes the set to `screenshots/help-<name>.png` with demo data and
the "Did you know...?" tips hidden. Copy each render to `assets/help/<name>.png`
keeping the sizes above; the help tour steps and `test/screen/help/` expect all
sixteen files.

## Revisión y regeneración

- Revisadas el 2026-12-23: cubren los quince módulos y Ajustes. Las capturas son
  renders de la app con datos de demostración; no contienen registros reales,
  tokens ni claves. No sustituyas estos archivos por capturas de un dispositivo
  con datos personales.
- La ayuda se abre con el icono `?` y agrupa las capturas por objetivo (inicio,
  organización, planificación, finanzas, colecciones, salud y ajustes).
- Si añades una captura nueva, actualiza la tabla anterior, `lib/screen/help/` y
  comprueba que el asset está incluido por el directorio `assets/help/`.
