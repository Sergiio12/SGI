# SGI · revisión de marca («SGI»)

> **Documento de trabajo (revisado el 23-12-2026).** No es un dictamen: la búsqueda formal y el registro son una decisión del titular, y la confirmación definitiva de disponibilidad exige las bases oficiales de cada oficina. El estado del proyecto y las acciones pendientes están en [LEGAL_ES.md](LEGAL_ES.md) y [RELEASE_CHECKLIST.md](RELEASE_CHECKLIST.md).

## 1. Qué usa SGI como marca de facto

- Nombre de producto: **SGI** («Sistema de Gestión Integral»).
- Identificadores técnicos derivados: `es.sgi.system` (Android/iOS bundle),
  User-Agent `SGI (+repo)`, icono y logotipo en `assets/app_icon.png`.
- Estado: **marca no registrada** — la postura actual (NOTICE, LICENSING.md,
  AUTHORS) reserva el nombre como denominación del titular sin registro.

## 2. Riesgo conocido (no verificado en bases oficiales)

El acrónimo **SGI** ha sido históricamente el nombre de Silicon Graphics, Inc. /
Silicon Graphics International Corp (SUSE lo adquirió en 2016), con registros
de marca en clases de tecnologías de la información (clase Niza 9 —software,
ordenadores— y 42 —servicios de diseño y desarrollo de software—). No es
posible afirmar desde aquí si esos registros siguen vivos, en qué países, ni su
solapamiento real con una app móvil de productividad personal.

**Implicación práctica:** dos marcas idénticas pueden coexistir si los
mercados/servicios son distintos, pero la coincidencia de clase (software de
consumo) hace que una **búsqueda formal previa al registro** sea necesaria
antes de gastar en marca, y antes de que la app crezca en notoriedad.

## 3. Búsquedas oficiales (manual, no automatizables aquí)

Las interfaces de búsqueda son aplicaciones JS que no se pueden consultar con
HTTP simple. Enlaces directos para la búsqueda manual del titular:

- **OEPM** (España): https://www.oepm.es/ → «Búsqueda de marcas»
- **EUIPO / eSearch plus** (marca de la UE): https://euipo.europa.eu/eSearch/
- **TMview** (toda la UE + oficinas asociadas): https://www.tmdn.org/tmview/
- **WIPO Global Brand Database** (internacional): https://branddb.wipo.int/
- **GitHub y buscadores**: buscar «SGI» junto a «personal organizer», «second brain» o similares, y revisar apps/iconos confundibles en directorios públicos (búsqueda manual).

Anotar en este documento los resultados (número de expediente, clase, titular)
y conservar capturas con fecha.

## 4. Opciones (decisión del titular)

| Opción | Coste | Efecto |
|---|---|---|
| Mantener uso sin registro (status quo) | 0 | Derechos por uso real limitados; riesgo crece con la notoriedad |
| Registro nacional OEPM (una clase, 9 y/o 42) | Bajo (tasas reducidas para persona física según la opción elegida) | Protección en España; base para internacionalizar |
| Registro de UE EUIPO | Medio-alto | Cobertura de todo el mercado de distribución de la app |
| Cambio de nombre | Alto (bundle id no puede cambiar tras publicar; identidad, repo, fingerprint) | Descartable salvo conflicto grave |

## 5. Relación con la licencia

La licencia (PolyForm Noncommercial) **no cede** derechos de marca — eso ya
está redactado. Separar siempre: código (licencia) ≠ nombre/logotipo (marca).
La reserva de marca está explícita en `NOTICE` y `docs/LICENSING.md`; el
acuerdo de contribuciones de `CONTRIBUTING.md` tampoco transfiere la
denominación, y el registro formal sigue siendo una decisión del titular.

## 6. Checklist de evidencia antes de publicar

- [ ] Buscar «SGI» y «Sistema de Gestión Integral» en OEPM, EUIPO/TMview y WIPO; guardar capturas fechadas, números de expediente, clases y titulares.
- [ ] Revisar GitHub y buscadores por proyectos, apps o iconos confundibles.
- [ ] Decidir si se mantiene «SGI» o se cambia de nombre/icono antes de publicar el `applicationId` `es.sgi.system` (cambiarlo después de publicar afecta a actualizaciones y datos).
- [ ] Si se registra marca, coordinar con la revisión legal de [LEGAL_ES.md](LEGAL_ES.md) y conservar el expediente fuera del repositorio.
- [x] Mantener `NOTICE`/`LICENSING.md` sin cláusulas de cesión de marca y aclarar en README que no hay afiliación con Silicon Graphics (incluido en README.md, README.es.md, Aviso legal y Términos del binario v2.1).
- [ ] Documentar la autoría y licencia del icono nuevo (cerebro + circuito) y conservar su archivo fuente; el icono procede de un diseño aportado por el titular.

Última actualización: 2026-12-23 · pendiente de búsqueda oficial y decisión del titular.
