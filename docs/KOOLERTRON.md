# Perfil Koolertron HCY-K016

Para el macropad que Windows identifica como **SIDE-KEYBOARD** (`0816:2475`), con el
mapa grabado en **Profile1 → Main Layer** del dispositivo. Disponible desde Elite Pen 2.22.0.

## Dónde queda guardado

| Qué | Archivo |
|---|---|
| Perfil: si está activo, cada tecla y los atajos generales a los que vuelve | `koolertron-profile.ini` |
| Copia de los atajos en uso, junto con las demás preferencias | `settings.ini` |
| Qué operación vació o recuperó un atajo, y cuál rechazó Windows | `hotkeys.log` |

Los tres están en `%LOCALAPPDATA%\Power Elite Studio\Elite Pen`; en la edición portable,
en la carpeta `data` junto al programa. El mapa de teclas, las perillas y las luces de cada
perfil viven en el propio macropad: Elite Pen no los reescribe.

## Activar, cambiar y restaurar

**Configuración → Atajos → Perfil Koolertron.**

- La casilla activa o desactiva el perfil. Al desactivarlo, esas 15 acciones vuelven a sus
  atajos generales y las teclas del macropad dejan de usarse. El perfil recuerda tus cambios.
- **Restaurar atajos del Koolertron** devuelve el mapa aprobado y no toca ningún otro atajo.
  Pregunta antes solo si va a sustituir algo que elegiste tú.
- Para cambiar una tecla, edita su acción en la lista de Atajos. **Supr** la desactiva; esa
  decisión se guarda como `off`. Una línea que falta o un `0,0` nunca desactivan una tecla:
  toman el mapa aprobado.
- **Restablecer atajos** e importar un archivo sin sección Koolertron conservan el perfil.

Si ya usabas este mapa en una versión anterior, el perfil se crea y se activa solo la primera vez.

## Mapa aprobado

| Tecla | Combinación | Acción | Tecla | Combinación | Acción |
|---|---|---|---|---|---|
| K1 | F13 | Línea | K9 | F21 | Aspa |
| K2 | F14 | Flecha recta | K10 | F22 | Chulito |
| K3 | F15 | Flecha curva arriba | K11 | F23 | Advertencia |
| K4 | F16 | Flecha curva abajo | K12 | F24 | Prohibido |
| K5 | F17 | Triángulo | K13 | Ctrl+Mayús+T | Texto |
| K6 | F18 | Elipse | K14 | Ctrl+Alt+F10 | Abrir Elite Pen (Windows) |
| K7 | F19 | Rectángulo | K15 | Ctrl+Mayús+F11 | Captura |
| K8 | F20 | Pentágono | K16 | Ctrl+Mayús+F12 | Fondo blanco/negro, solo en la pizarra editable |

Perillas: Ctrl+Mayús+rueda (grosor), Ctrl+rueda (zoom) y Ctrl+Alt+rueda (color).

## Recuperarlo en otro equipo

1. Instala Elite Pen 2.22.0 o posterior y conecta el macropad en el **Perfil 1**. Su mapa
   viaja en el dispositivo.
2. Con tus cambios: en el equipo anterior usa **Exportar ajustes…** y en el nuevo
   **Importar ajustes…**. El archivo incluye el perfil. También puedes copiar
   `koolertron-profile.ini` a la carpeta indicada arriba, con Elite Pen cerrado.
   Sin cambios propios basta con pulsar **Restaurar atajos del Koolertron**.
3. Para K14, crea un acceso directo a `Elite Pen.exe` en el escritorio, abre sus
   **Propiedades** y asigna `Ctrl+Alt+F10` en **Tecla de método abreviado**. Windows lo
   atiende aunque Elite Pen esté cerrado; por eso no aparece como atajo de la aplicación.
4. Las luces que siguen el color de la tinta se activan aparte, con el archivo
   `external-color.enabled` (ver README).

Los archivos exportados con perfil requieren 2.22.0 o posterior.

## Si una tecla no responde

- **«Atajo ocupado»:** el aviso nombra tecla, acción y combinación, y la sección la marca como
  *ocupada*. La asignación sigue guardada y las demás funcionan. Cierra el programa que la usa
  y reinicia Elite Pen.
- **Varias teclas sin acción:** al iniciar, Elite Pen recupera del perfil lo que falte en
  `settings.ini` y lo avisa. `hotkeys.log` indica fecha, programa y operación.
- **Ninguna tecla:** comprueba que el macropad esté en el Perfil 1; el clic de la perilla
  inferior cambia de perfil.

## Qué vació los atajos en diciembre de 2026

Hasta 2.21.4, abrir Elite Pen cuando ya estaba abierto —lo que hace K14— iniciaba una segunda
copia que terminaba enseguida, pero al salir guardaba los valores de fábrica encima de
`settings.ini`. La copia en uso seguía funcionando y corregía el archivo si se cerraba
normalmente o guardaba otro ajuste. Si Windows se apagaba antes, el siguiente inicio
encontraba 14 atajos en `0,0`; Texto se salvaba porque su combinación coincide con la de
fábrica. También se perdían los colores personalizados y la posición de la paleta.

Desde 2.22.0 una segunda copia no guarda nada.
