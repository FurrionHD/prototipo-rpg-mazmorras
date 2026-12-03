# ============================================================
#  net.gd  (autoload "Net")
#  Capa de RED del juego: el NUCLEO de la sesion. Aqui viven la conexion (host/cliente sobre ENet),
#  el saludo, quien es cada peer y donde esta (_peers, lugar, avatares), el cupo de personajes y el
#  estado de los dueños de piso, que leen casi todos los temas. Ver docs/MULTIJUGADOR.md.
#
#  CADA TEMA EN SU ARCHIVO, colgado de Net como hijo con NOMBRE FIJO (sus RPC viajan por la ruta del
#  nodo, que es la misma en todas las maquinas: /root/Net/<Nodo>). Se llaman como Net.<tema>.<funcion>:
#    jugadores   net_jugadores.gd    lo que los demas ven de ti (posicion, pose, aspecto, farolillo...)
#    pisos       net_pisos.gd        expedicion, muerte, escaleras, dueño de piso, relevos y fotos
#    enemigos    net_enemigos.gd     altas, bajas y posiciones de los bichos del dueño del piso
#    peleas      net_peleas.gd       pedir/unirse/traspasar peleas y el espejo del combate
#    extraccion  net_extraccion.gd   extraer cadaveres con candado del dueño
#    suelo       net_suelo.gd        soltar y recoger objetos
#    recoleccion net_recoleccion.gd  vetas, agotados, nonces y respawn
#    jefes       net_jefes.gd        jefe caido, sellos y su vuelta por reloj
#    pesca       net_pesca.gd        el charco compartido
#    hogar       net_hogar.gd        bote, cofres, baul, reservas, encargos y roster del hogar
#    mapa        net_mapa.gd         la libreta del mundo (mapa y niebla)
#    partida     net_partida.gd      personajes por red, guardado y entrar a un mundo compartido
#    fotos       net_fotos.gd        las fotos de cara: una vez por maquina, por la red solo su huella
#
#  TRAMPA DE GDSCRIPT (costo 471 errores en una prueba headless): los diccionarios de NODOS
#  (_avatares, _drops, _enem_nodos) guardan referencias que pueden quedar LIBERADAS al cambiar de
#  escena. Asignar una instancia ya liberada a una variable TIPADA (`var a: Node = _avatares[id]`)
#  LANZA error en Godot 4. Hay que leerlas SIN TIPAR (`var a = ...`) y filtrar con
#  is_instance_valid(). Todas las lecturas de esos tres diccionarios siguen esa regla.
#
#  TRANSPORTE AISLADO: lo unico especifico de ENet vive en hostear()/unirse() (crear el
#  ENetMultiplayerPeer). Todo lo demas usa la API de alto nivel de Godot y es agnostico del
#  transporte: portarlo a Steam el dia de manana = cambiar esas dos funciones por crear/unir un
#  lobby con SteamMultiplayerPeer (misma ranura multiplayer.multiplayer_peer) y la UI de conexion.
# ============================================================

extends Node

# El canal de cada mensaje (ver net_canales.gd: por que va cada uno en el suyo).
const Canal := preload("res://scripts/net/net_canales.gd")

const PUERTO := 24567

# LOS CARRILES DEL BANCO (25/11, el jefe: "¿no pueden usar puertos diferentes para hacer varias a la vez?"): las pruebas de
# red se reparten en varios worktrees a la vez (tools/pasar_pruebas.py --carriles) y cada uno lleva su DESPLAZAMIENTO en
# DO_DESPL_PUERTO (1000, 2000...). Todo el juego sigue hablando de sus puertos de siempre (24567, la ranura de cada prueba,
# lo que publica la sala...); solo al ABRIR de verdad (hostear/unirse) se le suma. Asi dos carriles no se pisan. Fuera de
# las pruebas vale 0. El tunel de Steam conecta a un puerto REAL que abre el (no se desplaza): sus pruebas van en el carril 0.
static func puerto_fisico(p: int) -> int:
	return p + int(OS.get_environment("DO_DESPL_PUERTO")) if OS.has_environment("DO_DESPL_PUERTO") else p
const MAX_JUGADORES := 4
# CONEXIONES, que no es lo mismo que jugadores: ENet deja entrar de sobra (los que esperan en la puerta, los
# que se reconectan antes de que se note su caida) y el tope de humanos lo pone _saludar. Venia de cuando los
# trabajadores (Godot sin ventana por piso y por pelea, hasta la fase 2) tambien eran clientes ENet.
const MAX_CONEXIONES := 32

# VERSION DEL PROTOCOLO. Sube cuando cambia lo que viaja en el saludo (o lo que significa).
#
# Hace falta porque un desajuste de version entre dos builds NO da error: si el cliente llama a
# _saludar con menos parametros de los que el host declara, Godot DESCARTA el paquete en silencio y
# el que entra se queda para siempre en "Validando codigo...". Con esto, el host puede decirle lo que
# pasa; y si el que esta viejo es el host (y por tanto no conoce este campo), lo tapa el plazo del
# cliente (ver _PLAZO_SALUDO).
# 3: el paquete de impactos estrena los bits 20-30 con el sonido de la habilidad. Un build del 2
#    los lee como cero y oye el generico del estilo -- no revienta, pero se oye otra pelea.
# 4: el estilo pasa de 6 a 8 bits (cabian 64 y hacen falta 104: cada arma y cada habilidad del
#    jugador tienen dibujo propio). Peso, solo_dibujo y sonido se corren a la izquierda, asi que un
#    build del 3 lee MAL los cuatro campos: ve otro efecto, otro peso y otro sonido.
# 6: cada impacto pasa de CUATRO enteros a CINCO. El quinto es la semilla con la que se sortean la
#    version del fichero de sonido y su tono, para que el golpe suene identico en las dos pantallas
#    en vez de que cada maquina se saque la suya. Un build del 5 lee el paquete CORRIDO desde el
#    segundo impacto: victimas, daños y efectos inventados, y sin dar ni un error.
# 9: mensajes nuevos (lo descubierto del mundo, imbuir a otro jugador) y el tick de enemigos lleva de
#    quien es la pelea. Añadir @rpc corre los ids de los demas: un build del 8 se entenderia MAL.
# 10: net.gd se parte en temas (Net.<tema>) y llegan los trabajadores de piso. Los RPC cambian de nodo
#     (/root/Net/<Tema>), asi que un build del 9 no entiende casi nada de lo que le llega.
# 11: las peleas las ejecutan los TRABAJADORES DE PELEA (RPC nuevos en Net.peleas y en los trabajadores, el
#     saludo del trabajador lleva su pid) y el lote de desgaste trae uid, durabilidad y pasivas. Un build
#     del 10 montaria la pelea en su PC mientras el otro la espera en un trabajador.
# 12: el corcho de pesca viaja como modo (int: nada / visible / pescando) en vez de bool; los aliados de la
#     instantanea del combate llevan los numeros de su ficha de detalle.
# 13: la FORMACION comun (Net.formacion: _set_formacion, peticiones de mover) y las filas del roster del
#     hogar llevan pos_equipo y el aspecto de los que van en equipo.
# 14: el encargo se pide con el OBJETIVO por grupos ({grupo: %}) en vez de la lista de tipos, y su
#     informe trae cristales, dinero y rotos. Un build del 13 mandaria tipos que el host leeria mal.
# 15: el daño del paquete de impactos va x100 (antes x10: un build del 14 veria diez veces el daño); el
#     tick de enemigos trae un sexto campo (contador de embestidas); la instantanea del combate lleva el
#     registro como Array de frases nuevas + "logn" (antes un String con la cola) y hay RPC nuevos para
#     pedir el registro entero.
# 16: sacar del cofre del hogar (equipo y consumibles) lleva "vender" en sus RPC, para vender desde la
#     tienda. Un build del 15 no casaria los argumentos y la peticion se perderia.
# 17: RPC nuevo _set_semilla_pueblo (las cañas del muelle salen igual para todos). Un build del 16 no
#     lo conoce y el pueblo se le colocaria con su propia semilla.
# 18: RPC nuevo _set_hora_pueblo (el dia y la noche del pueblo, con la hora del host). Un build del 17 no
#     lo conoce y veria su propio cielo.
# 19: las filas del roster llevan el aspecto de TODOS sin la foto (imagen_huella) y las fotos van por
#     _subir_fotos / _set_fotos_roster. Un build del 18 no las conoce y veria a todos sin foto.
# 20: RPC nuevo _esperando_permiso (alguien nuevo en un mundo compartido espera a que le acepten). Un
#     build del 19 lo metia directo a crear personaje; añadir un @rpc ademas corre los ids de los demas.
#     (Fase 3, mismo dia y sin repartir aun: _te_piden_permiso / _respuesta_permiso para la sala.)
# 21: _saludar lleva el TOKEN de invitacion de Steam al final y hay un RPC nuevo, _registrar_invitacion.
#     Un build del 20 no los conoce: el invitado se quedaria esperando el "Aceptar" que ya no toca.
# 22 (27/09): el paquete de impactos lleva MARCA_LANZA (el gesto de lanzar un hechizo en el tactico) y las
#     peleas de la ARENA las ejecuta un trabajador de pelea. Un build del 26 leeria la marca como un golpe.
# 23 (28/09): las crias del Brote nacen con cuerpo en el mapa (net_peleas.pedir_cria y su respuesta).
# 24 (03/10): la peticion de turno (_tu_turno) lleva las PREPARACIONES hechas (Cargar no acaba el turno).
# 25 (06/10): las HUELLAS llevan mas clases de charco (los huecos, la nube al morir y las burbujas del slime pestilente:
#     CombatTactico.CLASES_HUELLA 13). Un build del 24 numeraria las huellas distinto y pintaria charcos donde no son.
# 26 (06/10): las HABILIDADES SE RETRASAN media barra (Combatant.retrasando, viaja en la "carga" del estado). Un build
#     del 25 las soltaria al instante en la pelea que lleve y pintaria "LISTA" en las que esperan.
# 27 (07/10): el ALBOROTO viaja con su CAUSANTE (net_pisos._pedir_alboroto: el de la pelea de un trabajador es del
#     humano que la abrio) y hay estilos de golpe nuevos (CombatFX.PROFUNDO_ANEMONA/HELADA). Un build del 26 no los conoce.
# 28 (07/10): fase 4 de la BD. _tu_jugador lleva DONDE ESTABAS (lugar y posicion) y hay _pedir_volver/_volver_no
#     (volver a tu piso al entrar), las fotos periodicas de los trabajadores (_dame_foto_viva/_foto_viva) y los
#     charcos de pesca van y vienen de la sala (net_pesca.charco_a_la_sala / _charcos_del_piso).
# 29 (07/10): fase 5 de la BD. Caidas a media pelea: _ident_caido (la sala dice quien era), _vuelve (vuelve y
#     recupera a sus personajes), _retoma_tu_pelea (su espejo), _desgaste_de_ausente / _desgaste_suelto.
# 30 (07/10): los mutantes del REY SLIME. Estado nuevo DECRETO (al final del enum), estilos de golpe CombatFX.REY_DECRETO
#     /REY_TRIBUTO (208/209), suelo SueloRoto.REY_ESQUIRLAS (104) y piezas de charco de estilo 9/10 (esquirlas clavadas y
#     pedazos). Un build del 29 no los conoce.
# 31 (08/10): el TALLER AL INSTANTE. El baul compartido ya no se presta entero con candado: viajan DELTAS
#     con PERMISO por accion (_pedir_permiso / _permiso_ok / _permiso_no) y _delta_al_host / _aplicar_delta; fuera
#     _pedir_taller, _taller_ok, _taller_no, _soltar_taller.
#     Tambien: las RUNAS en serializar_equipo, materiales de tipo RUNA y la Voluntad / ataques magicos de las fases 1-4.
# 32 (09/10): unirse a una pelea que lleva un trabajador: _union_redirigida (el que solo la espeja te manda al que la
#     ejecuta) y _union_reintenta (aun se esta montando). Y _devuelve_sobrantes (los bichos que el trabajador no tenia).
#     Y _impactos pasa a FIABLE (iba unreliable_ordered y se tiraba detras del ATB).
# 33 (09/10): pasillos un bloque mas anchos (TRAZADO 2: otra generacion de pisos) y los CUERPOS marcados de los enemigos
#     (EnemyData.cuerpo / centro_golpe / alcance_marcado: otra colision, otro alcance y otras huellas). Un build del 32
#     generaria otro piso y resolveria otros golpes.
# 34 (09/10): la instantanea de la pelea lleva el campo 11 (el ESCUDO DE AGUA del set Marea: lo que queda, su maximo y
#     los estados que ha parado), y quien lleva la pelea resuelve distinto la nube al morir (radio desde el borde) y las
#     pasivas de al recibir golpe (una tirada por accion).
# 35 (09/10): el desliz de una CRIA lanzada (Desliz.CRIA, el espejo la esconde y le pone su bola de baba), el piso que
#     simula la arena (_pedir_piso_arena / _piso_arena) y el alcance de los mutantes (crece con ellos).
# 36 (10/10): embestidas que recorren su linea entera (Desliz.EMBISTE = 6), los provocados en la instantanea y el
#     traspaso, sangrado/fuego del golpe real, y el enemigo que se aparta acaba fuera del area (otra resolucion).
# 37 (10/10): las BARRAS de cada grupo para el otro jugador (Net.jugadores _rel_barras / _set_barras).
# 38 (11/10): la pelea de otro vista desde fuera: el IMPACTO (quieto al golpe) y la ZONA (Net.jugadores _rel_impacto,
#     _impacto, _rel_zona, _zona).
# 39 (12/10): la ANIMACION y el GESTO de la habilidad viajan en el paquete de impactos (combat_espejo MARCA_ANIM).
# 40 (15/10): el BAUL, la BOLSA, la CARBONERA y los CRISTALES viajan CONTADOS (plan de optimizacion, fase 1A): un
#     dict por monton con su "n", no uno por unidad (_set_almacen, _mi_estado, la mudanza...). Un cliente de antes
#     leeria cada monton como una sola pieza.
# 41 (21/10): fase 2, etapa 2: la sala lleva todos los pisos; fuera los trabajadores de piso, traspasos y herederos.
# 42 (22/10): fuera los reenvios a un dueño de piso CLIENTE y sus relevos de vuelta (net_enemigos _rel_spawn/_rel_tick...,
#     net_peleas _rel_resultado/_rel_cria..., net_extraccion, net_pesca _rel_charco/_charco_guardar...): cambian los RPC.
# 46 (28/10): fase 2, etapa 5: fuera los RPC de unirse a una pelea que llevaba un trabajador (_union_redirigida,
#     _union_reintenta) y _devuelve_sobrantes.
# 47 (28/10): fase 3: la foto del charco va empaquetada (un Array con Packed*Array) en vez de un dict con una lista por pez.
# 48 (28/10): fase 3: _tick_enemigos va empaquetado (Packed*Array) y solo con los que cambian (todos, 1 vez por segundo).
# 49 (28/10): fase 3: _dame_tu_estado dice si la sala tiene base, y _mi_estado puede venir EN PARTES (solo lo cambiado).
# 50 (28/10): fase 3: el "suelo" del mapa viaja como mapa de bits ("suelo_bits", ver net_mapa.mapa_a_red).
# 51 (28/10): fase 3: los mensajes gordos van comprimidos (Net.zip: almacen, jugador, roster y cofre del hogar, estado,
#     alta, fichas, union y roster de pelea).
# 52 (28/10): fase 3: en la instantanea, las filas sin cambios van como null (Net.peleas.solo_filas_nuevas).
# 53 (29/10): las FOTOS por su tema (Net.fotos: _subir / _pedir / _foto, huella de 64 bits); fuera _subir_fotos y
#     _set_fotos_roster del hogar. Un build del 52 no pediria las fotos y veria a todos sin cara. Y el saludo, _listo,
#     _presentarse, _presentar_ajeno, _set_aspecto/_rel_aspecto y el grupo (_set_grupo/_rel_grupo, "comps") llevan la
#     HUELLA de la foto en vez del PNG. Y las fichas (net_partida ficha_a_dict: alta, _tu_jugador, _mi_estado y el doble
#     de las peleas) llevan "imagen_huella" en vez de "imagen".
# 54 (29/10): el BAUL ya no va en la entrada: se pide al abrir algo que lo lee (Net.hogar._quiero_baul) y sus cambios
#     solo van a quien lo tiene. Un build del 53 esperaria el baul al entrar y lo veria vacio.
# 55 (29/10): el saludo lleva el SELLO de la tabla de ids de la red (IdsRed): lo que viaja pasa a ser numeros de 16 bits
#     en vez de rutas .tres, y dos builds con distintos recursos tienen que rechazarse. La animacion del paquete de
#     impactos (MARCA_ANIM) va por el id de su habilidad en vez del nombre en UTF-8.
# 56 (29/10): las POSICIONES de los jugadores van empaquetadas (net_jugadores.empaquetar_estado, un PackedByteArray) y el
#     ATB tambien (combat_espejo.empaquetar_atb); los dos, solo si cambian (con un latido).
# 57 (29/10): la LIBRETA del mapa (_set_mapa_sesion, _pedir_fusion_mapa) va comprimida (net_mapa.libreta_a_red): un solo
#     argumento en vez de mapa y niebla. Un build del 56 descartaria el paquete en silencio y entraria sin mapa.
# 58 (29/10): CANALES por tema (net_canales.gd: control, combate, mundo, hogar, partida, fotos) y BARRERA en el guardado
#     (_dame_tu_estado, _mi_estado y _guardar_ahora llevan su numero). Un build del 57 lo espera todo por el 0, en
#     orden: con uno del 58 al otro lado, lo que dependiera de otro tema podria llegarle antes.
# 59 (29/10): fuera _pedir_mover, _pedir_cria y _cria_lista (de cuando la pelea la llevaba un jugador: ahora la lleva
#     siempre la sala, que mueve los bichos y hace nacer las crias ahi mismo). Un build del 58 los mandaria al vacio.
# 60 (29/10): el ASPECTO (_set_aspecto/_rel_aspecto: piezas y equipo), el GRUPO (_set_grupo/_rel_grupo) y las filas del
#     hogar (_mi_hogar, y solo si cambian) van comprimidos (Net.zip). Un build del 59 los descartaria: sin aspecto
#     ni compañeros de los demas.
# 61 (29/10): el SALTO puede ir sin victima (el Oportunista que salta a su sitio sin nadie: turno_mapa.deslices.pedir_salto_al_sitio)
#     y la magia que no pilla a nadie manda su efecto y su gesto con un golpe al aire. Un build del 60 no veria ninguno.
# 62 (30/10): las bolas de la Andanada caen sobre los enemigos de dentro y sus puntos viajan con su efecto (MARCA_PUNTOS
#     en el paquete de golpes). Un build del 61 no sabria leerlos.
# 63 (30/10): los mutantes de la rata: estado EN_SOMBRAS (el sigilo de verdad de la sombria), estilos de efecto RATA_*
#     211-216 y suelos RATA_* 105-109. Un build del 62 no sabria pintarlos.
# 64 (31/10): los mutantes del rey rata: estado FURIA_REY, estilos REY_LLAMADA 217 y REY_CAMPANAZO 218, y la cria que sale
#     de la grieta (desliz CRIA con golpes 2); y los del jabali: estados COLMILLOS_ROTOS y MUSGO_QUEMADO, estilos
#     JABALI_ESPORAS 219 y JABALI_REFLEJO 220. Un build del 63 no sabria pintarlos.
#     (02-03/11, mismo protocolo: no salio ningun .exe con el 64) Y los del trent: estados RESINADO 47, SAVIA_NEGRA 48,
#     PICOR 49 y PRINGADO 50 (puerta PUERTA_PRINGADO), el campo 12 de la instantanea (costra, costra_max, hinchazon:
#     la costra del Tocon, la capa de ambar del set Ambar y la garrapata), estilos TRENT_CHUPAR 221 y AMBAR_REVIENTA
#     222 y suelos TRENT_RESINA/TRENT_SAVIA/TRENT_GEISER/AMBAR_BOLA 110-113 (con el charco_estilo 11, la savia negra).
#   65 = (03/11) los mutantes de la araña: PARALISIS 51 y ENCAPULLADO 52, las cargas en el campo 12 de la instantanea y los estilos ARANA_* 223-226.
#   66 = (04/11) estados IMANTADO..ELITROS 53-59 (el escarabajo); el campo 13 de la instantanea (los estados: el maniqui del espejo los pinta) y la espera de la costra en el 12.
#   67 = (04/11) el conjuro cargado en el mapa: "punto" en el casteo de la ficha, en la respuesta a la frase, y 'apuntar' en _tu_frase y _tu_disparo.
#   68 = (05/11) los mutantes del ciempies (Dos mentes: UNA_CABEZA y sus cabezas en el espejo).
#   69 = (05/11) los de la Segadora: la HUELLA lleva el abanico (Forma.abanico y su angulo, dos floats mas: FLOATS_HUELLA
#     17) para que el Vendaval de cortes se vea en tres lineas en los espejos; el elemento VIENTO y su estado.
#   70 = (06/11) el REGISTRO agrupado: cada frase del log viaja con su grupo delante (combat_registro.codificar).
#   71 = (07/11) ANIMS_SUELTAS crece con los anim_basico de los enemigos (golpe_6_8...): el codigo negativo de
#     MARCA_ANIM ya no significa lo mismo en una 0.15.7.
#   72 = (09/11) los mutantes del micónido: estados INFECTADO 61 y FLORECIDO 62; la cria con mutacion (dar_cuerpo_a_cria); el florecido que era uno de los tuyos viaja en el roster con
#     la direccion de su muñeco (peer/cuerpo en vez de nid); las habilidades de enemigo ya no heredan el elemento de su
#     ficha (solo el basico): un espejo viejo calcularia otro daño.
#   73 = (10/11) la PROVOCACION de tu personaje florecido: la instantanea lleva en el campo 14 de cada uno de los tuyos
#     quien le tiene provocado (tu pantalla no deja apuntar a otro).
#   74 = (12/11) la polilla y sus mutantes: estados OJOS_INSOMNES 65 (la pasiva que se ve de la Polilla insomne) y
#     CONCENTRACION 66 (el set de runas), el rotulo de PASIVA (CombatReacciones.Reaccion.PASIVA, con el estado en el peso) y la
#     Polilla de luto (ficha nueva). Un build del 73 no sabria pintarlos.
#   75 = (18/11) los mutantes de la chupasimas: estados COSTRA_SANGRE 67 y SED_MANA 68 (sus pasivas a la vista), la costra
#     de sangre (la capa del Tocon que nace a 0 y no rebrota) y la variante 'costra' de sus hojas.
#   76 = (18/11) los mutantes del chillon: estados A_OSCURAS 69, BEBE_LUZ 70 y RACIMO 71 (viajan por su id en la
#        instantanea y en el roster).
#   77 = (18/11) el set Ecolocalizacion del chillon: "eco" en la fila de cada aliado del roster (en su turno, su espejo ve
#        y deja elegir a los enemigos En las sombras).
#   78 = (20/11) los mutantes del acechador: estado PACIENCIA 72 (Paciencia del cazador, su pasiva a la vista; viaja por su
#        id) y el acechador que se funde en las sombras al acabar cada turno suyo; MARCA_LUNA 73, FASES_LUNA 74 (la fase en
#        su magnitud) y LUZ_LUNA 75 del Cazador lunar.
#   79 = (20/11) el set Noche de luna del acechador: estado NOCHE_LUNA 76 (la fase del portador en su magnitud; viaja por
#        su id).
#   80 = (03/12) el arco y la ballesta: los 7 estados del final del enum y el margen para moverse, que viaja con el turno (_tu_turno).
const PROTOCOLO := 80

# Cuanto espera el cliente una respuesta al saludo antes de dar por hecho que no se entienden.
const _PLAZO_SALUDO := 5.0
const _REMOTE_PLAYER := preload("res://scripts/actors/player/remote_player.gd")

# ¿Hay una sesion de red en marcha? El resto del juego (player.gd) lo consulta para decidir si
# emite su posicion. En un jugador es false y NADA cambia.
var activo := false
var es_host := false

# ¿Esta sesion es de un MUNDO COMPARTIDO (un solo save que lleva dentro a todos, ver mundos.gd) o del
# LAN de siempre (cada uno trae su propia ranura)? Es el interruptor de todo lo nuevo, y va aparte de
# `activo` a proposito: el camino viejo tiene que seguir funcionando exactamente igual.
var mundo_compartido := false

# Solo HOST: quien es cada peer de verdad (peer_id -> Identidad.id). El peer_id se reasigna en cada
# conexion, asi que no sirve para reconocer a nadie entre sesiones; esto si.
var _identidades: Dictionary = {}
# Solo HOST: los que han saludado pero AUN NO ESTAN DENTRO, porque les falta tener personaje. Se
# guarda su lugar para admitirles cuando avisen. Ver _saludar / _listo.
var _en_la_puerta: Dictionary = {}

var _codigo := ""                  # codigo de sala que hay que casar para entrar
# LA LAN DE TU PARTIDA (fase 2, paso 5): la sala de una ranura entra con una contraseña que nadie escribe (sale de tu
# clave, ver Mundos.codigo_de_ranura). Para que entren tus amigos de casa, su dueño le da un codigo de LAN y la sala
# deja pasar tambien con ese. Vacio = cerrada a la LAN. Solo en la SALA.
var _codigo_lan := ""

# --- QUIEN es cada peer y DONDE esta (hito 3b) ---
# _peers guarda los DATOS de cada peer (aspecto, lugar, ultima pos): sobrevive a cambios de
# escena. _avatares guarda el NODO visual, que solo existe si el peer esta en MI MISMO LUGAR
# ("pueblo" o "piso:N") y muere con la escena; se reconstruye desde _peers al viajar.
var _peers: Dictionary = {}        # peer_id -> {"color","metal","nombre","lugar","pos","comps"}
var _avatares: Dictionary = {}     # peer_id -> nodo RemotePlayer (solo peers de mi lugar)
# Sus ACOMPAÑANTES (hito 5.4): peer_id -> Array de cuerpos. Reusan remote_player.gd, que ya es un
# cuerpo del grupo "aliado": asi los bichos tambien pueden perseguirlos y saltarles encima, y la
# pelea se le empuja a su dueño por la meta peer_id, igual que con el cuerpo del jugador.
var _avatares_comp: Dictionary = {}
var _mi_lugar := "pueblo"          # donde estoy YO: "pueblo" o "piso:N"

# Semilla del mundo del HOST (solo la usa el cliente; en el host vale 0 = usa la suya).
# NUNCA se escribe en Game.semilla_mundo del cliente: esa es de SU save.
var semilla_host: int = 0

# ÉPOCA de la mazmorra de ESTA sesion (ver Game.reloj_pisos.epoca_mazmorra): decide QUE material y QUE pez sale
# en cada sitio. La pone el host y la tienen TODOS igual, o el invitado veria otra especie en el
# mismo charco y otro sub-tier en la misma veta.
#
# Viaja en _entrar_ok, junto al resto del estado de expedicion (agotados, sellos de jefe), porque es
# exactamente eso: estado de la expedicion. NO cambia al subir al pueblo —la mazmorra persiste—,
# solo cuando caeis todos (_olvidar_expedicion), que es el equivalente en sesion de olvidar_mazmorra.
# Un 0 significa "aun no me la han dicho": Game.reloj_pisos.epoca_actual cae entonces a la local.
var epoca_sesion: int = 0

# LA SEMILLA DEL PUEBLO de la sesion (ver Game.reloj_pisos.semilla_pueblo). La tiene el HOST: la estrena con la suya
# al primer invitado, la renueva cada vez que alguien baja a la mazmorra (Net.pisos._conceder_entrada) y
# la manda a todos. 0 = aun no ha llegado (el pueblo usa la local mientras tanto).
var semilla_pueblo: int = 0


# El surtido de la tienda manda el MUNDO DEL HOST: si el tiene la T2 abierta (Rey Slime muerto),
# ambos la ven. Llega en el handshake; no cambia en sesion (los enemigos estan apagados en multi,
# asi que el host no mata bosses mientras jugais).
var tienda_t2_host: bool = false

# ATAJOS por piso del MUNDO DEL HOST (los jefes que el ha matado). Misma regla que la tienda T2:
# estas en SU mundo, asi que sus accesos abiertos existen para todos. Llega en el handshake y se
# UNE con los tuyos en Game.reloj_jefes.pisos_desbloqueados() -- lo que abras en sesion (ver _boss_caido) se
# apunta ya en el Game de cada uno, asi que no hace falta re-difundir esta lista.
var pisos_host: Array = []

# --- EXPEDICION compartida (hito 3b; el host es la autoridad) ---
# El PRIMERO que entra la abre; el ULTIMO que sale la cierra (y se olvida, como en solitario).
# Mientras quede alguien dentro, la mazmorra vive: puedes salir a vender y volver.
var expedicion_abierta := false    # solo fiable en el host

# --- PISOS INDEPENDIENTES y DUEÑO DE PISO (hito 5.2) -----------------------------------------
# Cada uno anda por el piso que quiera: el piso de cada cual vive en _peers[id]["lugar"]
# ("piso:N"), NO en un escalar de sesion. Las escaleras te mueven solo a TI.
#
# Como cada maquina solo puede simular UN piso (el suyo: Game.current_floor, el grupo
# "dungeon_floor" y los grupos enemy/corpse son globales del arbol), la simulacion se reparte:
# cada piso tiene UN DUEÑO, que es quien corre la IA/spawns alli y replica sus bichos. Estar solo
# en un piso = ser su dueño; si coincidis, manda uno y el otro espeja.
var _dueno_piso: Dictionary = {}   # piso:int -> peer_id que lo simula (SOLO host)
# peer_id -> piso al que se le CONCEDIO viajar y aun no ha anunciado su lugar (SOLO host). Construir
# un piso lleva segundos y el lugar solo llega al acabar: sin esto, si otro bajaba en esa ventana el
# host no veia al viajero en el piso y nombraba DOS dueños (cada uno con sus bichos, sin verse).
var _viajando: Dictionary = {}
var _peleando := false             # ¿estoy en un combate ahora mismo? (se difunde: ver avisar_combate)

# FOTO de los pisos sin nadie dentro: el piso se congela tal cual (bichos y cadaveres) y se
# restaura al volver, como en solitario. Vive en la SESION (host), no en el save de nadie: asi las
# dos maquinas no divergen y el save del cliente sigue sin tocarse.
var _fotos_piso: Dictionary = {}   # piso:int -> {"enemigos": [...]} (SOLO host)
# Y la de los pisos que AHORA estan vivos en la sala, sacada cada poco (net_pisos, SEG_FOTOS_VIVAS): no
# se usa para jugar (el piso sigue vivo), solo para GUARDARLA. Si la sala se cierra de
# golpe, el mundo vuelve con esos pisos como estaban hace unos segundos (fase 4 de la BD).
var _fotos_vivas: Dictionary = {}  # piso:int -> foto (SOLO host)
# Donde estaba cada jugador del mundo al guardarse (identidad -> {lugar, pos}): para devolverle a su
# sitio al volver a entrar (Net.partida._tu_jugador / Net.pisos._pedir_volver). Lo siembra la sala.
var _posiciones: Dictionary = {}

# --- CUPO de personajes en sesion: maximo 4 EN TOTAL entre todos los humanos ---
# 2 humanos -> principal + 1 acompanante cada uno; 3 -> host con 1 acompanante, invitados solos;
# 4 -> todos solos. Los que sobran se van SOLOS al hogar y VUELVEN solos al irse gente o cerrar.
var _apartados: Array = []         # PersonajeData que el cupo mando al hogar, en su orden
# Cuantos HUMANOS hay en la sesion. Lo cuenta el HOST (es el unico que ve a todos: en la
# topologia estrella de Godot los clientes no se ven entre si, solo al host) y lo DIFUNDE. Un
# cliente jamas puede deducirlo de su _peers (que solo tiene al host).
var _num_humanos := 1
var _dentro: Dictionary = {}       # peer_id -> true: quienes estan en la mazmorra (host)
# peer_id -> true: quienes han CAIDO y todavia no han vuelto a bajar (host). Es la cuenta de "¿habeis
# muerto todos?", que es lo unico que olvida la mazmorra compartida (ver _registrar_muerte). Se le
# borra la marca al que vuelve a entrar: ha vuelto a la pelea.
var _muertos: Dictionary = {}

# LA SALA SIN NUBE (fase 5 de la BD): si la sala no puede hablar con la nube, el mundo no se puede guardar
# fuera de su disco y el arrendamiento corre. Se PAUSA a todos ("Sin conexión, reconectando…") hasta que
# vuelva; lo jugado mientras tanto ya estaba en su disco y sube en cuanto hay red.
var pausa_red := false
const TEXTO_PAUSA_RED := "Sin conexión con la nube. Reconectando…"


func _pausa_por_nube(hay_red: bool) -> void:
	if not (activo and es_host and mundo_compartido):
		return
	_pausa_red(not hay_red)
	_pausa_red.rpc(not hay_red)


@rpc("authority", "call_remote", "reliable", Canal.CONTROL)
func _pausa_red(on: bool) -> void:
	if pausa_red == on:
		return
	pausa_red = on
	Game.modales._refrescar_pausa()
	if soy_sala:
		return
	if on:
		Cargando.mostrar(TEXTO_PAUSA_RED)
	else:
		Cargando.ocultar()


# CON UN SOLO HUMANO SE JUEGA COMO EL SOLO DE SIEMPRE (fase 2, 20/10: toda partida va por la sala, tambien la de
# uno). En solitario un menu congelaba el arbol entero, y una pelea congelaba el mapa (no nacia ni se movia nadie
# mientras peleabas). Por la sala eso pasa en otros procesos, asi que lo decide ella y lo reparte:
#   0 = nada parado;
#   1 = el MAPA quieto (el unico humano esta peleando): la sala para sus pisos; la pelea, que va en
#       PROCESS_MODE_ALWAYS, sigue;
#   2 = TODO quieto (el unico humano tiene un menu abierto): ademas la pelea para su barra (combat._process) y el
#       juego del humano se pausa como en solitario.
# Desde el segundo humano, siempre 0: el mundo es de todos y tu menu es asunto tuyo (el multi de siempre).
const PAUSA_SOLO_MAPA := 1
const PAUSA_SOLO_TODO := 2
var pausa_solo := 0
# EN EL CLIENTE: lo ultimo que le conte a la sala de mis pantallas ([menu, pelea]), para no repetirlo.
var _mis_modales: Array = []
# EN LA SALA: peer -> [menu, pelea] de cada humano.
var _modales_de: Dictionary = {}


# EN EL CLIENTE: lo llama Game.modales._refrescar_pausa cada vez que se abre o cierra algo. Solo habla si ha cambiado.
func avisar_modales() -> void:
	if not activo or es_host or multiplayer.multiplayer_peer == null:
		_mis_modales = []
		return
	if multiplayer.multiplayer_peer.get_connection_status() != MultiplayerPeer.CONNECTION_CONNECTED:
		return
	var ahora: Array = [Game.modales.menu_de_jugador_abierto(), Game.modales.hay_modal_de(Game.menus_juego.Modal.COMBATE)]
	if ahora == _mis_modales:
		return
	_mis_modales = ahora
	print("[multi] a la sala: menu=%s pelea=%s %s" % [ahora[0], ahora[1],
		str(Game.modales._modal_stack.map(func(m): return [m["tipo"], str(m["fuente"])]))])
	_estado_modales.rpc_id(1, ahora[0], ahora[1])


@rpc("any_peer", "call_remote", "reliable", Canal.CONTROL)
func _estado_modales(menu: bool, pelea: bool) -> void:
	if not (es_host and soy_sala):
		return
	_modales_de[multiplayer.get_remote_sender_id()] = [menu, pelea]
	_revisar_pausa_solo()


# EN LA SALA: recalcula el nivel y lo reparte si ha cambiado. Se mira al llegar un aviso y al entrar o irse alguien.
func _revisar_pausa_solo() -> void:
	if not (es_host and soy_sala):
		return
	var n := 0
	var humanos: Array = []
	for pid in _peers:   # los registrados: el que se esta yendo ya no esta
		humanos.append(pid)
	if humanos.size() == 1:
		var m: Array = _modales_de.get(humanos[0], [false, false])
		if m[0]:
			n = PAUSA_SOLO_TODO
		elif m[1]:
			n = PAUSA_SOLO_MAPA
	if n == pausa_solo:
		return
	print("[sala] pausa de solo: %d -> %d" % [pausa_solo, n])
	pausa_solo = n
	_pausa_solo.rpc(n)
	# Los pisos los lleva la sala (etapa 2): se paran aqui mismo.
	if servidor != null:
		servidor.pausar(n != 0)


# --- ABRIR TU PARTIDA A LA LAN (paso 5) ---------------------------------------------------------
# EN EL CLIENTE (el menu de LAN): le pido a mi sala que deje entrar con 'codigo'. La respuesta llega como un
# estado_cambiado (lo pinta el panel). Vacio = cerrarla.
func abrir_lan(codigo: String) -> void:
	if not activo or es_host or multiplayer.multiplayer_peer == null:
		return
	_pedir_abrir_lan.rpc_id(1, codigo)


@rpc("any_peer", "call_remote", "reliable", Canal.CONTROL)
func _pedir_abrir_lan(codigo: String) -> void:
	if not (es_host and soy_sala):
		return
	var quien := multiplayer.get_remote_sender_id()
	# Solo el DUEÑO de la partida: un amigo que ya esta dentro no puede cambiarle la puerta.
	if String(_identidades.get(quien, "")) != Game.partidas.sala_dueno:
		_lan_respuesta.rpc_id(quien, false, [], "Solo quien abrió la partida puede abrirla a la LAN.")
		return
	_codigo_lan = codigo
	print("[sala] %s a la LAN" % ("ABIERTA" if codigo != "" else "cerrada"))
	_lan_respuesta.rpc_id(quien, codigo != "", Nube.direcciones_locales(), "")


@rpc("authority", "call_remote", "reliable", Canal.CONTROL)
func _lan_respuesta(abierta: bool, direcciones: Array, motivo: String) -> void:
	lan_abierta = abierta
	if motivo != "":
		estado_cambiado.emit(motivo)
	elif not abierta:
		estado_cambiado.emit("Tu partida ya no admite a nadie más por la LAN.")
	elif direcciones.is_empty():
		estado_cambiado.emit("Partida abierta a la LAN, pero no se encuentra tu IP: búscala en tu PC (ipconfig).")
	else:
		estado_cambiado.emit("Partida abierta a la LAN. Tus amigos pueden unirse a %s con tu código." % " o ".join(
			direcciones.map(func(d): return String(d))))


# EN EL CLIENTE: lo ultimo que dijo mi sala de la LAN (lo pinta el panel).
var lan_abierta := false


@rpc("authority", "call_remote", "reliable", Canal.CONTROL)
func _pausa_solo(n: int) -> void:
	if pausa_solo == n:
		return
	pausa_solo = n
	Game.modales._refrescar_pausa()


# El panel de conexion se suscribe para pintar "Conectado / Rechazado / Host caido...".
signal estado_cambiado(texto: String)
# La semilla del pueblo ha cambiado (ver Game.reloj_pisos.semilla_pueblo): el pueblo vuelve a colocar sus cañas.
signal semilla_pueblo_cambiada()
# El host ha contestado a un pedir_guardar_todos (corre en el invitado). Lo espera el "Guardar y salir"
# del invitado para no cortar antes de que su estado haya llegado y se haya escrito.
signal guardado_respondido(ok: bool)

# Se emite cuando cambia CUALQUIER estado compartido del hogar (bote, cofre, baul de materiales):
# los menus del pueblo abiertos se re-dibujan al oirlo (hoy la UI solo se refresca por accion
# propia; en multi el OTRO puede cambiar el estado y hay que enterarse).
signal hogar_cambiado()
# Una venta desde el cofre del hogar ya cobrada (en multi llega tarde: la concede el host). La escucha
# la tienda para decir lo que has cobrado.
signal venta_cofre(texto: String)

# ¿Soy un CLIENTE en sesion? (uso el almacen del host via mirror). El host y el modo un jugador
# usan Game.* directo.
# LOS MENSAJES GORDOS, COMPRIMIDOS (fase 3, 28/10). El almacen (~112 KB), el jugador al entrar (~85 KB), el roster del
# hogar, el cofre, las fichas y el roster de una pelea (10-20 KB) y la libreta del mapa (net_mapa.libreta_a_red) son
# diccionarios con las mismas claves repetidas cientos de veces: con ZSTD se quedan en una fraccion. Solo esos: los ticks pequeños no ganan nada. Va como
# [tamaño, bytes]; al deshacerlo hay TOPE de tamaño, que un paquete raro no haga reservar memoria sin fin.
# Y CON IDS (29/10): cada "ruta" de lo comprimido viaja como su numero (IdsRed.a_red) y vuelve a ruta al deshacerlo.
# Solo se usa para la red: lo que se guarda en disco no pasa por aqui.
const ZIP_TOPE := 16 * 1024 * 1024

static func zip(v) -> Array:
	var b: PackedByteArray = var_to_bytes(IdsRed.a_red(v))
	return [b.size(), b.compress(FileAccess.COMPRESSION_ZSTD)]


static func unzip(z: Array):
	if z.size() != 2 or not (z[1] is PackedByteArray) or int(z[0]) <= 0 or int(z[0]) > ZIP_TOPE:
		return null
	var b: PackedByteArray = (z[1] as PackedByteArray).decompress(int(z[0]), FileAccess.COMPRESSION_ZSTD)
	return IdsRed.de_red(bytes_to_var(b)) if b.size() == int(z[0]) else null


static func unzip_dict(z: Array) -> Dictionary:
	var v = unzip(z)
	return v if v is Dictionary else {}


static func unzip_array(z: Array) -> Array:
	var v = unzip(z)
	return v if v is Array else []


func _soy_cliente() -> bool:
	return activo and not es_host


# DONDE ESTA ahora el cuerpo de ese peer en MI escena, o Vector2.INF si no lo tengo. Con 0 ("yo")
# devuelve INF y quien pregunte usa mi jugador. Lo usa el brote del alboroto para reventar la pared delante de
# quien ha hecho el ruido.
func posicion_de_peer(peer: int) -> Vector2:
	var a = _avatares.get(peer) if peer != 0 else null   # sin tipar: puede estar liberado
	if a != null and is_instance_valid(a):
		return (a as Node2D).global_position
	return Vector2.INF


# LOS QUE ESTAN AHORA EN 'lugar' (solo la sala los sabe todos). A ellos, y solo a ellos, van los sucesos de ese sitio
# (un drop, un enemigo nuevo, un cadaver, una veta picada): a los de otro piso no les sirven de nada. Y no se pierde
# nada al llegar: quien cambia de sitio avisa ANTES (anunciar_lugar) de pedir lo que hay alli (el suelo y los enemigos,
# por el mismo canal), y las vetas y sus nonces le llegan con el viaje (_viaje_ok / _entrar_ok).
# Y LOS QUE VAN DE CAMINO (_viajando, desde que la sala les concede el viaje hasta que llega su _rel_lugar): sin ellos,
# lo que pasara en el piso nuevo en ese rato no le llegaria a nadie que lo vaya a ver. Lo que les llega antes de tener
# el piso montado se apunta (las vetas) o se rehace con lo que piden al llegar (el suelo, los enemigos).
func peers_en(lugar: String) -> Array:
	var piso: int = int(lugar.substr(5)) if lugar.begins_with("piso:") else -1
	var out: Array = []
	for id in _peers:
		if String(_peers[id].get("lugar", "")) == lugar or (piso >= 0 and int(_viajando.get(id, -1)) == piso):
			out.append(id)
	return out


# DIAGNOSTICO: cuantos mensajes me han llegado POR LA RED de un sitio que no llevo (un drop, un enemigo, una veta de
# otro piso). Con peers_en tiene que quedarse quieto mientras no viajo (lo mira prueba_town_dos_pisos).
var de_otro_sitio: int = 0

func contar_de_otro_sitio() -> void:
	if multiplayer.get_remote_sender_id() != 0:   # las llamadas locales (la sala a si misma) no cuentan
		de_otro_sitio += 1


# Quien simula ese lugar (0 = nadie). Solo el host lo sabe.
func _dueno_de(lugar: String) -> int:
	if not lugar.begins_with("piso:"):
		return 0
	return _dueno_piso.get(int(lugar.substr(5)), 0)


# Aviso corto en MI pantalla (el HUD es local: los avisos no se replican).
func _toast(texto: String) -> void:
	print("[toast] ", texto)   # tambien al registro: las pruebas miran que no salga un aviso que no toca
	var hud: Node = get_tree().get_first_node_in_group("hud")
	if hud != null and hud.has_method("mostrar_toast"):
		hud.mostrar_toast(texto)
	else:
		print("[net] ", texto)


# Acuse de recibo DISCRETO, en la esquina de abajo. Para lo rutinario (el autoguardado salta cada
# minuto): un cartelon en mitad de la pantalla cada 60 segundos era insufrible.
func _aviso_esquina(texto: String) -> void:
	var hud: Node = get_tree().get_first_node_in_group("hud")
	if hud != null and hud.has_method("mostrar_aviso_esquina"):
		hud.mostrar_aviso_esquina(texto)
	else:
		print("[net] ", texto)

# Se emite cuando cambia CUALQUIER reserva: los menus de profesion abiertos se redibujan para que el
# "disponible" del otro baje/suba en vivo.
signal reservas_cambiadas()


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS   # la red sigue sondeando aunque un menu pause mi arbol
	multiplayer.peer_connected.connect(_on_peer_connected)
	multiplayer.peer_disconnected.connect(_on_peer_disconnected)
	Nube.conexion_nube.connect(_pausa_por_nube)
	multiplayer.connected_to_server.connect(_on_connected_to_server)
	multiplayer.connection_failed.connect(_on_connection_failed)
	multiplayer.server_disconnected.connect(_on_server_disconnected)
	# LOS TEMAS DE LA RED, cada uno en su archivo (ver la cabecera de cada uno). Cuelgan con NOMBRE FIJO: sus RPC
	# viajan por la ruta del nodo, que tiene que ser la misma en todas las maquinas.
	# Los CANALES (y su barrera), antes que nadie: los demas mandan por ellos.
	canales = NetCanales.new()
	canales.name = "Canales"
	add_child(canales)
	# Las FOTOS las primeras: otros temas se enganchan a su señal al montarse.
	fotos = NetFotos.new()
	fotos.name = "Fotos"
	add_child(fotos)
	fotos.llegada.connect(_on_foto_llegada)
	pesca = NetPesca.new()
	pesca.name = "Pesca"
	add_child(pesca)
	jugadores = NetJugadores.new()
	jugadores.name = "Jugadores"
	add_child(jugadores)
	pisos = NetPisos.new()
	pisos.name = "Pisos"
	add_child(pisos)
	partida = NetPartida.new()
	partida.name = "Partida"
	add_child(partida)
	mapa = NetMapa.new()
	mapa.name = "Mapa"
	add_child(mapa)
	jefes = NetJefes.new()
	jefes.name = "Jefes"
	add_child(jefes)
	recoleccion = NetRecoleccion.new()
	recoleccion.name = "Recoleccion"
	add_child(recoleccion)
	hogar = NetHogar.new()
	hogar.name = "Hogar"
	add_child(hogar)
	formacion = NetFormacion.new()
	formacion.name = "Formacion"
	add_child(formacion)
	peleas = NetPeleas.new()
	peleas.name = "Peleas"
	add_child(peleas)
	extraccion = NetExtraccion.new()
	extraccion.name = "Extraccion"
	add_child(extraccion)
	enemigos = NetEnemigos.new()
	enemigos.name = "Enemigos"
	add_child(enemigos)
	suelo = NetSuelo.new()
	suelo.name = "Suelo"
	add_child(suelo)
	tunel = Tunel.new()
	tunel.name = "Tunel"
	add_child(tunel)
	invitaciones = Invitaciones.new()
	invitaciones.name = "Invitaciones"
	add_child(invitaciones)
	# LA SALA (fase 3): el nodo solo existe en ese proceso.
	var args_sala: PackedStringArray = _SALA.argumentos()
	if not args_sala.is_empty():
		sala = _SALA.new()
		sala.name = "Sala"
		add_child(sala)
		sala.arrancar.call_deferred(args_sala)


# --- LOS TEMAS, cada uno en su archivo ---
const NetPesca = preload("res://scripts/net/net_pesca.gd")
const NetJugadores = preload("res://scripts/net/net_jugadores.gd")
const NetPisos = preload("res://scripts/net/net_pisos.gd")
const NetPartida = preload("res://scripts/net/net_partida.gd")
const NetMapa = preload("res://scripts/net/net_mapa.gd")
const NetJefes = preload("res://scripts/net/net_jefes.gd")
const NetRecoleccion = preload("res://scripts/net/net_recoleccion.gd")
const NetHogar = preload("res://scripts/net/net_hogar.gd")
const NetFormacion = preload("res://scripts/net/net_formacion.gd")
const NetPeleas = preload("res://scripts/net/net_peleas.gd")
const NetExtraccion = preload("res://scripts/net/net_extraccion.gd")
const NetEnemigos = preload("res://scripts/net/net_enemigos.gd")
const NetSuelo = preload("res://scripts/net/net_suelo.gd")
const NetFotos = preload("res://scripts/net/net_fotos.gd")
const NetCanales = preload("res://scripts/net/net_canales.gd")
var pesca: NetPesca = null
var jugadores: NetJugadores = null
var pisos: NetPisos = null
var partida: NetPartida = null
var mapa: NetMapa = null
var jefes: NetJefes = null
var recoleccion: NetRecoleccion = null
var hogar: NetHogar = null
var formacion: NetFormacion = null
var peleas: NetPeleas = null
var extraccion: NetExtraccion = null
var enemigos: NetEnemigos = null
var suelo: NetSuelo = null
var fotos: NetFotos = null
var canales: NetCanales = null

# --- LA SALA (ver sala.gd) ---
const _SALA = preload("res://scripts/net/sala.gd")
var sala: Node = null
# LOS PISOS DE LA SALA (fase 2, etapa 2): solo en el proceso de la sala, que es la dueña de todos (servidor_pisos.gd).
var servidor: Node = null
# ¿Soy YO la sala (el Godot sin ventana que tiene el mundo abierto y no es ningun jugador)?
var soy_sala := false

# --- EL TUNEL POR STEAM (ver tunel_steam.gd) ---
# Siempre colgado y quieto ("" de modo) hasta que alguien se une por Steam o la sala lo abre. Por
# debajo de ENet: el resto de la red no sabe si hay tunel.
const Tunel = preload("res://scripts/net/tunel_steam.gd")
var tunel: Tunel = null
# Invitar amigos por Steam y atender cuando te invitan (ver invitaciones_steam.gd).
const Invitaciones = preload("res://scripts/net/invitaciones_steam.gd")
var invitaciones: Invitaciones = null

# --- ARRANQUE (lo unico especifico de ENet) -------------------------------------------------

# ¿Estoy en el pueblo? Las sesiones SOLO se abren/unen desde alli: montar una sesion con la
# mitad de la gente ya metida en una mazmorra de otro mundo es un nido de estados imposibles.
func _en_el_pueblo() -> bool:
	var esc: Node = get_tree().current_scene
	return esc != null and esc.scene_file_path.contains("town")


# ABRIR LA SESION. Solo la abre LA SALA, desde su escena vacia (etapa 2-bis, paso 7; desde el 21/10 sin excepciones: las
# pruebas que hosteaban en su proceso van ya por la sala): el juego del humano nunca hace
# de anfitrion, entra en su sala como un jugador mas.
func hostear(codigo: String, puerto: int = PUERTO) -> int:
	if not soy_sala:
		estado_cambiado.emit("La sesión la abre la sala.")
		return ERR_UNAVAILABLE
	var peer := ENetMultiplayerPeer.new()
	var err := peer.create_server(puerto_fisico(puerto), MAX_CONEXIONES)
	if err != OK:
		estado_cambiado.emit("No se ha podido abrir la partida (¿está ocupado el puerto %d?)" % puerto)
		return err
	multiplayer.multiplayer_peer = peer
	_codigo = codigo
	activo = true
	es_host = true
	# Si lo que tengo abierto es un mundo compartido, esta sesion lo es (lo consulta medio net.gd).
	mundo_compartido = Mundos.abierto != ""
	mapa._sembrar_mapa_sesion()    # el mapa de la sesion arranca siendo el MIO: se juega en mi mundo
	# Y la MAZMORRA VIVA del mundo, como quedo al guardarse (pisos congelados, suelo, jefes...).
	if mundo_compartido:
		pisos.sembrar_sesion(Game.partidas.sesion_guardada)
	Game.modales._refrescar_pausa()   # regimen multi: los menus dejan de pausar el arbol
	estado_cambiado.emit("Partida abierta. Esperando a que se unan...")
	return OK


# compartido = me uno a un MUNDO COMPARTIDO: mi personaje vive alli y me lo dara el host, asi que
# entro DESDE EL MENU y no desde un pueblo mio (no tengo partida cargada, ni tiene que haberla).
# 'reintento' = como repetir la entrada si se atasca (ver fase_entrada); sin el, se repite esta misma llamada. La de
# Steam pasa el suyo: tiene que volver a abrir el tunel.
func unirse(ip: String, codigo: String, puerto: int = PUERTO, compartido := false,
		reintento: Callable = Callable()) -> int:
	if not compartido and not _en_el_pueblo():
		estado_cambiado.emit("Solo puedes unirte a una sala desde el pueblo.")
		return ERR_UNAVAILABLE
	var peer := ENetMultiplayerPeer.new()
	var err := peer.create_client(ip, puerto_fisico(puerto))
	if err != OK:
		estado_cambiado.emit("No se ha podido conectar con %s" % ip)
		return err
	multiplayer.multiplayer_peer = peer
	_codigo = codigo
	activo = true
	es_host = false
	# Antes de que llegue la conexion: _on_connected_to_server lo consulta para no congelar un mundo
	# propio que no existe ni presentarse con un personaje que todavia no tengo.
	mundo_compartido = compartido
	Game.modales._refrescar_pausa()   # regimen multi: los menus dejan de pausar el arbol
	if reintento.is_valid():
		_reintento = reintento
	else:
		_reintento = func() -> bool: return unirse(ip, codigo, puerto, compartido) == OK
	if not _en_reintento:
		_reintentada = false   # una entrada nueva trae su reintento
	fase_entrada("conectando")
	estado_cambiado.emit("Conectando con %s..." % ip)
	return OK


func desconectar() -> void:
	invitacion_saludo = ""
	_fase_entrada = ""
	_vigilancia += 1   # los plazos que queden en marcha ya no cortan nada
	_reintento = Callable()
	if es_host:
		_invitaciones.clear()
	for id in _avatares.keys():
		var a = _avatares[id]
		if is_instance_valid(a):
			a.queue_free()
	_avatares.clear()
	for id in _avatares_comp.keys():
		jugadores._quitar_companeros(id)
	_avatares_comp.clear()
	# Los NODOS de los drops se quedan en el mundo como pickups locales normales (con
	# Net.activo=false el net_id deja de importar y F los coge por la rama de siempre). Solo se
	# vacian los registros. En el pueblo nada persiste, asi que el riesgo de duplicado tras una
	# desconexion es anecdotico y asumido (ver docs/MULTIJUGADOR.md).
	suelo._suelo.clear()
	suelo._drops.clear()
	# Enemigos: el host deja de simularlos por red; los cuerpos remotos del cliente se van (en el
	# pueblo no hay bichos, y al desconectar el cliente vuelve a su mundo sin sesion).
	for id in enemigos._enem_nodos.keys():
		var e = enemigos._enem_nodos[id]
		if is_instance_valid(e):
			e.retirar()
	enemigos._enem_nodos.clear()
	enemigos._enemigos.clear()
	peleas._enem_ocupados.clear()
	extraccion._extrayendo.clear()
	extraccion._extraccion_pidiendo = false
	enemigos._enem_next_id = 1
	enemigos._enem_acum = 0.0
	_peers.clear()
	_dentro.clear()
	_muertos.clear()
	recoleccion._vetas_ocupadas.clear()
	recoleccion._agotados_sesion.clear()
	recoleccion._nonces_sesion.clear()
	hogar._roster_ajeno.clear()
	hogar._hogar_sucio = false
	fotos.olvidar_sesion()
	canales.olvidar_sesion()
	hogar._olvidar_baul()
	hogar._hash_difundido.clear()   # lo que se difundio en esta sesion (ver net_hogar._cambio)
	epoca_sesion = 0
	semilla_pueblo = 0
	CicloDia.desfase = 0.0      # sin sesion, la hora vuelve a ser la de este PC
	jefes._bosses_sello.clear()
	expedicion_abierta = false
	_dueno_piso.clear()
	_viajando.clear()
	_fotos_piso.clear()
	_fotos_vivas.clear()
	_posiciones.clear()
	if pausa_red:
		_pausa_red(false)
	pausa_solo = 0   # el _refrescar_pausa de abajo lo aplica
	_codigo_lan = ""
	_mis_modales = []
	_modales_de.clear()
	lan_abierta = false
	Game.materiales_taller.vistos_mundo.clear()   # lo descubierto por los demas era de la sesion, no mio
	_peleando = false
	peleas._pelea_id = 0
	peleas._pelea_participantes.clear()
	peleas._dobles.clear()
	peleas._pelea_sigo = 0
	peleas._pelea_anfitrion = 0
	peleas._mis_en_pelea.clear()
	peleas._mis_huecos.clear()
	peleas._desgaste_pendiente = false   # se cae la sesion: ese lote ya no va a llegar nunca
	semilla_host = 0
	tienda_t2_host = false
	pisos_host.clear()
	# La libreta de la sesion era del mundo del HOST: se va con la sesion. Al invitado le vuelve la
	# suya intacta (nunca se toco Game.mapa_snapshot ni su mazmorra_persistente).
	mapa._mapa_sesion.clear()
	mapa._vistas_sesion.clear()
	# Restaurar MI baul de materiales si lo habia guardado al entrar de cliente (no perder nada).
	# En un MUNDO COMPARTIDO no hay nada que restaurar: el invitado no aparto ningun baul al entrar
	# porque no trae mundo propio (ver _on_connected_to_server). Volcarle aqui un `_almacen_solo`
	# vacio le borraria el baul del mundo en el que acaba de jugar.
	if hogar._almacen_guardado and not mundo_compartido:
		Game.baul.vaciar()
		Game.baul.anadir_lista(hogar._almacen_solo)
	if hogar._almacen_guardado:
		hogar._almacen_guardado = false
		hogar._almacen_solo = []
	# La foto de MI mundo al entrar de invitado (ver _congelar_mi_mundo) no sobrevive a la sesion:
	# fuera de ella no hay nada que revertir, y dejarla puesta significaria que un guardado de
	# invitado hecho por error volcaria el baul y el mapa de una sesion ya cerrada.
	partida._mundo_propio = {}
	hogar._bote_mirror = 0
	hogar._tiradas_novato_mirror = 0
	hogar._cofre_mirror = []
	hogar._encargos_mirror = []
	hogar._roster_mirror = []
	hogar._cofre_consum_mirror = {}
	hogar._taller_dueno = 0
	hogar._foto_activa = false
	hogar._foto_taller = {}
	hogar._reservas.clear()
	hogar._mi_reserva_local.clear()
	_mi_lugar = "pueblo"
	_num_humanos = 1
	if multiplayer.multiplayer_peer != null:
		multiplayer.multiplayer_peer.close()
		multiplayer.multiplayer_peer = null
	# El "me voy" de ENet acaba de salir hacia el tunel: se le deja pasar antes de cerrarlo, o la sala
	# no se entera hasta que ENet me da por muerto (~30 s).
	tunel.cerrar_pronto()
	activo = false
	es_host = false
	# De vuelta al regimen de un jugador: si hay un menu abierto, el arbol vuelve a pausarse.
	Game.modales._refrescar_pausa()
	# Fin de sesion: cupo = PARTY_MAX otra vez, asi que los apartados por el cupo vuelven todos.
	# En un mundo compartido NO: los apartados salieron de un grupo que vive en el mundo, y el
	# invitado se va del mundo entero (no vuelve a "su" partida donde recuperarlos). Devolverlos aqui
	# seria rearmar un grupo que ya no es de nadie en esta maquina.
	if not mundo_compartido:
		_aplicar_cupo()
	_apartados.clear()
	_identidades.clear()
	_en_la_puerta.clear()
	# El interruptor, al final: todo lo de arriba lo consulta.
	mundo_compartido = false


# --- RETRANSMISION de los mensajes de JUGADOR (topologia estrella) ---------------------------
# Mismo problema y misma cura que los ENEMIGOS (ver "El canal de enemigos" mas abajo): en estrella
# un cliente no tiene socket con otro cliente, asi que un mensaje cliente->cliente se pierde SIN
# error. La solucion: el cliente se lo manda al HOST y el host lo REPARTE. Y como el host reenvia
# con rpc_id, el EMISOR original no se puede leer con get_remote_sender_id() (seria el host): viaja
# DENTRO del mensaje. El host se lo aplica tambien a si mismo si le toca, y salta al emisor.
#
# Los mensajes "a todos" (aspecto, grupo, lugar, combate) son fiables, baratos y raros -> van a
# TODOS los peers a proposito: si se filtraran por lugar, quien no comparte piso no actualizaria su
# _peers y al reencontrarse pintaria datos rancios (el cuadrado blanco que se arreglo en 19f0aaa).
# Solo la POSICION (60 Hz -> estrangulada a 20) se filtra por lugar.

# Lo mismo, publico: lo pregunta el charco para no tratarse a si mismo como un pescador remoto.
func mi_peer() -> int:
	return _mi_id()


# El id de este peer, para meterlo como "emisor" cuando difundo yo directamente (host).
func _mi_id() -> int:
	return multiplayer.get_unique_id()


# --- LUGAR (hito 3b): "pueblo" o "piso:N" -----------------------------------------------------

# Lo llamo YO al viajar (puerta, escaleras). Difunde mi lugar nuevo y reconstruye mi vista
# (avatares y drops del lugar nuevo) cuando la escena nueva ya esta montada.
func anunciar_lugar(lugar: String) -> void:
	_mi_lugar = lugar
	jugadores.forzar_estado()   # los del sitio nuevo tienen que verme ya, aunque este quieto
	Game.arena_mapa.olvidar_zonas_ajenas()   # las zonas de pelea de los demas eran del sitio de antes
	if activo:
		if es_host:
			for pid in _peers:
				_cambiar_lugar.rpc_id(pid, _mi_id(), lugar)
		else:
			_rel_lugar.rpc_id(1, lugar)
		_reconstruir_vista()


@rpc("any_peer", "call_remote", "reliable", Canal.CONTROL)
func _cambiar_lugar(emisor: int, lugar: String) -> void:
	if not _peers.has(emisor):
		return
	_peers[emisor]["lugar"] = lugar
	# ¿Ahora compartimos lugar? Su avatar aparece. ¿Ya no? Desaparece.
	var a = _avatares.get(emisor)   # SIN tipar: puede ser una instancia ya liberada (ver nota abajo)
	if PisoVivo.lleva(lugar):
		# EN LA SALA (etapa 2) llevo VARIOS pisos: si pasa del 2 al 3, su cuerpo del 2 no vale, se rehace en el 3.
		if a != null and is_instance_valid(a) and not PisoVivo.un_sitio() and PisoVivo.de(a) != PisoVivo.del_lugar(lugar):
			a.queue_free()
			_avatares.erase(emisor)
			jugadores._quitar_companeros(emisor)
			a = null
		if a == null or not is_instance_valid(a):
			_crear_avatar_nodo(emisor)
		Game.arena_mapa.reanunciar_mi_zona()   # llega con mi pelea empezada: que la vea desde fuera
	else:
		if a != null and is_instance_valid(a):
			a.queue_free()
		_avatares.erase(emisor)
		jugadores._quitar_companeros(emisor)   # su sequito se va con el


@rpc("any_peer", "call_remote", "reliable", Canal.CONTROL)
func _rel_lugar(lugar: String) -> void:
	if not es_host:
		return
	var de := multiplayer.get_remote_sender_id()
	_viajando.erase(de)   # ya ha llegado: a partir de aqui manda su lugar de verdad
	peleas.revisar_vuelta(de, lugar)   # ¿es uno que se cayo a media pelea y vuelve a su piso? (fase 5)
	# Aplicar en el host PRIMERO (actualiza _peers[de]["lugar"]) y luego repartir a los demas: asi
	# cualquier decision posterior por lugar ve ya el sitio nuevo.
	_cambiar_lugar(de, lugar)
	for pid in _peers:
		if pid != de:
			_cambiar_lugar.rpc_id(pid, de, lugar)


# Tras viajar YO: la escena vieja murio (y con ella mis avatares/drops). Se espera a que la
# nueva este montada y se reconstruye lo que toca ver aqui.
func _reconstruir_vista() -> void:
	await get_tree().process_frame
	await get_tree().process_frame
	for id in _avatares.keys():
		var a = _avatares[id]
		if is_instance_valid(a):
			a.queue_free()
	_avatares.clear()
	for id in _avatares_comp.keys():
		jugadores._quitar_companeros(id)   # sus acompañantes murieron con la escena vieja tambien
	for id in _peers:
		if _peers[id]["lugar"] == _mi_lugar:
			_crear_avatar_nodo(id)
	for id in suelo._drops.keys():
		var n = suelo._drops[id]
		if is_instance_valid(n):
			n.queue_free()
	suelo._drops.clear()
	if es_host:
		for id in suelo._suelo:
			if suelo._suelo[id]["lugar"] == _mi_lugar:
				suelo._spawn_drop(id, suelo._suelo[id]["d"], suelo._suelo[id]["pos"], _mi_lugar)
	else:
		_pedir_suelo.rpc_id(1, _mi_lugar)
	# ENEMIGOS (hito 5.1/5.2): los cuerpos remotos murieron con la escena vieja. Si SIMULO este
	# piso no hay nada que pedir (los mios son reales y el piso ya los crea al poblarse/restaurar);
	# si solo lo espejo, se la pido a la sala, que los lleva todos (etapa 2).
	for id in enemigos._enem_nodos.keys():
		var en = enemigos._enem_nodos[id]   # sin tipar: puede ser una instancia ya liberada (ver purga del tick)
		if is_instance_valid(en):
			en.retirar()
	enemigos._enem_nodos.clear()
	if _mi_lugar.begins_with("piso:") and not es_host:
		enemigos._pedir_enemigos.rpc_id(1, _mi_lugar)


# Un cliente que acaba de viajar pide el suelo de su lugar nuevo.
@rpc("any_peer", "call_remote", "reliable", Canal.CONTROL)
func _pedir_suelo(lugar: String) -> void:
	if not es_host:
		return
	var quien := multiplayer.get_remote_sender_id()
	for id in suelo._suelo:
		if suelo._suelo[id]["lugar"] == lugar:
			suelo._spawn_drop.rpc_id(quien, id, IdsRed.a_red(suelo._suelo[id]["d"]), suelo._suelo[id]["pos"], lugar)


# --- CUPO de personajes (max 4 en total en la sesion) ----------------------------------------

# Cuantos personajes puede llevar MI equipo ahora mismo. Sin sesion: el tope normal. La regla
# del reparto (decidida por el usuario): con 3 humanos el acompanante extra es del HOST.
func cupo_party() -> int:
	if not activo:
		return Game.grupo.PARTY_MAX
	var n: int = _num_humanos   # lo mantiene y difunde el host (ver _sync_humanos)
	if n <= 1:
		return Game.grupo.PARTY_MAX
	if n == 2:
		return 2
	if n == 3:
		# El acompañante extra es del host... si juega. Con la SALA (fase 3) el host no es nadie y con
		# tres humanos va uno cada uno: los clientes nunca son es_host, asi que les sale 1 solos.
		return 2 if es_host else 1
	return 1


# Solo HOST: recuenta los humanos, lo difunde a los clientes y reajusta su propio equipo. LA SALA no se
# cuenta a si misma (no es ningun humano) ni tiene equipo que ajustar.
func _sync_humanos() -> void:
	_num_humanos = 0 if soy_sala else 1
	_num_humanos += _peers.size()
	_set_num_humanos.rpc(_num_humanos)
	_revisar_pausa_solo()   # con uno solo se juega como en solitario; con dos, ya no
	if not soy_sala:
		_aplicar_cupo()
	hogar._difundir_hogar()   # alguien entra o se va: la formacion se reconcilia y viaja ya


# Corre en los CLIENTES: el host dice cuantos humanos hay. Reajustan su equipo al cupo nuevo.
@rpc("authority", "call_remote", "reliable", Canal.CONTROL)
func _set_num_humanos(n: int) -> void:
	_num_humanos = n
	_aplicar_cupo()


# Ajusta MI equipo al cupo. Cada maquina se ajusta sola (todas conocen n y su rol).
#  - RECORTE: se quedan las primeras posiciones de la formacion, con la garantia del que va EN
#    CABEZA: si el cupo lo dejaria fuera, SE DESLIZA al ultimo hueco permitido desplazando al que
#    iba ahi. Los apartados van al hogar (banquillo) EN ORDEN.
#  - RESTAURACION: al bajar la gente (o cerrar sesion), los apartados vuelven en su orden.
# Se recompone el array party entero (sacar_del_equipo no desliza posiciones), reapuntando
# lider_idx a la misma persona.
#
# LA GARANTIA ES DEL LIDER, NO DEL ORIGINAL. Antes se protegia al personaje con el que empezaste la
# partida, pero eso es justo lo que el jugador pidio quitar: si en una sesion de cuatro humanos solo
# le cabe uno, ESE UNO LO ELIGE EL. Y el que ha elegido es a quien lleva en cabeza.
func _aplicar_cupo() -> void:
	var cupo := cupo_party()
	var antes: int = Game.party.size()

	# Restaurar primero (si hay hueco y gente esperando).
	while Game.party.size() < cupo and not _apartados.is_empty():
		var pj: PersonajeData = _apartados.pop_front()
		if not Game.grupo.meter_en_equipo(pj):
			break   # seguridad (no deberia pasar: estan en plantilla y hay hueco)

	# Recortar si sobra gente.
	if Game.party.size() > cupo:
		var lider_pj: PersonajeData = Game.grupo.lider()
		var mantener: Array = []
		for pj in Game.party:
			if mantener.size() < cupo:
				mantener.append(pj)
		if Game.party.has(lider_pj) and not mantener.has(lider_pj):
			mantener[cupo - 1] = lider_pj   # el que llevas en cabeza se desliza al ultimo hueco
		for pj in Game.party:
			if not mantener.has(pj):
				_apartados.append(pj)
		Game.party.assign(mantener)
		# El lider siempre esta en `mantener` por la garantia de arriba, asi que el find no falla; el
		# maxi es la red por si el equipo llegara vacio a esta rama.
		Game.lider_idx = maxi(0, Game.party.find(lider_pj))

	if Game.party.size() == antes:
		return   # nada cambio: ni refresco ni toast

	# El sequito/barras se refrescan solos (player._comprobar_grupo), pero el TRASPASO DE
	# AGUANTE del cambio de lider no: hay que llamarlo, como hace el menu del Hogar.
	var p: Node = get_tree().get_first_node_in_group("player")
	if p != null and p.has_method("refrescar_lider"):
		p.refrescar_lider()
	var hud: Node = get_tree().get_first_node_in_group("hud")
	if hud != null and hud.has_method("mostrar_toast"):
		if Game.party.size() < antes:
			hud.mostrar_toast("La partida en grupo está llena: tus acompañantes te esperan en el hogar.")
		else:
			hud.mostrar_toast("Tus acompañantes han vuelto al equipo.")


# Solo host: suelta todos los locks de un peer que se va (salida o desconexion a mitad de
# minijuego).
func _liberar_vetas_de(quien: int) -> void:
	for c in recoleccion._vetas_ocupadas.keys():
		if recoleccion._vetas_ocupadas[c] == quien:
			recoleccion._vetas_ocupadas.erase(c)


func _identidad_de_peer(peer: int) -> String:
	return String(_identidades.get(peer, ""))
# El peer de una identidad, o 0 si no esta conectada. Es lo que decide cual de las DOS VIAS de la
# excelia se toma (ver Game.encargos_grupo.recoger_encargo): mandarsela, o escribirla en su JugadorData.
func peer_de_identidad(identidad: String) -> int:
	if identidad.is_empty() or not activo:
		return 0
	for peer in _identidades:
		if String(_identidades[peer]) == identidad:
			return int(peer)
	return 0
# --- HANDSHAKE + CONTRASEÑA ------------------------------------------------------------------

# Cliente: nada mas conectar, se presenta al host (id 1) con el codigo, su aspecto y su lugar.
func _on_connected_to_server() -> void:
	estado_cambiado.emit("Conectado. Comprobando el código...")
	if not mundo_compartido:
		# LAN de siempre: tengo mi propia partida cargada y hay que protegerla del mundo del host.
		# Guardo MI baul de materiales antes de que el host me mande el suyo (lo recupero al salir).
		hogar._almacen_solo = Game.baul.a_lista()
		hogar._almacen_guardado = true
		partida._congelar_mi_mundo()   # para poder GUARDAR sin volcar en mi save nada del mundo del host

	# EL ASPECTO SOLO SI TENGO PERSONAJE. En un mundo compartido todavia no lo tengo (me lo va a dar
	# el host), y `Game.player_*` delega en Game.grupo.lider(), que con el grupo vacio NO devuelve null: se
	# INVENTA un PersonajeData en blanco y lo mete en la plantilla. Ese fantasma se quedaria ahi al
	# llegar el personaje de verdad. Asi que en compartido se saluda con un aspecto neutro y el bueno
	# se difunde solo (player.refrescar_grupo -> anunciar_aspecto) al pisar el pueblo.
	var col := Color(1, 1, 1)
	var met := 0.0
	var nom := Identidad.nombre
	var hue := 0   # la HUELLA de mi foto: la foto sube sola en cuanto la sala me admita (Net.fotos)
	var alp := 1.0
	if not mundo_compartido:
		col = Game.player_color
		met = Game.player_metalico
		nom = Game.player_nombre
		hue = fotos.publicar_pj(Game.grupo.lider())
		alp = Game.player_color_alpha

	# Sus PIEZAS (pelo y ropa) van con el resto del aspecto. En un mundo compartido todavia no hay
	# personaje, asi que ahi salen vacias y las buenas llegan luego con _listo.
	var pzs: Dictionary = {} if mundo_compartido else Game.grupo.lider().aspecto_completo()["piezas"]
	fase_entrada("saludo")
	_saludar.rpc_id(1, _codigo, PROTOCOLO, Identidad.id, Identidad.nombre,
		col, met, nom, _mi_lugar, hue, alp, pzs, invitacion_saludo, IdsRed.sello())
	invitacion_saludo = ""   # vale para ESTA entrada; la siguiente vez ya tendre personaje


# LOS PLAZOS DE LA ENTRADA (29/10; antes solo habia el del saludo). Entrar son varias esperas seguidas, cada una con
# el suyo, y NINGUNA puede quedarse mirando "Conectando..." para siempre:
#   conectando    de unirse() a que ENet conecte. Por Steam, si la red de Valve no lleva los paquetes, ENet tarda
#                 hasta 30 s en rendirse (visto en prueba_sala_steam, 5 seguidas en un mal rato): se corta antes.
#   saludo        a que la sala conteste al saludo (_tu_jugador, _crea_tu_personaje, _esperando_permiso, o
#                 _presentarse en LAN). Si es de otro build, su _saludar tiene otra firma y Godot tira el paquete SIN
#                 error.
#   alta          de mandar el personaje creado (o traido) a que vuelva como _tu_jugador.
#   presentacion  de _listo a que la sala me presente (_presentarse). Mi pueblo ya esta cargado.
# Las que esperan a una PERSONA ("creando" tu personaje, "permiso" de alguien de dentro) no tienen plazo.
# Si vence (o ENet se rinde antes): se dice y se REINTENTA UNA VEZ, sola, como diga unirse(); si tampoco, se dice que
# no se ha podido y se para ahi.
const _PLAZOS_ENTRADA := {"conectando": 15.0, "saludo": _PLAZO_SALUDO, "alta": 10.0, "presentacion": 10.0}
var _fase_entrada := ""            # "" = no estoy entrando (o ya estoy dentro)
# Cada fase lleva su numero: el plazo de una VIEJA (salir y volver a entrar en menos de lo que dura) no corta la nueva.
var _vigilancia := 0
var _reintento: Callable = Callable()   # como repetir ESTA entrada (lo deja unirse); devuelve si ha arrancado
var _reintentada := false          # el reintento de esta entrada ya se ha gastado
var _en_reintento := false         # la entrada que esta empezando ES el reintento: unirse no lo rearma
var entradas_atascadas := 0        # plazos vencidos en esta ejecucion (lo miran las pruebas)


func fase_entrada(fase: String) -> void:
	_fase_entrada = fase
	_vigilancia += 1
	var n: int = _vigilancia
	if not _PLAZOS_ENTRADA.has(fase):
		return
	await get_tree().create_timer(float(_PLAZOS_ENTRADA[fase]), true).timeout
	if n == _vigilancia and _fase_entrada == fase and activo and not es_host:
		_entrada_atascada(fase)


func _entrada_atascada(fase: String) -> void:
	entradas_atascadas += 1
	var que: String = {
		"conectando": "No se ha podido llegar por Steam a quien tiene el mundo abierto." if tunel.modo == "cliente"
			else "No se ha encontrado ninguna partida en esa dirección.",
		"saludo": "La sala no contesta (puede que sea de otra versión del juego).",
		"alta": "La sala no ha contestado con tu personaje.",
		"presentacion": "La sala ha dejado de contestar mientras entrabas.",
	}.get(fase, "Algo ha fallado al entrar.")
	print("[entrada] atascada en '%s'%s" % [fase, "" if _reintentada else ": la reintento"])
	var reintento: Callable = _reintento
	var puedo: bool = not _reintentada and reintento.is_valid()
	var a_menu: bool = fase == "presentacion" and mundo_compartido   # ya me habian llevado a mi pueblo
	desconectar()
	if a_menu:
		_sacar_a_escena(Mundos.menu_al_salir())
	if not puedo:
		estado_cambiado.emit(que + " No se ha podido entrar: vuelve a intentarlo.")
		return
	_reintentada = true
	_en_reintento = true
	var arranca: bool = await reintento.call()
	_en_reintento = false
	if arranca:
		estado_cambiado.emit(que + " Segundo intento...")
	else:
		estado_cambiado.emit(que + " No se ha podido entrar: vuelve a intentarlo.")


# Corre EN EL HOST, llamado por el cliente. Valida el codigo y, si vale, se registran
# mutuamente; si no, se echa al que intenta colarse.
@rpc("any_peer", "call_remote", "reliable", Canal.CONTROL)
func _saludar(codigo: String, protocolo: int, identidad: String, nombre_visible: String,
		color: Color, metal: float, nombre: String, lugar: String,
		huella: int = 0, alpha: float = 1.0,
		piezas: Dictionary = {}, invitacion: String = "", sello_ids: int = 0) -> void:
	var quien := multiplayer.get_remote_sender_id()
	if codigo != _codigo and (_codigo_lan == "" or codigo != _codigo_lan):
		estado_cambiado.emit("Se ha rechazado un intento de entrar con un código incorrecto.")
		await _echar(quien, "No hay ninguna sala con ese código en esa IP.")
		return
	# Y LA TABLA DE IDS (IdsRed): con el mismo protocolo, dos builds con distintos .tres numerarian distinto y se
	# entenderian mal sin dar ningun error. Su sello lo delata.
	if protocolo != PROTOCOLO or sello_ids != IdsRed.sello():
		estado_cambiado.emit("Se ha rechazado a alguien con otra versión del juego (la suya %d, la tuya %d%s)." % [
			protocolo, PROTOCOLO, "" if protocolo != PROTOCOLO else ", con otros recursos"])
		await _echar(quien, "La versión del juego no coincide: tenéis que tener la misma.")
		return
	# EL TOPE DE HUMANOS. Antes lo ponia ENet de rebote (create_server con MAX_JUGADORES); ahora ENet
	# deja sitio de sobra (ver MAX_CONEXIONES) y la cuenta se hace aqui: yo, los que ya estan y los que estan en
	# la puerta creando personaje.
	var humanos := (0 if soy_sala else 1) + _en_la_puerta.size()   # la sala no cuenta: no es nadie
	for pid in _peers:
		if not _en_la_puerta.has(pid):
			humanos += 1
	if humanos >= MAX_JUGADORES:
		estado_cambiado.emit("Se ha rechazado a alguien: la sala ya tiene %d jugadores." % MAX_JUGADORES)
		await _echar(quien, "La sala está llena.")
		return

	if mundo_compartido:
		# En un mundo compartido la identidad no es un adorno: es la llave de SU personaje.
		if identidad.strip_edges() == "":
			await _echar(quien, "Tu versión del juego no envía tu identidad: actualízala.")
			return
		# La MISMA identidad dos veces a la vez no puede ser (un identidad.cfg copiado en dos
		# maquinas). Se permite usarla por turnos —eso es tu personaje en otro PC— pero no a la vez:
		# los dos reclamarian el mismo personaje del mundo y el ultimo en guardar pisaria al otro.
		for id in _identidades:
			if String(_identidades[id]) == identidad:
				await _echar(quien, "Ya hay alguien dentro con tu misma identidad de jugador.")
				return

	_identidades[quien] = identidad

	if mundo_compartido:
		# NO se le admite todavia: primero tiene que tener personaje. Se guarda en la puerta y se
		# entra por _listo(). Aqui NO se puede esperar (`await`) a que rellene el creador: esto es un
		# RPC, y mientras el elige nombre no puede andar por el mundo sin ficha.
		_en_la_puerta[quien] = {"identidad": identidad, "lugar": lugar, "nombre": nombre_visible}
		var jd = Game.grupo.jugadores_mundo.get(identidad)
		if jd is JugadorData:
			estado_cambiado.emit("%s vuelve al mundo." % nombre_visible)
			# Con DONDE ESTABAS (fase 4 de la BD): sin el, el que volvia al mundo aparecia siempre en la plaza, aunque se
			# hubiera ido desde un piso (solo se lo decia a los que entraban por primera vez).
			partida._tu_jugador.rpc_id(quien, zip(partida.jd_a_red(partida.jd_a_dict(jd as JugadorData))), Game.semilla_mundo,
				partida._donde_estaba(quien))
		else:
			# ALGUIEN NUEVO: tener el codigo y la contraseña no basta, alguien de dentro le tiene que
			# dejar pasar. Si no, cualquiera a quien le llegaran los dos datos se haria un sitio en el
			# mundo sin que nadie se enterase.
			# Salvo QUIEN LANZO LA SALA, que es su mundo: en uno recien creado todavia no tiene personaje
			# (la sala lo estrena vacio) y no hay nadie dentro a quien preguntarle.
			if soy_sala and identidad == Game.partidas.sala_dueno:
				estado_cambiado.emit("%s estrena el mundo: está creando su personaje." % nombre_visible)
				partida._crea_tu_personaje.rpc_id(quien, nombre_para_invitados())
				return
			# INVITADO POR STEAM por alguien de dentro: la invitacion ya es el permiso.
			if _invitacion_valida(invitacion):
				estado_cambiado.emit("%s llega invitado: está creando su personaje." % nombre_visible)
				partida._crea_tu_personaje.rpc_id(quien, nombre_para_invitados())
				return
			estado_cambiado.emit("%s quiere entrar por primera vez." % nombre_visible)
			_esperando_permiso.rpc_id(quien)
			_pedir_permiso(quien, nombre_visible)
		return

	# LAN de siempre (cada uno con su ranura): dentro directo, como ha sido siempre.
	_admitir(quien, color, metal, nombre, lugar, huella, alpha, piezas)


# ============================================================
#  EL PERMISO PARA ENTRAR (mundo compartido, alguien que no tiene personaje aqui)
#  Lo decide quien tiene el mundo abierto, con un "Aceptar / Rechazar" que no para su partida. Sin
#  respuesta en PLAZO_PERMISO, es un no. La nube hace la otra mitad: un no miembro no puede ABRIR el
#  mundo cuando no hay nadie dentro (ver servidor/nube, "miembros").
#  FASE 3 (la sala sin jugador): aqui no habra HUD; la pregunta tendra que ir a los de dentro.
# ------------------------------------------------------------
const PLAZO_PERMISO := 60.0
var _esperan_permiso: Dictionary = {}   # peer -> true: en la puerta esperando a que le contesten (host)

func _pedir_permiso(quien: int, nombre: String) -> void:
	var texto: String = "«%s» quiere entrar en el mundo por primera vez." % nombre
	if soy_sala:
		# LA SALA no tiene pantalla: se lo pregunta a los que estan DENTRO, y el primero que conteste decide.
		var dentro: Array = humanos_dentro()
		if dentro.is_empty():
			await _echar(quien, "Ahora mismo no hay nadie dentro que pueda dejarte entrar. Prueba cuando haya alguien.")
			return
		_esperan_permiso[quien] = true
		for p in dentro:
			_te_piden_permiso.rpc_id(p, quien, texto)
	else:
		var hud: Node = get_tree().get_first_node_in_group("hud")
		if hud == null or not hud.has_method("pedir_permiso"):
			await _echar(quien, "Ahora mismo no hay nadie que pueda dejarte entrar. Prueba en un rato.")
			return
		_esperan_permiso[quien] = true
		hud.pedir_permiso(texto, func(si: bool): _permiso_respondido(quien, nombre, si), PLAZO_PERMISO)
	# El plazo tambien va AQUI: si el HUD desaparece (cambio de escena) su pregunta muere sin contestar,
	# y el de la puerta se quedaria esperando para siempre.
	await get_tree().create_timer(PLAZO_PERMISO + 2.0).timeout
	if _esperan_permiso.has(quien):
		_permiso_respondido(quien, nombre, false)


func _permiso_respondido(quien: int, nombre: String, si: bool) -> void:
	if not _esperan_permiso.has(quien):
		return   # ya contestado (o por el plazo)
	_esperan_permiso.erase(quien)
	if not _en_la_puerta.has(quien):
		return   # se fue mientras tanto
	if si:
		estado_cambiado.emit("%s entra por primera vez: está creando su personaje." % nombre)
		partida._crea_tu_personaje.rpc_id(quien, nombre_para_invitados())
	else:
		estado_cambiado.emit("No se ha dejado entrar a %s." % nombre)
		await _echar(quien, "No te han dejado entrar en este mundo.")


# ============================================================
#  LAS INVITACIONES DE STEAM (ver invitaciones_steam.gd)
#  Quien invita le da a la sala un TOKEN; el invitado lo trae en su saludo y entra sin preguntar. El
#  token vive solo en la memoria de la sala: se cierra la sala y las invitaciones viejas dejan de valer.
# ------------------------------------------------------------
var _invitaciones: Dictionary = {}    # token -> hasta cuando vale (unix, s). Solo en la sala/host.
var invitacion_saludo := ""           # cliente: el token con el que me presento (lo pone Mundos.unirse)


# Cliente (o el host, si juega): apuntar un token en la sala.
func registrar_invitacion(token: String, segundos: int) -> void:
	if not activo:
		return
	if es_host:
		_apuntar_invitacion(token, segundos, "yo")
	else:
		_registrar_invitacion.rpc_id(1, token, segundos)


@rpc("any_peer", "call_remote", "reliable", Canal.CONTROL)
func _registrar_invitacion(token: String, segundos: int) -> void:
	var quien := multiplayer.get_remote_sender_id()
	# Solo invita quien esta DENTRO: no alguien que aun espera en la puerta.
	if not _peers.has(quien) or _en_la_puerta.has(quien):
		return
	_apuntar_invitacion(token, segundos, String(_peers[quien].get("nombre", "?")))


func _apuntar_invitacion(token: String, segundos: int, de: String) -> void:
	if token.length() < 16:
		return
	var ahora: int = int(Time.get_unix_time_from_system())
	for t in _invitaciones.keys():
		if int(_invitaciones[t]) < ahora:
			_invitaciones.erase(t)
	_invitaciones[token] = ahora + clampi(segundos, 60, 3600)
	print("[net] %s invita por Steam (%d invitaciones vivas)" % [de, _invitaciones.size()])


func _invitacion_valida(token: String) -> bool:
	return token != "" and _invitaciones.has(token) \
		and int(_invitaciones[token]) >= int(Time.get_unix_time_from_system())


# Los HUMANOS que estan dentro de verdad (admitidos: ni la sala ni los que esperan en la puerta).
func humanos_dentro() -> Array:
	var out: Array = []
	for pid in _peers:
		if not _en_la_puerta.has(pid) and pid != 1:
			out.append(pid)
	return out


# Como se llama el mundo para el que llega ("TU PERSONAJE EN EL MUNDO DE ..."). Con un host que juega,
# el nombre de su personaje, como siempre; la SALA no es nadie y dice el de quien la lanzo.
func nombre_para_invitados() -> String:
	if not soy_sala:
		return Game.player_nombre
	var jd = Game.grupo.jugadores_mundo.get(Game.partidas.sala_dueno)
	if jd is JugadorData and not (jd as JugadorData).nombre_visible.is_empty():
		return (jd as JugadorData).nombre_visible
	return String(Mundos.entrada(Mundos.abierto).get("nombre", "este mundo"))


# Corre en un CLIENTE que esta dentro: la sala le pregunta si deja entrar a alguien nuevo.
@rpc("authority", "call_remote", "reliable", Canal.CONTROL)
func _te_piden_permiso(nuevo: int, texto: String) -> void:
	var hud: Node = get_tree().get_first_node_in_group("hud")
	if hud == null or not hud.has_method("pedir_permiso"):
		return   # en un menu sin HUD: que conteste otro, o vence el plazo
	hud.pedir_permiso(texto, func(si: bool): _respuesta_permiso.rpc_id(1, nuevo, si), PLAZO_PERMISO)


# Corre en LA SALA: la contestacion de uno de dentro. Vale la primera.
@rpc("any_peer", "call_remote", "reliable", Canal.CONTROL)
func _respuesta_permiso(nuevo: int, si: bool) -> void:
	if not es_host:
		return
	var de: int = multiplayer.get_remote_sender_id()
	if not humanos_dentro().has(de):
		return   # solo decide alguien que ya esta dentro
	var nombre: String = String(_en_la_puerta.get(nuevo, {}).get("nombre", "alguien"))
	_permiso_respondido(nuevo, nombre, si)


# Corre en el CLIENTE: el host me ha oido y le esta preguntando a los de dentro. Cuenta como respuesta
# para el plazo del saludo (si no, a los 5 s creeria que el anfitrion es de otro build).
@rpc("any_peer", "call_remote", "reliable", Canal.CONTROL)
func _esperando_permiso() -> void:
	if multiplayer.get_remote_sender_id() != 1:
		return
	fase_entrada("permiso")   # ahora espera a una persona: sin plazo
	estado_cambiado.emit("Es tu primera vez en este mundo: esperando a que alguien de dentro te deje entrar...")


# Echar a alguien DICIENDO por que. El respiro es obligatorio: los RPC salen en el siguiente poll, y
# desconectar en el mismo frame tira el paquete sin enviarlo (el cliente se quedaria sin saber por que
# se le echo, que es como estaba antes de que el motivo viajara).
func _echar(quien: int, motivo: String) -> void:
	_rechazado.rpc_id(quien, motivo)
	await get_tree().create_timer(0.3).timeout
	_en_la_puerta.erase(quien)
	_identidades.erase(quien)
	if multiplayer.multiplayer_peer != null:
		multiplayer.disconnect_peer(quien)


# METERLE DENTRO de verdad. Es el cuerpo que antes era la segunda mitad de _saludar; se extrajo
# porque en un mundo compartido hay un paso intermedio (darle su personaje) y hasta que lo tenga no
# puede entrar.
func _admitir(quien: int, color: Color, metal: float, nombre: String, lugar: String,
		huella: int, alpha: float, piezas: Dictionary = {}) -> void:
	_en_la_puerta.erase(quien)
	# Presentaciones cruzadas con los que YA estaban (roster): antes de registrar al
	# nuevo, para no presentarselo a si mismo. Cada cliente que ya estaba se entera del nuevo, y al
	# nuevo se le pasa la lista entera. Sin esto, dos clientes serian invisibles entre si.
	for otro in _peers:
		var p: Dictionary = _peers[otro]
		# Al que ya estaba: aqui viene uno nuevo.
		_presentar_ajeno.rpc_id(otro, quien, color, metal, nombre, lugar, huella, alpha, [], piezas)
		# Al nuevo: este otro ya estaba (con SUS datos, sequito incluido).
		_presentar_ajeno.rpc_id(quien, otro, p["color"], p["metal"], p["nombre"], p["lugar"],
			int(p.get("huella", 0)), float(p.get("alpha", 1.0)), IdsRed.a_red(p.get("comps", [])),
			p.get("piezas", {}))
	# Presentarme al nuevo (registra al HOST en su _peers) ANTES de registrarle yo: _registrar_peer
	# dispara mi anunciar_grupo(), y si su _set_grupo llegara antes que este _presentarse, el cliente
	# aun no me tendria en _peers y lo tiraria en la puerta (mi sequito no le apareceria). Viaja la
	# SEMILLA del mundo del host (para generar la MISMA mazmorra sin replicar geometria) y mi lugar.
	_presentarse.rpc_id(quien, Game.player_color, Game.player_metalico, Game.player_nombre,
		_mi_lugar, Game.semilla_mundo, Game.tienda.tienda_t2_abierta(), fotos.publicar_pj(Game.grupo.lider()),
		Game.player_color_alpha, PackedInt32Array(Game.reloj_jefes.pisos_desbloqueados()),
		Game.grupo.lider().aspecto_completo()["piezas"])
	# Registro mutuo (en el host): apunta al nuevo y me re-anuncia el grupo a todos, el ya incluido.
	_registrar_peer(quien, color, metal, nombre, lugar, huella, alpha, true, piezas)
	estado_cambiado.emit("%s se ha unido." % nombre)
	# Y ponerle al dia el SUELO de su lugar: lo que ya estaba soltado antes de que entrara.
	for id in suelo._suelo:
		if suelo._suelo[id]["lugar"] == lugar:
			suelo._spawn_drop.rpc_id(quien, id, IdsRed.a_red(suelo._suelo[id]["d"]), suelo._suelo[id]["pos"], lugar)
	# Estado compartido del hogar (el del HOST): bote y cofre. El BAUL no: lo pide cuando abre algo que lo lee
	# (Net.hogar.necesito_baul).
	hogar._set_bote.rpc_id(quien, Game.bote_dinero)
	hogar._set_cofre.rpc_id(quien, zip(Game.cofre_equipo))
	hogar._set_cofre_consumibles.rpc_id(quien, IdsRed.claves_a_red(Game.cofre_consumibles))
	# Los encargos en marcha y quien hay en el hogar de todos: sin esto entraria viendo el hogar
	# vacio y solo se le poblaria al primer cambio.
	hogar._set_encargos.rpc_id(quien, Game.encargos)
	hogar._set_roster_hogar.rpc_id(quien, zip(hogar._construir_roster()))
	# Y la LIBRETA del mundo (mapa + niebla): al entrar en mi mundo recoge lo que yo tenga descubierto.
	mapa._set_mapa_sesion.rpc_id(quien, mapa.libreta_a_red(mapa._mapa_sesion, mapa._vistas_sesion))
	# LA BIBLIOTECA DEL MUNDO. Mientras jugais juntos es COMUN: lo que lea uno cuenta para todos, que
	# es lo que se espera de una estanteria compartida -- si tu hermano ya se ha leido el del kebab,
	# el texto esta desbloqueado y no tiene sentido que a ti te lo vuelva a dar el gacha.
	# Al desconectar, cada uno recupera la suya (ver Game.partidas.exportar_partida_invitado).
	hogar._set_biblioteca.rpc_id(quien, Game.biblioteca)
	# Y LO DESCUBIERTO: las recetas que ya se enseñan en este mundo (ver _set_vistos_mundo).
	hogar._set_vistos_mundo.rpc_id(quien, hogar._vistos_de_todos())
	hogar._set_tiradas_novato.rpc_id(quien, Game.tiradas_novato)
	# Y la SEMILLA DEL PUEBLO, para que sus cañas caigan donde las mias.
	if semilla_pueblo == 0:
		semilla_pueblo = Game.reloj_pisos.semilla_pueblo
	_set_semilla_pueblo.rpc_id(quien, semilla_pueblo)
	# Y SU HORA, para que el dia y la noche del pueblo (CicloDia) vayan a la par aunque el reloj de algun
	# PC vaya adelantado o atrasado. Lo que tarde en llegar (milisegundos) no se ve en un ciclo de 40 min.
	_set_hora_pueblo.rpc_id(quien, Time.get_unix_time_from_system() + float(Encargos.desfase_prueba))


@rpc("any_peer", "call_remote", "reliable", Canal.CONTROL)
func _set_hora_pueblo(t_host: float) -> void:
	if multiplayer.get_remote_sender_id() != 1:
		return
	# La hora llega TARDE: va al final del alta, detras del baul y el cofre, y medido tarda ~5 s. Aplicarla
	# siempre le meteria ese retraso a un reloj que ya iba bien. Solo se corrige un reloj MAL PUESTO de verdad.
	var d: float = t_host - (Time.get_unix_time_from_system() + float(Encargos.desfase_prueba))
	CicloDia.desfase = d if absf(d) > 30.0 else 0.0


# HOST: estrena semilla del pueblo y se la manda a todos (ver Game.reloj_pisos.semilla_pueblo).
func renovar_semilla_pueblo() -> void:
	if not activo or not es_host:
		return
	semilla_pueblo = randi() | 1
	_set_semilla_pueblo.rpc(semilla_pueblo)
	semilla_pueblo_cambiada.emit()


@rpc("any_peer", "call_remote", "reliable", Canal.CONTROL)
func _set_semilla_pueblo(v: int) -> void:
	if multiplayer.get_remote_sender_id() != 1:
		return
	semilla_pueblo = v
	semilla_pueblo_cambiada.emit()


# Corre en el CLIENTE, llamado por el host tras aceptarlo: registra al host y guarda su semilla.
@rpc("any_peer", "call_remote", "reliable", Canal.CONTROL)
func _presentarse(color: Color, metal: float, nombre: String, lugar: String, semilla: int,
		t2: bool, huella: int = 0, alpha: float = 1.0,
		atajos: PackedInt32Array = PackedInt32Array(), piezas: Dictionary = {}) -> void:
	var quien := multiplayer.get_remote_sender_id()
	fase_entrada("")   # dentro
	fotos.al_entrar()   # ya estoy dentro: suben mis fotos y salen las peticiones que esperaban
	semilla_host = semilla
	tienda_t2_host = t2
	pisos_host = Array(atajos)
	_registrar_peer(quien, color, metal, nombre, lugar, huella, alpha, true, piezas)
	# MI HOGAR AL ENTRAR (10/10, playtest 09/10: "los personajes de Arian no salen en el Hogar"). Solo se mandaba al
	# CAMBIAR algo; con la sala de host, ninguno de los dos lo habia mandado y salian los de la foto guardada.
	hogar.marcar_hogar_sucio()
	estado_cambiado.emit("Conectado con %s." % nombre)


# Corre en el CLIENTE si el host lo rechaza por codigo. El flag evita que la desconexion
# posterior pise el aviso con un "el host ha cerrado" que no cuenta la verdad.
var _fui_rechazado := false

@rpc("any_peer", "call_remote", "reliable", Canal.CONTROL)
func _rechazado(motivo: String = "No hay ninguna sala con ese código en esa IP.") -> void:
	_fui_rechazado = true
	fase_entrada("")   # me han dicho que no: eso no se reintenta
	_motivo_rechazo = motivo
	# El motivo lo redacta el host. Para el codigo malo sigue siendo ambiguo a proposito ("no hay
	# ninguna sala con ese codigo en esa IP"): no se distingue "la sala existe pero el codigo esta
	# mal" de "no hay sala", asi que a un curioso no se le confirma que ahi hay una partida. Los
	# demas motivos (version distinta, identidad repetida) SI son claros: ahi ya sabes que existe.
	estado_cambiado.emit(motivo)


# Se guarda para que la desconexion posterior repita el MISMO motivo en vez de pisarlo con un
# "el host ha cerrado" que no cuenta la verdad.
var _motivo_rechazo := "No hay ninguna sala con ese código en esa IP."


# --- AVATARES -------------------------------------------------------------------------------

# Registra los DATOS de un peer y, si comparte mi lugar, le monta el nodo visual.
#
# 'avisar' (por defecto true) dispara los efectos de "acabamos de conocernos": re-anunciar MI
# sequito y, en el host, recontar humanos. Se pone a FALSE cuando el host me PRESENTA a varios peers
# ajenos de golpe (_presentar_ajeno): alli no quiero N difusiones de grupo en cascada ni tocar el
# recuento (los ajenos no cambian cuantos humanos hay: eso lo lleva el host aparte).
func _registrar_peer(peer_id: int, color: Color, metal: float, nombre: String, lugar: String,
		huella: int = 0, alpha: float = 1.0, avisar: bool = true,
		piezas: Dictionary = {}) -> void:
	# De la FOTO de la cara solo viaja su HUELLA: la foto la tiene Net.fotos, que la pide si no la tiene y avisa al
	# llegar (_on_foto_llegada repinta su cuerpo). Se guarda por peer para poder repintarle cada vez que se recrea
	# (al cambiar de piso, por ejemplo).
	# El ALPHA es la opacidad del color SOBRE la imagen (color_alpha del shader): sin el, el color
	# tapaba del todo la cara del compañero (se fijaba a 1.0).
	_peers[peer_id] = {"color": color, "metal": metal, "nombre": nombre,
		"lugar": lugar, "pos": Vector2.INF, "peleando": false, "comps": [],
		"huella": huella, "alpha": alpha, "piezas": piezas}
	if PisoVivo.lleva(lugar):
		_crear_avatar_nodo(peer_id)
	jugadores.forzar_estado()   # el nuevo tiene que verme ya, aunque este quieto
	if es_host:
		pisos.contar_piso_arena(peer_id)
	if avisar:
		# Acabamos de conocernos: le digo como es MI sequito (el suyo me llegara igual). Sin esto, los
		# acompañantes del que ya estaba saldrian sin cara hasta que tocara su equipo. La SALA no tiene.
		if not soy_sala:
			jugadores.anunciar_grupo()
		# El HOST recuenta y difunde el numero de humanos (los clientes reajustan al recibirlo).
		if es_host:
			_sync_humanos()


# --- ROSTER: que los CLIENTES se conozcan entre si (topologia estrella) ----------------------
# En estrella un cliente solo tiene socket con el host: por su cuenta NUNCA sabe que existe otro
# cliente, asi que su _peers solo tendria al host y todos los manejadores de jugador (_set_aspecto,
# _set_grupo, _cambiar_lugar, _recibir_estado) tirarian los mensajes del otro en la puerta con
# `if not _peers.has(emisor)`. El HOST, que si los ve a todos, hace de presentador: cuando entra
# alguien, le pasa la lista de los que ya estaban y avisa a esos del nuevo. El peer va DENTRO del
# mensaje porque get_remote_sender_id() aqui seria siempre el host.
@rpc("authority", "call_remote", "reliable", Canal.CONTROL)
func _presentar_ajeno(peer_id: int, color: Color, metal: float, nombre: String, lugar: String,
		huella: int = 0, alpha: float = 1.0, comps: Array = [],
		piezas: Dictionary = {}) -> void:
	if peer_id == multiplayer.get_unique_id() or _peers.has(peer_id):
		return   # yo mismo, o ya lo conozco (llego dos veces): idempotente
	_registrar_peer(peer_id, color, metal, nombre, lugar, huella, alpha, false, piezas)
	# Su SEQUITO viaja en la misma presentacion (no solo el lider): si no, veria al lider del otro
	# cliente pero sus acompañantes no naceran hasta que ese cliente vuelva a tocar su grupo. Basta
	# con guardarlo: _mover_companeros crea los cuerpos con esta cara en cuanto lleguen sus posiciones.
	if not comps.is_empty():
		_peers[peer_id]["comps"] = IdsRed.de_red(comps)


# El host me dice que un peer ajeno se ha ido. Idempotente: con server_relay podria llegarme
# ademas mi propia señal peer_disconnected, y no pasa nada por limpiar dos veces.
@rpc("authority", "call_remote", "reliable", Canal.CONTROL)
func _quitar_ajeno(peer_id: int) -> void:
	_olvidar_peer(peer_id)


# Limpia la parte VISUAL y el registro de un peer: su avatar, su sequito y su entrada en _peers.
# El arbitraje del host (vetas, pisos, peleas) NO va aqui: eso se queda en _on_peer_disconnected,
# que es lo unico que corre cuando de verdad se cae un socket. Esto lo llaman los dos caminos.
func _olvidar_peer(peer_id: int) -> void:
	var a = _avatares.get(peer_id)
	if a != null and is_instance_valid(a):
		a.queue_free()
	_avatares.erase(peer_id)
	jugadores._quitar_companeros(peer_id)
	_peers.erase(peer_id)
	_viajando.erase(peer_id)


# LA SALA ACABA DE MONTAR UN PISO (etapa 2): los cuerpos de los que ya estan en ese lugar nacen en el. Sus
# acompañantes llegan solos con su proxima posicion (_mover_companeros).
func montar_cuerpos_del_lugar(lugar: String) -> void:
	for id in _peers:
		if String(_peers[id].get("lugar", "")) == lugar:
			_crear_avatar_nodo(id)


# Pinta el cuerpo de un peer con lo que se de el en _peers (si lo tengo delante). La foto sale de su huella: si aun no
# ha llegado, sin ella, y se repinta al llegar (_on_foto_llegada).
func pintar_avatar(peer_id: int) -> void:
	var a = _avatares.get(peer_id)   # SIN tipar: puede estar liberado
	if a == null or not is_instance_valid(a) or not a.has_method("aplicar_aspecto") or not _peers.has(peer_id):
		return
	var p: Dictionary = _peers[peer_id]
	a.aplicar_aspecto(p["color"], p["metal"], p["nombre"], fotos.pedir(int(p.get("huella", 0))),
		float(p.get("alpha", 1.0)), p.get("piezas", {}), p.get("equipo", {}))


# Ha llegado una foto: los cuerpos que la llevan (jugadores y acompañantes), repintados.
func _on_foto_llegada(huella: int) -> void:
	for id in _peers:
		if int(_peers[id].get("huella", 0)) == huella:
			pintar_avatar(id)
	jugadores.repintar_companeros(huella)


# Monta el nodo visual de un peer YA registrado (solo si compartimos lugar).
func _crear_avatar_nodo(peer_id: int) -> void:
	if not _peers.has(peer_id):
		return
	if _avatares.has(peer_id) and is_instance_valid(_avatares[peer_id]):
		return
	var p: Dictionary = _peers[peer_id]
	# Su cuerpo va al piso de SU lugar: en un cliente es la escena actual (lo de siempre); en la sala, que lleva varios
	# pisos, el de ese lugar (para que los enemigos de ese piso le vean y le persigan).
	var mundo: Node = PisoVivo.raiz_del_lugar(String(p["lugar"]), get_tree())
	if mundo == null:
		return
	var av: Node2D = _REMOTE_PLAYER.new()
	mundo.add_child(av)
	# De quien es este cuerpo: al alcanzarlo un bicho hay que mandarle la pelea a SU dueño. Va como
	# meta, mismo patron que el net_id de bichos y drops.
	av.set_meta("peer_id", peer_id)
	_avatares[peer_id] = av
	pintar_avatar(peer_id)
	if p["pos"] != Vector2.INF:
		av.ir_a(p["pos"])   # aparece donde iba, no en el origen
	# Su imbuicion, de lo ultimo que anuncio. Va DESPUES de guardar el avatar en _avatares porque
	# _aplicar_imbue_a_avatares lo busca ahi. Sin esto, entrar a una partida en marcha te mostraba
	# sin rastro a alguien que ya iba imbuido: el reparto en vivo (_set_imbue) solo alcanza a quien
	# ya estaba escuchando.
	jugadores._aplicar_imbue_a_avatares(peer_id, p.get("imbue", PackedInt32Array()))
	# Y su FAROLILLO, por el mismo motivo y con la misma trampa: sin esto, quien entra a mitad de
	# partida (o vuelve a montar la vista al viajar) pinta al compañero con el radio por defecto, que
	# es el suelo duro -- se veria a alguien con un farol bueno alumbrando un palmo hasta que se le
	# gastara el carbon y volviera a anunciar.
	jugadores._aplicar_luz_a_avatares(peer_id, float(p.get("luz", -1.0)))


func _on_peer_disconnected(id: int) -> void:
	var conocido := _peers.has(id)
	# Quien era y donde estaba, ANTES de olvidarle: para devolverle su pelea si vuelve (fase 5 de la BD).
	var ident_caido: String = _identidad_de_peer(id) if es_host else String(peleas._ident_de_ido.get(id, ""))
	if es_host and ident_caido != "":
		peleas.apuntar_caido(id, ident_caido, String(_peers.get(id, {}).get("lugar", "")))
	var piso_viejo: int = pisos._piso_de(id) if es_host else -1   # antes de olvidarle: lo lee de _peers
	_olvidar_peer(id)   # avatar, sequito y registro (la parte visual, comun con _quitar_ajeno)
	# Su marcha cuenta como salir de la mazmorra: libera sus vetas y, si era el ultimo
	# dentro, la expedicion se cierra (solo decide el host).
	if es_host:
		# Roster: avisar a los DEMAS clientes de que este se ha ido, para que borren su avatar (en
		# estrella no se enteran por su cuenta). A quien se cayo no hay a quien mandarselo.
		for otro in _peers:
			_quitar_ajeno.rpc_id(otro, id)
		_liberar_vetas_de(id)
		pesca._liberar_pesca_de(id)
		if hogar._taller_dueno == id:   # se fue con el taller cogido: se libera (su crafteo a medias se pierde)
			hogar._taller_dueno = 0
		if hogar._reservas.has(id):   # se fue con material reservado: lo suelta para que el otro lo vea libre
			hogar._reservas.erase(id)
			hogar._set_reservas.rpc(hogar._reservas)
			reservas_cambiadas.emit()
		# Sus filas EN VIVO del hogar se van con el: a partir de ahora manda la foto de
		# jugadores_mundo, que para quien no esta jugando es la buena. Sin esto se quedarian filas de
		# alguien que ya no esta, y vuelve el personaje fantasma por otra puerta.
		var ident_ida: String = _identidad_de_peer(id)
		if not ident_ida.is_empty() and hogar._roster_ajeno.erase(ident_ida):
			hogar.marcar_hogar_sucio()
		fotos.olvidar_peer(id)   # si vuelve es otra conexion: lo que pida se le manda de nuevo
		canales.olvidar_peer(id)   # y sus marcas de barrera, tambien de esa conexion
		hogar._con_baul.erase(id)   # y el baul, si lo vuelve a abrir
		# El piso en el que estaba puede haberse quedado vacio (la sala lo congelara).
		_viajando.erase(id)
		pisos.revisar_vacio(piso_viejo, id)
		# Y si se fue A MEDIA PELEA, los bichos que tenia reservados quedarian congelados para
		# siempre. Que cada dueño suelte los suyos.
		peleas._soltar_reservas_de.rpc(id)
		peleas._soltar_reservas_de(id)
		# Irse NO es morir: se le quita la marca de caido para que no cuente en el "¿habeis muerto
		# todos?" de _registrar_muerte (el que se va tambien deja de contar en _num_humanos).
		_muertos.erase(id)
		if _dentro.has(id):
			_dentro.erase(id)
			if _dentro.is_empty():
				pisos._cerrar_expedicion()
	# ¿Se ha ido el que llevaba la pelea que yo estoy espejando? Mi pantalla se queda huerfana:
	# sin el no llegan ni instantaneas ni turnos, y se quedaria colgada para siempre.
	if id == peleas._pelea_anfitrion:
		peleas._anfitrion_perdido()
	# SE LE HA CAIDO LA CONEXION a alguien de MI pelea (fase 5 de la BD): sus personajes se quedan un
	# rato y juegan solos (ver Net.peleas.marcar_caido). Solo si de verdad no se puede (no son suyos los
	# dobles), salen como antes.
	# (Etapa 3: en la sala, SU pelea de las que lleva.)
	var pe_suya: PeleaViva = peleas._pe_de_peer(id)
	var en_la_suya: bool = pe_suya != null and pe_suya.id != 0 and pe_suya.participantes.has(id)
	if en_la_suya and peleas.marcar_caido(id, ident_caido):
		pass
	# Si se ha ido alguien que estaba en MI pelea, sus personajes salen de ella (y sus reservas ya
	# las suelta el host mas arriba). Si no, la pelea esperaria un turno que no va a llegar nunca.
	elif en_la_suya:
		pe_suya.participantes.erase(id)
		pe_suya.dobles.erase(id)
		var mia: Node = peleas._pantalla_combate(pe_suya)
		if mia != null and (mia.get("salidas") != null):
			mia.salidas.sacar_a(id)
	# Solo avisar de gente que llego a ENTRAR (registrada): un intento rechazado por codigo
	# tambien dispara esta señal y no es "un jugador que se va".
	_modales_de.erase(id)
	if conocido:
		estado_cambiado.emit("Un jugador se ha ido.")
		# Somos uno menos: el host recuenta y difunde; los apartados por cupo van volviendo.
		if es_host:
			_sync_humanos()
	# SU IDENTIDAD SE VA CON EL, y va AL FINAL porque lo de arriba todavia la lee. _saludar rechaza a
	# quien traiga una identidad que ya esta dentro, y esto no se borraba nunca: el que salia al menu
	# no podia volver a entrar hasta que el host cerrase la sesion (playtest del 11/09/2026).
	_identidades.erase(id)
	_en_la_puerta.erase(id)


# El resto de señales de multiplayer.
func _on_peer_connected(_id: int) -> void:
	# El intercambio de aspecto lo dispara el handshake (_saludar/_presentarse), no esta señal:
	# aqui aun no sabemos el codigo ni el aspecto del que entra.
	pass


# Sacar al jugador de la escena en la que esta por orden del host o por un corte de red. TODAS las
# salidas de este tipo tienen que pasar por aqui, y no es cosmetico: la pila de modales vive en Game,
# que es un autoload y PERSISTE entre escenas. Si al jugador se le saca con un menu abierto (el de
# ESC es el caso tipico: el host guarda y cierra mientras el otro lo tiene delante), la pila se queda
# con su pausa puesta y la escena nueva NACE CONGELADA: no responde a nada y la unica salida es
# cerrar el juego a lo bruto. Es el mismo motivo por el que pause_menu._salir limpia antes de
# cambiar de escena.
func _sacar_a_escena(ruta: String) -> void:
	Game.modales.limpiar_modales()
	get_tree().change_scene_to_file(ruta)


func _on_connection_failed() -> void:
	if _fase_entrada == "conectando":
		_entrada_atascada("conectando")   # ENet se ha rendido antes que mi plazo: lo mismo, con su reintento
		return
	if tunel.modo == "cliente":
		estado_cambiado.emit("No se ha podido llegar por Steam a quien tiene el mundo abierto.")
	else:
		# IP mal escrita, host sin abrir, o no hay red: para el jugador es lo mismo.
		estado_cambiado.emit("No se ha encontrado ninguna partida en esa IP.")
	desconectar()


func _on_server_disconnected() -> void:
	# Se guarda ANTES de limpiar el flag: mas abajo hay que volver a saber si esto fue un rechazo, y
	# si se lee `_fui_rechazado` despues de ponerlo a false siempre parece que no lo fue -- y se le
	# pisaba al jugador el motivo de verdad ("tu identidad ya esta dentro") con un "se cerro el mundo".
	var rechazado := _fui_rechazado
	if rechazado:
		_fui_rechazado = false
		estado_cambiado.emit(_motivo_rechazo)
	else:
		estado_cambiado.emit("El anfitrión ha cerrado la partida.")
	# MUNDO COMPARTIDO: mi personaje vive en el mundo del host, asi que aqui no me queda nada que
	# jugar -- ni pueblo propio al que volver. Al menu de multijugador, y lo que hubiera sin guardar
	# se queda en el ultimo guardado del host (el suyo autoguarda cada minuto).
	if mundo_compartido:
		desconectar()
		if not rechazado:
			estado_cambiado.emit("Se cerró el mundo. Tu personaje queda guardado dentro de él.")
		_sacar_a_escena(Mundos.menu_al_salir())
		return
	# Si me pilla DENTRO de la mazmorra, de vuelta al pueblo: ese piso era del MUNDO DEL HOST
	# (su semilla); sin sesion no tiene sentido seguir alli.
	var en_mazmorra := _mi_lugar.begins_with("piso:")
	desconectar()
	if en_mazmorra:
		Game.current_floor = 1
		Game.mapa_visto.olvidar_mazmorra()
		_sacar_a_escena("res://scenes/levels/town.tscn")
