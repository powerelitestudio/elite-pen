# Motor de tinta: contrato 1.1

`Elite Pen Engine.exe` ofrece la tinta de Elite Pen a otras aplicaciones de la familia. Recibe puntos y devuelve trazos y figuras vectoriales, pasa escritura a texto y lee los ajustes. No abre ventanas, no usa la red y no escribe archivos. Se incluye desde Elite Pen 2.23.0.

Se compila con el mismo código que la aplicación (`core`, `board`, `board_recognition` y `preferences`). Al actualizar Elite Pen se actualiza también el motor.

## Saber si está instalado

1. Carpeta de Elite Pen: el valor `InstallLocation` de `HKCU\Software\Microsoft\Windows\CurrentVersion\Uninstall\{A6182B1A-4B96-4E6C-AE4F-C3B56D952CEE}_is1`. La ruta predeterminada es `%LOCALAPPDATA%\Programs\Power Elite Studio\Elite Pen`.
2. Si allí existe `Elite Pen Engine.exe`, hay motor. Si solo está `Elite Pen.exe`, la versión es anterior al motor. Nunca se debe arrancar `Elite Pen.exe` con argumentos: abriría la aplicación.
3. La primera línea que escribe el motor dice qué contrato ofrece (`contract`) y qué versión de Elite Pen es (`app`). La versión también figura en las propiedades del archivo. No sirve `DisplayVersion` del registro: se queda atrás si el programa se actualizó copiando los archivos.

Para consultar solo la versión, se arranca con la entrada cerrada: saluda y termina.

La edición portable también trae el motor, pero no deja rastro en el registro: el cliente solo la encuentra si la persona le indica la carpeta.

## Conversación

- Arranque: `"Elite Pen Engine.exe" --contract 1 [--idle segundos]`.
- Por la entrada y la salida estándar, un objeto JSON por línea, en UTF-8. Cada línea acaba en `\n`.
- Cada petición lleva `id`, un entero no negativo o un texto ASCII de hasta 64 caracteres. La respuesta lo repite. Si no se pudo leer, vale `null`.
- `draw` y `settings` responden en orden. `recognize` responde cuando acaba, quizá después de peticiones posteriores.
- Al cerrarse la entrada, termina con código 0 después de responder lo pendiente. Espera el reconocimiento 30 segundos como máximo.
- Tras `--idle` segundos sin peticiones (120 si no se indica; 0, nunca) termina solo, para no estorbar la actualización de Elite Pen. Si el proceso acaba sin responder, el cliente lo arranca otra vez y repite la petición.
- Al actualizar o desinstalar Elite Pen, el instalador cierra el motor aunque esté en uso. Antes de arrancarlo de nuevo, el cliente comprueba que el archivo sigue ahí y vuelve a leer el saludo: puede ser otra versión.

### Saludo

Es la primera línea y no hay que pedirla:

```json
{"engine":"elite-pen","contract":[1,1],"app":"2.23.1","ops":["draw","recognize","settings"],"tools":[{"id":"Pen","label":"Lápiz","input":"points"},{"id":"Line","label":"Línea","input":"box"}],"limits":{"line":16777216,"items":2000,"points":200000,"recognize":100000}}
```

`tools` trae todas las herramientas de esa versión: una figura nueva aparece ahí sin cambiar el contrato. `id` coincide con el nombre de la acción en `settings.keys`. `limits` indica bytes por línea, elementos y puntos por petición de `draw`, y puntos por petición de `recognize`.

## `draw`

```json
{"id":1,"op":"draw","items":[{"tool":"Pen","width":8,"points":[10,10,0.4,40,12,0.6]},{"tool":"Arrow","width":4,"box":[10,20,110,80]}]}
```

| Campo | Uso |
|---|---|
| `tool` | Un `id` del saludo |
| `width` | Grosor, de 0.01 a 10000 |
| `points` | Herramientas `points`: `x, y, presión` de cada punto, seguidos. La presión va de 0 a 1 |
| `pressure` | `false` ignora la presión y da un trazo suave de grosor constante. Predeterminado: `true` |
| `scale` | Píxeles de pantalla por unidad, para descartar puntos a menos de 0,35 px del anterior, como la pizarra. Predeterminado: 1 |
| `box` | Herramientas `box`: principio y final del gesto. En las flechas importa el sentido. `Square` iguala los lados |

Respuesta, con los elementos en el mismo orden:

```json
{"id":1,"ok":true,"items":[{"parts":[{"paint":"fill","d":"M13.06 10C…Z"}],"opacity":1,"bounds":[6.94,6.94,43.06,15.06]},{"parts":[{"paint":"stroke","width":4,"cap":"round","d":"M10 20L110 80"},{"paint":"stroke","width":4,"cap":"flat","d":"M110 80L97.24 81.02M110 80L104.89 68.26"}],"opacity":1,"bounds":[8,18,112,83.02]}]}
```

- `parts` se pinta en orden, todas con el color que elija el cliente.
- `fill` se rellena con la regla *nonzero*. `stroke` se traza con `width`, uniones redondas y extremos redondos (`round`) o rectos (`flat`, `butt` en SVG).
- `d` es un trazado SVG solo con `M`, `L`, `C` y `Z` absolutos, sin exponentes y con dos decimales como máximo.
- `opacity` se aplica una vez al conjunto, no a cada parte.
- `bounds` es `[izquierda, arriba, derecha, abajo]` con el grosor incluido. Puede sobrar un poco en las curvas.
- Un elemento mal formado devuelve `{"error":{…}}` en su lugar y no afecta a los demás.
- La misma petición a la misma versión da siempre la misma respuesta.

Hay una diferencia con la pizarra. Allí, un resaltador con presión superpone sus tramos y se oscurece hasta parecer opaco; el motor lo entrega como una sola forma con opacidad uniforme.

## `recognize`

```json
{"id":2,"op":"recognize","strokes":[[10,10,10,60],[40,10,40,60],[10,35,40,35]]}
{"id":2,"ok":true,"text":"H","recognizer":"Reconocimiento de escritura a mano en español de Microsoft","alternates":["H","Hl","Ha","He","H.","Ho"]}
```

Cada trazo lleva `x, y` de cada punto. El reconocimiento es local, con Windows Ink y el idioma de Windows. La primera petición carga el reconocedor y puede tardar varios segundos; con `"strokes":[]` se carga por adelantado. Después queda abierto y cada lectura tarda unos milisegundos. Sin reconocedor instalado responde `unavailable`.

Desde el contrato 1.1:

- `alternates` trae hasta seis lecturas de todo lo escrito, sin repetir y de más a menos probable. La primera es siempre `text`. Si Windows no da otras, solo trae `text`; si no hay texto, va vacía.
- `"expect":"number"` en la petición da preferencia a los números, con sus signos: `2,1`, `1.250,50`, `-4`, `12%`, `$ 300`. No obliga: una palabra se sigue leyendo como palabra. Una sola letra se lee como cifra si Windows encuentra alguna que encaje (un 5 que parecía S, un 0 que parecía O), y la letra queda como segunda lectura.
- El texto llega como lo da Windows, a veces con espacios (`- 27,5`). Convertirlo en número es cosa del cliente.
- Otro valor de `expect`, o un reconocedor sin esa ayuda, lee como siempre y no da error. Un motor 1.0 también ignora `expect`: el cliente mira `contract` en el saludo para saber si cuenta con ello.

## `settings`

```json
{"id":3,"op":"settings"}
{"id":3,"ok":true,"color":"#18181b","colors":["#ff8800"],"width":8,"font":"Palitoon","textSize":28,"autoText":false,"keys":[{"action":"Line","scope":"global","mods":0,"vk":124}],"koolertron":{"enabled":true,"keys":[{"key":1,"action":"Line","mods":0,"vk":124}]},"files":["C:\\…\\settings.ini","C:\\…\\koolertron-profile.ini"]}
```

- `keys` trae los atajos en uso, con los valores predeterminados, el perfil Koolertron y los conflictos ya resueltos. `mods` y `vk` son los de `RegisterHotKey`. `scope` es `global`, `zoom` o `board`.
- `koolertron.keys` trae el mapa del teclado aunque el perfil esté desactivado. `vk` 0 es una tecla desactivada.
- `files` son los archivos que conviene vigilar para volver a preguntar. Pueden no existir todavía.
- Si los ajustes existen y no se pueden leer, responde `unavailable`: el cliente debe conservar los que tenía.

## Errores

```json
{"id":4,"ok":false,"error":{"code":"unknown_op","message":"Operación desconocida."}}
```

| Código | Significado |
|---|---|
| `bad_request` | Línea, campo o elemento mal formado |
| `unknown_op` | Operación que esta versión no tiene |
| `too_large` | Supera un límite del saludo |
| `unavailable` | Falta el reconocedor o no se pueden leer los ajustes |
| `internal` | Fallo inesperado |
| `contract` | Contrato no admitido: es la única línea y el proceso termina con código 3 |

`message` es para personas y puede cambiar. Ningún error, salvo `contract`, cierra el motor.

## Versiones

- **Menor** (1.1): añade campos, operaciones, códigos o herramientas. El cliente ignora lo que no conoce.
- **Mayor** (2.0): cambia o quita algo. El motor seguirá aceptando la mayor anterior durante al menos dos versiones publicadas de Elite Pen.
- Una mejora del dibujo no cambia el contrato; se distingue por `app`.

| Contrato | Elite Pen | Añade |
|---|---|---|
| 1.0 | 2.23.0 | `draw`, `recognize` y `settings` |
| 1.1 | 2.23.1 | `expect` y `alternates` en `recognize` |

`tests/fixtures/engine-numbers.jsonl` guarda números escritos a mano y lo que dicen; se exige acertarlos con el reconocedor en español. `tests/fixtures/engine-v1.jsonl` guarda peticiones y respuestas del contrato 1. Si una de esas respuestas cambia, la prueba falla. Solo cuando el cambio de dibujo es intencional se regeneran:

```powershell
& '.\build\release\elite-pen-engine-tests.exe' '.\build\release\Elite Pen Engine.exe' '.\tests\fixtures\engine-v1.jsonl' --write
```
