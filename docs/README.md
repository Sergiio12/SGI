# SGI · índice de documentación

Este directorio reúne la documentación técnica, funcional, legal y operativa de SGI. El [README principal](../README.md) (en inglés) y su [versión en español](../README.es.md) son la puerta de entrada y la [guía funcional](FUNCTIONAL_GUIDE.md) explica el producto módulo por módulo. Los documentos describen el estado del código de la versión **8.0.3** a **24 de diciembre de 2026** (revisión de publicación y endurecimiento: 24 de diciembre de 2026); lo que aún requiere dispositivo, publicación de release o acciones externas está separado en [RELEASE_CHECKLIST.md](RELEASE_CHECKLIST.md) y [PUBLIC_RELEASE_CHECKLIST.md](PUBLIC_RELEASE_CHECKLIST.md).

## Por dónde empezar según tu objetivo

| Si quieres… | Lee |
|---|---|
| Conocer qué hace la app | [Guía funcional](FUNCTIONAL_GUIDE.md) y [README](../README.md) |
| Entender cómo está construida | [Arquitectura](ARCHITECTURE.md) y [Mapa del código](CODE_MAP.md) |
| Revisar seguridad y amenazas | [Modelo de seguridad](SECURITY_MODEL.md), [SGIENC03](SGIENC03_DESIGN.md) y [Autenticidad](AUTHENTICITY.md) |
| Ver qué datos salen del dispositivo | [Inventario de privacidad](PRIVACY_DATA_INVENTORY.md) y [Política de privacidad](PRIVACY_POLICY.md) |
| Ejecutar, probar o contribuir | [Testing y calidad](TESTING.md), [Contribuir](../CONTRIBUTING.md), [Checks estáticos](../scripts/checks/README.md) y [Código de conducta](../CODE_OF_CONDUCT.md) |
| Resolver un problema de uso | [Preguntas frecuentes y resolución de problemas](TROUBLESHOOTING.md) y [Soporte](../SUPPORT.md) |
| Entender Finanzas en detalle | [Módulo de Finanzas](FINANCE_MODULE.md) |
| Publicar o operar releases y canal firmado | [Versionado](VERSIONADO.md), [Avisos oficiales](OFFICIAL_NOTIFICATIONS.md), [Autenticidad](AUTHENTICITY.md) y [Checklist de release](RELEASE_CHECKLIST.md) |
| Revisar licencia, marca o cumplimiento | [Licenciamiento](LICENSING.md), [Aviso legal](LEGAL_NOTICE.md), [Términos del binario](EULA_BINARIOS.md), [Revisión legal](LEGAL_ES.md), [Proveedores](PROVIDER_TERMS_REVIEW.md) |

## Producto y arquitectura

- [Guía funcional](FUNCTIONAL_GUIDE.md) — comportamiento implementado por módulo, onboarding, ajustes, búsqueda, notificaciones, copias, exportaciones, actualizaciones y límites conocidos.
- [Arquitectura](ARCHITECTURE.md) — capas, providers, almacenamiento cifrado, ciclo de vida, copias, búsqueda, red, actualizaciones, errores y arranque.
- [Mapa del código](CODE_MAP.md) — estructura del repositorio, responsabilidades por archivo, providers, modelos, servicios, recetas de cambio y reglas de dependencia.
- [Decisiones de arquitectura](DECISIONS.md) — decisiones vigentes y límites deliberados (ADR ligero).
- [Módulo de Finanzas](FINANCE_MODULE.md) — dominio, persistencia, cálculos, migraciones, importación CSV/XLSX, presupuestos, exportaciones y pruebas.
- [Preguntas frecuentes y resolución de problemas](TROUBLESHOOTING.md) — recuperación, copias, importación de Finanzas, notificaciones, canal firmado y soporte.
- [Diseño de SGIENC03](SGIENC03_DESIGN.md) — formato de cifrado en reposo implementado, compatibilidad v1/v2/v3 y notas de migración.
- [Modelo de seguridad](SECURITY_MODEL.md) — activos, modelo de amenazas, gestión de claves, copias, canal firmado, red, cadena de suministro y riesgos residuales.
- [Procedencia y autoría](PROVENANCE.md) — copyright, SPDX, fingerprint público, SBOM y verificación ante terceros.

## Legal y privacidad

> Textos vigentes desde su publicación (versión 2.2, 24 de diciembre de 2026). Están incluidos en la app y se abren sin conexión desde **Ajustes → Acerca de → Legal**.

- [Política de privacidad](PRIVACY_POLICY.md) — v2.2, texto auténtico en español (responsable, datos locales, permisos, proveedores externos, transferencias, conservación, derechos, seguridad y contacto).
- [Privacy policy](PRIVACY_POLICY_EN.md) — traducción de cortesía al inglés.
- [Aviso legal](LEGAL_NOTICE.md) — v2.2, texto auténtico en español (titularidad, licencia, uso de la app, privacidad, responsabilidad, jurisdicción y contacto).
- [Legal notice (English)](LEGAL_NOTICE_EN.md) — traducción de cortesía al inglés.
- [Términos de uso del binario oficial](EULA_BINARIOS.md) — v2.2, texto auténtico en español (condiciones para la APK oficial distribuida desde GitHub Releases; el código fuente se rige por PolyForm Noncommercial 1.0.0).
- [Official binary terms of use (English)](EULA_BINARIOS_EN.md) — traducción de cortesía al inglés.
- [Revisión legal (UE)](LEGAL_ES.md) — análisis técnico-jurídico y acciones externas abiertas. **No es un dictamen ni sustituye a un abogado.**
- [Licenciamiento](LICENSING.md) — PolyForm Noncommercial 1.0.0, source-available, no OSI open source.
- [Inventario técnico de datos y privacidad](PRIVACY_DATA_INVENTORY.md) — datos locales, hosts, permisos, cachés, exportaciones y solicitudes externas.
- [Revisión de proveedores](PROVIDER_TERMS_REVIEW.md) — condiciones, atribuciones y riesgos de APIs externas.
- [Revisión de marca](TRADEMARK_REVIEW.md) — «SGI», riesgo conocido y búsqueda formal pendiente.
- [Checklist de publicación pública](PUBLIC_RELEASE_CHECKLIST.md) — estado de publicación, seguridad del repositorio, release APK y comprobaciones previas.

## Desarrollo y calidad

- [Testing y calidad](TESTING.md) — estrategia de pruebas, estructura de `test/`, comandos, checks estáticos, CI, convenciones y cobertura.
- [Contribuir](../CONTRIBUTING.md) — licencia de contribuciones, entorno, checks, estilo y proceso de PR.
- [Código de conducta](../CODE_OF_CONDUCT.md) — Contributor Covenant 2.1 y canal de reporte.
- [Soporte](../SUPPORT.md) — ayuda, alcance y límites del soporte.
- [Seguridad](../SECURITY.md) — reporte privado de vulnerabilidades, alcance y divulgación coordinada.
- [Checks estáticos](../scripts/checks/README.md) — comandos, cobertura y límites de la suite local.
- [Guía de capturas de ayuda](../assets/help/README.md) — imágenes reales usadas por la ayuda y cómo regenerarlas.

## Release, comunicaciones y operación

- [Changelog](../CHANGELOG.md) — novedades de la versión y enlace al changelog generado.
- [Versionado y releases](VERSIONADO.md) — formato de versión, bump, tags, changelog, manifiesto firmado, firma de APK y procedencia.
- [Autenticidad de actualizaciones y app](AUTHENTICITY.md) — firmas Ed25519, canal oficial, verificación de APK y procedencia.
- [Avisos oficiales](OFFICIAL_NOTIFICATIONS.md) — feed firmado, formato, publicación, consumo en la app, caché y límites.
- [Checklist de release](RELEASE_CHECKLIST.md) — controles incluidos, bloqueantes legales/seguridad y validación técnica en dispositivos y de la release APK.
- [Checklist de publicación pública](PUBLIC_RELEASE_CHECKLIST.md) — secretos, historial, licencia, visibilidad del repositorio y verificación final.

> Las herramientas privadas de firma, publicación de canal y releases del mantenedor **no forman parte de este repositorio**; este repositorio solo incluye la app, los checks y la documentación pública.

## Convenciones de la documentación

- Los documentos viven en `docs/` (salvo README raíz, licencia/avisos, contribución/conducta/seguridad/soporte y documentos de ayuda).
- Los enlaces internos son relativos y se comprueban con `python3 scripts/checks/check_doc_links.py`; al añadir un documento, inclúyelo en `DEFAULT_TARGETS` de `scripts/checks/check_doc_links.py` y enlázalo desde este índice.
- Las afirmaciones técnicas se contrastan con el código y los checks de `scripts/checks/`; las fechas de revisión indican el corte, no una certificación.
- Los textos legales vigentes son los de `PRIVACY_POLICY.md`, `LEGAL_NOTICE.md` y `EULA_BINARIOS.md` (originales en español, auténticos) y sus traducciones de cortesía `PRIVACY_POLICY_EN.md`, `LEGAL_NOTICE_EN.md` y `EULA_BINARIOS_EN.md`; cualquier cambio futuro debe reflejarse también en la app, en ambos idiomas y en `assets/changelog.json`/docs relacionados.
- El material local no versionado (por ejemplo `.aiagents/`, sesiones de agentes o auditorías en bruto) no forma parte de la documentación pública. Los informes históricos retirados quedan fuera de este repositorio (archivo privado del mantenedor) y el [CHANGELOG](../CHANGELOG.md) resume las versiones.
