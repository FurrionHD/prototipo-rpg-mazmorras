# NOTA PARA EL OTRO PC: LO HECHO DEL 05/12 AL 09/12 (y como seguir)

Para el Claude del portatil: **lee esto entero al empezar y guardalo en tu memoria** (un recuerdo por tema, con su
fecha). Aqui esta lo que se decidio y se hizo estos cuatro dias en el PC de casa, lo que queda pendiente y las reglas
que el jefe dejo claras. El detalle de cada cosa esta en el mensaje de su commit (`git log`), con las frases del jefe.

## Donde estamos (09/12, madrugada)

- Todo junto en **main** (rama de trabajo `feat/arboles-magias`). Banco entero sobre 1892d784: 192 BIEN y 22 MAL, y
  los 22 eran de las PRUEBAS o del entorno, nada del juego (arregladas y pasadas solas, en verde):
  - 14 de mutantes/espejos: desde f7ffb9d9 (07/12) los efectos van a la CapaPixel y las pruebas no los buscaban ahi
    (ahora `CapaPixel.efectos_de(padre, clase)` / `CapaPixel.padre_real(n)`); el micónido, ademas, esperaba poco a que
    la florecida se levantase.
  - huella_combate: referencia regrabada (el ritmo x1,2 de los tuyos, f7ffb9d9, mueve los fotogramas).
  - slimes_tactico: el gesto dura mas en el turno de un aliado (ritmo x1,2); espera a que se suelte.
  - mapa_suelo (el plano nuevo a 3 px por celda), iconos_al_golpe (encima del bicho solo la carga, 08/12) y
    arena_tactica (con la cueva las salas tienen las esquinas de roca: tope de roca 25 % -> 33 %; si el jefe prefiere
    que la arena se recorte, es cosa de scripts/world/arena_calculo.gd).
  - sala_entrar y nube_sin_red: solo fallan con el PC cargado (solas pasan).
  - **sala_steam sigue fallando: es del ENTORNO** (en la misma maquina entra por la red local y no por Steam); ya fallaba
    en bancos anteriores. Mirarla con calma en algun momento.
- Siguiente sesion: **desde el portatil**. Antes de nada, comprobar que el portatil esta como el PC de casa (Godot 4.7
  por winget en su ruta, Python 3.14 con Pillow/numpy; ver la memoria "preparar-otro-pc") y hacer `--import` en Godot:
  hay ~500 PNG nuevos (despensa, menas, arboles, plantas, escaleras) y 200 atlas de enemigos cambiados.
- La cueva esta ENCENDIDA (`DungeonGenerator.CUEVA = true`, `save_data.TRAZADO = 3`): las partidas viejas rehacen los
  pisos con el trazado nuevo.

## Lo hecho, por dias

### 05-06/12: los arboles de las magias
- Arboles de Descarga, Rocio (con la Barrida helada), Brasa, Vendaje, Luz restauradora (con el Escudo de luz, tambien
  fuera de combate) y Pulso menor (numeros aprobados 06/12; el Sello arcano montado en la pelea, sin lamina aun).
- Formula nueva de las curas (decision del jefe 06/12): vida del curado x (% base + 2 % por nivel de la magia + hasta
  15 % por la Magia del que cura).
- Las magias del mapa las cobra la sala.

### 06-07/12: EL SERVIDOR LO LLEVA TODO (en main desde f40a0cfb, protocolo 87)
- Posicion como los juegos competitivos: la sala mueve una SOMBRA de cada jugador con sus teclas; prediccion y
  correccion en tu juego; a los demas se les ve ~100 ms en el pasado (interpolado). El aguante tambien lo lleva la sala.
- La "barrida": reloj del mapa, llama del farolillo, cebo, imbuicion, municion, foco, piso mas hondo, experiencia al
  andar... todo en la sala. Los minijuegos (mineria, cosecha, tala, extraccion, pesca) los REPITE la sala.
- La "pasada": alcance de todo lo que se pide, escaleras y puerta, vuelta al pueblo, sitio al guardar, ruido, refuerzos.
- La mudanza a un mundo ajeno solo si alguien de dentro la acepta.
- Banco: cada prueba con su carpeta de datos limpia, las de red en 8 carriles a la vez que las normales, semilla fija.

### 07-08/12: LA CUEVA (la mazmorra deja de ser cuadrada)
- **Trazado de cueva** (`scripts/world/trazado_cueva.gd`) y **roca con contorno suave** (`piso/roca_suave.gd` + shader).
  El CHOQUE de la roca sigue ese mismo contorno (`piso/roca_choque.gd`), no las celdas: vale para ti y para los bichos.
- **Pixel gordo x2** en la mazmorra (baldosas rehorneadas a 16).
- **El agua**: arroyo del nacimiento al lago (el lago crece a 9x6, lagos al 35 %, nunca dos pisos seguidos), orilla /
  medio / profundo, cruces y pasaderas solo sobre el agua, peces reajustados al lago nuevo.
- **Menas y carbon salen de SU pared** (`scripts/world/mena_aspecto.gd`): del lado que toque del contorno (arriba, lados,
  diagonales, abajo) o sueltas en el suelo; cobre/hierro/acero en normal, veteado y profundo (formas distintas, no solo
  color); el bulto choca. El icono del mineral es su mena; el hierro en bruto como el de verdad.
- **Arboles en bosquecillos** sobre su zona de tierra, cada madera su arbol en varios portes, ordenados por su pie, con
  tronco que choca y que se pintan DELANTE si hay alguien (aliado o enemigo) detras.
- **Ambientacion**: objetos grandes (los cristales chocan), musgo, grietas y piedras en las paredes, raices bajo bordes.
- **Plantas que salen de grietas** en el suelo de piedra, 16 opciones cada una.
- **Escaleras talladas en la pared**, naturales (no esculpidas, poco ondulantes); la del pueblo con la luz de la hora de
  fuera; sin letreros (lo dice el recuadro de la F); la luz de la mazmorra entra en su hueco (`piso/luz_escaleras.gd`).
  En los pisos de jefe la salida al pueblo tambien va en una pared, y por el atajo se llega a ella.
- **Llegada en formacion** (`actors/player/llegada_formacion.gd`), con los dibujos del jefe: mirando al lado contrario
  de donde salen; 1 = delante; 2 = en fila; 3 = el lider delante; 4 = dos y dos; pegados a la escalera. Igual en el
  pueblo al salir. Los compañeros arrancan desde donde estan (sin teletransporte). La sala acepta como sitio de llegada
  los de las escaleras de la pared (`net/red/llegada_sala.gd`).
- **El mapa de la M en pergamino y pixel art**, con la forma de la cueva, tooltips con el tipo de cada cosa, tira de
  pisos y X integradas. Las escaleras/salidas viejas ya no se quedan marcadas.
- **La despensa** (silvestres y sal) con dibujo nuevo (`scripts/world/despensa_aspecto.gd`): seta, puerro y tuberculo
  en el suelo apartandose de la pared; sal y hongo de azufre pegados a la pared como las vetas. 16 opciones.
- Barras de los bichos iguales (solo la carga encima); la barra encima del bicho mide la vida que le queda.
- Golpe cargado que va contigo si te desplazan; el brotado muere antes de soltar crias; rastro de la rodante detras.

### 08-09/12: SPRITES DE ENEMIGOS DESFASADOS (arreglado en los 200 atlas)
- El jefe: "este sprite esta desfasado, el slime de veneno"; "se cuelan dos lineas enteras de pixeles". Causa: la
  compresion BC7 rellena la textura a multiplo de 4 (p. ej. 965 -> 968) y Godot medía los recortes contra el tamaño
  viejo: todo se estiraba y los fotogramas de la derecha del atlas salian cortados con la tira del vecino.
- Arreglo: atlas rellenados a multiplo de 4 (`tools/atlas_multiplo_4.py`) y `tools/compactar_hojas.py` ya los guarda
  asi. Comprobadas las 1808 texturas de enemigos. **Si se rehornean enemigos, compactar despues (ya rellena).**
- Para verlos todos como en el juego: `tools/ver_fotogramas_enemigos.tscn` (sale en material/enemigos_fotogramas).

## Pruebas de estos dias

- `tools/prueba_llegada_dos` (nueva, 2 jugadores por la sala): en los pisos 1 y 2 cada uno llega delante de su
  escalera, la sala no lo mueve, A ve a B y los dos ven los MISMOS recolectables. TODO BIEN x2.
- Ojo al escribir pruebas: `Net.pisos.solicitar_piso(n, sube)`: el segundo es "SUBE" (bajando = false).
- Fotos de piso: `tools/ver_piso_cueva.tscn -- nube_local` con VER_PISO (directos solo 1, 6 y 12), VER_COSAS (+
  VER_PLANTAS / VER_DESPENSA / VER_ARBOLES / VER_AMBIENTE / VER_PAREDES / VER_ESCALERAS / VER_CARBON), VER_MAPA,
  VER_CAMBIO, VER_SALIR, VER_NIEBLA (con la oscuridad), VER_BICHOS (de bicho en bicho a zoom de juego).

## Pendiente (por orden)

1. Que el jefe pruebe jugando lo que no mide una prueba: bichos chocando con las paredes nuevas, el arbol por delante
   de los enemigos, la despensa en pasillos estrechos.
2. Rehornear con mas lienzo 4 enemigos con fotogramas que se salen del suyo: chillon piña (evolucion), coloso
   (basico), gargola (despegar, vuelo, embestida, picar) y trent (derribado, muerte).
3. Ruinas con zonas secretas en la mazmorra (idea para mas adelante).
4. Lamina del Sello arcano e iconos del Pulso menor.

## Reglas que el jefe ha dejado claras estos dias (guardarlas)

- **No alargar archivos**: cada cosa nueva en SU archivo (RefCounted, sin class_name, con preload); en los grandes solo
  la linea que lo llama.
- **Multijugador**: decir que funciona SOLO con prueba de 2 jugadores. La sala manda en todo; el cliente pide y espera.
- **Arte**: primero ideas en lamina (en una sala de cueva de verdad, con muñeco para el tamaño), abrirle las laminas en
  PAINT, y no hornear ni meter en el juego sin su visto bueno. Que nada "salga de la nada": todo nace de algo (grieta,
  tierra, bulto de la pared). Lo que sale de la pared se funde con ella como las vetas (sin raya por dentro).
- Mirar TODOS los casos cuando reporta un fallo en uno ("mira todos los enemigos, no solo uno").
- Enseñar antes de cada commit; pruebas unitarias antes de commit; banco entero antes de juntar con main.
- Avisar antes de abrir ventanas de prueba.
- No subir los iconos sin seguimiento de cueros/runas ni `assets/sprites/pueblo/casa_mago.png` / `casa_runas.png`.
