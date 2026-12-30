# Elite Pen · La «e» de Elite (v1.0.0)

Logo de producto de Elite Pen, elegido por Miguel el 29 de diciembre de 2026 (propuesta A, en
amarillo). Reemplaza a la paleta ilustrada.

- **Idea:** un lápiz escribe una «e» minúscula, la de Elite, en un solo trazo.
- **Familia:** sin baldosa de fondo, trazo grueso con extremos redondos y degradado diagonal, como
  Elite Pulse, Elite Slides y Elite Dictation.
- **Color:** amarillo, de `#FFC61A` a `#E38C00`. Es más profundo que el del boceto para que se
  distinga también sobre la barra de tareas clara.
- **Maestros:** `elite-pen-regular.svg` (trazo de 24 sobre 256) y `elite-pen-compact.svg` (trazo de
  27, con una «e» más abierta).
- **Windows:** `windows/` tiene los PNG. El compacto se usa a 16, 20 y 24 px; el normal, a 32, 40,
  48, 64, 128 y 256 px. `elite-pen.ico` reúne los nueve tamaños.

## Cambiar el dibujo

1. Edita los dos SVG. El dibujo no puede tocar el borde del lienzo.
2. Ejecuta `.\scripts\build-brand-icon.ps1` (usa Microsoft Edge). Regenera los PNG, el ICO y
   `assets/elite-pen-mark.svg`.
3. Compila con `.\scripts\build.ps1`: el icono del programa y el del instalador salen de ese ICO.

El logo es una marca de Power Elite Studio; consulta [TRADEMARKS.md](../../../../TRADEMARKS.md).
