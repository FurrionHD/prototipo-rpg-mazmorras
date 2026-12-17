# ============================================================
# COMO LLEGA EL GRUPO POR UNA ESCALERA (08/12, el jefe, con dibujos: "hay que arreglar como aparecen los personajes al subir
# y bajar de piso"; "siempre mirando al lado contrario de donde han salido, en la superficie igual; si solo es uno, pues
# delante; con dos, uno delante del otro; con tres, el lider delante y dos detras a los lados; con cuatro, dos y dos").
# Antes aparecian en fila diagonal (el rastro de party_trail sembrado hacia cualquier lado). Ahora, delante de la BOCA
# de la escalera por la que se llega, en FORMACION, todos mirando hacia fuera de ella ('normal' = hacia el suelo):
#   1: · delante                      2: lider delante y el otro detras, en fila
#   3: lider delante, dos detras a los lados        4: dos y dos (el lider delante a la izquierda)
# El lider se coloca con player.recolocar; los compañeros con party_trail.formacion, que los deja QUIETOS en su puesto
# hasta que el lider se mueve (si no, echaban a andar al instante a ponerse en fila).
# (tema de piso/actores.gd; sin class_name, por preload)
# ============================================================
extends RefCounted

const DELANTE := 20.0      # de la boca al puesto mas cercano (px de mundo) (08/12, el jefe: "mas pegados a las escaleras")
const FILA := 32.0         # de una fila a la siguiente (08/12: "un poco mas juntos")
const ANCHO := 18.0        # medio hueco entre dos que van lado a lado (08/12: "un poco mas juntos")


# Los puestos, el del LIDER primero. 'n' = cuantos sois (lider incluido).
static func puestos(n: int, boca: Vector2, normal: Vector2) -> Array:
	var d: Vector2 = normal.normalized()
	var a := Vector2(-d.y, d.x)
	var cerca: Vector2 = boca + d * DELANTE
	var lejos: Vector2 = cerca + d * FILA
	match n:
		1:
			return [cerca]
		2:
			return [lejos, cerca]
		3:
			return [lejos, cerca + a * ANCHO * 1.3, cerca - a * ANCHO * 1.3]
	var out: Array = [lejos - a * ANCHO, lejos + a * ANCHO, cerca - a * ANCHO, cerca + a * ANCHO]
	for i in range(4, n):   # (por si algun dia sois mas: filas de dos hacia dentro)
		out.append(lejos + d * FILA * float((i - 2) / 2) + a * ANCHO * (1.0 if i % 2 == 1 else -1.0))
	return out


# Coloca al jugador y a su sequito delante de la boca, mirando hacia 'normal'. 'gen' para no dejar a nadie en la roca.
static func colocar(jugador: Node2D, gen: DungeonGenerator, boca: Vector2, normal: Vector2, desde_abajo: bool = false) -> void:
	var sequito: Node = jugador.get("_sequito") as Node
	# el GRUPO de verdad, no los cuerpos que ya hay: al entrar desde el pueblo los compañeros aun no se han creado
	var cuantos: int = 1 + Game.grupo.companeros().size()
	var lista: Array = puestos(cuantos, boca, normal)
	if gen != null:   # (en el pueblo no hay rejilla de mazmorra: alli el sitio de delante de la caracol es plaza)
		for i in lista.size():
			lista[i] = preload("res://scripts/world/piso/escaleras_pared.gd").suelo_cerca(gen, lista[i])
	if jugador.has_method("recolocar"):
		jugador.recolocar(lista[0])
	if "_facing" in jugador:
		jugador.set("_facing", normal.normalized())
	if sequito != null and sequito.has_method("formacion") and sequito.is_node_ready():
		sequito.call("formacion", lista.slice(1), normal.normalized())
	else:
		# al entrar desde el pueblo el piso se monta ANTES que el sequito: la orden se deja apuntada en el jugador y
		# party_trail la recoge al nacer (su _ready)
		jugador.set_meta("llegada_formacion", {"puestos": lista.slice(1), "mira": normal.normalized()})
	if Cargando.tapando_piso():
		_al_verse(jugador, boca, normal, desde_abajo, gen == null)


# Cuando se destape la pantalla, salen ANDANDO de la escalera hasta esos puestos (salir_escalera.gd).
static func _al_verse(jugador: Node2D, boca: Vector2, normal: Vector2, desde_abajo: bool, plaza: bool) -> void:
	await Cargando.descubierto
	if not is_instance_valid(jugador) or not jugador.is_inside_tree():
		return
	var sequito: Node = jugador.get("_sequito") as Node
	var quienes: Array = [jugador]
	if sequito != null:
		quienes.append_array(sequito.get("_cuerpos"))
	Sonido.menus.pedir("escalera_salir")
	const _Salir := preload("res://scripts/actors/player/salir_escalera.gd")
	if plaza:
		_Salir.lanzar_en_plaza(jugador.get_parent(), quienes)
	else:
		_Salir.lanzar(jugador.get_parent(), quienes, boca, normal, desde_abajo)
