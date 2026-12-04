# ============================================================
#  botin_cuerpo.gd  (sin class_name: lo usan recolectar.gd y cartera_ops_botin.gd por preload)
#  LO QUE DEJA UN CUERPO AL EXTRAERLO: el cristal y la tirada de material, nucleo, runa y carne. Salio de recolectar.gd el
#  04/12 (SALA DUENA): lo ejecuta LA SALA con el cadaver de verdad. El jugador juega el minijuego y dice como le salio
#  (la calidad); que cristal es, cuantos caen y si el cuerpo era suyo lo decide ella.
#
#  LOS MODIFICADORES (mods) salen del personaje y de su cuchillo, que aun lleva el juego del jugador (tandas 3 y 4): los
#  manda el y la sala los RECORTA a lo mas que puede dar el juego (limpiar). El Pulso de joyero no: lo mira en su ficha.
# ============================================================
extends RefCounted

const SUERTE_MAX := 2.0
const DOBLE_MAX := 0.25


# Los mios, en el juego del jugador, al cerrar el minijuego. 'cuchillo' se fijo al abrirlo (start_extraction).
static func mods(cuchillo: float) -> Dictionary:
	var lid: PersonajeData = Game.grupo.lider()
	return {"joyero": Game.excelia.tiene_pasiva("reco_extraccion"), "cuchillo": cuchillo,
		"suerte": lid.estados_drop_mult if lid != null else 1.0, "doble": lid.estados_drop_doble if lid != null else 0.0,
		"dev": Game.recolectar.dev_force_drop}


static func limpiar(m: Dictionary, joyero: bool) -> Dictionary:
	return {"joyero": joyero, "cuchillo": _num(m, "cuchillo", 1.0, 1.0, 1.0 + Upgrades.CUCHILLO_DROP_TOPE),
		"suerte": _num(m, "suerte", 1.0, 0.0, SUERTE_MAX), "doble": _num(m, "doble", 0.0, 0.0, DOBLE_MAX),
		"dev": Net.ficha.PANEL_DESARROLLO and bool(m.get("dev", false))}


static func _num(m: Dictionary, k: String, serie: float, lo: float, hi: float) -> float:
	var v = m.get(k, serie)
	return clampf(float(v), lo, hi) if (v is float or v is int) and is_finite(float(v)) else serie


# La categoria del cristal de ESE cuerpo, ponderada por el poder del bicho. El +1 del MUTANTE va dentro (ver
# EnemyData.categoria_cristal: la comparte el cadaver podrido).
static func categoria(corpse: Node) -> int:
	var t: float = corpse.poder_normalizado() if corpse.has_method("poder_normalizado") else 0.5
	return corpse.data.categoria_cristal(t, bool(corpse.get("mutante")), _mutacion(corpse))


static func _mutacion(corpse: Node) -> StringName:
	return StringName(corpse.get("mutacion")) if corpse.get("mutacion") != null else &""


# Mete el cristal en la bolsa (la de Game: en la sala, la del jugador montada) y deja en el suelo lo demas. Devuelve
# cuantos cristales han entrado.
static func extraer(corpse: Node, calidad: int, m: Dictionary, lugar: String = "") -> int:
	var cristal := Cristal.new()
	cristal.categoria = categoria(corpse)
	cristal.calidad = calidad as Cristal.Calidad
	var cuantos: int = 0
	if not cristal.se_pierde():
		cuantos = 2 if bool(m["joyero"]) else 1   # Pulso de joyero: uno de mas, igual
		Game.cristales.anadir(cristal, cuantos)
		print("Obtienes %d cristal(es) categoria %d (%s)." % [cuantos, cristal.categoria, cristal.calidad_texto()])
		Game.recolectar._aviso_recogida("Cristal T%d" % cristal.categoria, cuantos, cristal.calidad_texto())
	_al_suelo(corpse, tirar(corpse, calidad_material(calidad), m), lugar)
	return cuantos


# Calidad del material que cae, HEREDADA de la del cristal que extrajiste (mismo enum en Cristal y MaterialItem): cristal
# intacto -> material intacto (premia el minijuego, no el grindeo). Unico matiz: un cristal ROTO (se pierde) no deja el
# material tambien roto (seria doble castigo y ademas ROTO se descarta): baja a DAÑADO.
static func calidad_material(cal: int) -> MaterialItem.Calidad:
	return mini(cal, int(MaterialItem.Calidad.DANADO)) as MaterialItem.Calidad


# Calidad de UNA pieza, con el Pulso de joyero puesto. Se tira POR PIEZA (una piel puede salir pura y su nucleo no), y
# solo si la extraccion fue PERFECTA (INTACTO).
static func _calidad_joyero(calidad: MaterialItem.Calidad, joyero: bool) -> MaterialItem.Calidad:
	if not joyero or calidad != MaterialItem.Calidad.INTACTO or randf() >= Game.recolectar.PASIVA_RECO_PURO:
		return calidad
	return MaterialItem.Calidad.PURO


# Tira (o no) lo que suelta el monstruo. Son tiradas INDEPENDIENTES, y esa separacion es el punto del modelo de familias:
#   - el material CORRIENTE (la baba): frecuente, va a las pociones.
#   - el NUCLEO: raro de verdad, va a mejorar el equipo.
static func tirar(corpse: Node, calidad: MaterialItem.Calidad, m: Dictionary) -> Array[MaterialItem]:
	var data: EnemyData = corpse.data
	var caidos: Array[MaterialItem] = []
	# Factor por PROFUNDIDAD: el mismo bicho rinde menos en los pisos donde acaba de aparecer y llega al 100% mas abajo. Es
	# lo que hace que bajar a por SU material compense. Los jefes salen a 1.0 solos (ver EnemyData.drop_factor_piso).
	# EL PISO DEL CADAVER, no el de la maquina (30/10): la sala lleva varios pisos.
	var f_piso: float = data.drop_factor_piso(PisoVivo.numero_de(corpse))
	# PULSO DE JOYERO: sube las DOS probabilidades. Se suma DESPUES del factor de piso: es tu pulso, no el bicho.
	var joyero: bool = bool(m["joyero"])
	var mas: float = Game.recolectar.PASIVA_JOYERO_DROP if joyero else 0.0
	var mas_n: float = Game.recolectar.PASIVA_JOYERO_NUCLEO if joyero else 0.0
	# PLATO DE LA FORTUNA, del LIDER: el botin cae al suelo para el grupo entero.
	#   - suerte: MULTIPLICA las probabilidades (antes del clamp, para que no regale un 100%).
	#   - doble:  cuando el material ya ha salido, a veces sale el doble. Se tira aparte para que el golpe de suerte se vea.
	var doble: float = float(m["doble"])
	# MUTANTE (mini-jefe): suelta como dos. En material y nucleo, NO en la cocina: lo que compensa pelearlo es su NUCLEO.
	var mutante: bool = bool(corpse.get("mutante"))
	var mut: float = float(EnemyData.mult_mutante(bool(corpse.get("es_boss")),
		data.grado_de(true, _mutacion(corpse)))["botin"]) if mutante else 1.0
	# CUCHILLO DE DESOLLAR: multiplica, como la suerte, lo que ya tiene el bicho. Solo material y nucleo: la carne se queda
	# como esta, lo pidio el jefe.
	var mult: float = f_piso * float(m["suerte"]) * mut * float(m["cuchillo"])
	var dev: bool = bool(m["dev"])

	if data.drop_material != null and randf() < (1.0 if dev else clampf(data.drop_chance * mult + mas, 0.0, 1.0)):
		var cuantos: int = randi_range(maxi(1, data.drop_cantidad_min), maxi(1, data.drop_cantidad_max))
		if doble > 0.0 and randf() < doble:
			cuantos *= 2
		for _i in range(cuantos):
			caidos.append(MaterialItem.crear(data.drop_material, _calidad_joyero(calidad, joyero)))

	if data.nucleo != null and randf() < (1.0 if dev else clampf(data.nucleo_chance * mult + mas_n, 0.0, 1.0)):
		# El nucleo tambien puede salir doble: es lo caro, y dejarlo fuera haria que el plato solo se notase en la baba.
		for _i in range(2 if doble > 0.0 and randf() < doble else 1):
			caidos.append(MaterialItem.crear(data.nucleo, _calidad_joyero(calidad, joyero)))

	# LA RUNA (08/10/2026): casi nunca del normal, mucho de sus mutantes (Runas.DROP_RUNA por grado). Sin factor de
	# piso, suerte ni cuchillo: es lo que se gana por PELEARSE con el mutante, no por desollar bien.
	if data.drop_runa != null:
		var grado: int = data.grado_de(mutante, _mutacion(corpse))
		if randf() < (1.0 if dev else float(Runas.DROP_RUNA[clampi(grado, 0, Runas.DROP_RUNA.size() - 1)])):
			caidos.append(MaterialItem.crear(data.drop_runa, MaterialItem.Calidad.NORMAL))

	# La de COCINA (carne) va aparte y no la tocan ni el factor de piso ni el Pulso de joyero: una rata del piso 1 tiene la
	# misma carne que la del 4, y el joyero no hace mejor carnicero a nadie.
	if data.drop_extra != null and randf() < (1.0 if dev else clampf(data.drop_extra_chance, 0.0, 1.0)):
		for _i in range(randi_range(maxi(1, data.drop_extra_min), maxi(1, data.drop_extra_max))):
			caidos.append(MaterialItem.crear(data.drop_extra, calidad))
	return caidos


# Lo deja en el SUELO donde estaba el cuerpo, cuando ha terminado de desvanecerse. Por la red: el suelo es el MISMO para
# todos y quien llega primero se lo lleva.
static func _al_suelo(corpse: Node, caidos: Array[MaterialItem], lugar: String) -> void:
	if caidos.is_empty():
		return
	var pos: Vector2 = corpse.global_position
	await Game.get_tree().create_timer(0.7).timeout
	for item in caidos:
		Net.suelo.solicitar_soltar(item, pos + Vector2(randf_range(-14.0, 14.0), randf_range(-14.0, 14.0)), 1, lugar)
		print("El monstruo deja en el suelo: ", item.nombre(), " (", item.calidad_texto(), ")")
