# Elite Pen 2.23.1 — contrato de producto

Estado: versión 2.23.1 implementada como software de código abierto bajo Apache
License 2.0.

## 0. Pizarra editable

Herramientas > Pizarra editable abre una ventana Whiteboard / Blackboard propia.
El documento del escritorio y los fondos rápidos existentes permanecen separados.
Mientras la pizarra está visible, las superficies del escritorio se ocultan
temporalmente; minimizarla o cerrarla recupera esos controles sin descartar el documento.

- Lienzo navegable sin tamaño fijo de página, zoom al cursor y encuadre de contenido.
- F11: pantalla completa con solo lienzo y caja de herramientas. F11, Esc o el
  botón del panel recuperan la ventana sin cerrar el documento.
- Lápiz con muestras de presión Windows Ink, resaltador, figuras, símbolos, texto y emojis.
- Selección individual, múltiple y por área; movimiento, escalado, orden y bloqueo.
- Panel flotante con iconos vectoriales, colores y muestras de grosor; pin,
  arrastre, contracción, escala 80–300 % y desplazamiento de controles grandes.
- Imágenes, capturas estáticas, pegado y PNG de la vista actual.
- Guardado editable `.epboard` con recursos incluidos, checksum y copia anterior.
- Recuperación tras pausas y puntos periódicos durante el dibujo continuo; al
  reabrir la pizarra vuelve la sesión con su cámara. Nueva/Abrir archiva primero
  el documento anterior. La pizarra no aparece automáticamente al iniciar Elite Pen.
- Panel independiente del 80 % al 300 %, ocultable con Tab, y acción global
  Pizarra editable configurable para macropad. Se conservan los atajos anteriores.

Esta primera versión no enlaza automáticamente tinta e imagen, no abre `.wboard`
y no integra ventanas de aplicaciones en vivo. Imagen y trazos pueden moverse
juntos mediante selección múltiple. Las rutas y controles se describen en README.

## 1. Identidad e interaccion principal

La ventana de control ofrece dos presentaciones intercambiables: `Paleta`, una
paleta de pintor compacta, y `Lineal`, una barra vertical estrecha. Ambas son
siempre visibles, movibles y escaladas por monitor. El fondo exterior es
transparente y el control no roba foco a la aplicacion sobre la que se presenta.
Paleta es el valor predeterminado; la selección se conserva entre sesiones.

### Lenguaje visual

- El sistema visual compartido con Elite Slides usa fondos grafito o marfil,
  superficies frías, violeta para selección y jerarquía, y menta para estados.
- Configuración ofrece temas `Claro` y `Oscuro`; Claro es el valor inicial. El cambio
  es inmediato, abarca paleta, paneles, configuración, lupa e indicadores y se
  conserva entre sesiones.
- El volumen se comunica con gradientes breves, brillos controlados y sombras
  contenidas; no se emplean biseles, marcos blancos ni cromados clásicos.
- Las selecciones siempre disponen de forma, contorno o luminancia además del color.
- Herramientas, Colores y Configuración comparten radios, elevación, tipografía y
  comportamiento de foco/hover.
- Segoe UI Variable es la familia preferida en Windows 11; Windows 10 usa la
  sustitución nativa Segoe UI sin descargar fuentes ni perder rendimiento.

### Paleta

- Su cuerpo usa las mismas superficies grafito/marfil de Lineal. Ojo, hibernación,
  selección de color y mango comparten el violeta activo y los bordes fríos; no se
  emplean halos negros independientes alrededor de las muestras.

- Seis colores rapidos en este orden: negro, amarillo, azul, rojo, verde y morado.
- El septimo acceso es un `+` sin circulo exterior; abre una cuadricula de 42 colores
  y el selector RGB personalizado de Windows.
- El ojo central abierto muestra las anotaciones; al ocultarlas se transforma en un
  parpado cerrado con pestanas sutiles, sin alterar el historial.
- Un glifo limpio, sin círculo decorativo, bajo el ojo contrae la unidad completa. Desaparecen colores,
  grosores, ojo, pincel y papelera; queda únicamente una paleta oscura al 30 % del
  tamaño seleccionado con un icono de expansión. Solo ese icono expande la unidad;
  la superficie restante muestra el cursor de movimiento y permite reubicarla sin
  salir del modo compacto. Su estado se conserva entre sesiones.
- Los puntos de grosor seleccionan 2, 4, 7, 12 y 20 pixeles logicos; 4, el segundo
  punto de arriba hacia abajo, es el valor inicial y se configura desde Ajustes.
  Sobre una superficie activa de Elite Pen, `Ctrl+Shift+rueda` recorre 2, 4, 8, 16, 24,
  32, 48, 64, 80 y 100 píxeles y se detiene en los extremos.
- La paleta se arrastra desde cualquier zona vacia y recuerda su posicion por monitor.
- El arrastre usa coordenadas absolutas derivadas del puntero y no realimenta la
  posición ya desplazada de la ventana; debe seguir cada delta sin rebote ni lastre.
- El componente principal mide 174 x 168 pixeles fisicos a escala 100 %, una
  reduccion uniforme del 40 % respecto del lienzo visual anterior de 290 x 280.
- Configuración ofrece tamaños Compacta 80 %, Estándar 100 %, Grande 125 %, Muy
  grande 150 %, Extra grande 200 % y Gigante 300 %. El tamaño Estándar conserva
  exactamente los 174 x 168 píxeles; Extra grande mide 348 x 336 y Gigante 522 x 504.
- El escalado se aplica a la unidad completa: forma, puntos, colores, ojo, pincel,
  papelera, ayudas y zonas interactivas; conserva el centro visual y se limita al
  área útil del monitor. Si una dimensión supera el área útil, se conserva la escala
  solicitada y el origen queda accesible en el borde superior o izquierdo. El control
  puede seguir arrastrándose; no se aplica un ajuste de tamaño silencioso.
- Todos los comandos permanecen por encima del lienzo y muestran cursor de mano, por
  lo que color, grosor y herramienta se seleccionan sin abandonar el modo de dibujo.

### Lineal

- Organiza en una columna visibilidad, Cursor/Lápiz, menú completo, resaltador,
  borrador, figuras, texto, pizarra, zoom, Deshacer, Rehacer, Limpiar y Configuración.
- Conserva acceso directo a los cinco grosores y a negro, amarillo, azul, rojo,
  verde, morado y el selector `+` en el pie de la barra.
- A escala Estándar mide 46 × 406 píxeles físicos. Los otros cinco tamaños aplican
  el mismo factor uniforme usado por Paleta a dibujo, iconos y zonas de clic.
  Extra grande mide 91 × 811 y Gigante 137 × 1217 píxeles. En monitores más bajos
  que la barra, esta conserva el tamaño elegido y puede desplazarse manualmente.
- El estado activo se comunica mediante superficie violeta, contorno y cambio del
  propio glifo. El hover solo invalida la barra cuando cambia de elemento.
- Al contraerse queda una píldora Elite de 46 × 49 píxeles a escala Estándar; el
  icono central expande y el espacio restante permite moverla.
- Clic en Pizarra abre el lienzo blanco y clic derecho abre el negro. El selector de
  herramientas y los paneles se anclan al costado disponible de la misma ventana.
- Paleta y Lineal son presentaciones del mismo controlador: no duplican documento,
  historial, zoom, preferencias, hotkeys ni superficies de renderizado.

### Pincel

- Punta del pincel: alterna entre Lapiz e Interactuar (cursor normal).
- Mango violeta limpio, unido y alineado con la ferula blanca, y un 10 % adicional mas
  corto que en la version 1.9.
- Cualquier punto del mango abre un unico panel con todas las herramientas y
  Configuracion; no contiene iconos ni comandos diminutos sobre su superficie.
- Ferula blanca: clic alterna la pizarra blanca; clic derecho alterna la negra.
- Papelera: limpia el documento mediante una operacion reversible; se integra cerca
  del extremo del mango, pero mantiene una zona de clic independiente.
- No se dibujan etiquetas, nombres, muestras de color ni indicadores de grosor debajo
  del mango.

## 2. Herramientas

1. Interactuar: la superposicion deja pasar raton, lapiz y tacto.
2. Lapiz: trazo suavizado con raton o lapiz y presion cuando el hardware la informa.
   Usa un cursor nativo de lápiz inclinado en lugar de la cruz de Windows; la punta
   de grafito coincide con el punto exacto donde comienza el trazo y escala por DPI.
   La punta ocupa el cuadrante superior izquierdo y el cuerpo se extiende abajo y a
   la derecha: −45° cartesianos, sin cubrir el texto que se está subrayando.
3. Resaltador: trazo semitransparente y ancho ampliado; comparte el cursor de lápiz.
4. Borrador: elimina objetos tocados; la operacion se puede deshacer.
5. Linea: linea recta con vista previa.
6. Rectangulo: contorno perfecto; `Shift` conserva proporcion cuadrada.
7. Elipse: contorno perfecto; `Shift` conserva proporcion circular.
8. Flecha: linea recta con punta proporcional al grosor.
9. Flecha curva: curva cubica Bezier calculada entre inicio y fin, con arco uniforme,
   limites y hit testing sobre la trayectoria real, y punta tangencial.
10. Pentágono: contorno de cinco lados inscrito en el área de arrastre; `Shift`
    conserva ejes iguales. El borrador sigue sus cinco aristas, incluido el cierre.
11. Hexágono: contorno de seis lados con las mismas reglas de tamaño, vista previa,
    color, grosor, selección y borrado del Pentágono.
12. Texto: al elegir `T`, el siguiente clic fija el punto de insercion y abre un editor
    transparente directamente sobre el escritorio. Admite multilinea, pegado,
    `Ctrl+Enter` para confirmar y `Esc` para cancelar, sin dialogo independiente ni
    superficie opaca: DirectComposition muestra únicamente caracteres y caret.
13. Captura: seleccion rectangular, guardado PNG y copia al portapapeles. Sobre zoom
    congelado aplana la imagen ampliada exacta y todas las anotaciones visibles; la
    paleta se incluye o excluye según la preferencia general de captura.
14. Zoom: ampliacion en vivo centrada en el puntero, ajuste con rueda, congelación o
    reanudación con `P` y salida con `Esc`.

Con Lapiz activo, un modificador aplicado al comenzar el arrastre selecciona una
figura temporal sin cambiar la herramienta persistente: `Shift` Linea, `Ctrl`
Rectangulo, `Tab` Elipse, `Ctrl+Shift` Flecha y `Shift+Tab` Flecha curva Bezier.
Esta interpretación también funciona sobre el zoom congelado y nunca sustituye
los gestos propios de Texto, Borrador ni una figura elegida explícitamente.

El panel abierto desde el mango reune todas las herramientas en un solo lugar y
añade una fila independiente para Configuracion. El acceso `Figuras` presenta Línea,
Flecha, Flecha curva en sus dos sentidos, Triángulo, Cuadrado, Rectángulo, Elipse,
Pentágono, Hexágono, Heptágono, Octágono, Tacha (X), Chulito, Advertencia y Prohibido
en cuatro filas de cuatro iconos. El panel completo
crece automáticamente con su número de herramientas y mantiene Configuración al final.
Pentágono, Hexágono y los cuatro símbolos aparecen en Configuración > Atajos como
acciones globales personalizables, pero se entregan `Sin asignar`. Los atajos previos
se conservan por sus claves de preferencias, incluidos los diez contextuales de zoom.

Figuras usa una ventana independiente para poder convivir con Herramientas. Su
cabecera permite elegir 80, 100, 125, 150, 200 o 300 %, fijar el panel y cerrarlo.
La escala transforma conjuntamente texto, iconos y zonas de clic. La base de 100 %
es 366 × 232 px; a 300 % ocupa 1098 × 696 px. La paleta mantiene su propia escala.
Se puede arrastrar por el título entre monitores, incluidas coordenadas negativas.
Al redimensionar, restaurar o cambiar de pantallas, su origen se ajusta al área útil
del monitor más cercano sin aplicar límites invertidos si el panel es mayor.

`Fijar` conserva la ventana al seleccionar figuras, colores, otras herramientas,
configuración y zoom. El estado se guarda por separado como GeometrySize,
GeometryPinned, GeometryVisible, HasGeometryPosition y GeometryX/Y. Solo se restaura
automáticamente cuando quedó fijado y visible; un cierre explícito se conserva.
Las instalaciones anteriores arrancan con escala 100 %, sin fijación ni autoapertura.
El menú de Herramientas ofrece un botón Figuras y se conserva Ctrl+Shift+G.
El zoom mantiene el panel por encima de sus superficies, excluye esa ventana del
Magnifier y no interpreta sus clics como una orden de congelar la imagen.

Los símbolos son geometría vectorial nativa, sin dependencia de glifos emoji. Usan
color y grosor actuales. Un clic coloca una figura de 64 px visuales; arrastrar define
su caja y Shift conserva sus ejes iguales. En Zoom editable, esos 64 px se convierten
a coordenadas de origen según la escala actual. Cada símbolo constituye una sola
operación de documento, incluidos los dos trazos de la X y el punto de la advertencia.
El borrador reconoce las líneas, el círculo y el punto sin seleccionar sus espacios
vacíos. El mismo generador geométrico alimenta renderizado, iconos y hit testing.
Las cuatro acciones globales admiten F1–F24 o combinaciones modificadas; un macropad
puede emitir exactamente esas mismas teclas. No se programa ni presupone el hardware.
Los glifos de Flecha y Flecha curva usan cabezales simétricos de dos alas. La punta
recta sigue el eje de su segmento; la curva sigue la tangente final de una Bézier de
arco amplio. Su escala óptica es independiente del tamaño mínimo accesible usado al
dibujar sobre el lienzo, evitando recortes o puntas desproporcionadas en el panel.

### Emojis de colores y favoritos — 2.14.0

Herramientas > Emojis abre un panel separado con 72 emojis en tres categorías y
ocho favoritos numerados. Clic derecho en un emoji ofrece Guardar en favorito 1–8;
en un favorito también permite vaciarlo. Los espacios son estables: reemplazar su
emoji conserva el atajo asociado. Los predeterminados son Bien, Correcto, Error,
Advertencia, Prohibido, Idea, Objetivo y Corazón.

Configuración > Atajos incluye Emojis y Emoji favorito 1–8. Son nueve acciones
globales sin asignación inicial, compatibles con las mismas F1–F24 y combinaciones
de modificadores de las demás herramientas. Activar un favorito selecciona su emoji;
después se coloca con clic o arrastre. Un espacio vacío no cambia la herramienta.

El panel tiene seis escalas independientes 80/100/125/150/200/300 %. La base es
366 × 336 px y 300 % ocupa 1098 × 1008 px. Fijar mantiene el panel accesible al
seleccionar emojis, herramientas, configuración y zoom. Se arrastra por EMOJIS y
guarda posición, escala, selección, favoritos, fijación y visibilidad. Solo reaparece
al iniciar si quedó fijado y visible. X lo oculta incluso fijado. Desfijarlo devuelve
el cierre tras seleccionar. Restablecer posición se ofrece en el menú de tamaño.

Cada anotación Emoji guarda la secuencia Unicode completa y dos esquinas. El clic
crea un cuadrado de 64 px visuales; el arrastre conserva la proporción. Segoe UI Emoji
y Direct2D con ENABLE_COLOR_FONT conservan los colores originales; no se redistribuyen
fuentes ni imágenes de terceros. El diseño exacto depende de la fuente de Windows.
Es independiente de color y grosor del lápiz. El borrador selecciona la caja del emoji
y deshacer/rehacer conserva toda su secuencia. Las tres rutas de documento (escritorio,
zoom congelado y Zoom editable) comparten el renderizador y el historial por objetos.

## 3. Documento e historial

- Cada monitor comparte un solo documento en coordenadas del escritorio virtual.
- Deshacer y rehacer conservan inserciones, borrados y limpiezas.
- Limpiar nunca destruye el historial inmediatamente.
- El cambio de visibilidad, color, grosor o herramienta no altera dibujos existentes.
- El historial se limita por cantidad y descarta primero lo más antiguo en tiempo
  constante. Los trazos se mueven entre documento e historial, sin duplicar sus
  vectores de puntos.
- Al cerrar, las preferencias se guardan de forma atomica. Las anotaciones no se
  persisten por defecto para evitar recuperar informacion sensible inesperadamente.

### Contrato de rendimiento

- La tinta terminada se rasteriza en una superficie Direct2D retenida por monitor;
  el repintado normal compone un bitmap, no vuelve a recorrer todos los trazos.
- Añadir un trazo actualiza únicamente ese objeto. Borrar, limpiar, deshacer o
  rehacer reconstruyen la superficie solo cuando la operación elimina o reordena
  píxeles existentes.
- La entrada nunca espera deliberadamente al compositor. Un cuadro ocupado se
  reintenta mediante el ciclo de mensajes conservando la interfaz receptiva.
- El benchmark de lanzamiento exige, con 5.000 trazos en el equipo de referencia,
  menos de 8 ms de media por cuadro en caché, menos de 12 ms mientras se dibuja y
  menos de 350 MiB de memoria de trabajo.
- El zoom clásico evita reconfiguración si puntero, vista, aumento y modo general
  no cambian. Enfoque conserva geometría y transformación, pero actualiza los
  píxeles del control nativo incluso con origen fijo.
- Zoom editable conserva una caché dispersa en coordenadas de la fuente; navegar no
  vuelve a recorrer ni rasterizar el historial vectorial. El benchmark de 5.000
  objetos exige menos de 8 ms de costo medio por cuadro de paneo para la capa añadida.

## 4. Pizarra y zoom

- Las pizarras blanca y negra cubren el escritorio virtual, conservan las anotaciones
  y se activan sin recrear el documento. Al entrar en pizarra negra con color negro,
  Elite Pen cambia a amarillo para conservar contraste. Tras cada trazo o borrado,
  la paleta se recompone sobre el lienzo y continúa visible y seleccionable.
- Zoom usa la capacidad nativa de Windows en proceso x64. Al detectar OBS y una
  ventana enfocada compatible, usa una composición DWM viva con el mismo origen y
  factor para que Windows Graphics Capture grabe la ampliación. Magnifier permanece
  como respaldo general; la tinta y el resto de superficies usan `WDA_NONE`.
- En OBS sobre Windows 10 se requiere `Captura de pantalla > Windows 10 (1903 y
  posteriores)`. DXGI Desktop Duplication puede reemplazar por negro tanto el
  control Magnifier como la composición DWM en portátiles con gráficos híbridos.
- El zoom vivo presenta directamente la salida de Magnifier, sin interponer la capa
  de tinta transparente antes de congelar. Esto evita superficies negras o sin
  inicializar al entrar con `Ctrl+Shift+Z`.
- Al entrar con la vista `F`, el factor presentado progresa de 1x al aumento
  configurado durante 180 ms mediante una curva ease-out y permanece anclado al
  punto de invocación. El factor guardado no se altera; `P`, `E`, rueda o un cambio
  de vista completan la transición antes de ejecutar su acción.
- La congelación copia la salida ampliada ya compuesta en pantalla. Una imagen
  completamente vacía se rechaza y el zoom continúa vivo en vez de mostrar una
  pizarra negra falsa.
- `P` o clic congela la salida ampliada en una superficie GPU independiente y activa Lapiz.
  Sobre ella funcionan Lapiz, Resaltador, Borrador, Texto, Linea, Rectangulo, Elipse,
  Pentagono, Hexagono, Flecha y Flecha curva. `P` reanuda el zoom vivo sin perder esas
  anotaciones.
- El zoom mantiene documento e historial propios durante su sesión. Papelera,
  Deshacer y Rehacer actúan exclusivamente sobre ese documento mientras el zoom
  está abierto; salir del zoom descarta la sesión sin tocar el documento normal.
- Factores admitidos: 1.25x a 8x; valor inicial 2x. Las vistas son pantalla completa,
  lente y acoplada; admiten inversion de color y vista general 1x.
- La vista Lente presenta el contenido en un círculo real, no en un cuadro: una región
  elíptica nativa recorta tanto Magnifier/DWM como la tinta congelada. Un aro óptico
  transparente añade sombra difuminada, borde frío y brillo violeta/menta mediante
  DirectComposition, permanece capturable y no recibe entrada.
- Al recorrer bordes y esquinas, la lente conserva el punto señalado en su centro.
  Solo se recorta el área exterior al monitor, representada mediante un margen
  neutro; el contenido disponible conserva su posición y escala. Magnifier y la
  ruta DWM de grabación comparten este comportamiento.
- `Shift+rueda` o `[` / `]` recorre diámetros de 360, 440, 520, 640 y 760 px sin
  cambiar el factor de ampliación. Configuración > General ofrece los mismos cinco
  tamaños; el valor inicial es 520 px y se conserva en `ZoomLensDiameter`.
- Un cursor propio con aro de lupa y retícula central muestra con precisión qué punto
  del escritorio alimenta el centro de la ampliación. La guía transparente sigue al
  puntero y se excluye del contenido magnificado para evitar recursión.
- Mientras el zoom está vivo, un capturador de clic temporal y limitado a esa sesión
  congela al completar el clic izquierdo en cualquier monitor. Los clics dentro de la
  paleta se excluyen para permitir preparar color o herramienta sin congelar.
- En estado congelado, el orden Z contractual es Paleta/paneles sobre ZoomInk y
  ZoomInk sobre la salida nativa. Dibujar o activar la tinta no puede invertirlo.
- Con varios monitores, el zoom se limita al monitor que contiene el puntero y migra
  al cruzar de monitor.
- `Esc` sale del zoom y también abandona las pizarras blanca o negra, conservando las
  anotaciones vectoriales.

### Zoom de enfoque — 2.15.0

- Modo de presentación independiente, desde Herramientas o Ctrl+Shift+M. La
  primera entrada elige monitor por cursor y solicita un rectángulo; clic sin
  arrastre crea un encuadre rápido 2×. Reabrir usa el último encuadre.
- El rectángulo se ajusta a la proporción del monitor sin deformación, con aumento
  1–8×. Su fuente permanece fija al mover el cursor y su contenido continúa vivo.
  Origen y aumento interpolan juntos con smoothstep. Velocidades: 120, 220, 280
  (inicial), 420 y 600 ms. Entrada, cambio de zona, contexto y salida se animan.
- Ocho zonas guardadas con encuadre y hasta ocho máscaras opacas cada una. Guardar
  o reemplazar es explícito; recuperar una zona no modifica otras. Se conservan
  tras reiniciar. Un monitor desconectado recupera el área en el disponible cercano.
- Barra inferior permanente con Elegir zona, Ocultar área, Máscaras, Aislar, Vista
  completa, Velocidad y Cerrar. Los espacios vacíos guardan el encuadre; clic derecho
  permite reemplazar o vaciar. Sus dimensiones responden al DPI y al ancho disponible.
- Aislar oscurece el exterior de la selección. Ocultar área convierte un arrastre
  en máscara de coordenadas fuente; Máscaras alterna visibilidad sin eliminarlas.
  Clic derecho sobre una máscara la elimina; el menú Velocidad permite borrarlas
  todas. Cambiar de zona mantiene las máscaras de origen y destino en la transición.
- Ctrl+Alt+M elige otra zona desde contexto, Ctrl+Alt+Shift+M oculta, Ctrl+Alt+F1–F8
  recupera y Ctrl+Alt+Shift+F1–F8 guarda. Ctrl+Shift+PageDown/PageUp recorre las zonas
  guardadas. Las 24 acciones admiten reasignación para macropad; Máscaras, Aislar y
  Vista completa no tienen combinación inicial. No se sobrescriben atajos anteriores.
- Esc cancela selección recuperando el encuadre anterior; fuera de selección sale
  con transición. Ctrl+Shift+M también cierra. Los clics permanecen en presentación;
  se usa Zoom editable para operar la aplicación ampliada. Las máscaras son una
  ocultación visual reversible y desaparecen al devolver el escritorio.
- Reutiliza Magnifier y la ruta DWM al detectar OBS. No modifica factor, inversión
  ni vista del zoom clásico. El HUD queda debajo de la paleta y paneles fijados.

### Zoom editable

- `E` activa un flujo adicional y reversible; no sustituye `P` ni cambia `F`, `L`,
  `D`, `I`, `0`, rueda, `+`/`-` o la salida existente.
- Una barra flotante excluida de la fuente ampliada presenta `MANO`, `LÁPIZ`, nivel,
  acercar, alejar y cerrar. La paleta queda por encima de barra, tinta y Magnifier.
- `MANO` mantiene el seguimiento del puntero y entrega ratón, rueda y teclado a la
  aplicación real. Así se puede pulsar una barra de direcciones, escribir o desplazar
  contenido sin salir del zoom; las teclas simples tampoco se reservan para Elite Pen.
- `LÁPIZ` fija temporalmente el centro, conserva el cuadro ampliado exacto de ese
  instante y recibe entrada de anotación. `MANO` o `Espacio` descartan esa instantánea,
  ocultan la superficie de tinta y devuelven el foco a la aplicación subyacente. El
  nivel se controla desde `+`/`−` de la barra y `Ctrl+Shift+Z` sale desde Mano.
- El documento editable usa coordenadas de píxeles de la fuente, no del viewport.
  Cada punto y grosor se convierte mediante origen y factor del zoom; al panear o
  ampliar se aplica la transformación inversa, manteniendo la tinta unida al objeto
  observado en escritorios con coordenadas positivas o negativas.
- Lápiz, Resaltador, Borrador, Texto, Línea, Rectángulo, Elipse, Flecha, Flecha curva,
  Captura, Limpiar, Deshacer y Rehacer operan en ese documento independiente. La
  captura aplana la vista ampliada y las anotaciones visibles en PNG y portapapeles.
- Las anotaciones permanecen en el documento al volver a Mano y reaparecen al entrar
  otra vez en Lápiz. La tinta terminada se rasteriza en bloques GPU dispersos de 512 × 512 píxeles de
  fuente. Añadir actualiza solo los bloques tocados; paneo y ampliación transforman
  únicamente los bloques visibles. Limpiar vacía la caché y operaciones que retiren
  o reordenen objetos la reconstruyen una sola vez. El atlas se limita a 160 bloques
  (aproximadamente 160 MiB BGRA8); si una sesión extrema lo supera, se degrada de
  forma segura a renderizado vectorial visible sin seguir reservando memoria.

## 5. Rendimiento y compatibilidad

- Objetivo de entrada a presentacion: menos de 16.7 ms en el equipo de referencia.
- El dibujo continuo invalida solo mientras existe gesto o animacion.
- Geometria vectorial, sin capturas permanentes de pantalla para las anotaciones.
- Limite adaptable de puntos por trazo y simplificacion sin saltos visibles.
- Direct3D 11 con `D3D11_CREATE_DEVICE_BGRA_SUPPORT`; si falla la GPU se intenta WARP.
- DPI por monitor V2 y coordenadas negativas del escritorio virtual.
- Ninguna funcion esencial requiere instalador, servicio, driver o elevacion.

## 6. Accesibilidad y seguridad operativa

- Tooltips y nombres accesibles para todos los controles, no solo informacion por
  color.
- Contraste visible para seleccion, foco y modo oculto.
- Confirmacion configurable para limpiar; el valor inicial permite deshacer sin modal.
- Tinta temporal configurable en 3, 8 o 15 segundos sin contaminar el historial.
- Resaltado de cursor configurable para presentaciones.
- Atajo de emergencia `Esc` devuelve interaccion al escritorio.
- Icono de bandeja con acciones equivalentes y salida explicita.
- Configuración separa `General`, `Atajos` y `Ayuda`; la segunda pestaña permite capturar una
  combinación nueva para cada acción global o contextual mediante un lápiz explícito,
  detecta duplicados dentro de su ámbito o reservas de Windows, admite dejar acciones
  sin asignar con `Supr`/`Retroceso`, restablece los valores de fábrica y explica
  `P`/clic, rueda, `+`/`-`, `F`/`L`/`D`, `I`, `0`, `Espacio`/`M`, `Esc`, `F4` y clic derecho.
- El esquema global 2.4 usa `Ctrl+Shift+Q` para Cursor/Lapiz,
  `Ctrl+Shift+A` para visibilidad, `Ctrl+Shift+Z` para Zoom, `Ctrl+Shift+E` para
  Limpiar y `Ctrl+Shift+D` para contraer/expandir. Deshacer migra a `Ctrl+Alt+Z`.
  Los colores rápidos usan `Ctrl+Shift+1..6`; `Ctrl+Shift+7` y `Ctrl+Shift++`
  abren Colores. La migración reemplaza solo valores de fábrica antiguos y conserva
  cualquier combinación personalizada.
- `Atajos` documenta también los cinco gestos temporales del Lápiz en el propio
  producto: `Shift` Línea, `Ctrl` Rectángulo, `Tab` Elipse, `Ctrl+Shift` Flecha y
  `Shift+Tab` Flecha curva Bézier.
- `Ctrl+Z` y `Ctrl+Y` deshacen y rehacen al anotar sobre escritorio, pizarras y
  zoom congelado, incluido Lápiz del Zoom editable, sin exigir foco en la paleta.
  En Cursor, zoom vivo, Mano, texto activo y Configuración, las combinaciones
  contextuales no interceptan la entrada. Las asignaciones explícitas del usuario
  prevalecen; los atajos globales existentes se conservan. Una pulsación ejecuta
  una acción y la repetición de tecla no vacía el historial.
- `Ayuda` identifica Elite Pen y su versión, resume su propósito y compatibilidad,
  acredita a Power Elite Studio y abre tanto https://powerelite.studio/ como el
  repositorio público en el navegador predeterminado. También comunica el estado de
  acceso anticipado, la licencia Apache 2.0 y que no existe cuenta ni telemetría.
- Los atajos, la escala y el estado contraído se guardan atómicamente en LocalAppData
  para la instalación o en `data/settings.ini` junto al ejecutable portable.

## 7. Criterios de aceptacion 1.0

- Todas las herramientas crean el resultado esperado en DPI 100 %, 150 % y 200 %.
- La entrada no queda capturada al cambiar a Interactuar o pulsar `Esc`.
- Ocultar/mostrar, pizarra y zoom no pierden el historial.
- Congelar/reanudar no altera la imagen fija ni el documento del escritorio; limpiar
  y deshacer seleccionan el documento correcto según el contexto.
- Limpiar, deshacer y rehacer funcionan con documento vacio y con miles de objetos.
- Reinicio de Explorer, desconexion de monitor y cambio de resolucion no cierran la
  aplicacion ni dejan una ventana inaccesible.
- No hay bloqueos de interfaz durante trazos largos ni crecimiento de memoria sin
  limite.
- El paquete portable inicia en Windows 10 22H2 y Windows 11 sin runtimes externos.

## Board 2.18 — claridad y personalización

- Título Elite Pen · Board, cabecera compacta y sin marca duplicada; F11 mantiene el lienzo inmersivo.
- A texto: conversión local opcional tras una pausa al escribir con Lápiz. Empieza apagada.
  Palitoon incluida como primera fuente, recomendadas y selector de cualquier fuente instalada.
  Texto editable y Deshacer para recuperar los trazos en la sesión actual.
- Color fondo: color arbitrario y preajustes. Fondo conserva el clic blanco/negro.
- Configuración de los ocho atajos Board con detección de conflictos y acceso directo desde Opciones.
- Guardado formato 2 con lectura de documentos anteriores y recuperación de ajustes y textos.

## Board 2.18.1 — borrado visible y cursor por herramienta

Borrar todo permanece en la cabecera del panel, con confirmación y deshacer único.
Mantiene el atajo Limpiar personalizable y no afecta al documento del escritorio.
Lápiz/Resaltar usan el cursor propio sobre el lienzo; Mano y Selección recuperan
los cursores estándar de Windows. Los controles, el texto y los bordes de ventana
conservan sus cursores apropiados. El cursor se adapta a cambios de DPI.

## Colores y configuración transportable — 2.19

Hasta 16 colores propios compartidos con el escritorio, entrada HEX/RGB,
selección, vista previa, eliminación individual y persistencia instalada/portable.
La fila de favoritos se integra al panel de Board (80–300 %). Configuración
incluye exportación e importación JSON versionada de preferencias, fuente,
atajos, emojis y enfoque. Importar exige archivo válido, respaldo previo y
registro correcto de atajos; los documentos siguen independientes en .epboard.

## Cuentagotas y apariencia rápida — 2.19.1

El editor de colores ofrece muestra de pantalla completa multimonitor, incluidos
orígenes negativos, con lupa y valor HEX. Clic/Enter elige; flechas ajustan de a un
píxel; Esc, clic derecho, cambio de pantalla o pérdida de activación cancelan.
Cancelar conserva campos, validación y favoritos. Elegir sincroniza HEX/RGB;
Guardar color persiste explícitamente. Captura local en memoria con recursos acotados.

La cabecera de Board incluye luna/sol para alternar AppTheme y guardarlo en las
preferencias existentes. Actualiza paneles y marco nativo, sin cambiar fondo,
objetos, historial ni cámara. Accesible al 300 %, contraído y en pantalla completa.

## Figuras y curvas — 2.20.0

- Triángulo ocupa todo el recuadro de arrastre, con la base abajo. Heptágono y Octágono
  siguen las reglas de Pentágono y Hexágono; Octágono apoya un lado plano, como una
  señal de pare. Cuadrado fuerza siempre ejes iguales.
- Flecha curva es cóncava hacia arriba y su variante, cóncava hacia abajo, al trazar de
  izquierda a derecha. El gesto Shift+Tab del Lápiz conserva la curva original.
- Mismas figuras en el panel del escritorio (Paleta y Lineal), pizarras rápidas, zoom y
  menú Figuras de Board, con vista previa, color, grosor, borrado, historial y guardado.
- Sus cinco atajos globales llegan sin asignar y no desplazan los existentes.

## Perillas y luces del macropad — 2.21.1 a 2.21.4

- `Ctrl+Shift+rueda` cambia el grosor y `Ctrl+Alt+rueda` el color en escritorio, Zoom y
  Board. El color recorre los ocho de Board y los guardados; no da la vuelta al llegar al final.
- La iluminación del HCY-K016 puede seguir la tinta. Es optativa, solo escribe luces y
  restaura las anteriores al cerrar.

## Perfil Koolertron y atajos persistentes — 2.22.0

- El perfil del HCY-K016 es opcional, se activa de forma explícita y se guarda aparte de los
  atajos generales. Se activa sin preguntar únicamente si la instalación ya usaba ese mapa.
- Mientras está activo decide sobre sus 15 acciones; cada acción tiene un único atajo.
  Restablecer, importar un archivo sin sección Koolertron o perder `settings.ini` no lo cambia.
- Una entrada ausente toma el mapa aprobado; una tecla desactivada por el usuario sigue así.
- Restaurar actúa solo sobre el mapa y confirma si va a sustituir una personalización.
- K14 pertenece a un acceso directo de Windows y K16 solo actúa en la pizarra editable.
- Un atajo rechazado por Windows se identifica, se conserva y no afecta a los demás.
- Abrir una segunda copia nunca modifica la configuración.

## Fila de figuras en Board — 2.21.0

La caja de herramientas muestra Triángulo, Hexágono, Heptágono, Octágono, Curva arriba
y Curva abajo justo debajo de la fila de Rectángulo, sin reordenar las demás. Marca la
figura activa; Figuras se marca solo con las que no tienen botón propio.
