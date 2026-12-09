# ============================================================
#  resource_node.gd
#  Lo que se RECOLECTA en el mapa: una VETA (pegada a la pared de una sala), una PLANTA
#  (en un pasillo), una ENREDADERA de la que sacar MADERA (trepando la pared del pasillo), una
#  PIEDRA DE SAL (roca, como la veta) o una mata del HUERTO (los silvestres de comer).
#  Se interactua con F, abre su minijuego y suelta el material.
#
#  NO tiene colision a proposito: no quiero que una planta te tape un pasillo de 3 celdas
#  ni que una veta te empuje contra la pared. Estorbar no es interesante; decidir si te
#  paras a picar con bichos deambulando, si.
#
#  Grupo propio "recolectable" (y no "interactable"): en player.interaccion._try_interact los
#  interactuables van ANTES que los cadaveres, asi que una veta en el grupo equivocado
#  volveria inextraible al bicho que muriese encima de ella.
#
#  Una vez agotado se desvanece, y su CELDA se apunta en la memoria del piso: al volver,
#  la veta picada no reaparece entera (ver dungeon_floor).
#  Aspecto placeholder por codigo; el arte va al final.
# ============================================================

extends Node2D

# El tipo viaja como NUMERO (dungeon_floor lo pasa asi y Net lo reconstruye), o sea que todo valor
# nuevo va al FINAL: 0 veta, 1 planta, 2 madera, 3 sal, 4 huerto.
#
# SAL y HUERTO son los dos sitios de la DESPENSA (ver MaterialData.Tipo.DESPENSA). No traen minijuego
# propio: la sal es roca y va con el de mineria, el huerto es tallo y va con el de herboristeria. Lo
# que los hace distintos de una veta o una planta es que tienen su PROPIA tabla y su propio cupo (asi
# no le quitan sitio al mineral de forjar) y que tardan el DOBLE en volver (ver
# Game.recolectar.RESPAWN_LENTO_SEGUNDOS): son el grifo de la comida.
# CARBON va el ULTIMO, como todo valor nuevo: este enum viaja por RED como numero (ver Net) y se
# guarda en el save. Es roca, asi que se pica con el pico y comparte el minijuego de la veta; lo
# que lo separa es que tiene TABLA y CUPO propios -- si saliera de la tabla de vetas, cada carbon
# seria un mineral de forjar que no sale, y el carbon no es opcional: es con lo que se ve.
enum Tipo { VETA, PLANTA, MADERA, SAL, HUERTO, CARBON }

var tipo: int = Tipo.VETA
# OJO con el nombre: NO puede llamarse 'material'. Esto es un Node2D, y CanvasItem ya tiene
# una propiedad 'material' (la del shader): declararla aqui la pisa y Godot ni compila.
var material_data: MaterialData = null
var celda: Vector2i = Vector2i.ZERO
var agotado: bool = false
# Nace con un fundido de entrada en vez de aparecer de golpe. Lo pone DungeonFloor cuando el nodo
# viene del RESPAWN en vivo (puede brotar delante de tus narices); al generar el piso, no.
var brotando: bool = false
# (08/12) La VETA sale de su pared: de que lado y donde pegarla, lo pone el piso al crearla (MenaAspecto.preparar).
var mena: Dictionary = {}
const _TMena := preload("res://scripts/world/mena_aspecto.gd")
const _TArbol := preload("res://scripts/world/arbol_aspecto.gd")   # (08/12) cada madera, su arbol
const _TDespensa := preload("res://scripts/world/despensa_aspecto.gd")   # (08/12) los silvestres y la sal
const _TPlanta := preload("res://scripts/world/planta_aspecto.gd")   # (08/12) las plantas, de su grieta

var _rect: ColorRect = null
var _lbl: Label = null
var _fx: CPUParticles2D = null


func _ready() -> void:
	add_to_group("recolectable")
	_crear_aspecto()
	# Espejo de agotar(): el que vuelve por respawn entra con el mismo fundido con el que se fue.
	if brotando:
		modulate.a = 0.0
		create_tween().tween_property(self, "modulate:a", 1.0, 0.45)
	# EL ARBOL TAPA a quien pasa por detras (ver _process). Lo demas (vetas, matas, sal) no llega a la
	# altura de la cabeza y se queda siempre debajo.
	if tipo == Tipo.MADERA:
		z_as_relative = false
	set_process(tipo == Tipo.MADERA)


# UN ARBOL MIDE 68x104 y no choca: quien pasa por detras (mas al norte que su tronco) mete el cuerpo en la
# copa y el arbol tiene que taparle; quien pasa por delante, al reves. Misma regla que un enemigo pegado a
# un personaje (Game.z_frente_a_personajes), con el alcance de la copa y un margen para la faena de talar,
# donde el personaje se planta al lado del tronco a su misma altura.
const ARBOL_CERCA := Vector2(56.0, 150.0)   # (08/12) los arboles altos (arbol_aspecto.gd) llegan a ~160
const ARBOL_MARGEN := 8.0

func _process(_delta: float) -> void:
	z_index = _TArbol.z_frente(self, ARBOL_CERCA, ARBOL_MARGEN)   # (08/12) tambien con los enemigos


# Se pica con el PICO: la veta de mineral y la piedra de sal (que tambien es roca).
func es_veta() -> bool:
	return tipo == Tipo.VETA or tipo == Tipo.SAL or tipo == Tipo.CARBON

func es_madera() -> bool:
	return tipo == Tipo.MADERA

# ¿Es de la DESPENSA? Lo unico que cambia: tarda el doble en volver (ver Game.recolectar._cerrar_recoleccion).
func es_despensa() -> bool:
	return tipo == Tipo.SAL or tipo == Tipo.HUERTO


# Lo que dice el boton flotante del HUD al tenerlo a mano (ver player.texto_interaccion).
# Con el NOMBRE del material de este nodo ("Minar Cobre", "Recoger Hierba lunar"): lo pidio el usuario,
# para saber que es antes de ponerse a picar.
func texto_interaccion() -> String:
	var nombre: String = material_data.nombre if material_data != null else ""
	var verbo: String = "Recoger"
	match tipo:
		Tipo.VETA, Tipo.CARBON, Tipo.SAL: verbo = "Minar"
		Tipo.MADERA: verbo = "Talar"
		Tipo.HUERTO: verbo = "Cosechar"
	return ("%s %s" % [verbo, nombre]).strip_edges()


# Lo llama el jugador al pulsar F (ver player.interaccion._try_interact).
func interactuar() -> void:
	if agotado or material_data == null:
		return
	# MULTIJUGADOR: la veta la trabaja UNO a la vez. Se le pide al host; si esta libre, el te
	# abre el minijuego (abrir_minijuego via Net); si no, te llega el toast "esta ocupado".
	# En la ARENA no: lo que planta el spawner de materiales es de quien lo planta, y su celda (0,0) y
	# su piso (el de juego) chocarian con las vetas de verdad del piso 1 en el candado del host.
	if not Game.arena_mapa.es_arena():
		Net.recoleccion.solicitar_veta(celda, Game.current_floor)
		return
	abrir_minijuego()


# El minijuego que toque segun el tipo. Separado de interactuar() para que la concesion del
# host (multi) pueda abrirlo sin repetir este despacho.
func abrir_minijuego() -> void:
	if agotado or material_data == null:
		return
	if es_veta():
		Game.recolectar.start_mineria(self)
	elif es_madera():
		Game.recolectar.start_talado(self)
	else:
		Game.recolectar.start_herboristeria(self)


# Ya lo has sacado: se desvanece. Quien avisa a la memoria del piso es Game (que sabe
# en que piso estamos), no el nodo.
func agotar() -> void:
	agotado = true
	remove_from_group("recolectable")
	# Antes del fundido: si no, la veta sigue soltando destellos mientras se desvanece.
	Particulas.apagar(_fx)
	var tw := create_tween()
	tw.tween_property(self, "modulate:a", 0.0, 0.45)
	tw.tween_callback(queue_free)


# ============================================================
#  LA FAENA: lo que le pasa al recurso cuando le das (ver scripts/world/faena.gd)
# ============================================================
# Un golpe lo SACUDE: un temblor corto de lado a lado que se apaga. 'fuerza' 1 = golpe limpio; el
# bruto sacude mas y el flojo casi nada. Va con el arbol en PAUSA (la faena pausa el juego en
# solitario, como la pesca), asi que el tween se salta la pausa a proposito.
var _base_pos := Vector2.INF
var _temblor: Tween = null

# Mientras lo trabajas, el cartel de encima sobra (ya no hay ninguno: la F la dice el boton flotante del
# HUD, ver hud.gd). Se queda por si vuelve.
func en_faena(si: bool) -> void:
	if _lbl != null:
		_lbl.visible = not si


func sacudir(fuerza: float = 1.0) -> void:
	if _base_pos == Vector2.INF:
		_base_pos = position
	if _temblor != null and _temblor.is_valid():
		_temblor.kill()
	position = _base_pos
	var a: float = 2.2 * fuerza
	_temblor = create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	for k in [1.0, -0.75, 0.5, -0.3, 0.0]:
		_temblor.tween_property(self, "position", _base_pos + Vector2(a * k, 0.0), 0.035)


# Donde cae el golpe, en coordenadas de MUNDO: el centro del dibujo, que asoma por encima del pie
# de la celda (ver _crear_sprite). De ahi saltan las esquirlas.
# 'altura' es la fraccion del dibujo, desde el pie: la veta se pica por la mitad y la enredadera, que
# es alta, se tala abajo.
func punto_golpe(altura: float = 0.4) -> Vector2:
	var alto: float = 25.0 * altura
	var fam: String = _familia_sprite()
	if fam != "":
		alto = float(RecolectableSprites.lienzo(fam).y) * altura
	return global_position + Vector2(0.0, 6.0 - alto)


func _crear_aspecto() -> void:
	var color: Color = material_data.color if material_data != null else Color(0.7, 0.7, 0.7)

	if _crear_sprite(color):
		return
	_crear_aspecto_placeholder(color)


# EL SPRITE de verdad (RecolectableSprites). Son DOS Sprite2D, uno encima del otro:
#   CUERPO -> la roca / el tronco / las hojas. Neutro, nunca se tiñe.
#   TINTE  -> solo el mineral (o el fruto), modulado con material_data.color.
# Sin esa separacion, tintar el sprite entero convertia cada veta en un manchurron del color del
# metal y la roca de alrededor tambien salia cobriza.
#
# El MODELO sale de la celda, no de un randf: asi la misma veta se ve igual cada vez que se
# reconstruye el piso, y en multijugador el invitado ve la misma que el host sin que viaje nada.
func _crear_sprite(color: Color) -> bool:
	var fam: String = _familia_sprite()
	if fam == "":
		return false
	if (fam == "veta" or fam == "carbon") and not mena.is_empty():
		var sm: Sprite2D = _TMena.pintar(self, material_data, mena)
		if sm != null and fam == "carbon":
			return true   # (el carbon no es metal: no destella)
		if sm != null:
			var tam: Vector2 = sm.texture.get_size() * sm.scale * 0.6
			_crear_destellos(tam, sm.position - tam * 0.5)
			return true
	if fam == "madera" and _TArbol.pintar(self, material_data, celda) != null:
		return true
	if fam == "planta" and _TPlanta.pintar(self, material_data, celda, String(get_meta("tramo", "roca"))) != null:
		return true
	if (fam == "sal" or fam == "huerto") and _TDespensa.pintar(self, material_data, celda, mena, String(get_meta("tramo", "roca"))) != null:
		return true   # (08/12) la despensa con su dibujo: del suelo o pegada a la pared (despensa_aspecto.gd)
	var modelo: int = RecolectableSprites.modelo_de(celda)
	# El SUB-TIER entra en la silueta, no solo en el tinte: cobre bruto, veteado y profundo son tres
	# dibujos distintos (veta/carbon/madera lo usan; el resto ignora la forma por ahora).
	var forma: int = material_data.forma_recolectable() if material_data != null else 0
	# La MADERA ademas cruza la ESPECIE (pino/roble/cipres), que sale del TIER y no del sub-tier:
	# resource_node es quien conoce la familia, asi que el cruce se hace aqui y no en
	# RecolectableSprites (que solo sabe indexar por 'forma', sea lo que sea que signifique).
	# La PLANTA y la VETA usan el mismo indice (tier-1)*3+subtier, pero cada una de las 9
	# combinaciones es una especie/mineral con nombre propio (ver RecolectableSprites._planta()/
	# _veta()), no una formula compartida. "carbon" se queda fuera: sus 10 materiales no forman
	# un 3x3 limpio, asi que sigue con las 3 formas genericas de siempre.
	if (fam == "madera" or fam == "planta" or fam == "veta") and material_data != null:
		forma = (clampi(material_data.tier, 1, 3) - 1) * 3 + forma
	var t: Vector2i = RecolectableSprites.lienzo(fam)
	for tinte in [false, true]:
		var s := Sprite2D.new()
		s.texture = RecolectableSprites.textura(fam, forma, modelo, tinte)
		s.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		# El sprite se apoya con el PIE en la celda: estas cosas se plantan EN el suelo, y
		# centradas se quedan flotando.
		s.centered = false
		s.position = Vector2(-float(t.x) * 0.5, -float(t.y) + 6.0)
		# El TINTE (mineral/fruto) lleva el color a saco; el CUERPO (roca/tronco) solo un lavado
		# suave -- si no, dos sub-tiers "profundos" con la matriz casi toda oscura se leen igual
		# de un vistazo por mucho que el mineral suelto sea de otro color.
		s.modulate = color if tinte else RecolectableSprites.tinte_cuerpo(color)
		# Brillo metalico SOLO en el tinte del mineral de verdad (familia "veta": cobre/hierro/
		# acero). Ni el carbon (roca, no metal) ni la roca que lo rodea destellan.
		if tinte and fam == "veta":
			s.material = RecolectableSprites.material_metal()
		add_child(s)
	_crear_destellos(Vector2(t), Vector2(-float(t.x) * 0.5, -float(t.y) + 6.0))
	return true


func _familia_sprite() -> String:
	match tipo:
		Tipo.SAL:
			return "sal"
		Tipo.HUERTO:
			return "huerto"
		Tipo.MADERA:
			return "madera"
		Tipo.PLANTA:
			return "planta"
		Tipo.VETA:
			return "veta"
		Tipo.CARBON:
			return "carbon"
	return ""


# El rectangulo de color de toda la vida. Se queda como RESPALDO: si algun dia entra un tipo de
# nodo sin sprite (o se toca el generador y falla), sigue viendose algo en vez de nada.
func _crear_aspecto_placeholder(color: Color) -> void:
	var tam: Vector2
	var esquina: Vector2
	if tipo == Tipo.SAL:
		# La sal es un terron cuadrado que asoma de la roca: mas pequeña que una veta y con la misma
		# altura que anchura, para no confundirla con el mineral desde el otro lado del pasillo.
		tam = Vector2(18, 18)
		esquina = Vector2(-9, -9)
	elif tipo == Tipo.HUERTO:
		# La mata de comer va a ras de suelo: ancha y baja, lo contrario que el manojo de la planta.
		tam = Vector2(20, 12)
		esquina = Vector2(-10, -6)
	elif es_veta():
		# La veta es un bulto en la roca: ancha y baja.
		tam = Vector2(26, 18)
		esquina = Vector2(-13, -9)
	elif es_madera():
		# La enredadera TREPA por el muro: muy alta y muy estrecha. Se distingue de la planta
		# de un vistazo, que es lo unico que le pido a un placeholder.
		tam = Vector2(10, 34)
		esquina = Vector2(-5, -26)
	else:
		# La planta es un manojo: estrecha y alta.
		tam = Vector2(14, 22)
		esquina = Vector2(-7, -14)

	_rect = ColorRect.new()
	_rect.size = tam
	_rect.position = esquina
	_rect.color = color
	add_child(_rect)

	_crear_destellos(tam, esquina)


# DESTELLOS del color de su RANGO. Ojo: el cuerpo lleva material_data.color (que dice QUE es: un
# marron para el cuero, un cobrizo para el cobre) y el destello lleva color_rango() (que dice lo
# BUENO que es). Son dos ejes distintos a proposito -- los tres cobres son marrones casi iguales,
# y el destello es lo que los separa de un vistazo.
#
# Se le pasa el TAMAÑO real de la silueta, asi que la enredadera centellea a lo largo de sus 34px
# en vez de en un cuadradito central. Y se coloca en el CENTRO del rect, que no es el origen del
# nodo (la enredadera y la planta cuelgan hacia arriba).
#
# MULTIJUGADOR: nada que sincronizar AQUI, pero no es gratis. El invitado genera el mismo piso con
# Net.semilla_host y deriva el color por su cuenta; que le salga el MISMO material depende de que la
# tirada este sembrada con (semilla del piso, celda, nonce), y el nonce del respawn lo manda el host
# (ver dungeon_floor.estanque_recolectables._material_del_sitio y Net.recoleccion._revivir_celda). Cuando esa tirada iba al randf()
# global, cada uno veia un sub-tier distinto en la misma veta.
func _crear_destellos(tam: Vector2, esquina: Vector2) -> void:
	if material_data == null:
		return
	_fx = Particulas.destellos(self, material_data.color_rango(), tam,
		material_data.rango_intensidad())
	_fx.position = esquina + tam * 0.5
