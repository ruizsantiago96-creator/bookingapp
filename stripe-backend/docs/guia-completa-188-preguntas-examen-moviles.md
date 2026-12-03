# Guía Completa de las 188 Preguntas y Respuestas del Examen de Desarrollo Móvil

Este documento constituye la transcripción y estructuración integral de las 188 preguntas y respuestas recuperadas de la sesión de evaluación de desarrollo móvil (origen: grabación de Wayground del 22 de octubre de 2026). La numeración respeta el orden secuencial del cuestionario original (1–188) y normaliza los enunciados para facilitar el estudio, la memorización activa y la preparación conceptual técnica.

---

## Metodología y Recomendaciones de Estudio

El material combina conceptos teóricos de arquitectura de software, fundamentos del lenguaje Dart, desarrollo de interfaces con Flutter, animaciones interactivas en Rive y Lottie, sistemas de control de versiones con Git, diseño UI/UX y normativas de publicación en tiendas comerciales. Para una preparación efectiva:
* **Recitación activa:** Cubrir la respuesta y formular la solución en voz alta antes de verificarla.
* **Asociación por palabras clave:** Relacionar términos técnicos específicos (por ejemplo, `SMIBool`, `BuildContext`, `Box Model`, `initState`, `pubspec.yaml`) con su función operativa en el código y en el diseño.
* **Defensa conceptual:** Comprender la justificación técnica detrás de cada respuesta, distinguiendo entre comportamiento en tiempo de compilación y tiempo de ejecución.

---

## Bloque 1: Preguntas 1 a 40

**1. ¿Cada cuánto tiempo se debe pagar la membresía de desarrollador de Apple?**  
*Respuesta:* Anualmente (cada año).

**2. Si hablamos de cualquier dato o información que pueda cambiar en la aplicación durante su ejecución y afectar lo que se muestra en pantalla, ¿nos referimos a la gestión de qué?**  
*Respuesta:* Estado (State).

**3. ¿Cómo se llama la clase (tipo de dato) del objeto que representa la ubicación o referencia exacta de un componente dentro del árbol jerárquico de la aplicación?**  
*Respuesta:* BuildContext.

**4. ¿Qué clase de Flutter permite consultar información y dimensiones actuales de la pantalla del dispositivo (celular, tablet, orientación, etc.)?**  
*Respuesta:* MediaQuery.

**5. Además de Bitbucket y GitHub, ¿cuál es la plataforma en la nube para alojar repositorios cuyo logo es un zorro naranja geométrico y su nombre termina en “Lab”?**  
*Respuesta:* GitLab.

**6. ¿Qué clase de componente se usa cuando la interfaz es dinámica, puede cambiar sus datos internos por interacciones del usuario y necesita redibujar en pantalla?**  
*Respuesta:* Widget con estado (StatefulWidget).

**7. ¿Qué componente de Material Design se utiliza dentro de Scaffold para colocar una barra de título o encabezado superior en la pantalla?**  
*Respuesta:* Barra de aplicaciones (AppBar).

**8. ¿En qué año fue lanzada oficialmente la versión 1.0 (estable) del framework Flutter?**  
*Respuesta:* 2018.

**9. ¿Qué constructor con nombre del componente Image sirve para cargar y mostrar imágenes empaquetadas desde archivos locales del proyecto?**  
*Respuesta:* Image.asset().

**10. ¿Cuál es el famoso error visual de Flutter representado por una cinta amarilla y negra cuando un componente ocupa más espacio en píxeles del disponible?**  
*Respuesta:* Desbordamiento (RenderFlex overflow).

**11. En las animaciones interactivas de Rive, ¿cómo se traducen al español las siglas SMI?**  
*Respuesta:* Entrada de máquina de estados (State Machine Input).

**12. ¿Qué propiedad de un TextField recibe una función y detecta cada cambio de texto en tiempo real conforme el usuario teclea carácter por carácter?**  
*Respuesta:* onChanged.

**13. ¿Qué tipo de dato en Rive (empieza con SMI...) se utiliza para variables de entrada que reciben valores numéricos (double)?**  
*Respuesta:* SMINumber (en algunas opciones aparece SMINumeric, pero la clase técnica es SMINumber).

**14. Entre 0, "" (cadena vacía) y null, ¿cuál de los tres representa la ausencia total de valor o referencia en memoria?**  
*Respuesta:* null.

**15. En las animaciones interactivas de Rive, ¿qué significan en inglés las siglas SMI (como en SMIBool, SMITrigger y SMINumber)?**  
*Respuesta:* State Machine Input.

**16. ¿Qué valor de MainAxisAlignment distribuye a los hijos uniformemente dejando el máximo espacio entre ellos y pegando el primero y el último exactamente a los bordes?**  
*Respuesta:* MainAxisAlignment.spaceBetween.

**17. ¿Cómo se llama el framework declarativo multiplataforma exclusivo para crear interfaces en todo el ecosistema de Apple (iOS, macOS, watchOS)?**  
*Respuesta:* SwiftUI.

**18. ¿Cómo se llama la estructura condicional u operador que sirve para escribir una evaluación if-else completa en una sola línea de código (condición ? valorSiTrue : valorSiFalse)?**  
*Respuesta:* Operador ternario.

**19. ¿Qué propiedad de InputDecoration muestra un texto gris de pista o sugerencia dentro del TextField cuando el campo aún está vacío?**  
*Respuesta:* hintText.

**20. ¿En qué año se presentó por primera vez el proyecto experimental que dio origen al framework Flutter?**  
*Respuesta:* 2015.

**21. Si tienes un contenedor Column y aplicas alineación sobre su eje cruzado o perpendicular (crossAxisAlignment), ¿en qué dirección se alinearán sus elementos?**  
*Respuesta:* Horizontalmente (a lo ancho de la columna).

**22. ¿Cómo se llama en inglés la característica de seguridad del lenguaje que previene errores en tiempo de ejecución al prohibir que una variable almacene valores nulos por defecto?**  
*Respuesta:* Null safety.

**23. ¿Cómo se llama la plataforma en la nube más popular (logo del gato-pulpo Octocat) donde se alojan repositorios de control de versiones?**  
*Respuesta:* GitHub.

**24. ¿Qué lenguaje de programación orientado a objetos utiliza Flutter para construir aplicaciones?**  
*Respuesta:* Dart.

**25. El término informático “bug” se popularizó cuando encontraron un insecto real atorado en un relevador de la computadora Harvard Mark II en 1947. ¿Qué era el insecto?**  
*Respuesta:* Una polilla.

**26. ¿Cómo se llama en inglés cualquier recurso local estático (imagen, fuente tipográfica o archivo de animación .riv) que se empaqueta y declara en pubspec.yaml para usarse dentro de la aplicación?**  
*Respuesta:* Asset.

**27. ¿Cuál es el nombre exacto de la variable booleana (SMIBool) de la práctica de Login con el oso de Rive que hace que suba las manos para taparse los ojos al escribir la contraseña?**  
*Respuesta:* isHandsUp.

**28. ¿Qué componente utilizamos para envolver el contenido en la pantalla de Login para permitir hacer desplazamiento (scroll) cuando sube el teclado virtual y evitar las cintas amarillas y negras?**  
*Respuesta:* SingleChildScrollView.

**29. ¿Qué propiedad de InputDecoration coloca un componente o ícono interactivo al final (a la derecha) dentro del TextField?**  
*Respuesta:* suffixIcon.

**30. ¿Qué alternativa a Rive permite usar animaciones vectoriales ligeras basadas en JSON exportadas de After Effects, pensadas como reproducciones lineales?**  
*Respuesta:* Lottie.

**31. ¿Qué significan en español las siglas GUI?**  
*Respuesta:* Interfaz gráfica de usuario.

**32. ¿Qué significan las siglas UI en inglés?**  
*Respuesta:* User Interface.

**33. ¿Qué herramienta de diagnóstico por consola verifica el entorno de desarrollo y dependencias necesarias (SDK, Android Studio, Xcode, VS Code)?**  
*Respuesta:* flutter doctor.

**34. En la analogía del ajedrez vista en clase para explicar la arquitectura de Rive, ¿a qué objeto físico equivale el Artboard?**  
*Respuesta:* Al tablero de ajedrez.

**35. Si tienes un contenedor Row y aplicas alineación sobre su eje cruzado o perpendicular (crossAxisAlignment), ¿en qué dirección se alinearán sus elementos?**  
*Respuesta:* Verticalmente (a lo alto de la fila).

**36. ¿Qué componente de diseño estructural en Flutter acomoda a sus elementos hijos en una línea horizontal (eje X)?**  
*Respuesta:* Row.

**37. ¿Cómo se llama la famosa web de portafolios de diseño UI/UX cuyo icono es un balón de básquetbol rosa y su nombre se escribe con tres letras “b” seguidas?**  
*Respuesta:* Dribbble.

**38. Al escribir una condición abreviada de una sola línea con el operador ternario, ¿qué símbolo ortográfico se utiliza para separar el resultado verdadero del resultado falso?**  
*Respuesta:* : (dos puntos).

**39. ¿Qué pilar de la programación orientada a objetos permite crear una nueva clase a partir de una existente para reutilizar y extender su código?**  
*Respuesta:* Herencia.

**40. ¿Qué propiedad de un String usamos en la práctica de Login para obtener el número total de caracteres escritos por el usuario en el campo de correo?**  
*Respuesta:* length.

---

## Bloque 2: Preguntas 41 a 80

**41. ¿Cuánto cuesta en dólares la membresía estándar de desarrollador de Apple (App Store Connect)?**  
*Respuesta:* 99 USD al año (según el examen).

**42. En diseño de interfaces (web y móvil), ¿cómo se llama en inglés el concepto que estructura todo elemento visual en cuatro capas rectangulares concéntricas (contenido, espacio interno, borde y espacio externo)?**  
*Respuesta:* Box Model (modelo de caja).

**43. ¿Cuál es el framework multiplataforma creado por Meta (Facebook) que es el principal competidor directo en este curso?**  
*Respuesta:* React Native.

**44. ¿Qué significan en español las siglas de la expresión inglesa AKA?**  
*Respuesta:* También conocido como (Also Known As).

**45. ¿Cómo se denomina el enfoque de desarrollo creado específicamente para un solo sistema operativo utilizando sus lenguajes y herramientas oficiales?**  
*Respuesta:* Desarrollo nativo.

**46. ¿Qué significan las siglas UX en inglés?**  
*Respuesta:* User Experience.

**47. ¿Qué comando sirve para descargar y fusionar en nuestro proyecto local los cambios más recientes alojados en el repositorio en la nube?**  
*Respuesta:* git pull.

**48. ¿Cuál es el “cerebro” lógico de las animaciones en Rive que controla las transiciones entre estados e interacciones según las entradas recibidas desde el código?**  
*Respuesta:* State Machine (máquina de estados).

**49. ¿Qué clase u objeto de Flutter permite escuchar y detectar cuándo un TextField gana o pierde el foco de atención del usuario (por ejemplo, al tocar el campo de contraseña)?**  
*Respuesta:* FocusNode.

**50. ¿Cuál fue el nombre código con el que se presentó por primera vez en 2015 el proyecto experimental que dio origen a Flutter?**  
*Respuesta:* Sky.

**51. En la analogía local vista en clase sobre la ciudad californiana sede de Apple (a diferencia de destinos turísticos como Mérida, Progreso, Izamal o Telchac), ¿con qué municipio vecino de Mérida en Yucatán la comparamos?**  
*Respuesta:* Kanasín (según la analogía de clase; confirmar).

**52. ¿Qué propiedad de InputDecoration coloca un ícono decorativo al inicio (a la izquierda) dentro de la caja del TextField?**  
*Respuesta:* prefixIcon.

**53. ¿Qué símbolo ortográfico colocamos justo después del tipo de dato (ej. String____) al declarar una variable para permitir explícitamente que almacene un valor nulo?**  
*Respuesta:* ? (signo de interrogación).

**54. ¿Qué clase de componente se usa cuando la interfaz es completamente estática y su apariencia nunca cambia por sí sola durante su ciclo de vida?**  
*Respuesta:* StatelessWidget.

**55. ¿Qué método de un String elimina los espacios en blanco sobrantes al principio y al final de una cadena?**  
*Respuesta:* trim().

**56. Si quiero evitar que mis contraseñas, llaves privadas o archivos pesados de compilación se suban al repositorio en la nube, ¿qué archivo oculto debo editar?**  
*Respuesta:* .gitignore.

**57. ¿Qué significan en inglés las siglas GUI?**  
*Respuesta:* Graphical User Interface.

**58. ¿Qué framework multiplataforma actual de Microsoft (evolución de Xamarin) tiene un nombre de cuatro letras que coincide con un personaje de Disney (Moana)?**  
*Respuesta:* .NET MAUI.

**59. ¿Cómo se llama la tecnología multiplataforma que permite compartir lógica escrita en el lenguaje moderno de Android?**  
*Respuesta:* Kotlin Multiplatform (KMP).

**60. Si una variable de tipo String contiene únicamente comillas sin espacio adentro (""), no es nula. ¿Cuál es el tamaño o cantidad de caracteres que devuelve su propiedad length?**  
*Respuesta:* 0.

**61. En Dart, ¿qué palabra reservada se usa al declarar una variable para indicar que su valor solo puede asignarse una vez en tiempo de ejecución?**  
*Respuesta:* final.

**62. ¿Cómo se conoce al sistema de diseño creado por Google que se usa en Flutter para emplear componentes con el estilo visual propio de Android?**  
*Respuesta:* Material Design.

**63. ¿Cómo se llama la estructura jerárquica que organiza y determina la relación padre-hijo de cada componente visual dentro de la aplicación?**  
*Respuesta:* Árbol de widgets (Widget Tree).

**64. ¿Cuál es el directorio principal del proyecto Flutter donde se crea la mayoría de los archivos de código fuente .dart que programa el desarrollador?**  
*Respuesta:* lib.

**65. ¿Qué método obligatorio y fundamental en todo componente visual de Flutter construye y retorna la interfaz de usuario que ve la persona en pantalla?**  
*Respuesta:* build().

**66. Al declarar el método que dibuja la interfaz Widget build(BuildContext ______), ¿qué nombre de variable recibe por convención el parámetro que guarda la ubicación actual del componente?**  
*Respuesta:* context.

**67. ¿Cómo se llama en inglés la herramienta de VS Code (ícono de foquito amarillo) que ofrece soluciones rápidas y refactorizaciones automatizadas en el código?**  
*Respuesta:* Quick Fix.

**68. ¿Qué propiedad de un Row o Column define cómo se alinean y distribuyen los elementos hijos a lo largo de su eje principal o natural?**  
*Respuesta:* mainAxisAlignment.

**69. Cuando restringimos el alcance de una variable con un guion bajo inicial para que solo pueda accederse a ella dentro de su mismo archivo o librería, ¿cómo se llama su visibilidad o alcance?**  
*Respuesta:* Privada (private).

**70. ¿Qué significan las siglas UX en español?**  
*Respuesta:* Experiencia de usuario.

**71. ¿Qué significa en inglés la expresión AKA (usada frecuentemente en documentación técnica al referirse al alias de una tecnología)?**  
*Respuesta:* Also Known As.

**72. ¿Cómo se llama esa ciudad californiana sede de Apple que da nombre a los componentes de estilo iOS en Flutter?**  
*Respuesta:* Cupertino.

**73. En el ciclo de vida de un componente dinámico (State), ¿cómo se llama el método que se ejecuta una sola vez cuando el componente se inserta en el árbol antes de dibujarse por primera vez?**  
*Respuesta:* initState().

**74. En VS Code, ¿cuál es el atajo corto (snippet) para autogenerar la estructura de un componente dinámico (con estado)?**  
*Respuesta:* stf (o stful).

**75. ¿Qué acrónimo de cinco letras agrupa los cinco principios fundamentales de la programación orientada a objetos para lograr arquitecturas limpias y escalables?**  
*Respuesta:* SOLID.

**76. ¿Qué comando del sistema de control de versiones configura nuestro nombre de usuario y correo en la computadora?**  
*Respuesta:* git config.

**77. En diseño UI/UX, ¿cuál es la famosa red de portafolios creativos cuya empresa dueña es mundialmente conocida por Photoshop e Illustrator?**  
*Respuesta:* Behance.

**78. ¿Qué gigante tecnológico es dueño de GitHub (el sitio con el logotipo Octocat)?**  
*Respuesta:* Microsoft.

**79. En el vocabulario técnico de interfaces, ¿cómo se traduce al español la palabra inglesa “Edge”?**  
*Respuesta:* Borde / orilla.

**80. ¿En qué año se creó originalmente el framework Xamarin?**  
*Respuesta:* 2011.

---

## Bloque 3: Preguntas 81 a 120

**81. En un Container, a diferencia del espacio interno (padding), ¿cómo se llama la propiedad que define el espacio vacío externo hacia afuera del borde?**  
*Respuesta:* margin.

**82. ¿Con qué término corto en inglés se conoce a las expresiones regulares utilizadas para validar patrones de texto como correos electrónicos?**  
*Respuesta:* Regex (RegExp).

**83. ¿Qué significan las siglas UI en español?**  
*Respuesta:* Interfaz de usuario.

**84. ¿Cómo se llama el enfoque de diseño que adapta la interfaz de usuario automáticamente y proporcionalmente a diferentes tamaños y resoluciones de pantalla?**  
*Respuesta:* Diseño responsivo (Responsive Design).

**85. ¿Cómo se llama el framework de código abierto que estudiamos para crear aplicaciones multiplataforma (móvil, web y escritorio) desde un solo código base?**  
*Respuesta:* Flutter.

**86. ¿En qué década o año aproximado nació el primer lenguaje que se utilizaba antiguamente en iOS?**  
*Respuesta:* 1980 / 1984 (Objective-C).

**87. Cuando agregas archivos con git add, estos pasan a un estado o área de preparación intermedia antes de confirmarse en el historial. ¿Cómo se llama en inglés ese estado?**  
*Respuesta:* Staged (Staging area).

**88. ¿Qué componente ligero en Flutter (similar a un div con dimensiones fijas) se usa mayormente como una caja invisible para dejar espacio vacío vertical u horizontal entre elementos?**  
*Respuesta:* SizedBox.

**89. ¿Cómo se denomina el enfoque de desarrollo que permite crear una aplicación para varios sistemas operativos con un solo código base?**  
*Respuesta:* Desarrollo multiplataforma.

**90. ¿Cuál es el lenguaje moderno recomendado oficialmente desde 2017 para el desarrollo nativo en Android?**  
*Respuesta:* Kotlin.

**91. ¿Qué clase de la librería de Rive en Flutter se conecta al Artboard en código para extraer y controlar las variables interactivas de la máquina de estados?**  
*Respuesta:* StateMachineController.

**92. ¿Cuál es la traducción literal al español del nombre del componente Scaffold (que sirve como estructura visual básica o esqueleto de una pantalla)?**  
*Respuesta:* Andamio.

**93. ¿En qué año se consolidó como versión estable la tecnología KMP?**  
*Respuesta:* 2024 (según las opciones del cuestionario).

**94. ¿Cómo se llama el estilo de nomenclatura donde todas las palabras van en minúsculas y se separan con un guion medio (ej. mi-archivo), simulando una brocheta?**  
*Respuesta:* kebab-case.

**95. ¿Cómo se llama el componente de Material Design que sirve como esqueleto o estructura visual básica de una pantalla en blanco (donde colocamos AppBar, body, FloatingActionButton, etc.)?**  
*Respuesta:* Scaffold.

**96. Si tienes un contenedor Column y aplicas alineación sobre su eje principal (mainAxisAlignment), ¿en qué dirección se alinearán sus elementos?**  
*Respuesta:* Verticalmente (de arriba a abajo).

**97. ¿En qué año se lanzó públicamente de manera comercial el lenguaje de programación clásico creado originalmente por Sun Microsystems?**  
*Respuesta:* 1995 (Java).

**98. ¿Cuánto cuesta en dólares la licencia de desarrollador de la tienda de Android (Google Play Console)?**  
*Respuesta:* 25 USD (pago único, según el examen).

**99. Al definir medidas de espacio con EdgeInsets, ¿qué método constructor (ej. EdgeInsets._____(horizontal: 20, vertical: 10)) aplica espacios espejados en pares?**  
*Respuesta:* EdgeInsets.symmetric().

**100. ¿Qué significan en inglés las siglas del lema WORA?**  
*Respuesta:* Write Once, Run Anywhere.

**101. ¿Qué símbolo u operador lógico se coloca justo antes de una variable booleana (ej. !___obscureText) para invertir o negar su valor?**  
*Respuesta:* ! (signo de exclamación).

**102. ¿Cómo se llama el estilo de nomenclatura donde las palabras se unen sin espacios y cada una inicia con mayúscula, usado para nombrar clases como LoginScreen?**  
*Respuesta:* PascalCase / UpperCamelCase.

**103. ¿Qué acción se recomienda hacer siempre con cualquier Timer existente antes de iniciar uno nuevo o al destruir la pantalla para evitar fugas de memoria?**  
*Respuesta:* Cancelarlo con .cancel().

**104. Al definir medidas de espacio con EdgeInsets, ¿qué método constructor (ej. EdgeInsets._____(20)) aplica exactamente el mismo espacio en los cuatro lados por igual?**  
*Respuesta:* EdgeInsets.all().

**105. ¿A qué empresa tecnológica le pertenecen tanto el framework principal de este curso como su lenguaje de programación?**  
*Respuesta:* Google (Flutter y Dart).

**106. ¿Qué comando sirve para enviar o subir nuestros cambios confirmados localmente hacia el repositorio remoto en la nube?**  
*Respuesta:* git push.

**107. En el ciclo de vida de versiones de software (después de la fase Beta), ¿qué significan en inglés las siglas RC?**  
*Respuesta:* Release Candidate.

**108. En el ciclo de vida de versiones de software, ¿cómo se traducen al español las siglas RC?**  
*Respuesta:* Candidato a lanzamiento (versión candidata a lanzamiento).

**109. ¿Cuál es el nombre exacto de la variable gatillo SMITrigger que disparamos en nuestra práctica de Login cuando la validación del correo y contraseña es exitosa?**  
*Respuesta:* trigSuccess (según las opciones del examen).

**110. ¿Qué anotación (iniciada con @) se coloca encima de un método como build, initState o dispose para indicar que sobrescribimos un método heredado de la clase padre?**  
*Respuesta:* @override.

**111. ¿Qué componente de diseño estructural en Flutter organiza a sus elementos hijos en una lista vertical (a lo largo del eje Y)?**  
*Respuesta:* Column.

**112. Si tienes un contenedor Row y aplicas alineación sobre su eje principal (mainAxisAlignment), ¿en qué dirección se alinearán sus elementos?**  
*Respuesta:* Horizontalmente (de izquierda a derecha).

**113. ¿Qué palabra reservada exige que un valor sea constante desde el tiempo de compilación y quita las líneas azules de advertencia (linter) al optimizar componentes estáticos?**  
*Respuesta:* const.

**114. En las plataformas de repositorios en la nube, ¿cómo se llama en inglés la acción de crear una copia o bifurcación independiente del repositorio de otra persona en tu propia cuenta?**  
*Respuesta:* Fork.

**115. En Rive, ¿cómo se llama el método en inglés (que significa “disparar”) que se invoca sobre una variable de tipo SMITrigger para ejecutar la animación momentánea?**  
*Respuesta:* fire().

**116. Al consultar información de pantalla con MediaQuery.of(context), ¿qué propiedad devuelve el objeto con el ancho (width) y alto (height) de la pantalla?**  
*Respuesta:* size.

**117. ¿En qué año se creó la primera versión interna del lenguaje clásico de Sun Microsystems, cuando aún era un proyecto interno llamado Oak?**  
*Respuesta:* 1991 (Java).

**118. En el ciclo de vida de lanzamiento de software, ¿cómo se llama la segunda fase de pruebas, nombrada como la segunda letra del alfabeto griego, que se abre a usuarios externos para detectar errores?**  
*Respuesta:* Beta.

**119. En sus inicios, ¿cuál era el lenguaje principal utilizado para programar aplicaciones nativas en iOS?**  
*Respuesta:* Objective-C.

**120. ¿Cómo se llama el reciente framework multiplataforma lanzado por ByteDance (la empresa dueña de TikTok)?**  
*Respuesta:* Lynx.

---

## Bloque 4: Preguntas 121 a 160

**121. ¿Qué lenguaje de programación moderno fue creado por Apple para el desarrollo nativo actual en iOS?**  
*Respuesta:* Swift.

**122. ¿Cómo se llama la empresa de software creativo que es dueña de la plataforma de portafolios Behance?**  
*Respuesta:* Adobe.

**123. ¿Qué propiedad obligatoria de cualquier botón en Flutter recibe la función o acción (callback) que se ejecutará al presionarlo?**  
*Respuesta:* onPressed.

**124. ¿Qué valor de la clase TextDecoration (TextDecoration.____) sirve para subrayar un texto en Flutter?**  
*Respuesta:* TextDecoration.underline.

**125. ¿Cuáles fueron las dos famosas aplicaciones vistas en clase (una de aprender idiomas y otra de música en streaming) que utilizan Rive en sus interfaces?**  
*Respuesta:* Duolingo y Spotify (según las opciones del cuestionario).

**126. ¿En qué año Microsoft adquirió Xamarin para integrarlo a su ecosistema?**  
*Respuesta:* 2016.

**127. En Rive, ¿cómo se llama el método en inglés (que significa “cambiar”) que se invoca sobre una variable SMIBool pasándole true o false para activar o desactivar su efecto?**  
*Respuesta:* change() (según las opciones; en APIs recientes también se asigna .value).

**128. ¿Cuál es la unidad básica de construcción gráfica en Flutter (botones, imágenes, textos, márgenes, contenedores), donde aplica la frase “en este framework todo es un...”?**  
*Respuesta:* Widget.

**129. ¿Qué atributo en plural reciben los contenedores de múltiples elementos (como Column, Row o Stack) para almacenar su lista de componentes hijos (List)?**  
*Respuesta:* children.

**130. En UI/UX y web, ¿cuál es la famosa plataforma de premiación y portafolios cuyo nombre lleva tres letras “w” seguidas?**  
*Respuesta:* Awwwards.

**131. ¿Qué tipo de dato en Rive (empieza con SMI...) permite activar o desactivar un estado continuo asignándole valores booleanos (true o false)?**  
*Respuesta:* SMIBool.

**132. ¿Cuál es el nombre exacto de la variable booleana (SMIBool) en nuestra práctica de Login con Rive que indica que el personaje está mirando atentamente o revisando el campo de texto?**  
*Respuesta:* isChecking.

**133. En otras tecnologías o frameworks externos (React, Angular o proyectos en Java/C++), ¿cómo se suele llamar (abreviatura inglesa “source”) al directorio principal donde vive el código fuente?**  
*Respuesta:* src.

**134. ¿A qué lenguaje de programación clásico se refiere el lema WORA explicado en clase?**  
*Respuesta:* Java.

**135. ¿Cómo se llama el fragmento de código reutilizable o plantilla (boilerplate) que se autogenera con un atajo corto en el editor?**  
*Respuesta:* Snippet.

**136. En el menú contextual de refactorización rápida de VS Code, ¿qué palabra en inglés significa “envolver” y nos sirvió para rodear un componente dentro de otro (ej. Padding o Column)?**  
*Respuesta:* Wrap (Wrap with...).

**137. ¿Cómo se llama en inglés el componente o propiedad que se encarga exclusivamente de añadir espacio vacío hacia adentro, separando el borde del elemento de su contenido interno?**  
*Respuesta:* Padding.

**138. ¿Qué propiedad de BoxDecoration o de OutlineInputBorder permite redondear las esquinas de un contenedor o campo de texto?**  
*Respuesta:* borderRadius.

**139. En el ciclo de vida de un componente dinámico (State), ¿cómo se llama el método que se ejecuta cuando el componente se destruye definitivamente para liberar recursos como timers, nodos de foco o controladores?**  
*Respuesta:* dispose().

**140. En el ciclo de vida del lanzamiento de software, ¿cómo se llama la etapa preliminar (fase 1) donde el proyecto apenas es un prototipo inicial antes de iniciar las pruebas formales?**  
*Respuesta:* Pre-alpha.

**141. ¿En qué año liberó ByteDance (dueña de TikTok) su propio framework multiplataforma?**  
*Respuesta:* 2025 (Lynx).

**142. ¿Qué tipo de entrada en Rive (empieza con SMI...) funciona como un gatillo o disparador instantáneo de una sola vez para ejecutar una reacción momentánea?**  
*Respuesta:* SMITrigger.

**143. ¿Qué componente de botón de Material Design se utilizó en la práctica para construir el botón principal de enviar el formulario de Login?**  
*Respuesta:* ElevatedButton.

**144. ¿Cómo se llama el proceso de reestructurar y limpiar el código interno sin alterar su comportamiento ni su funcionalidad externa?**  
*Respuesta:* Refactorizar (Refactoring).

**145. ¿Qué componente de Flutter dibuja un recuadro con una “X” cruzada para reservar temporalmente el lugar donde irá una imagen o elemento futuro durante el diseño del boceto?**  
*Respuesta:* Placeholder.

**146. ¿Qué significan en inglés las siglas SDK (el paquete de herramientas para crear aplicaciones en una plataforma)?**  
*Respuesta:* Software Development Kit.

**147. ¿Qué framework de desarrollo multiplataforma es el más popular en los repositorios públicos de GitHub por número de estrellas?**  
*Respuesta:* Flutter (según el cuestionario).

**148. ¿Cómo se llama el sistema de control de versiones distribuido local más utilizado en el mundo?**  
*Respuesta:* Git.

**149. ¿Qué clase en plural de Material Design provee la paleta de colores predefinidos listos para usar como _____.blue o _____.pink?**  
*Respuesta:* Colors (por ejemplo Colors.blue y Colors.pink).

**150. ¿Cuál es el archivo de configuración principal de nuestro proyecto (en formato YAML) donde se definen el nombre de la app, versiones de paquetes, dependencias y rutas de imágenes o animaciones?**  
*Respuesta:* pubspec.yaml.

**151. ¿A qué famosa empresa tecnológica de plataforma de hospedaje y alojamiento le pertenece originalmente el desarrollo de la librería Lottie?**  
*Respuesta:* Airbnb.

**152. ¿Qué valor de la clase FontWeight (FontWeight._____) sirve para poner un texto en negritas?**  
*Respuesta:* FontWeight.bold.

**153. ¿Qué clase controladora se enlaza a un TextField para poder leer, capturar o limpiar mediante código el texto que el usuario ha escrito?**  
*Respuesta:* TextEditingController.

**154. ¿Qué comando del sistema de control de versiones sirve para empezar o inicializar un repositorio local nuevo en una carpeta?**  
*Respuesta:* git init.

**155. En diseño de interfaces, ¿cuál es la traducción técnica al español del término Padding (espacio interno entre el borde de un contenedor y su contenido)?**  
*Respuesta:* Relleno (relleno interno).

**156. ¿En qué año se lanzó la primera versión temprana de pruebas (Alpha) del framework Flutter?**  
*Respuesta:* 2017.

**157. ¿Qué propiedad booleana de TextField usamos para ocultar con puntos o asteriscos los caracteres escritos en un campo de contraseña?**  
*Respuesta:* obscureText.

**158. En programación, ¿qué adjetivo recibe un objeto o variable cuyo estado o valor NO puede ser modificado una vez que ha sido creado?**  
*Respuesta:* Inmutable (Immutable).

**159. En la convención de confirmaciones de código (Conventional Commits), ¿de qué palabra en inglés proviene la abreviatura “feat” (usada al agregar una nueva funcionalidad a la app)?**  
*Respuesta:* Feature.

**160. ¿Qué concepto fundamental de Rive (en inglés) funciona como el lienzo o escenario principal donde viven todos los gráficos, huesos y máquinas de estado de la animación?**  
*Respuesta:* Artboard.

---

## Bloque 5: Preguntas 161 a 188

**161. Además de eBay, menciona la famosa empresa asiática de comercio electrónico (dueña de AliExpress) que usa nuestro framework de estudio en sus apps.**  
*Respuesta:* Alibaba.

**162. ¿Cómo se llama el método que notifica al framework que un dato interno cambió y fuerza a ejecutar nuevamente el método build() para actualizar la pantalla?**  
*Respuesta:* setState().

**163. ¿Cómo se llama el estilo de nomenclatura donde todas las letras van en minúsculas separadas por un signo de subrayado (ej. mi_archivo), obligatorio para nombrar nuestros archivos de código en Dart?**  
*Respuesta:* snake_case.

**164. ¿Cuál es el nombre exacto de la variable gatillo (SMITrigger) que disparamos en la práctica de Login cuando la validación falla o los datos son incorrectos?**  
*Respuesta:* trigFail.

**165. ¿Cuál es el nombre exacto de la variable numérica (SMINumber) de la práctica de Login que usamos para mover dinámicamente la dirección de los ojos del personaje según la longitud del correo?**  
*Respuesta:* numLook.

**166. ¿En qué año salió públicamente el framework multiplataforma creado por Meta (Facebook)?**  
*Respuesta:* 2015 (React Native).

**167. ¿Cuál es el nombre del gestor de paquetes oficial (y sitio web .dev de la comunidad) donde buscamos e instalamos librerías externas para proyectos Flutter y Dart?**  
*Respuesta:* pub.dev.

**168. En las propiedades de alineación de contenedores flexibles en Flutter, ¿cómo se escribe la palabra “eje” en inglés?**  
*Respuesta:* Axis.

**169. ¿A qué empresa tecnológica de bases de datos le pertenece actualmente el lenguaje clásico tras adquirir a Sun Microsystems?**  
*Respuesta:* Oracle (Java).

**170. En el ciclo de vida de lanzamiento de software, ¿cómo se llama la primera fase formal de pruebas (usualmente interna e incompleta, nombrada como la primera letra del alfabeto griego)?**  
*Respuesta:* Alpha.

**171. ¿Qué técnica consiste en agregar espacios o tabulaciones al inicio de una línea de código para estructurar visualmente los bloques jerárquicos?**  
*Respuesta:* Indentación (sangría).

**172. En nuestro lenguaje de programación (a diferencia de Java que usa la palabra private), ¿qué carácter o símbolo especial se escribe al inicio del nombre de una variable o clase para restringir su acceso únicamente a ese archivo?**  
*Respuesta:* _ (guion bajo).

**173. ¿Qué propiedad de un Row o Column determina la alineación de los elementos hijos en el eje perpendicular o cruzado a su eje principal?**  
*Respuesta:* crossAxisAlignment.

**174. ¿En qué año lanzó Apple dicho framework declarativo de interfaces para su ecosistema?**  
*Respuesta:* 2019 (SwiftUI).

**175. ¿Qué componente envuelve la interfaz para respetar las zonas seguras de la pantalla y evitar que el contenido se tape con el notch, barra de estado superior o isla dinámica?**  
*Respuesta:* SafeArea.

**176. ¿Cuál es la extensión de archivo que tienen las animaciones interactivas compiladas y exportadas desde Rive que importamos a la carpeta assets de nuestro proyecto?**  
*Respuesta:* .riv.

**177. Al alinear elementos en una fila (Row), ¿qué valor de MainAxisAlignment (que significa “final” en inglés) empuja a los elementos hasta el extremo derecho?**  
*Respuesta:* MainAxisAlignment.end.

**178. ¿Qué componente colocamos en el suffixIcon del campo de contraseña para que el ícono del ojo funcione directamente como un botón presionable?**  
*Respuesta:* IconButton.

**179. ¿Qué propiedad del TextField (________: TextInputType.emailAddress) cambia el tipo de teclado virtual para mostrar cómodamente el símbolo “@”?**  
*Respuesta:* keyboardType.

**180. ¿Qué significan en español las siglas WORA?**  
*Respuesta:* Escribe una vez, ejecuta en cualquier parte (Write Once, Run Anywhere).

**181. En la terminología inglesa de los componentes de interfaz (Stateless vs Stateful), mientras el sufijo “-ful” significa “con / lleno de”, ¿qué sufijo significa “sin / que carece de”?**  
*Respuesta:* -less.

**182. ¿Qué comando del sistema de control de versiones se usa para confirmar y guardar formalmente los cambios preparados dentro del historial local?**  
*Respuesta:* git commit.

**183. ¿En qué año fue lanzado públicamente por Apple su lenguaje moderno para desarrollo nativo en iOS?**  
*Respuesta:* 2014 (Swift).

**184. ¿Cuál es la frecuencia o modalidad de pago de la licencia de desarrollador de Android?**  
*Respuesta:* Pago único (una sola vez).

**185. ¿Cómo se llama la clase en Flutter que define en qué lados (arriba, abajo, izquierda, derecha) se aplican las dimensiones de espacio interno (padding) o externo (margin)?**  
*Respuesta:* EdgeInsets.

**186. En VS Code, ¿cuál es el atajo corto (snippet) que escribimos para autogenerar la estructura de un componente estático (sin estado)?**  
*Respuesta:* stl (o stless).

**187. ¿Qué significan en español las siglas SDK?**  
*Respuesta:* Kit de desarrollo de software.

**188. En el componente raíz de nuestra aplicación (MaterialApp), ¿qué propiedad booleana asignada en false oculta la cinta roja de “DEBUG” en la esquina superior derecha?**  
*Respuesta:* debugShowCheckedModeBanner: false.

---

## Síntesis Temática y Clasificación de Conceptos

Para facilitar el repaso por áreas de conocimiento técnico, los contenidos se agrupan en las siguientes categorías funcionales:

### 1. Framework Flutter y Lenguaje Dart
* **Estructura del Árbol de Widgets:** `Widget`, `Widget Tree`, `BuildContext`, `Scaffold`, `AppBar`, `Placeholder`, `SafeArea`.
* **Componentes y Estado:** `StatelessWidget`, `StatefulWidget`, `State`, `setState()`, `Inmutable`.
* **Ciclo de Vida:** `initState()`, `build()`, `dispose()`, `@override`.
* **Manejo de Layout y Flexibles:** `Row`, `Column`, `SizedBox`, `SingleChildScrollView`, `mainAxisAlignment`, `crossAxisAlignment`, `MainAxisAlignment.spaceBetween`, `MainAxisAlignment.end`.
* **Tipos y Seguridad en Dart:** `Null safety`, `null`, `final`, `const`, `_` (privacidad), `trim()`, `length`, operador ternario (`? :`), operador de negación (`!`).
* **Formularios e Interacción:** `TextField`, `TextEditingController`, `FocusNode`, `onChanged`, `onPressed`, `hintText`, `prefixIcon`, `suffixIcon`, `obscureText`, `keyboardType`, `IconButton`, `ElevatedButton`.
* **Estilizado y Decoración:** `BoxDecoration`, `borderRadius`, `TextDecoration.underline`, `FontWeight.bold`, `Colors`, `EdgeInsets.all()`, `EdgeInsets.symmetric()`.
* **Configuración del Proyecto:** `pubspec.yaml`, `assets`, `lib`, `pub.dev`, `debugShowCheckedModeBanner: false`, `flutter doctor`.

### 2. Animaciones Interactivas (Rive y Lottie)
* **Arquitectura de Rive:** `Artboard` (tablero), `State Machine` (cerebro de transiciones), formato `.riv`.
* **Tipos de Entrada (SMI - State Machine Input):** `SMIBool` (verdadero/falso), `SMITrigger` (disparador puntual), `SMINumber` (numérico decimal).
* **Controladores y Métodos:** `StateMachineController`, `fire()`, `change()`.
* **Variables de la Práctica de Login:** `isChecking`, `isHandsUp`, `numLook`, `trigSuccess`, `trigFail`.
* **Formatos Lineales:** `Lottie` (JSON desarrollado por Airbnb a partir de After Effects).
* **Casos Reales de Uso:** Duolingo y Spotify.

### 3. Control de Versiones con Git y Flujo de Trabajo
* **Comandos Fundamentales:** `git init`, `git config`, `git commit`, `git push`, `git pull`.
* **Estados y Configuración:** Área de preparación (`Staged`), exclusiones locales (`.gitignore`), bifurcaciones (`Fork`), prefijo `feat` en Conventional Commits.
* **Plataformas de Hospedaje:** GitHub (Microsoft, Octocat), GitLab (logo de zorro naranja), Bitbucket.
* **Herramientas de Edición:** Atajos de VS Code (`stl`, `stf`), refactorización (`Wrap`, `Quick Fix`), indentación.

### 4. Ecosistema de Plataformas, UI/UX y Publicación
* **Arquitecturas de Desarrollo:** Nativo (Swift, Objective-C, Kotlin, Java) vs. Multiplataforma (Flutter, React Native, KMP, .NET MAUI, Lynx).
* **Sistemas de Diseño y Ergonomía:** `Box Model` (contenido, padding, borde, margin), `Material Design` (Google), `Cupertino` (Apple), `Responsive Design`, `GUI`, `UI`, `UX`.
* **Costos y Licencias:** Apple Developer Program (99 USD al año) vs. Google Play Console (25 USD, pago único).
* **Fases del Software:** Pre-alpha, Alpha, Beta, Release Candidate (RC).
* **Historia y Nomenclaturas:** Historia del término *bug* (polilla en Harvard Mark II), nomenclaturas `camelCase`, `PascalCase`, `snake_case` y `kebab-case`.
