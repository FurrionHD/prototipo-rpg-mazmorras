# ============================================================
#  net_escaleras.gd  (hijo de Net: Net.escaleras; sin class_name)  --  VER AL COMPAÑERO METERSE POR UNA ESCALERA Y SALIR
#  POR LA OTRA (17/12). La sala avisa a los demas en cuanto le concede el viaje a uno (_se_mete); si lo tienes delante, sus
#  dibujos se van por la escalera. Cuando la sala dice que ya ha llegado (Net._cambiar_lugar) y es donde estas tu, salen
#  por la que tengan al lado. Solo lo pintan los jugadores: la sala no toca nada.
#  Con la piedra de retorno, el panel o una caida no hay aviso, y aparece y desaparece como siempre.
# ============================================================
extends Node

const Canal := preload("res://scripts/net/net_canales.gd")
const _Marcha := preload("res://scripts/ui/viaje/marcha_escalera.gd")
const ESPERA_MS := 1500    # lo que se espera a saber donde estan el y los suyos
const CERCA_AL_LLEGAR := 150.0   # la formacion de cuatro, desde el centro de la caracol
const SE_OYE := 260.0

var _andando: Dictionary = {}   # peer -> va por una escalera


# En la sala: 'quien' se va andando por una escalera. Su cuerpo sigue en el piso hasta que llega al otro lado (un par de
# segundos): mientras, los bichos ya no lo miran, que el no puede verlos ni defenderse.
func avisar(quien: int) -> void:
	if not Net.es_host:
		return
	if Net.soy_sala:
		for c in _cuerpos_de(quien):
			if c != null and is_instance_valid(c):
				c.remove_from_group(&"aliado")
	for pid in Net._peers:
		if pid != quien:
			_se_mete.rpc_id(pid, quien)


@rpc("authority", "call_remote", "reliable", Canal.CONTROL)
func _se_mete(emisor: int) -> void:
	_andando[emisor] = true
	var av = Net._avatares.get(emisor)   # sin tipar: puede estar liberado
	if av == null or not is_instance_valid(av) or not av.is_inside_tree():
		return
	var n: Node = preload("res://scripts/ui/viaje/meterse_ajeno.gd").lanzar(av.get_parent(), _cuerpos_de(emisor))
	if n != null and _cerca(av.global_position):
		Sonido.menus.pedir("encargo_escalera")


# Le han quitado el cuerpo a media escalera: lo borra meterse_ajeno.gd cuando su dibujo haya acabado de bajar.
func acaba_de_irse(c: Node) -> bool:
	if not c.has_meta(&"metiendose"):
		return false
	c.set_meta(&"borrar", true)
	return true


func _cuerpos_de(emisor: int) -> Array:
	var out: Array = [Net._avatares.get(emisor)]
	out.append_array(Net._avatares_comp.get(emisor, []))
	return out


func _cerca(pos: Vector2) -> bool:
	var yo := get_tree().get_first_node_in_group("player") as Node2D
	return yo != null and yo.global_position.distance_to(pos) < SE_OYE


# La sala dice que 'emisor' ya esta en 'lugar' (Net._cambiar_lugar, con su cuerpo ya creado si es donde estoy yo).
func ha_llegado(emisor: int, lugar: String) -> void:
	var andando: bool = _andando.get(emisor, false)
	_andando.erase(emisor)
	if not andando or Net.soy_sala or lugar != Net._mi_lugar:
		return
	var tope: int = Time.get_ticks_msec() + ESPERA_MS
	var cuerpos: Array = []
	while Time.get_ticks_msec() < tope:
		if String(Net._peers.get(emisor, {}).get("lugar", "")) != lugar or lugar != Net._mi_lugar:
			return
		cuerpos = _cuerpos_de(emisor)
		for c in cuerpos:
			if c != null and is_instance_valid(c) and c.get("_muneco") != null:
				c._muneco.visible = false
				c._nombre.visible = false
		if _colocados(emisor, cuerpos):
			break
		await get_tree().process_frame
	cuerpos = cuerpos.filter(func(c: Variant) -> bool: return c != null and is_instance_valid(c) and c.get("_muneco") != null)
	for c in cuerpos:
		c._muneco.visible = true
		c._nombre.visible = true
	if cuerpos.is_empty() or not cuerpos[0].is_inside_tree():
		return
	var sitio: Dictionary = _Marcha.sitio_cerca(get_tree(), cuerpos[0].global_position, CERCA_AL_LLEGAR)
	if sitio.is_empty():
		return
	const _Salir := preload("res://scripts/actors/player/salir_escalera.gd")
	var n: Node
	if sitio["plaza"]:
		n = _Salir.lanzar_en_plaza(cuerpos[0].get_parent(), cuerpos)
	else:
		n = _Salir.lanzar(cuerpos[0].get_parent(), cuerpos, sitio["boca"], sitio["normal"], not sitio["subiendo"])
	if _cerca(cuerpos[0].global_position):
		Sonido.menus.pedir("escalera_salir")


# Ya se sabe donde esta el y cada uno de los suyos.
func _colocados(emisor: int, cuerpos: Array) -> bool:
	if cuerpos.size() < 1 + (Net._peers.get(emisor, {}).get("comps", []) as Array).size():
		return false
	for c in cuerpos:
		if c == null or not is_instance_valid(c) or c.get("_objetivo") == Vector2.INF:
			return false
	return true
