# Personajes nuevos (SDF): qué animaciones hay y cuáles faltan

Cruce de las 212 animaciones de `scripts/fx/pose_jugador.gd` con las nuevas (21/12). El juego guarda la misma animación
varias veces (con escudo, andando, mano izquierda); aquí van por gesto.
Marcar aquí cada una al hacerla. Los sonidos de cada habilidad, en `SONIDOS_HABILIDADES.md`.

## Hechas (en `tools/salida/sdf/personajes/<arma>/`)
- De diario: quieto, pasear, correr, sigilo, recibir golpe, morir, recoger.
- Con cada arma hecha: guardia, andar y correr con el arma, defender, desenvainar, **envainar** (el juego no la tenía).
- Golpes: atacar, horizontal, revés, estocada, ocho cortes encadenados; ráfaga (dagas); honda, pinchazo y finta (estoque); disparo (arco).
- Encargos: arrancar, leer, girarse, andar con el papel, entregar. Subir de nivel: elevarse, estallido, celebrar.
- Armas: espada (sola, doble y con los tres escudos), mandoble, maza, daga, dos dagas, estoque, arco.

## Faltan

### Armas enteras (dibujo, dónde se guarda y todos sus gestos)
- [x] Hacha grande (una hoja y pincho; a la espalda, la cabeza por el hombro)
- [x] Martillo grande (bloque de hierro con bandas y PICO detras; a la espalda como el hacha). Las pesadas con cabeza van por `personaje_pesadas.py`
- [ ] Martillo de dos manos
- [x] Bastón (25/12): el arma (vara de madera con tres garras y un cristal, a la espalda como las pesadas), atacar, bastonazo, foco, sello, velo, viento y los 5 GESTOS DE LANZAR por la forma del hechizo (h_apuntar, h_alzar, h_clavar, h_propio, h_curar). La boca recita. Efectos que siguen al cristal (scripts/fx/baston_sdf.gd); en curas y mantos solo un brillo corto (el hechizo pone lo suyo).
- [x] Varita (25/12): en la mano IZQUIERDA con un arma de una mano (pruebas con la espada corta, una_varita). Foco (girarla al pecho), chispa (brazo estirado al aliado), egida (circulo y empujar), purificar (aguanta sobre el aliado) y los 5 gestos de lanzar de una mano (v_apuntar, v_alzar, v_toque, v_propio, v_curar). El brazo de la espada acompaña (se recoge y baja la punta). Efectos en el cristal (personaje_efectos_varita.py con baston_sdf.gd).
- [x] Habilidades de ESCUDO (25/12): solo con el brazo del escudo y el cuerpo, valen con cualquier arma de una mano (pruebas con la espada corta). Comunes: golpe (escudazo), embestida (carrera y escudazo), guardia de carne (se abre y se planta, pisoton). Pequeño: postura de rodela. Normal: cobertura (onda azul hasta 79) y escolta (paso de lado). Grande: muro (clava el escudo, impacto) y provocacion (golpea el escudo y ruge, grito hasta 150). El arma acompaña apartandose del escudo.
- [x] Ballesta (25/12): el arma nueva (tablero de madera, placa de hierro curvada, estribo, carcaj de virotes), disparo con retroceso REAL (el pesado ~25 px), virote pesado, perno de impacto, virote de clavo, andanada como una ESCOPETA (12 virotes por el cono), recarga rapida = plantarse con un pisoton (no recarga). Cargar y Untar con arco y ballesta. Efectos: virote igual que el de la mano, polvo del pisoton, brillo de cargar, gotas y brillo de untar.
- [x] Espada larga (con y sin escudo): rota, pesado, desarme, voto, voz
- [x] Dos mazas; maza con escudo (24/12): aplastamiento (y de tres) con el escudazo nuevo; el brazo del escudo ya no asoma por la chapa (todas las armas)

### Habilidades de las armas ya hechas (mirar cuáles sirven con los cortes nuevos)
- [x] Mandoble: devastador, alzar, espera en alto, verdugo, molinete (2 y 3 vueltas), segar (2 y 3 barridos), grito
- [x] Hacha: básico, hendedura, hachazo (y arco completo), sed, carnicería (3 y 4 golpes, con y sin último tajo), desgarro con cuerda (y tirón largo)
- [x] Martillo: básico (mazazo), golpe sísmico, onda expansiva, rompecorazas (con el pico), martillo de guerra (alzar, en alto, caída y sin aviso), temblor (3 golpes; 4 con Segunda onda). Con efecto: los del suelo del juego (FRAGMENTOS, ESTALLIDO, GRIETAS, ESTELA). El básico con efecto falta: su efecto del juego (MARTILLO_GOLPE) no va por SueloRoto
- [x] Espada corta (una y dos): tajo quebrantador, doble tajo (en X), cambio de ritmo (amago y media vuelta de la hoja), señalar el hueco (X pequeña de muñeca que se queda en el aire; la estocada la atraviesa y deja la marca, `scripts/fx/marca_hueco.gd`), corte de tendones. Estelas por la PUNTA de verdad (`personaje_efectos_espada.py`)
- [x] Espada corta: doble tajo con 3 y 4 tajos (los nodos del Doble tajo), con una y con dos
- [x] Espada larga A DOS MANOS (sin escudo siempre a dos manos; a la espalda): tajo pesado, tajo desarmante, estocada marcial (horizontal junto a la cabeza y se lanza), media espada (la izquierda en la hoja), guardia del buey (alzar + en guardia), corte en cruz (2, 3 y 4 trazos). Con efecto por sus claves, como el mandoble
- [x] Espada larga CON ESCUDO (normal): tajo pesado (y con golpe de escudo), desarmante, estocada, guardia rota (y doble escudazo), voto de guardia, voz de mando. Estelas a la punta de verdad; ESCUDAZO NUEVO que sigue al escudo (scripts/fx/escudazo_sdf.gd: ecos + onda, destello y chispas)
- [ ] Martillo: clavar y las suyas
- [ ] Espada: tajo bajo, tajo con paso
- [x] Maza: rompe, culatazo, demoledor, aliento, muro, aplasta. Efectos nuevos del demoledor, el grito y el muro (scripts/fx/maza_sdf.gd)
- [x] Puños (24/12): guardia de boxeo, uno-dos (con escudo solo la derecha), defender, crujir los nudillos; estela corta, destello y anillo de aire
- [x] Hacha, gran espada y rompecorazas (24/12): la estela de la pose de verdad pegada al arma y la onda hasta el borde del alcance (personaje_efectos_pesadas.py)
- [ ] Daga: lanzar humo, afilar con veneno
- [x] Estoque (22/12): fintas (con el baiteo), estocada (y doble), punzada al nervio, danza de acero (3 y 4), paso ligero, en guardia (entrar y esperar) y avance cubierto con rodela (y doble); con los tres escudos. Codo abajo en el IK (personaje_brazo_ik). Efecto propio de estocada: scripts/fx/estocada_sdf.gd (copias de la hoja, ondas en media luna hacia atras como el Venablo, destello).
- [x] Arco (25/12): disparo cargado, perforante, flecha clavadora (de rodillas), lluvia (un puñado de 9 que se abren en curva y caen por el circulo; con Sigue lloviendo, un remolino de flechas encima), salto atras (y dos cuerdas). Efecto: scripts/fx/flecha_sdf.gd (la misma flecha que la de la mano, clavada donde llega) y flecha_remolino.gd
- [ ] Escudo: golpe, embestida, provocar, amparo, rodela, carne, escolta
- [ ] Florituras: dos manos, daga, estoque, espada, espada larga, maza

### Fuera de pelea
- [ ] Picar, talar, segar, extraer, pescar (cada una con su herramienta)
- [ ] Cadáver (tumbado, quieto)

### Ropa
- [ ] Vestir por piezas sueltas (solo guantes, solo botas...): hoy solo la tela, y quitar el casco en todas

## Al meterlos en el juego
- [ ] Los tajos: `scripts/fx/tajo_hoja.gd` (la estela por el camino de la hoja) en vez de los de `BarridoAire`/`HachaAire` en segar, molinete, hachazo y carnicería. Con el set Filo de aire (Segadora), la copia alargada y verde se mira con `VIENTO=1` en `tools/visores/foto_tajos.tscn` (21/12: se ve bien)
- [ ] El escudazo nuevo (`scripts/fx/escudazo_sdf.gd`) en el juego en vez de la chapa de `EscudoAire` (por la red, como todo lo de la pelea)
- [x] CON ESCUDO (pequeño, normal y grande) las de una mano: espada de una mano y daga con sus habilidades (el escudo se aparta donde pasa la hoja; en el Filo lo deja a la espalda, vierte y lo vuelve a coger) y la espada larga (tajo pesado, desarmante y estocada; rota, voto y voz solo con el normal). `personaje_con_escudo.py`
- [ ] Espada larga con escudo grande: en nacer (capullo) y estallar la hoja atraviesa su vaina
- [x] (29/12, `scripts/fx/desgarro_cuerda.gd` + la foto `vuelo_<d>` del hacha en su capa) El Desgarro con cuerda: el hacha que vuela y la cuerda (hoy en `tools/sprites_sdf/personaje_hacha_lanza.py`, solo para los GIF) tienen que ir al juego en vez del gancho de `HachaAire.DESGARRO`, llegando a la vez que el tirón de 100. Con Filo de aire el cono es más largo: que vuele hasta ahí
- [ ] La grieta nueva de la Hendedura (`scripts/fx/raja_suelo.gd`) ya está en el juego: falta su prueba
- [x] (27/12) Señalar el hueco: la X del aire (`tajo_hoja.gd` con `queda`) y la marca `scripts/fx/marca_hueco.gd` en el enemigo marcado, por la red (evento a los jugadores)
- [ ] Hornear las hojas y engancharlas a `MunecoJugador`
- [x] (29/12, `expedicion_sdf.gd`, `subida_sdf.gd`) Encargos y subida de nivel con sus gestos nuevos (hoy solo en los visores `ver_expedicion_nuevos` y `ver_subida_nuevos`)
- [x] (29/12, `jugador/envainar_sdf.gd`, tambien el de la red) Envainar cuando el arma se guarda: hoy cambia de golpe (`player.gd`), sin gesto
- [x] Cadena: el trozo de cada golpe, hacia SU enemigo

## Muerte en combate (21/12, el jefe: "agarrada y que se le caiga de la mano")
- [x] Hacha y mandoble: `muerte_arma` (personaje_muerte_arma.py). En guardia, el golpe, se le abren las manos, el arma cae por delante girando y se queda tumbada a su lado; el se desploma. La `muerte` de siempre (arma guardada) queda para fuera de combate.
- [x] (29/12; tambien arco, con su flecha al lado, y ballesta, con su virote; en el juego `tactico/muerte_sdf.gd`; se añade con `personaje_horno_anadir.py`) Las demas armas: pequeñas rebotan mas, dos dagas caen las dos, el arco suelta la flecha, el escudo se queda en el brazo.
- [ ] Sonido: el arma que da en el suelo (pesada para hacha y mandoble), en el fot. 6 de 14.

## Para el final (21/12, el jefe)
- [ ] MAS PEINADOS (hoy hay 10). Van colgados del hueso de la cabeza, asi que siguen solos las animaciones; los largos (melena, coleta) tendran que balancearse con el cuerpo (como la linea de la vaina).
- [ ] EL CUERPO DE MUJER: aun no hay. Con el mismo esqueleto para que valgan todas las animaciones, la ropa y las armaduras.
- Todo esto se hornea en la GRAFICA (personaje_gpu.py + sdf_gpu_personaje.py): con tantas combinaciones, en la CPU serian dias.
