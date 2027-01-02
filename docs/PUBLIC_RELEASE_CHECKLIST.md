# Publicación abierta de Elite Pen

Desarrollo 2.23.1 (2 de enero de 2027): el motor de tinta lee mejor los números y devuelve
otras lecturas (contrato 1.1).

Desarrollo 2.23.0 (30 de diciembre de 2026): motor de tinta para otras aplicaciones Elite,
con contrato versionado. El programa no cambia para quien lo usa.

Desarrollo 2.22.1 (29 de diciembre de 2026): nuevo logo, con el estilo de la familia Elite, e
icono de Windows en nueve tamaños.

Desarrollo 2.22.0 (29 de diciembre de 2026): corrección de la pérdida de preferencias al
abrir el programa dos veces y perfil persistente del macropad Koolertron HCY-K016. Reúne
además las perillas de grosor y color y la iluminación de 2.21.1 a 2.21.4, que se
integraron sin Release propia.

Desarrollo 2.21.0 (21 de diciembre de 2026): fila de figuras con acceso directo en la
caja de herramientas de Board.

Desarrollo 2.20.0 (21 de diciembre de 2026): Triángulo, Cuadrado, Heptágono,
Octágono y Flecha curva cóncava hacia abajo. Reúne además lo añadido desde 2.10.3:
pizarra editable, Zoom de enfoque, emojis, colores personalizados y cuentagotas.
Las versiones 2.11.0 a 2.19.1 se integraron en el código sin Release propia.

Última actualización: 2 de enero de 2027. Elite Pen se mantiene en el repositorio
público <https://github.com/powerelitestudio/elite-pen>. La versión 2.23.1 continúa
el modelo íntegramente abierto bajo Apache License 2.0 inaugurado por 2.7.1; la
licencia source-available de 2.7.0 solo conserva valor histórico para aquel tag y
sus paquetes.

Sus notas, portable, instalador y manifiesto de integridad se reúnen en
[Release v2.23.1](https://github.com/powerelitestudio/elite-pen/releases/tag/v2.23.1).
La cobertura y sus límites están documentados en [QA_REPORT.md](QA_REPORT.md).

## Repositorio y gobierno

- [x] `LICENSE` contiene el texto canónico e íntegro de Apache License 2.0.
- [x] `NOTICE` acredita a Power Elite Studio sin modificar la licencia.
- [x] `TRADEMARKS.md` separa los derechos sobre el código de las marcas, nombres,
  logotipos e identidad visual.
- [x] README y CONTRIBUTING describen los permisos de uso, modificación,
  redistribución, contribución y las obligaciones de atribución.
- [x] Código de conducta, política de seguridad, plantillas de incidencias y pull
  requests disponibles.
- [x] Repositorio público con `main`, CI de Windows y CodeQL.
- [x] Secret scanning, Push protection, Code scanning, alertas de dependencias y
  Private vulnerability reporting habilitados.
- [x] Topics, descripción y enlace oficial configurados.
- [x] Binarios, builds, toolchain, artefactos y preferencias locales ignorados por
  Git; ningún secreto ni archivo rastreado mayor de 1 MiB detectado en la auditoría.

## Contrato de los paquetes oficiales

- El ZIP portable y el instalador nacen del mismo commit y la misma versión.
- Ambos incluyen `LICENSE.txt`, `NOTICE`, `TRADEMARKS.md` y la guía de uso.
- `SHA256SUMS.txt` publica los hashes del ZIP y del instalador.
- La edición portable incluye además hashes internos y `build-info.json`.
- Los binarios sin firma digital se anuncian expresamente; nunca se oculta la posible
  advertencia de SmartScreen.
- Al actualizar `D:\Aplicaciones\Elite Pen`, se preserva primero su carpeta `data`;
  la copia temporal anterior sólo se elimina después de verificar versión y hashes.

## Control por cada Release

- [ ] Ejecutar unitarias, preferencias, rendimiento, interfaz y transparencia.
- [ ] Inspeccionar visualmente Configuración > Ayuda y su acción de código fuente.
- [ ] Validar inicio portable e instalación/desinstalación silenciosa aislada.
- [ ] Confirmar versión, contenido de licencias y hashes del ZIP y del instalador.
- [ ] Crear el tag desde `main`, publicar notas basadas en `CHANGELOG.md` y adjuntar
  los tres activos generados por `scripts/build-release-assets.ps1`.
- [ ] Descargar los activos publicados, recalcular SHA-256 y comprobar que GitHub
  detecta `Apache-2.0` como licencia del repositorio.

Estos pasos se repiten para cada versión: las casillas no sustituyen la evidencia
concreta registrada en [QA_REPORT.md](QA_REPORT.md) y en GitHub Actions.
