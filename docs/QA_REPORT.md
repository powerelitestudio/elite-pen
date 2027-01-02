# Informe de calidad — Elite Pen 2.23.1

## Lectura de números en el motor — 2.23.1

Validación local: 2027-01-02 (America/Bogota), con el reconocedor en español de Windows.

- Prueba del motor: 155 comprobaciones aprobadas. Incluye diez números escritos a mano de
  `tests/fixtures/engine-numbers.jsonl` y que esperar un número no influya en la petición siguiente.
- Catorce formas intermedias entre 5 y S: 4 se leían como 5 y ahora las 14. Dieciséis números, doce
  veces cada uno con temblor: de 179 aciertos a 192 de 192. Son trazos generados, no letra de personas.
- Sin `expect`, 128 escritos dan el mismo texto que el motor de 2.23.0.
- Cada lectura, con el reconocedor ya abierto: de unos 450 ms a unos 8 ms. Tras 2.422 lecturas
  seguidas, la memoria se mantiene en 68 MB.
- Peticiones dañadas al azar: 2,7 millones de dibujo y 107.000 de lectura, todas con respuesta válida.
- Núcleo, Board (431), preferencias, luces (264), cuentagotas (9), rendimiento CPU, figuras (213) y
  cierre (8) aprobados. Instalador de 2.23.1 aprobado con `installer-smoke-test.ps1 -SkipUi`.
- La conversión a texto de Board usa el mismo código y su prueba directa pasa. No se repitieron las
  pruebas que mueven el puntero.

## Motor de tinta — 2.23.0

Validación local: 2026-12-30 (America/Bogota).

- `tests/engine_tests.cpp` arranca `Elite Pen Engine.exe` y habla con él: saludo, las 18
  herramientas, presión, límites, peticiones dañadas, reconocimiento, ajustes, cierre y reposo.
  Compara además 34 respuestas guardadas en `tests/fixtures/engine-v1.jsonl`.
- Aplicación sin cambios de dibujo: 378 dibujos de `draw_drawable` (todas las herramientas, seis
  grosores y tres escalas) dan los mismos píxeles antes y después de compartir la geometría. Una
  segunda comparación independiente, con 1.104 dibujos que incluyen trazos con presión y al azar,
  dio el mismo resultado.
- Peticiones dañadas al azar: 2,6 millones, todas con respuesta válida y sin que el motor se cerrara.
- Ajustes reales de un equipo en uso: leídos sin cambiar sus archivos.
- `figures-smoke-test.ps1`: 213 comprobaciones aprobadas con el ejecutable anterior y con el nuevo,
  y sus cuatro capturas son iguales byte a byte.
- Cierre de Windows (8), bordes de la lente (80) y transparencia aprobados en copias aisladas. En la
  última, esta sesión de Windows no permitió medir los píxeles de la paleta.
- Núcleo, 431 comprobaciones de Board, preferencias, luces (264), cuentagotas (9) y rendimiento CPU
  aprobados.
- Trazos del motor frente a los de Elite Pen: coinciden salvo el suavizado de los bordes. La
  excepción es el resaltador con presión, descrita en [ENGINE.md](ENGINE.md).
- Instalador con el motor abierto por otra aplicación: antes la actualización fallaba y la
  desinstalación dejaba el archivo. Ahora lo cierra, lo reemplaza y lo elimina. Se comprobó con
  `installer-smoke-test.ps1 -SkipUi` sobre el instalador de 2.23.0; la instalación previa del equipo
  quedó igual.
- Pruebas con puntero y teclado reales, hechas antes de cambiar el número de versión: interfaz, Pizarra (88), zoom
  de presentación, atajos de historial (47), Koolertron (48) y captura del zoom. Pasan todas, y también
  la de rendimiento con 5.000 trazos (cuadro medio en vivo: 0,97 ms).
- La captura del zoom fallaba por la propia prueba, también con la versión anterior: Windows
  PowerShell leía mal un título con raya y a veces tomaba la capa de dibujo por la paleta. Corregida,
  pasa 16 de 16 veces, alternando ambas versiones.

## Logo e icono de Windows — 2.22.1

Validación local: 2026-12-29 (America/Bogota).

- Release compilada sin errores ni advertencias. El único cambio de comportamiento está en la
  carga del icono; el resto del código es el de 2.22.0.
- Núcleo, 431 comprobaciones de Board, preferencias, luces (264), cuentagotas (9) y rendimiento
  CPU aprobados.
- Icono extraído del ejecutable en sus nueve tamaños, de 16 a 256 px, en 32 bits y sin bordes
  oscuros sobre fondo claro ni oscuro. En una copia aislada, a 125 %, la ventana recibe 40 px y
  el icono pequeño 20 px.
- El generador del icono da el mismo archivo al repetirlo y rechaza un dibujo que toque el borde.
- Portable e instalador generados desde el mismo ejecutable probado. Con el instalador publicado:
  instalación, comparación de archivos y desinstalación aprobadas mediante
  `installer-smoke-test.ps1 -SkipUi`.
- No se repitieron las pruebas que mueven el puntero. En la última pasada con el instalador de
  2.22.0, la interfaz falló una sola medida: el primer instante de la animación de entrada del
  Zoom, que sí terminó en su tamaño. La misma prueba había pasado antes con ese ejecutable. La
  causa probable es que lee dos valores en momentos distintos; no está confirmada.
- Versión instalada en el equipo del estudio con respaldo: atajos registrados, perfil Koolertron
  igual y cero diferencias en los ajustes.

## Perfil Koolertron y pérdida de atajos — 2.22.0

Validación local: 2026-12-29 (America/Bogota).

- Fallo reproducido en 2.21.4 con una copia aislada: abrir el programa por segunda vez deja
  `settings.ini` con los valores de fábrica (37 atajos en `0,0`, sin posición de paleta ni
  colores propios). Es el mismo estado hallado el 23, 25 y 29 de diciembre. Que cada episodio
  viniera de pulsar K14 es la explicación que encaja con los archivos, no un registro directo:
  hasta esta versión no había uno.
- Release compilada sin errores ni advertencias. Núcleo, 431 comprobaciones de Board,
  preferencias, cuentagotas (9), reconocimiento, luces (264) y rendimiento CPU aprobados.
- `tests/preferences_tests.cpp`: guardado, recarga, migración, 14 entradas vacías,
  importación antigua, desactivación deliberada, perfil dañado, archivo bloqueado o en ceros y
  registro de vaciados.
- `scripts/koolertron-smoke-test.ps1`: 48 comprobaciones en una copia aislada. Pulsa por
  código las 15 teclas de la aplicación, K16 dentro de la pizarra; abre una segunda copia;
  ocupa F13 desde otro programa; restaura, desactiva y restablece desde Configuración.
- Copia de una configuración real en uso: migrar y abrir dos veces deja cero diferencias.
- Cierre en los cuatro modos (8) y figuras (213) aprobados.
- Portable e instalador generados desde el mismo ejecutable probado.
- Con puntero y teclas reales: Board (88), historial (47), interfaz completa, Zoom de enfoque
  e instalación/desinstalación aislada aprobados. Rendimiento gráfico dentro del presupuesto;
  una primera medición lo superó con el procesador saturado por otro programa.
- Tres pruebas corregidas: paso de grosor de las perillas (4 a 8 px), espera tras un cierre
  forzado y Zoom de enfoque compatible con Windows PowerShell 5.1.
- Transparencia: geometría y texto en línea aprobados; muestreo óptico no disponible.
- Versión instalada sobre 2.21.4 con respaldo: 15 de 15 atajos del mapa, ninguno rechazado, y
  cero diferencias en los ajustes tras repetir K14 y tras cerrar y volver a abrir.
- Dispositivo físico: el usuario confirmó que el macropad responde bien con la versión
  instalada. No se registraron por separado el reinicio de Windows, la reconexión USB ni el
  cambio de perfil.
- Limitación conocida, anterior a esta versión: las casillas de Configuración > General no
  muestran su estado y no se pueden activar desde la ventana.

## Fila de figuras en Board — 2.21.0

Validación local: 2026-12-21 (America/Bogota).

- Release compilada sin errores ni advertencias. Núcleo, Board y preferencias aprobados.
- `scripts/figures-smoke-test.ps1`: 213 comprobaciones. Las nuevas pulsan los seis botones
  a 80, 100, 200 y 300 %, con desplazamiento, y verifican la figura elegida y el orden.
- Las capturas de esa prueba usan `PrintWindow`: solo incluyen la ventana de Elite Pen,
  nunca otras aplicaciones que la cubran.
- Panel revisado en claro y oscuro al 100 %.
- `board-smoke-test.ps1`: 88 comprobaciones con puntero y teclas reales. El script lleva
  ahora marca UTF-8 para funcionar también en Windows PowerShell 5.1.
- Interfaz completa y presupuestos de rendimiento gráfico aprobados. Transparencia:
  geometría y texto en línea aprobados; muestreo óptico de la paleta no disponible.
- Portable e instalador (Inno Setup 6.7.3) generados desde el mismo ejecutable probado.
  Instalación aislada, licencias, interfaz y desinstalación aprobadas.
- Actualización instalada por respaldo y reemplazo del ejecutable: hash igual al build y
  158 claves de preferencias y pizarras sin cambios.
- Pendiente: lápiz físico XP-Pen con la fila nueva.
- Evidencia y respaldos privados en `artifacts/figures-2.21.0/`, excluidos de Git.

## Figuras nuevas y curva cóncava hacia abajo — 2.20.0

Validación local: 2026-12-21 (America/Bogota).

- Release compilada sin errores ni advertencias. Núcleo, preferencias, rendimiento CPU,
  reconocimiento local, cuentagotas y 431 comprobaciones de Board aprobados.
- `scripts/figures-smoke-test.ps1`: 160 comprobaciones sobre una copia aislada en modo
  Lineal. Cada una de las 16 figuras se elige en el panel, se dibuja y se deshace en el
  escritorio y en el zoom editable; también se dibuja en las pizarras blanca y negra y en
  Board. Guardar y reabrir conserva las 16. Mide en el PNG exportado los lados del
  cuadrado y el sentido de cada flecha curva. No mueve el puntero ni registra atajos.
- Interfaz completa aprobada, incluidas las cuatro filas del panel Figuras y F13–F24.
  Requiere cerrar la app instalada si usa esas teclas.
- 5.000 trazos, 240 cuadros: caché 1,038 ms, vivo 1,085 ms y navegación editable
  0,104 ms de media. Todos los presupuestos de rendimiento aprobados.
- Transparencia: geometría en los seis tamaños y texto en línea aprobados. El muestreo
  óptico de la paleta no estuvo disponible en esta sesión de Windows.
- Los scripts de rendimiento y transparencia llevan ahora marca UTF-8 para funcionar
  también en Windows PowerShell 5.1; el segundo usa la posición actual de Configuración.
- Actualización instalada por respaldo y reemplazo del ejecutable: hash igual al build,
  datos intactos durante el reemplazo y 153 claves de preferencias sin cambios al iniciar.
- Portable e instalador generados con `build-release-assets.ps1` desde el ejecutable
  probado. Portable: hashes internos, inicio y cierre correctos. Instalador (Inno Setup
  6.7.3): instalación aislada, licencias, interfaz completa y desinstalación aprobadas.
- `installer-smoke-test.ps1` comparte identidad con una instalación real. Desde el commit
  posterior a v2.20.0 respalda y restaura sus accesos directos y su registro de
  desinstalación, y exige cerrar antes la app. Comprobado con Elite Pen instalado.
- Configuración > Ayuda revisada: versión 2.20.0 y acción de código fuente visibles.
- Pendiente: lápiz físico XP-Pen con las figuras nuevas.
- Evidencia y respaldos privados en `artifacts/figures-2.20.0/`, excluidos de Git.

## Cuentagotas y tema rápido de Board — 2.19.1

Validación local: 2026-10-24 (America/Bogota).

- Release compilada sin errores ni advertencias. Núcleo, preferencias,
  reconocimiento local, rendimiento CPU y 417 comprobaciones de Board aprobados.
- 9 casos del lector de píxeles: orden BGRA, alfa, origen negativo, filas,
  bordes y buffers insuficientes/coordenadas grandes. Se ejecutan también en CI.
- 19 comprobaciones del cuentagotas con `elite-pen-picker-tests.exe --desktop`:
  lectura RGB 17/143/219 en los tres monitores conectados, Escape/clic derecho,
  reapertura del editor, sincronización HEX/RGB, guardado explícito y cancelación
  que conserva incluso texto inválido. Repetición sin crecimiento de recursos GDI.
  El modo desktop usa ventanas de prueba propias y no configura la XP-Pen.
- 14 comprobaciones de interfaz del tema: clic real en la cabecera a 100/200/300 %,
  ventana mínima de 640×480, panel contraído y pantalla completa. Reiniciar conserva
  tema, objetos y fondo del documento. Capturas revisadas en claro y oscuro.
- Revisión general de interfaz y las 86 comprobaciones de regresión de Board
  aprobadas: presión sintética, selección, capturas, guardado y recuperación.
- 5.000 trazos, 240 frames: caché 1,661 ms, vivo 1,511 ms y navegación editable
  0,291 ms de media. Todos los presupuestos de rendimiento aprobados.
- Ejecutable instalado y portable 2.19.1 iguales al build por SHA-256.
  Respaldo previo de ejecutable, preferencias y cuatro archivos de pizarra;
  los cuatro hashes coinciden después del reemplazo. Al arrancar se conservan
  las 153 claves de preferencias sin cambios. App iniciada y respondiendo.
- Actualización por reemplazo respaldado del ejecutable existente. No se generó
  un instalador nuevo (Inno Setup no está disponible en este equipo).
- Evidencia y respaldos privados en `artifacts/eyedropper-2.19.1/` y
  `artifacts/qa/board-captures/`, excluidos de Git.

## Colores personalizados y configuración portable — 2.19.0

Validación local: 2026-10-24 (America/Bogota).

- Release compilada sin errores ni advertencias. Núcleo, preferencias, reconocimiento
  y rendimiento CPU aprobados; 417 comprobaciones del modelo y persistencia de Board.
- Persistencia e ida/vuelta JSON con colores, fuentes Unicode, tamaño, conversión,
  atajos y zonas con máscaras. Rechazo de duplicados, campos desconocidos, versiones
  incompatibles, valores fuera de rango, controles/inyección y archivos mayores de 64 KiB;
  la configuración activa y el resultado anterior quedan intactos ante rechazo.
- Revisión de interfaz general aprobada. Se corrigieron dos supuestos de la prueba:
  el final de la lista ya incluye atajos de Board, y los emojis necesitan una espera
  de visibilidad independiente al restaurar. La carrera de emojis se reprodujo también
  sobre una copia aislada de la versión instalada 2.18.1 antes de corregir la espera.
- 86 comprobaciones de regresión de Board aprobadas, incluidos presión sintética
  64–864, captura, selección, escalas, pantalla completa, guardado y recuperación.
  No se atribuye a esta prueba una nueva validación física de la XP-Pen.
- Editor revisado con controles nativos: #7C3AED sincroniza RGB 124/58/237; RGB rojo
  999 deshabilita Guardar/Usar; corregirlo a 255 produce #FF3AED. Ambas muestras se
  guardan inmediatamente en el INI de prueba y aparecen en la fila Mis colores.
- Exportación e importación verificadas desde Archivo de Board con la aplicación real
  en copia aislada. Se cambió la segunda muestra a #00AAFF y la fuente a Consolas 48 px;
  el respaldo automático conserva la paleta y la fuente previas. Al cerrar Board,
  la recuperación .epboard contiene Consolas/48: importar marca la revisión del
  estilo de texto para que no se pierda si se cierra antes de dibujar.
- Rendimiento GPU con 5.000 trazos: media de caché 1,464 ms, vivo 1,335 ms y navegación
  editable 0,29 ms; todos los presupuestos existentes aprobados.
- Actualización instalada 2.19.0 por respaldo y reemplazo del ejecutable: hash igual
  al build y al portable; INI intacto durante el reemplazo. Cuatro archivos de pizarras
  respaldados y verificados por SHA-256. En este equipo falta Inno Setup: no se generó
  un instalador nuevo; no se atribuye una validación de instalación/desinstalación a esta entrega.
- Evidencia privada y respaldos en artifacts/palette-2.19.0/; excluidos de Git.




## Borrar todo y cursor de Board — 2.18.1

Validación local: 2026-10-22 (America/Bogota).

- Compilación Release sin errores ni advertencias; núcleo, preferencias y
  **417 comprobaciones del modelo y persistencia** aprobados.
- **31 comprobaciones nuevas de interfaz** con una copia portable aislada:
  cursor nativo de lápiz distinto de los de Windows, clase de ventana con mano
  simulada, cambios P/H/V sin mover el puntero, Espacio temporal, texto, controles,
  actualización de recursos tras ajustes de Windows y esquema del sistema intacto.
- Borrar todo comprobado con trazo, figura e imagen: abrir/Cancelar no elimina,
  Enter elige No, confirmar elimina todos los objetos y un solo Undo los recupera.
  Redo y la acción global Limpiar comparten el mismo recorrido.
- Botón visible en cabecera al 100/200/300 %, en ventana estrecha de 760×800,
  con cuerpo desplazable y en pantalla completa. Cursor y botón inspeccionados en PNG.
- **86 comprobaciones de regresión** aprobadas: lápiz nativo sintético (1 down,
  10 updates, 1 up; presión 64–864), ratón compatible, selección, capturas,
  pin/arrastre del panel, escalas, pantalla completa, guardado y recuperación.
  Las copias de prueba terminan con código cero.
- Build, portable e instalación 2.18.1 comparten SHA-256
  `1C3D16CC36F320D5308008D843514BB8AB40C5BC7E39729CF9401685368789EC`.
  Respaldo verificado en `backups/update-2.18.1-20261022-203359`; hash INI idéntico
  antes/después de copiar. Sesión reabierta y documento recuperado idéntico al respaldo
  al normalizar ambos archivos con el lector actual. No se publica contenido de la pizarra.
- Evidencia local: `artifacts/board-2.18.1/` y `artifacts/qa/board-captures/`, ignoradas.
  Las pruebas de entrada son sintéticas; no se atribuye una nueva prueba física XP-Pen
  ni un cambio físico de monitor a este conjunto de verificaciones.

## Escritura a texto, fuentes, fondos y atajos — 2.18.0

Validación local: 2026-10-21.

- Release sin errores ni advertencias. Núcleo, preferencias y rendimiento CPU aprobados;
  **417 comprobaciones de modelo/persistencia**, incluida lectura de una muestra v1,
  estilo de texto, fondo arbitrario, sustitución atómica y recuperación de tinta con Undo.
- **33 comprobaciones de escritura en interfaz**: reconocedor real de Windows en español,
  Palitoon en memoria, modo inicial apagado, conversión tras pausa, deshacer/rehacer,
  píxeles del fondo, guardado/recuperación, F13 personalizado, protección de Ctrl+S y
  Ctrl+Shift+M, cancelación al desactivar y aislamiento al crear otro documento.
- **10 comprobaciones del selector de fuentes** con el diálogo real de Windows,
  selección de Consolas e inserción de texto; captura inspeccionada.
- **86 comprobaciones de regresión de Board**: Windows Ink sintético (1 down, 10 updates,
  1 up, presión 64–864), ratón de compatibilidad, panel 300 %, pantalla completa,
  selección, capturas, exportación y recuperación. Cierre Board/Idle con código 0.
- El ensayo aislado de reconocimiento convierte trazos en texto con el motor español
  instalado. La precisión depende de la escritura; estas pruebas no sustituyen una
  nueva comprobación física con la XP-Pen. Si no hay texto reconocido, se conserva tinta.
- Palitoon original OTF: SHA-256 `D7C747CE8207DA6BAB68AEDBC728199D23994331CFB0E6303FA1E1D5AFEADDE6`.
  Copyright de metadatos: Daniel Maciel; SIL OFL 1.1 completa en `NOTICE` y `resources/fonts/OFL.txt`.
- Build, portable e instalación 2.18.0: SHA-256 `E93536675CE118FFE7926A10F217993EC2824B4AA4196064DB26503A547CE734`.
  Respaldo verificado: `backups/update-2.18.0-20261021-122614`. INI antes/después con hash idéntico.
  La app se encontró cerrada al instalar y se abrió después con Board en pantalla completa.
  La recuperación conserva el único objeto de la sesión: al normalizar ambos archivos
  con el lector actual, el documento coincide exactamente con el respaldo previo.
- Evidencia local: `artifacts/board-2.18.0/` y `artifacts/qa/board-captures/`, ignoradas por Git.

## Pantalla completa de pizarra — 2.17.2

Validación local: 2026-10-21.

- Release sin errores ni advertencias; núcleo, preferencias y 399 comprobaciones
  de modelo/persistencia aprobados.
- **86 comprobaciones de interfaz** en una copia portable aislada, sin registrar
  atajos globales mientras estaba abierta la app instalada. F11 usa entrada real
  de teclado; el botón de pantalla completa se acciona con clics reales.
- En pantalla completa, cabecera de altura cero, viewport con toda la altura
  del cliente, ausencia de controles superiores y presencia de los botones de
  salida/ajustes en la caja. Los píxeles superior e inferior corresponden al
  lienzo negro. Se inspeccionó la captura real de pantalla.
- Dibujo de compatibilidad de lápiz sin desplazamiento de coordenadas,
  tinta sobre la antigua zona de cabecera, color rojo verificado en PNG e
  historial de deshacer. El panel al 300 % conserva su botón de salida.
- F11 y el botón recuperan el tamaño/posición anteriores; Esc sale de pantalla
  completa sin cerrar la pizarra. Pasan también las pruebas existentes de presión
  Windows Ink, selección, imágenes, guardado y recuperación, con salida normal.
- Build, portable e instalación 2.17.2 comparten SHA-256
  `477C4606F49C33C004E7652C681D305C508FF0871FF186A5EDDAEE131C71A8E5`.
  Respaldo verificado en `backups/update-2.17.2-20261021-113807`; preferencias
  conservadas con hash idéntico y sesión reabierta en pantalla completa.
- Evidencia local: `artifacts/fullscreen-2.17.2-20261021/` y
  `artifacts/qa/board-captures/whiteboard-fullscreen.png`, ignoradas por Git.

## Cierre del motor de zoom — 2.17.1

Validación local: 2026-10-21.

- La comprobación de procesos y eventos de las copias aisladas reveló una
  excepción al salir en `Magnification.dll_unloaded`. Reproducción controlada
  sobre 2.17.0: iniciar y cerrar sin dibujar devuelve **-1073740771**.
  El harness anterior no verificaba ese código al finalizar; se corrige esa
  omisión. Las 75 comprobaciones de interacción anteriores siguen siendo válidas,
  pero no probaban por sí solas una salida sin excepción.
- Con la corrección, **ocho ciclos de vida** (dos por modo: inicio/salida,
  pizarra, zoom y enfoque activo) terminan con código **0**. El HWND de Magnifier
  se destruye antes de descargar su biblioteca y COM sigue disponible hasta
  liberar la aplicación.
- Release sin errores/advertencias; núcleo, preferencias, rendimiento CPU y
  399 comprobaciones de modelo/persistencia aprobados. Las 75 comprobaciones
  de interfaz y las diez de lápiz compatible pasan otra vez sobre 2.17.1,
  esta vez exigiendo también un cierre con código cero.
- Instalación, build y portable comparten SHA-256
  `848F05E77CFC2FA32B8DA5167648DF4B0DD371BA259A61364978A3457D3F6CF8`.
  Respaldo completo verificado en `backups/update-2.17.1-20261021-111933`.
  Preferencias conservadas con hash idéntico y sesión de pizarra reabierta.
- Evidencia local: `artifacts/shutdown-2.17.1-20261021/`, ignorada por Git.

## Panel visual de pizarra — 2.17.0

Validación local: 2026-10-21.

- Release final sin errores ni advertencias; núcleo, preferencias, rendimiento
  CPU y **399 comprobaciones de modelo/persistencia** aprobados.
- **75 comprobaciones nativas de interfaz** con el ejecutable de entrega:
  Windows Ink, presión, colores y contactos sucesivos, atajo global real,
  selección, escalado, imágenes, capturas, guardado, minimización y recuperación
  tras cierre y terminación forzada de una copia aislada.
- Panel: seis escalas 80/100/125/150/200/300 %, chips de grosor accionados con
  clics reales, pin, arrastre, contracción y expansión. Una ventana de 760×800
  mantiene escala 300 %, reorganiza columnas, desplaza el cuerpo con la rueda
  y permite seleccionar 16 px al final de la lista. La cabecera conserva 50 px;
  no se resta al lienzo toda la altura del panel. Capturas inspeccionadas.
- Regresión de compatibilidad: diez comprobaciones con SendInput etiquetado
  como lápiz aprobadas durante la integración. La prueba física XP-Pen del
  usuario corresponde a 2.16.1, documentada abajo; las pruebas de 2.17.0 usan
  entrada nativa sintética y ratón, sin atribuirles una nueva validación física.
- Rendimiento gráfico existente: 5.000 trazos y 240 cuadros, población
  242,276 ms, primer render 53,664 ms, cuadro en caché 1,032 ms y activo
  0,964 ms. Zoom editable: primer Lápiz 120,226 ms, Mano 0,139 ms y retorno
  caliente 22,034 ms. Memoria 302,32 MiB. Todos los presupuestos pasan.
  Este benchmark mide los motores existentes; no es un benchmark comparativo
  frente a SQLBI o Excalidraw.
- Build, portable e instalación 2.17.0 comparten SHA-256
  `4AD8EDA3D1F7C3339829BB9A2435918DAA9A401CF829FB2AF1601B85A12521A5`.
  Respaldo de aplicación, registro, ajustes y pizarras verificado en
  `backups/update-2.17.0-20261021-110837` de la carpeta local de datos.
  `settings.ini` conserva su SHA-256 exacto antes/después de sustituir archivos.
- Evidencia local ignorada por Git:
  `artifacts/whiteboard-ui-2.17.0-20261021/` y `artifacts/qa/board-captures/`.
  La publicación de código en GitHub no sustituye la Release descargable histórica.

## Toque del lápiz en la pizarra — 2.16.1

Validación local: 2026-10-21.

- Reproducción sobre 2.16.0 sin modificar: cuatro fallos de diez comprobaciones
  con eventos reales SendInput de ratón etiquetados como lápiz. El cursor se
  movía, pero el filtro descartaba el contacto y los colores no respondían.
- Con la corrección pasan las diez comprobaciones de compatibilidad y las
  **52 comprobaciones nativas de pizarra**, incluidos contactos Windows Ink
  sobre controles, selección de rojo, dibujo posterior y presión variable.
- **Confirmación del usuario con su XP-Pen Deco 01 física:** el toque ya
  selecciona el color y permite dibujar. Esta confirmación no mide la curva de
  presión física del controlador.
- Release sin errores ni advertencias; núcleo, preferencias, rendimiento CPU
  y 399 comprobaciones de modelo/persistencia aprobados.
- Instalación 2.16.1 verificada con SHA-256
  `8FDCA39562DEC0EB914E86D786A8B83A8A286B03051F7A09E096C830F62983BE`.
  Respaldo completo de aplicación, ajustes, registro y pizarras en
  `backups/update-2.16.1-20261021-104347` de la carpeta local de datos.
  El hash de `settings.ini` se conserva exactamente.
- Evidencia local ignorada por Git:
  `artifacts/whiteboard-pen-2.16.1-20261021/`.

## Pizarra editable — 2.16.0

Validación local: 2026-10-21.

- Compilación Release sin errores ni advertencias. Núcleo, preferencias,
  rendimiento CPU y **399 comprobaciones de pizarra** aprobados en Debug y Release.
  Las pruebas de persistencia se ejecutaron con los permisos reales de Windows;
  la primera ejecución restringida por el entorno no podía escribir en Temp.
- Cámara con zoom anclado, coordenadas negativas, encuadre y límites; presión,
  selección, transformaciones, bloqueo, duplicación, orden e historial. El borrador
  agrupa su gesto en un solo deshacer. Los recursos se comparten en las copias.
- Archivos: ida/vuelta determinista, texto Unicode, imágenes compartidas,
  presión, cámara, escala y ajustes; archivos truncados, 300 mutaciones,
  versión desconocida, checksum, datos sobrantes, errores de escritura y fallback
  a la copia anterior válida. Un archivo inválido no reemplaza el documento abierto.
- **44 comprobaciones nativas de interfaz** en una copia portátil aislada:
  atajo real configurable de macropad, Ctrl+Z/Ctrl+Y, lápiz, selección, movimiento,
  escalado, imagen pegada, captura, PNG, panel al 300 %, píxeles de fondo negro,
  minimizar, cerrar/reabrir, guardado explícito y recuperación automática tras
  una terminación forzada. Nueva y Abrir preservan la sesión anterior.
- Windows recibió un trazo sintético con 1 DOWN, 10 UPDATE y 1 UP, que produjo
  11 muestras guardadas con presión variable (64–864 sobre 1024). Una exportación
  independiente verifica que la zona con más presión es visiblemente más gruesa.
  La inyección usa el origen del escritorio virtual para varios monitores.
  Esto valida Windows Ink; queda pendiente la comprobación manual con la
  **XP-Pen física y su controlador**, que no se simula como si estuviera realizada.
- Smoke completo de interfaz anterior aprobado: escritorio, fondos rápidos,
  texto, capturas, zoom clásico/editable, símbolos, emojis, favoritos, atajos y
  paneles fijados. Se cerró primero la app instalada, cuyos tres documentos de
  anotaciones estaban vacíos, para liberar los atajos globales durante la prueba.
- Rendimiento gráfico existente, 5.000 trazos / 240 cuadros: población 287,368 ms,
  primer render 70,622 ms, cuadro en caché 1,268 ms y activo 1,763 ms. Zoom editable:
  primer Lápiz 112,163 ms, Mano 0,163 ms y retorno caliente 20,330 ms. Memoria
  308,02 MiB. Todos los presupuestos pasan.
- Instalación 2.16.0 respaldada y sustituida con hashes verificados. Build,
  portable e instalación comparten SHA-256
  `E6B6B977DA84D271ACAE235C7FACBED43658C7859AB7342D4465016C1B55F2DE`.
  `settings.ini` conserva exactamente su SHA-256 anterior a la sustitución.
- Estudio de referencia documentado con REA y fuentes oficiales en
  [WHITEBOARD_REFERENCE_STUDY.md](WHITEBOARD_REFERENCE_STUDY.md). No se declara
  equivalencia funcional completa con SQLBI ni compatibilidad con sus archivos.

## Zoom de enfoque — 2.15.0

Validación local: 2026-10-17.

- Build Release final sin errores ni advertencias del compilador. Núcleo,
  preferencias y rendimiento CPU aprobados en Debug y Release. La geometría cubre
  proporciones, bordes, coordenadas negativas, límite 8×, transiciones intermedias,
  monitores desconectados y escenas inválidas. Se verifican ocho zonas con máscaras,
  valores corruptos y conservación de una personalización anterior Ctrl+Shift+M.
- Prueba nativa aislada: Ctrl+Shift+M inicia selección, Ctrl+Alt+M cambia encuadre
  y Ctrl+Alt+Shift+M añade una máscara. Ctrl+Alt+Shift+F1–F8 guarda ocho encuadres
  distintos; Ctrl+Alt+F1–F8 los recupera. PageDown/PageUp recorre y envuelve la lista.
  Se comprueban velocidad, contexto, cancelación, eliminación y visibilidad de
  máscaras, salida animada y recuperación de encuadres con máscaras tras reiniciar.
- El origen consultado con `MagGetWindowSource` coincide con el encuadre calculado.
  Antes y después de mover el cursor de (20,20) a (1600,900), la fuente permanece
  (280,200)–(920,600). Una fuente animada confirma rojo y verde en el mismo píxel
  del zoom nativo mientras el ratón permanece quieto; se refresca el bitmap del
  control sin cambiar encuadre ni factor.
- La ruta DWM se ejercita con una ventana animada de prueba y Windows Graphics
  Capture: el mismo píxel ampliado alterna rojo y verde mientras el origen permanece
  fijo. Una máscara devuelve RGB (9,11,17) en el punto oculto. Se inspeccionan también
  las capturas. El HUD usa NOREDIRECTIONBITMAP para evitar una capa negra sobre el
  zoom; GDI por sí solo no demuestra los píxeles finales de Magnifier/DWM.
- Smoke completo de interfaz aprobado, incluidos texto, capturas, pizarras, zoom
  clásico y editable, figuras, emojis, favoritos y paneles fijados hasta el 300 %.
- Rendimiento GPU, 5.000 trazos / 240 cuadros: población 213,208 ms, primer render
  47,792 ms, cuadro en caché 0,862 ms y dibujo activo 0,827 ms. Zoom editable:
  primer Lápiz 63,330 ms, Mano 0,137 ms y retorno caliente 16,313 ms. Memoria
  273,78 MiB. Se cumplen todos los presupuestos existentes.
- Instalación 2.15.0 respaldada antes de sustituir archivos y registro. El ejecutable
  instalado, portable y build validado comparten SHA-256
  `3D234736C261D8E6DA3A6FAD07705614C799E25EAFDBEEE59438748B23490A30`.
  El archivo de preferencias real conserva exactamente su hash durante la actualización.
- Una copia aislada del ejecutable recupera además la zona 8 en DISPLAY5, con
  coordenadas negativas, sin que el cursor situado en la pantalla principal la
  desplace a otro monitor. La ventana y la región nativa respetan ese monitor.

Las pruebas de teclado emiten eventos reales de Windows desde una copia portable;
no se programa ni se valida hardware físico de macropad. La prueba WGC no equivale
a una nueva grabación de una escena real de OBS ni a toda la matriz Windows 10/11.
Evidencias locales en `artifacts/focus-zoom-2.15.0-20261017/`, ignoradas por Git.
Actualizar el código no publica por sí solo una nueva Release descargable.

## Emojis, favoritos y panel fijo — 2.14.0

Validación local: 2026-10-16.

- Compilación Release sin errores ni advertencias del compilador. Núcleo,
  preferencias y rendimiento CPU aprobados en Debug y Release. Se validan 72 IDs
  únicos, secuencias completas, coordenadas negativas, borrado e historial por
  objeto, favoritos vacíos, recuperación de IDs inválidos y compatibilidad de atajos.
- Smoke completo de interfaz aprobado: Herramientas > Emojis, tres categorías,
  seis escalas de 80 % a 300 %, selección escalada, pin, arrastre, cierre y desfijado.
  El menú de clic derecho se abre y acciona con entrada real de ratón, guarda un
  emoji diferente en favorito 1 y ese cambio sobrevive al reinicio.
- Los editores de Configuración asignan F17–F24 a los ocho favoritos. Eventos
  globales de teclado activan cada emoji desde Cursor; cada clic añade el glifo
  correcto, con un paso de deshacer, rehacer y borrado completo. No se programa ni
  se valida físicamente un macropad externo.
- Se prueban emojis en Zoom editable y congelado. Con zoom vivo, un clic físico
  simulado selecciona el favorito desde el panel fijado sin congelar la vista;
  el panel conserva su lugar por encima del zoom y se excluye de Magnifier.
- El ejecutable instalado se copia a una sesión portable aislada: el panel restaura
  300 %, fijación y posición (-440, -1056) en DISPLAY5 tras reiniciar. Dimensiones
  1098×1008 en la tercera pantalla detectada de 2400×1080; el área de trabajo mantiene
  accesible el panel. No se modifica la resolución ni el escalado de Windows.
- Capturas de las tres categorías y ocho emojis colocados en una pizarra confirman
  los colores nativos. La muestra de lienzo contiene 2.763 muestras cromáticas
  comprobadas automáticamente; también se inspecciona visualmente el resultado.
- Rendimiento GPU, 5.000 trazos / 240 cuadros: población 351,858 ms, primer render
  74,182 ms, cuadro en caché 1,593 ms y dibujo activo 0,987 ms. Zoom editable:
  primer Lápiz 70,929 ms, Mano 0,124 ms y Lápiz caliente 19,833 ms. Memoria 330,06 MiB.
  Todos los límites del benchmark se cumplen.
- La instalación se respalda antes de sustituir sus archivos. El SHA-256 del
  ejecutable instalado, la distribución portable y el build validado coincide:
  `EA953F40D755E55BCC714DC25FC43EF2FAF19C1C63D188D655FA241D35EF060E`.
  El INI real mantiene exactamente su hash durante actualización y validación.

Las evidencias detalladas permanecen en `artifacts/emoji-update-2.14.0-20261016-161957/`,
ignoradas por Git. La actualización de código no publica por sí sola una nueva Release.

## Panel de figuras ampliable y fijo — 2.13.0

Validación: 2026-10-16.

- Núcleo, preferencias y rendimiento CPU aprobados en Debug y Release. Las seis
  escalas de Figuras se guardan independientemente de la paleta; se verifican
  dimensiones, conversión de zonas de clic, coordenadas negativas y valores futuros.
  Las instalaciones anteriores conservan sus atajos y arrancan al 100 % sin fijación.
- Smoke completo de interfaz aprobado con el binario Release final: acceso desde
  Herramientas, los seis tamaños de 293 × 186 a 1098 × 696 px, selección escalada,
  modo fijo, convivencia con otras herramientas y Configuración, y arrastre real
  de la cabecera mediante coordenadas del escritorio.
- Se cierra y reinicia el proceso limpiamente; el panel fijado recupera visibilidad,
  posición y tamaño 300 %. Se prueban el botón de cierre escalado y la vuelta al
  cierre automático al desactivar Fijado.
- Una copia aislada del ejecutable instalado restaura el panel al 300 % en la tercera
  pantalla detectada, situada sobre la principal: posición (-440, -1040), tamaño
  1098 × 696 px. La posición se conserva tras reiniciar y el hash coincide con el build.
- Con zoom vivo se verifica el orden de ventanas y se envía un clic físico simulado
  al panel: cambia la figura sin congelar el zoom. La ventana de Figuras se excluye
  de la fuente del Magnifier y respeta la preferencia de exclusión de capturas.
- Rendimiento GPU de 5.000 trazos y 240 cuadros aprobado: caché 0,525 ms/cuadro,
  dibujo activo 1,122 ms/cuadro, Mano editable 0,105 ms/cuadro y 243,49 MiB.
  Población 307,536 ms; primer cuadro 54,578 ms; primer Lápiz editable 81,854 ms
  y retorno caliente 21,929 ms. Todos dentro de los presupuestos existentes.
- La instalación local se respalda y actualiza conservando los bytes de preferencias.
  Las pruebas usan copias portables aisladas. No se declara una nueva validación
  física de panel táctil, OBS, presión o de toda la matriz Windows 10/11.

Fecha de validación de símbolos y atajos: 2026-10-16.

## Símbolos y macropad — 2.12.0

- Núcleo, preferencias y rendimiento CPU aprobados en Debug y Release. La geometría
  común cubre las cuatro figuras, arrastres invertidos, coordenadas negativas,
  contornos, huecos, punto de advertencia y un solo paso de borrar/deshacer/rehacer.
- Se conservan las claves guardadas de polígonos y zoom; los cuatro símbolos llegan
  sin asignar. F13–F16 sobreviven al guardado y carga de preferencias.
- Smoke completo de interfaz aprobado con el binario Release final. Asigna F13–F16
  desde los editores y envía eventos de teclado a Windows para activar los cuatro
  símbolos desde modo cursor. También verifica volver a capturar un atajo registrado
  sin activar su herramienta anterior y muestra nombres explícitos F1–F24.
- Once figuras en tres filas de 232 px; panel completo de 544 px con Configuración
  accesible. Se prueban selección por iconos, clic para estampar, arrastre y borrado
  completo de cada símbolo. La caja de detección se invalida al completar el clic
  para incluir los 64 px finales y evitar tinta fuera del área cacheada.
- Zoom congelado y Zoom editable admiten los cuatro símbolos y los deshacen en un
  solo paso; el resto del recorrido de texto, capturas, pizarras y zoom sigue pasando.
- Rendimiento GPU con 5.000 trazos y 240 cuadros: caché 0,500 ms/cuadro; dibujo
  activo 0,963 ms/cuadro; Mano editable 0,131 ms/cuadro; memoria 250,33 MiB.
  Población 244,530 ms, primer cuadro 54,826 ms; primer Lápiz editable 68,339 ms
  y retorno caliente 17,371 ms. Todos los presupuestos aprobados.
- Instalación local actualizada a 2.12.0 después de respaldar aplicación, preferencias
  y registro. El ejecutable instalado coincide con el build validado y los bytes de
  preferencias permanecen idénticos. Las pruebas usan copias portables aisladas.
- La activación de macropad se valida mediante teclado simulado; no se declara una
  prueba ni programación de hardware físico. Tampoco una nueva matriz física de
  OBS, presión o Windows 10/11. La última Release pública sigue siendo 2.10.3.

Fecha de validación de tamaños: 2026-10-15.

## Tamaños Extra grande y Gigante — 2.11.0

- Extra grande 200 % y Gigante 300 % amplían Paleta a 348 × 336 y 522 × 504 px,
  y Lineal a 91 × 811 y 137 × 1217 px. Las cuatro opciones anteriores conservan
  sus índices, dimensiones y el valor predeterminado Estándar.
- Pruebas de núcleo, preferencias y rendimiento CPU aprobadas en Debug y Release.
  La persistencia recorre los seis índices y comprueba tamaño contraído, un monitor
  con coordenadas negativas y una superficie menor que el control gigante.
- Smoke completo de interfaz aprobado: seis opciones, dimensiones, selección de
  color y grosor, contracción/expansión y cambio entre ambas presentaciones.
  El selector dispone de ancho suficiente para mostrar las etiquetas completas.
- Rendimiento GPU con 5.000 trazos y 240 cuadros: caché 0,784 ms/cuadro; dibujo
  activo 1,044 ms/cuadro; Mano del zoom editable 0,078 ms/cuadro; memoria 247,75 MiB.
  Población 411,186 ms, primer cuadro 98,598 ms; primer Lápiz editable 140,915 ms
  y retorno con caché caliente 39,239 ms. Todos dentro de los presupuestos.
- Transparencia: geometría y texto inline aprobados. El muestreo de píxeles de la
  paleta no estuvo disponible en esta sesión; no se declara una aprobación óptica
  completa. La tabla del smoke incluye los seis tamaños.
- Instalación del usuario respaldada antes de actualizar; las pruebas de UI usan
  copias portables aisladas y no cambian sus preferencias.
- No se declara una nueva validación física de presión, OBS o de la matriz completa
  Windows 10/11. La evidencia histórica se conserva a continuación.

## Referencia histórica de 2.10.3

Fecha: 2026-09-24
Equipo de referencia: Lenovo 80NV, Intel Core i7-6700HQ, 12 GB RAM, Intel HD 530,
GeForce GTX 960M, Windows 10 Pro 22H2 x64, dos monitores con escalado mixto.

## Historial desde teclado — 2.10.3

- Causa: solo estaban registrados `Ctrl+Alt+Z` y `Ctrl+Shift+Y`. Las superficies
  de dibujo no activan su ventana y no recibían `Ctrl+Z` / `Ctrl+Y` de la app
  que conservaba el foco. El nuevo filtro es contextual, sin cambiar preferencias.
- Compilación Release, pruebas del núcleo y preferencias aprobadas. Pruebas puras
  del ciclo pulsar/repetir/soltar, cambio de modo con tecla mantenida, prioridad
  de asignaciones explícitas y paso de combinaciones con Shift, Alt o Windows.
- `history-shortcuts-smoke-test.ps1`: 47 comprobaciones con `SendInput` real y una
  ventana desechable que conserva el foco. Escritorio, pizarras blanca/negra, línea,
  borrador, limpiar/restaurar, historial vacío, invalidación de rehacer, vista previa
  interrumpida, texto confirmado, zoom congelado y Lápiz del Zoom editable.
- Cursor, zoom vivo, Mano, texto activo y Configuración dejan pasar Ctrl+Z/Y;
  se comprueba que el receptor externo recibe ambas combinaciones y el documento
  de Elite Pen no cambia. Los tests no escriben en aplicaciones del usuario.
- Smoke completo de interfaz aprobado. Se comprueba que Ayuda coincide con la
  versión del ejecutable y se revisa visualmente la explicación en Atajos.
- Rendimiento del núcleo: agregar 5.000 trazos 11,96 ms; 250 borrados fallidos
  24,74 ms; 10.000 ciclos deshacer/rehacer 0,39 ms; limpiar/restaurar 0,48 ms;
  simplificar 100.000 muestras 39,16 ms. Todos dentro de sus presupuestos.
- Las pruebas de congelación usan captura sintética. No se declara una nueva
  validación visual de OBS ni de Windows 11.
- Portable local actualizado a 2.10.3: todos los archivos coinciden por SHA-256
  con el paquete validado, conservando intacto `data/settings.ini`. Respaldo del
  paquete anterior dentro de `artifacts/portable-backups/`, no en Aplicaciones.
  SHA-256 del ejecutable final:
  `2396C14FD172CFE8D48C7975723D0F1D65BC4C5982FC110C73A9EA5F1A265850`.

### Paquetes de distribución — 2.10.3

- Portable e instalador generados desde el mismo ejecutable Release validado.
  Se inspeccionó el ZIP: ocho archivos, sin preferencias del usuario ni datos
  locales, con versión 2.10.3 y hashes internos correctos. LICENSE, NOTICE,
  TRADEMARKS y LEEME coinciden con sus fuentes.
- Instalación silenciosa, inicio, smoke completo de interfaz y desinstalación
  aislados aprobados. No había otra edición instalada al iniciar la prueba.
- Transparencia: geometría y texto inline aprobados; el muestreo de píxeles de
  la paleta no estuvo disponible en esta sesión de Windows y no se da por validado.
- Se repitieron núcleo, preferencias y rendimiento: todos aprobados. La versión
  continúa bajo Apache License 2.0 y los ejecutables no están firmados digitalmente.
- SHA-256 de `Elite.Pen.Portable.2.10.3.zip`:
  `7627BB5F02AC1D26BA74692CF82EDCAFE99CB53F3A39FF48523F2929583A8F43`.
- SHA-256 de `Elite.Pen.Setup.2.10.3.exe`:
  `24A837682D7295E52DDACD0782140D0B9D1FAD6466039D4717F90401D3224FA9`.

## Corrección de bordes de lente — 2.10.2

- Reproducción en 2.10.1: con puntero en `(8, 8)` y lente de 360 px a 2x,
  el foco quedaba en `(90, 90)`. Las esquinas del monitor podían quedar fuera de
  la máscara circular al desplazar la fuente para contenerla en el escritorio.
- Release compilado sin errores; núcleo y preferencias aprobados. Se añadieron
  1.920 combinaciones puras de monitor, diámetro, factor y posición, además de
  recortes parciales de ventanas, ausencia de intersección y preservación de F/D.
- `scripts/lens-edge-smoke-test.ps1`: 80 casos aprobados en los dos monitores
  conectados (cuatro esquinas y cuatro bordes por cinco tamaños). Consulta
  `MagGetWindowSource` dentro del proceso propietario y los rectángulos reales
  de las ventanas para verificar posición, escala y límites aceptados por Windows.
- El punto de entrada determinista solo se acepta con `ELITE_PEN_QA_INSTANCE_ID`;
  permite probar sin competir con el ratón real ni modificar preferencias del usuario.
- Congelar/reanudar en los bordes preserva el foco. Esta comprobación utiliza la
  captura sintética de QA; no equivale a validar los píxeles de una grabación.
- Smoke completo de interfaz Release aprobado: paleta, herramientas, anotación,
  zoom F/L/D, congelación, zoom editable, captura y preferencias.
- La comprobación óptica automatizada no pudo mostrar de forma fiable su fondo
  de prueba en el escritorio capturado; no se declara aprobada. La ruta DWM para
  OBS tiene cobertura geométrica del recorte, sin una nueva grabación OBS validada.
- Rendimiento del núcleo: agregar 5.000 trazos 29,78 ms; borrados fallidos 44,54 ms;
  deshacer/rehacer 0,46 ms; limpiar/restaurar 0,70 ms; simplificar 42,01 ms. Todos
  dentro del presupuesto. No se incorporan capturas continuas ni superficies GPU.
- Portable local actualizado a 2.10.2; se verificaron todos los archivos contra el
  staging y las preferencias conservaron su SHA-256. Ejecutable verificado:
  `8E7F7D0F3DEAA588975DF4D69604BB8A66DD45F996186E9A2CB7B27FBEFE39BC`.

## Cobertura automatizada de base (2.10.1)

- Modelo vectorial: geometria, limites, hit testing, simplificacion, historial,
  borrado compuesto, limpiar, deshacer y rehacer.
- Polígonos 2.10: generación exacta de cinco y seis vértices, orientación superior,
  contorno cerrado, hit testing por arista, centro vacío, modificación explícita y
  entrada inválida segura.
- Interfaz real: inicio, una superposicion por monitor, seis colores directos, cinco
  grosores, punta lapiz/cursor, ojo, pizarras blanca/negra, configuracion, todas las
  herramientas, texto, captura, zoom completo/lente/acoplado, inversion y cierre.
- Iteracion 1.1: orden de los cinco colores rapidos, selector `+`, ancho de paleta,
  prioridad de la paleta sobre el lienzo en modo Lapiz, accesos directos de Texto,
  Figuras y Configuracion, y altura reducida del panel geometrico.
- Regresion 1.1.1: clics enviados deliberadamente a traves del overlay sobre color,
  grosor, ojo, punta, pizarra, Texto, Figuras, Configuracion y Limpiar.
- Iteracion 1.2: sexto acceso directo verde, arco compacto de colores y estado oculto
  representado mediante un ojo cerrado sin `X`.
- Iteracion 1.3: panel de figuras solo con iconos, curva cubica Bezier, texto directo
  y transparente, papelera, grosor inicial configurable, indicador inclinado sin
  fondo, selector `+` sin circulo y paleta de 280 px de alto.
- Iteracion 1.4: paleta principal de 174 x 168 px, escalado uniforme al 60 %, zonas
  de clic y tooltips transformados, union alineada entre ferula y mango, e iconos del
  mango sin fondos circulares.
- Iteracion 1.5: mango sin iconos y 10 % mas corto, clic unificado sobre su segmento,
  panel general con Configuracion y retiro total del indicador inferior.
- Iteracion 1.6: sistema visual Obsidian Atelier, contraste de selección, gradientes
  de bajo costo, estados hover, paneles coherentes y Configuración con marco y
  controles propios. La geometría y las zonas interactivas de la paleta no cambian.
- Iteración 1.7: arrastre en coordenadas de pantalla con prueba anti-oscilación,
  papelera integrada junto al pincel, zonas de clic no solapadas y selectores oscuros
  dibujados a medida en Configuración.
- Iteración 1.8: persistencia de escala integral, dimensiones 139 x 134, 174 x 168,
  218 x 210 y 261 x 252 para Compacta, Estándar, Grande y Muy grande; hit testing
  transformado, pestañas General/Atajos y guía explicada de combinaciones.
- Regresión 1.8.1: la paleta usa composición directa sin superficie de redirección
  heredada; una prueba aislada sobre fondo blanco comprueba por píxel que las cuatro
  escalas mantienen esquinas transparentes y contenido visible.
- Iteración 1.9: cursor de lápiz nativo para Lápiz/Resaltador, rasterizado 4x y
  adaptado por DPI; QA verifica que no sea la cruceta del sistema, que conserve un
  bitmap de color de al menos 32 px y que el hotspot permanezca sobre el grafito.
- Iteración 2.0: `P` congela y reanuda el zoom; QA dibuja sobre la superficie fija,
  comprueba que el lápiz se active, que la tinta sobreviva al reanudar y que Limpiar,
  Deshacer y Rehacer operen sólo sobre el documento del zoom.
- Regresiones 2.0: `Esc` sale del zoom y de ambas pizarras; la paleta entra en modo
  hibernación a 52 x 50 px desde el tamaño estándar de 174 x 168 y vuelve a sus
  dimensiones exactas al expandir.
- Regresión 2.1: el zoom vivo no muestra `ZoomInk` hasta congelar, eliminando la capa
  que podía cubrir de negro Magnifier. Se validan nuevamente seguimiento, tres vistas,
  inversión, vista general, congelación por clic y por `P`, reanudación y salida.
- Atajos 2.1: 32 acciones persistentes, siete filas visibles desplazables, lápiz de
  edición independiente del texto, asignación contextual de una tecla, desasignación,
  detección de conflictos por ámbito y restauración completa de fábrica.
- Compactación 2.1: un clic fuera del icono no expande; el área restante desplaza la
  mini paleta y el icono central conserva su acción exclusiva.
- Regresión 2.1.1: el clic se envía al hijo Magnifier real; la congelación solo se
  acepta cuando la instantánea contiene información visual y la prueba confirma el
  cambio a tinta. La vista Lente debe activar un cursor distinto de la flecha estándar.
- Regresión 2.1.2: dos ejecuciones consecutivas usan entrada física para congelar;
  el overlay normal no intercepta el gesto. Tras el primer trazo se verifican
  visibilidad y orden Z de la paleta, cambio a rojo y selección de Rectángulo.
- Lente 2.1.2: una superficie transparente `ZoomTarget` permanece visible, cambia de
  posición con el puntero, deja pasar entrada y se excluye del filtro de Magnifier.
- Regresión 2.1.3: después de completar el primer trazo se comprueba que `ZoomInk`
  permanezca sobre la raíz nativa `Zoom` y que la paleta permanezca sobre ambas.
  El mismo contrato se repite al cambiar color, elegir geometría y congelar Lente.
- Sincronización 2.1.3: el centro óptico de `ZoomTarget` se compara directamente con
  el centro de la región fuente enviada a Magnifier, incluido el ajuste en bordes.
- Regresión 2.1.4: se completa un trazo sobre pizarra blanca y se comprueba que la
  paleta siga visible, encima del overlay y receptora del input en su punto central.
- Transparencia 2.1.4: el editor de Texto exige `WS_EX_NOREDIRECTIONBITMAP` sin
  `WS_EX_LAYERED`; una prueba visual compara el color real de un punto vacío antes
  y después de abrir el caret para descartar cualquier rectángulo opaco.
- Familia Elite 2.2: los temas Oscuro y Claro comparten los tokens exactos de Elite
  Slides; una prueba real activa ambos desde Configuración y consulta el estado en
  paleta, mientras las pruebas de preferencias verifican su persistencia portable.
- QA visual 2.2: Configuración se inspecciona en grafito y marfil, con estados activos
  violetas, tipografía Segoe UI Variable, superficies frías y contraste legible.
- Atajos 2.4: 39 acciones persistentes; se validan `Q`, `A`, `Z`, `E`, `D`, los seis
  colores directos, ambos accesos al selector completo y la migración selectiva que
  conserva una combinación personalizada de una instalación 2.3.
- Gestos 2.4: pruebas puras comprueban Línea con `Shift`, Rectángulo con `Ctrl`,
  Elipse con `Tab`, Flecha con `Ctrl+Shift` y Flecha curva Bézier con `Ctrl+Alt`,
  además de prioridad y protección de Texto/Borrador/herramientas explícitas.
- Interfaz 2.4: QA real recorre colores por atajo, grosor por rueda, contracción y
  expansión por `Ctrl+Shift+D`, y repite zoom vivo, lente, congelación, tinta y
  orden Z. En escritorios restringidos usa una imagen sintética solo dentro del
  sandbox de pruebas; el binario normal continúa capturando Magnifier realmente.
- Presentaciones 2.5: QA inicia en Paleta, cambia en vivo a Lineal y vuelve sin
  reiniciar; valida 46 × 406 px Estándar, color morado, grosor 12 px y la píldora
  contraída de 46 × 49 px. El round trip portable conserva `ControlMode=1`.
- Revisión visual 2.5: capturas reales verifican Lineal oscuro, claro y contraído,
  además de Configuración con selector de presentación sin superposiciones.
- Armonización 2.5.1: capturas equivalentes verifican que Paleta use los mismos
  fondos, violeta activo, bordes y contraste de Lineal en Oscuro y Claro.
- Limpieza 2.5.2: el ojo conserva su geometría y hit zone sin el círculo exterior.
- Limpieza 2.6: el control de contraer conserva su hit zone, pero elimina el círculo
  decorativo y deja únicamente el glifo de contracción.
- Apariencia 2.6: una instalación portable aislada debe iniciar en tema Claro; el
  cambio a Oscuro y el retorno a Claro siguen siendo inmediatos y persistentes.
- Gestos 2.6: las pruebas unitarias fijan Línea con `Shift`, Rectángulo con `Ctrl`,
  Elipse con `Tab`, Flecha con `Ctrl+Shift` y Flecha curva con `Shift+Tab`.
- Captura 2.6: el zoom congelado compone directamente su instantánea y documento de
  tinta. La prueba UI exige un PNG adicional, presencia real de la línea roja y un
  bitmap de 210 × 130 en el portapapeles.
- Configuración 2.7.1: la prueba UI exige las pestañas `General`, `Atajos` y `Ayuda`,
  verifica el texto accesible de los cinco gestos, la versión 2.7.1, Apache License
  2.0, la autoría de Power Elite Studio y las acciones del sitio y código fuente.
  Capturas reales comprueban que encabezados, filas y contenido no se solapen ni
  queden recortados.
- Publicación 2.7: la revisión de archivos rastreados no encontró patrones comunes de
  secretos ni archivos mayores de 1 MiB. README, licencia, seguridad, contribución,
  plantillas y CI conforman la base de acceso anticipado; el script de Release crea
  ZIP portable, instalador y hashes desde la misma versión.
- Publicación 2.7.1: la licencia Apache 2.0 canónica se compara con la fuente oficial;
  portable e instalador deben contener `LICENSE.txt`, `NOTICE`, `TRADEMARKS.md` y
  metadatos 2.7.1 antes de publicar los hashes SHA-256.
- Zoom editable 2.8: `E` abre la barra Mano/Lápiz sin modificar `P`; QA consulta la
  máquina de estados, orden topmost, herramienta activa y retorno al zoom vivo
  original. Mano exige raíz transparente/no activable, hijo Magnifier deshabilitado
  para hit testing y `ZoomInk` oculto; Lápiz revierte esas condiciones y exige una
  instantánea válida. La tinta usa `WS_EX_NOREDIRECTIONBITMAP` y no `WS_EX_LAYERED`
  para no cubrir el zoom de negro.
- Grabación de zoom 2.8: una prueba gráfica aislada exige `WDA_NONE` en la raíz del
  zoom y en `ZoomInk`, captura el cuadro completo visible y rechaza una salida con
  menos de 3 % de muestras no negras. La validación Release obtuvo 100 %.
- Regresión OBS 2.8: se grabaron MP4 reales con OBS 32.2.1 sobre Windows 10 22H2,
  Intel HD 530 + NVIDIA GTX 960M. Magnifier fue negro tanto en DXGI como WGC;
  la ruta DWM nueva produjo texto ampliado visible con WGC. DXGI continuó negro y
  queda documentado como método no compatible para grabar Zoom en ese entorno.
- Anclaje 2.8: pruebas puras cubren round trip viewport/fuente, origen negativo,
  escalado de grosor y factor inválido seguro. QA real dibuja, panea y cambia el nivel,
  comprobando que el mismo punto proyectado se mueva con la fuente.
- Herramientas 2.8: la prueba UI combina Lápiz, Rectángulo, Texto transparente,
  Captura de 220 × 140, Deshacer, Rehacer, Limpiar y restaurar dentro del documento
  editable; también confirma un texto pendiente al volver a Mano y después repite la
  batería completa de congelación clásica.
- Rendimiento 2.8: 5.000 trazos fuente construyen una caché GPU dispersa de bloques.
  El benchmark mide por separado población, primer cuadro y 240 transformaciones de
  paneo sin volver a rasterizar el historial.
- Transición 2.8.1: pruebas puras fijan los extremos, la monotonía y el ease-out de
  la curva. QA real comprueba que `F` comienza por debajo del factor configurado,
  aterriza exactamente en él a los 180 ms y libera el estado transitorio.
- Cursor 2.8.2: la inspección nativa exige un bitmap de color de al menos 32 px y
  sitúa el hotspot de grafito en el cuadrante superior izquierdo. El cuerpo se
  prolonga hacia abajo y a la derecha para mantener libre el texto subrayado; la
  misma fábrica de cursor cubre overlays normales y tinta de Zoom.
- Lente 2.9: QA exige ancho y alto idénticos, centro incluido, esquinas excluidas por
  la región elíptica nativa y `ZoomLensFrame` visible por encima de la raíz sin
  bloquear entrada. `Shift+rueda` aumenta el diámetro, lo conserva en preferencias
  y puede devolverlo al tamaño anterior; la prueba portable valida el valor inicial
  de 520 px y el round trip de un valor de 760 px.
- Aislamiento QA 2.9: cada smoke UI usa un mutex propio y busca ventanas por PID. La
  limpieza final solo cierra la instancia de prueba, incluso si la copia portable del
  usuario permanece abierta con las mismas clases Win32.
- Figuras 2.10: QA abre el panel geométrico de 172 px, comprueba sus dos filas,
  captura el diseño real y selecciona Pentágono y Hexágono por sus zonas de clic.
  Luego dibuja ambos desde el panel completo sobre el escritorio; la misma ruta de
  documento y renderizado queda disponible en pizarra y Zoom congelado/editable.
- Atajos 2.10: el esquema conserva las 40 acciones y valores de fábrica anteriores,
  añade Pentágono y Hexágono como acciones personalizables y las entrega `Sin
  asignar`; ninguna combinación existente cambia.
- Iconos 2.10.1: Flecha debe mostrar sus dos alas simétricas en lados opuestos del
  eje; Flecha curva usa una Bézier de arco amplio y orienta el cabezal por la tangente
  final. La escala óptica mantiene cada ala por debajo de 7 px sin modificar las
  flechas dibujadas en las superficies reales.
- Orden Z 2.10.1: la barra de Zoom editable no puede adelantarse a la paleta durante
  su refresco de 16 ms; el smoke aislado e instalado verifica la secuencia Zoom,
  barra y paleta por PID y conserva diagnóstico completo ante cualquier fallo.
- Persistencia 2.0: una prueba portable aislada escribe y vuelve a leer posición con
  coordenadas negativas, escala, modo contraído, color, grosor, zoom y atajos
  personalizados; también comprueba el reemplazo atómico sin archivo `.tmp` residual.
- QA visual mediante capturas reales de Paleta, Herramientas, Colores y Configuración;
  se comprueban jerarquía, alineación, separación, legibilidad y estados activos.
- Captura: el gesto y el codificador PNG se prueban con una superficie determinista;
  la copia real del escritorio dispone de ruta GDI y respaldo DXGI Desktop Duplication.
- Empaquetado: inicio portable, integridad SHA-256 e instalacion/desinstalacion
  silenciosa en una carpeta aislada.

## Criterios de rendimiento

Las pruebas de estres agregan 5.000 trazos, ejecutan 250 borrados sobre 5.000 objetos,
limpian/restauran 5.000 elementos y simplifican un trazo de 100.000 muestras. Los
tiempos exactos se registran en cada compilacion Release; cualquier salida distinta
de cero invalida el paquete.

Resultado de referencia de 2.10.1 (2026-08-25), conservado como histórico:

| Prueba | Resultado | Presupuesto |
|---|---:|---:|
| Agregar 5.000 trazos | 21,20 ms | 250 ms |
| 250 borrados fallidos sobre 5.000 objetos | 39,63 ms | 400 ms |
| 10.000 ciclos de deshacer/rehacer el último objeto | 0,56 ms | 200 ms |
| Limpiar y restaurar 5.000 objetos | 1,44 ms | 100 ms |
| Simplificar 100.000 muestras | 57,37 ms | 500 ms |

Renderizado real con 5.000 trazos: 6,577 ms de media para cuadros en caché,
5,355 ms durante dibujo activo y 108,55 MiB de memoria de trabajo. Zoom editable
puebla el documento fuente en 127,655 ms, entra por primera vez en Lápiz en 461,073 ms,
recorre 240 cuadros de Mano a 0,449 ms de media y vuelve a Lápiz con caché caliente en
36,650 ms. Todos permanecen dentro de sus presupuestos respectivos.

## Compatibilidad y recuperacion

- GPU Direct3D 11 con WARP por software como respaldo.
- DPI por monitor V2, escritorio virtual y coordenadas negativas.
- Limite de 8.192 muestras vivas por gesto y simplificacion posterior.
- Historial acotado, instancia unica, `Esc` de emergencia y bandeja de sistema.
- Preferencias separadas para edicion portable e instalada, incluidos atajos y
  estado de hibernación.
- El zoom vivo permanece en Magnifier nativo sin OBS; al detectar OBS puede usar una
  miniatura DWM viva, también acelerada y sin bucle de capturas de CPU. La copia de
  imagen se realiza una sola vez al congelar y la tinta se compone por GPU.
- En sesiones automatizadas cuyo DC de pantalla omite las superficies
  DirectComposition, la regresión de transparencia valida dimensiones y orden de
  ventana y declara el muestreo de píxeles no disponible; en un escritorio
  interactivo conserva además las muestras alfa por píxel.

## Riesgos residuales conocidos

- Windows puede denegar la captura del escritorio en una sesion bloqueada, segura o
  no interactiva; Elite Pen informa el fallo y no genera un archivo corrupto.
- La presion depende del controlador del lapiz y de que Windows entregue WM_POINTER.
- El binario 2.10.3 no esta firmado digitalmente; los hashes del paquete permiten
  verificar integridad hasta incorporar el certificado de Power Elite Studio.
