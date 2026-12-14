# ============================================================
# COMO SE VE lo que se queda en el suelo, las raices, el olor y la carne
# (tema de combat_tactico.gd: combat.turno_mapa.charcos_vista; llega a el por _tm)
# ============================================================
extends RefCounted
const _TLuzQueda = preload("res://scripts/fx/magia_mayor/luz_queda.gd")
const _TSueloMagia = preload("res://scripts/fx/magia_suelo_zona.gd")   # (10/12) el suelo de las magias poco comunes   # (06/12) la zona de la Luz restauradora

const _TNubeQueda = preload("res://scripts/fx/nube_queda.gd")
const _TZonas = preload("res://scripts/ui/tactico/zonas_jugador.gd")
const Pantalla = preload("res://scripts/ui/combat.gd")
const Mod = preload("res://scripts/ui/combat_tactico.gd")

var _pantalla: Pantalla
var _tm:
	get: return _pantalla.turno_mapa


func _init(pantalla: Pantalla) -> void:
	_pantalla = pantalla


var _sitio_vis: Dictionary = {}      # clave -> donde se pinto
var _charco_vis: Dictionary = {}     # clave -> BestiaAire (o una lista de ellos, el rastro)
var _pisado: Dictionary = {}         # Combatant -> {clave: true}: los que ya se llevo este turno (uno por charco)
var _desde_charco: Dictionary = {}   # Combatant -> de donde parte lo que anda (sus pies)
var _orden_estrellas: Dictionary = {}   # Combatant -> [clase...] de la mas vieja a la mas nueva


# ------------------------------------------------------------
#  LA SEGADORA MUTANTE (05/11; plan elegant-popping-firefly)
# ------------------------------------------------------------
# ZONA DE SIEGA (la de sierra, Combatant.zona_siega): quien ENTRE o SE MUEVA dentro de su alcance se lleva un tajo de
# zona_siega x su golpe, fuera de turno, UNA VEZ POR TURNO SUYO. Como los charcos: lo andado (a-b, en recta) al cerrar
# su accion; quedarse quieto dentro no cuenta. Solo quien lleva la pelea (el golpe viaja como cualquier otro).
var _segados: Dictionary = {}   # Combatant (de los tuyos) -> {Combatant (la segadora): true} en este turno suyo


func _pisar_si(c: Combatant, a: Vector2, b: Vector2) -> void:
	if not c.is_alive() or not _pantalla._aliados.has(c):
		return
	# UNA VEZ POR TURNO Y POR CHARCO (06/10, el rastro de pinchos: "la primera vez que lo pisas por turno").
	var ya: Dictionary = _pisado.get(c, {})
	for clave in _tm._charcos.keys():
		if ya.has(clave) or not _tm._charcos.has(clave):
			continue
		var ch: Dictionary = _tm._charcos[clave]
		var f = ch["f"]
		if ch.get("estrella", false) or ch.get("jugador", false):
			continue   # las estrellas no se pisan: son piezas de sus ataques; la nube de humo es de los tuyos
		var queda: float = float(ch["turnos"]) / float(maxi(1, int(ch["max"])))
		if ch.get("burbuja", false):
			# LA BURBUJA: si la atraviesas, te revienta encima (y ya no esta).
			var cerca_b: Vector2 = Geometry2D.get_closest_point_to_segment(f.centro, a, b)
			if cerca_b.distance_to(f.centro) <= f.radio + _tm.radio_pisa(c) * 0.5 and c.is_alive():
				_tm.charcos._reventar_burbuja(clave, c)
			continue
		if f.tipo == CombatFormas.Tipo.LINEA:
			# EL RASTRO: lo que has andado (a-b) contra la linea que dejo.
			var pq: PackedVector2Array = Geometry2D.get_closest_points_between_segments(a, b, f.origen,
				f.origen + f.dir * f.largo)
			if pq[0].distance_to(pq[1]) > f.ancho * 0.5 * lerpf(0.6, 1.0, queda) + _tm.radio_pisa(c) * 0.5:
				continue
		else:
			var cerca: Vector2 = Geometry2D.get_closest_point_to_segment(f.centro, a, b)
			if cerca.distance_to(f.centro) > BestiaAire.radio_charco(f, queda) + _tm.radio_pisa(c) * 0.5:
				continue
		ya[clave] = true
		_pisado[c] = ya
		var dueno: Combatant = ch["dueno"]
		var ab: AbilityData = ch["ab"]
		# Sus estados: los del charco si los trae (la baba frena) o los de la habilidad (la Savia envenena). SI LO PISAS,
		# PRENDE (lo dijo el usuario): la probabilidad de su ficha sube a segura; tu resistencia a estados sigue contando.
		var ab_ef: AbilityData = ab
		if not ab.charco_efectos.is_empty():
			if not ch.has("ab_ef"):
				var copia: AbilityData = ab.duplicate()
				copia.efectos = ab.charco_efectos
				ch["ab_ef"] = copia
			ab_ef = ch["ab_ef"]
		var p_max: float = 0.01
		for a_e in ab_ef.efectos:
			p_max = maxf(p_max, float(a_e.prob))
		var puestos: Array = _pantalla.enemigos.defensa_jugador._enemy_tirar_efectos(dueno, ab_ef, c, 1.0, "objetivo", 1.0 / p_max)
		# EL DAÑO al pisarlo (el rastro de pinchos: el 50 % de su ataque).
		var dano_txt: String = ""
		if ab.charco_dano > 0.0:
			var dano: float = dueno.atk() * ab.charco_dano
			c.take_damage(dano)
			dano_txt = " (%d de daño)" % roundi(dano)
		# La nube no se pisa: se respira.
		_pantalla._set_log("🧪 %s %s %s%s%s." % [c.nombre, "respira" if ab.charco_estilo in [2, 5, 7] else "pisa", ab.charco_texto,
			dano_txt, (": " + ", ".join(puestos)) if not puestos.is_empty() else (" y aguanta" if dano_txt.is_empty() else "")])
		# (07/10) LAS PIEZAS del destronado se acaban al pisarlas: lo aplastas (y ya no se le puede volver a juntar).
		if int(ch.get("pieza", 0)) != AbilityData.Pieza.NINGUNA:
			_tm.charcos._quitar_pieza(clave)
		_pantalla._update_hp()


# Lo que se ve de un charco: lo crea si no esta y le dice lo que le queda (se encoge y apaga al secarse). 'dueno' da
# el COLOR de la baba (el de su slime, el del piso).
static func _sitio_de(f) -> Vector2:
	return f.origen if f.tipo == CombatFormas.Tipo.LINEA else f.centro


func _charco_visible(clave: String, f, queda: float, dueno: Combatant = null) -> void:
	var arena: ArenaCombate = _tm._arena()
	if arena == null or f == null:
		return
	var n = _charco_vis.get(clave)
	var vivo: bool = n != null and (n is Array or is_instance_valid(n))
	# (13/12) OTRA VEZ LA MISMA ZONA, EN OTRO SITIO: se quedaba pintada donde la anterior. La vieja se seca y sale la nueva.
	if vivo and not (n is Array) and n.has_method("mover_a"):
		n.mover_a(f)   # la nube de la Supercelula se mueve sola
	elif vivo and _sitio_vis.has(clave) and (_sitio_vis[clave] as Vector2).distance_to(_sitio_de(f)) > 4.0:
		_secar_charco_vis(clave)
		vivo = false
	if not vivo:
		var estilo: int = roundi(f.apertura)
		if estilo == 3 or estilo == 4:
			# LA BABA de las mutaciones del slime (06/10: "tendria que ser un charco UNICO y que sea god"): una sola
			# mancha, el rastro alargado o el charco redondo, con sus pinchos si los lleva (BabaSuelo).
			n = SlimeAire.baba_pixel(arena, f, _color_de(dueno), estilo == 4)
		elif f.tipo == CombatFormas.Tipo.LINEA:
			# EL RASTRO: una fila de charquitos a lo largo de lo que recorrio.
			var lista: Array = []
			# (solapados: con el ancho del slime, separados salian dos manchas gordas)
			var r: float = maxf(f.ancho * 0.45, 6.0)
			var pasos: int = maxi(1, ceili(f.largo / (r * 0.75)))
			for i in pasos:
				var fi := CombatFormas.circulo(f.origen + f.dir * f.largo * (float(i) + 0.5) / float(pasos), r)
				fi.apertura = f.apertura
				var b: PiezaPixel = BestiaAire.charco(arena, fi, hash(clave) + i, BestiaAire.T_SAVIA_CAE * 0.3 * i / pasos)
				_vestir_charco(b, estilo, dueno)
				lista.append(b)
			n = lista
		# La telaraña (charco_estilo 1), la nube de esporas (2), la baba (3, 4) o el charco de savia de siempre.
		elif estilo == 1:
			n = InsectoAire.red(arena, f, hash(clave), InsectoAire.T_TELA_CAE / maxf(preload("res://scripts/fx/ritmo_pelea.gd").vel, 0.05))   # (14/12) x2
		elif estilo == 2:
			# (10/11) LA DEL MICONIDO, en pixel y sin rejilla: la nube del venenoso, parda, de luz o de seta segun cual sea.
			var cu_d: Node2D = _tm.cuerpo_de(dueno) if dueno != null else null
			if cu_d != null and _tm.pixel_bichos._de_los_miconidos(cu_d):
				var col_n: Color = {"normal": Color8(176, 148, 104), "campana": Color8(120, 232, 214),
					"florecido": Color8(236, 150, 60)}[_tm.pixel_bichos._cual_miconido(cu_d)]
				n = SlimeAire.nube_pixel(arena, f, col_n, SimaAire.T_NUBE_SALE)
			else:
				n = SimaAire.nube(arena, f, hash(clave), SimaAire.T_NUBE_SALE)
		elif estilo == 5:
			# LA NUBE DE MIASMA (06/10, el miasma y el pestilente): la misma nube, del color de su slime.
			n = SlimeAire.nube_pixel(arena, f, _color_de(dueno), SimaAire.T_NUBE_SALE)
		elif estilo == 7:
			# LA NUBE DE CENIZA (06/10, la ceniza y brasa): la misma nube, gris ceniza.
			n = SlimeAire.nube_ceniza_pixel(arena, f, SimaAire.T_NUBE_SALE)
		elif estilo == 15:
			# (06/12) LA LUZ QUE SE QUEDA (Luz restauradora): el anillo de la onda que se queda en el suelo.
			n = _TLuzQueda.crear(arena, f.centro, f.radio, hash(clave))
		elif estilo >= 16 and estilo <= 27:
			# (10/12) EL SUELO DE LAS MAGIAS (suelo_magia.gd): 16 fuego (Suelo en llamas), 17 agua (Charcos), 18 rayo (Aire
			# cargado); y LOS CAMPOS de las raras (con su borde): 19 brasas, 20 charcos, 21 tormenta (Filos), 22 fuerza, 23
			# quebranto. El dibujo, aprobado por el jefe en bucle (magia_suelo_zona.gd, campo_dibujos.gd).
			n = _TSueloMagia.crear(arena, f, [0, 1, 2, 0, 1, 2, 3, 4, 5, 6, 7, 8][estilo - 16], hash(clave))   # (13/12) 26 obsidiana, 27 vapor (Shock termico)   # (11/12) 24 claridad, 25 sombras (Filos epicos)
			if n != null and estilo >= 19 and estilo <= 25:
				n.campo = true
		elif estilo == 29:   # (13/12) Las grietas no se cierran (Fauces del Vacío): se queda con las del hechizo
			n = preload("res://scripts/fx/magia_mayor/eclipse_queda.gd").crear(arena, f)
		elif estilo == 28:
			n = _TNubeQueda.crear(arena, f, hash(clave))   # (13/12) la nube de la Supercelula (Tormenta)
			if n != null:
				n.ocupado = _TZonas.ocupado.bind(_pantalla)
		elif estilo >= 12:
			# (04/12) las zonas de los arboles: la Replica (12), el Temblor (13) y el suelo de flechas (14).
			n = ArbolAire.zona(arena, ArbolAire.Modo.REPLICA + estilo - 12, f, hash(clave))
		elif estilo == 6:
			# LA BURBUJA FLOTANTE (06/10, el pestilente): sale volando de sus pies (f.origen) y flota hasta que revienta.
			n = SlimeAire.burbuja_pixel(arena, f, _color_de(dueno))
		elif estilo == 8:
			# LA ESTRELLA del cielo nocturno y el de mil ojos (06/10): la que deja al moverse.
			n = AbisalAire.estrella(arena, f, hash(clave))
		elif estilo == 9 or estilo == 10:
			# (07/10, el Rey destronado) LA ESQUIRLA CLAVADA de su corona y EL PEDAZO de su gel (ReyAire.pieza).
			n = ReyAire.pieza(arena, f, ReyAire.Modo.CLAVADA if estilo == 9 else ReyAire.Modo.PEDAZO, _color_de(dueno),
				hash(clave))
		else:
			n = BestiaAire.charco(arena, f, hash(clave), BestiaAire.T_SAVIA_CAE)
			_vestir_charco(n, estilo, dueno)
		_charco_vis[clave] = n
		_sitio_vis[clave] = _sitio_de(f)
	_TZonas.vestir(n, f)   # (13/12) las marcas de los campos y sus puas
	if n is Array:
		for b in n:
			if is_instance_valid(b):
				b.set("queda", queda)
	elif n != null:   # (10/12) el suelo de las magias, sin dibujo hasta su lamina
		n.set("queda", queda)


# LA BABA (06/10, el slime brotado y el brotado punzante): el charco de siempre, del color de SU slime y, el de pinchos,
# sembrado de puas de cristal.
func _vestir_charco(b, estilo: int, dueno: Combatant) -> void:
	if b != null and estilo == 11:
		BestiaAire.vestir_savia_negra(b)   # (03/11) la Savia negra del Espantajo
		return
	if b == null or (estilo != 3 and estilo != 4):
		return
	BestiaAire.vestir_baba(b, _color_de(dueno), estilo == 4)


# El color de SU slime (el del piso), para su baba.
func _color_de(dueno: Combatant) -> Color:
	if dueno != null and dueno.sprite_res != "" and ResourceLoader.exists(dueno.sprite_res):
		var ed: EnemyData = load(dueno.sprite_res) as EnemyData
		if ed != null:
			return ed.color_visual(dueno.sprite_t)
	return Color(0.85, 0.2, 0.2)


func _secar_charco_vis(clave: String) -> void:
	var n = _charco_vis.get(clave)
	_charco_vis.erase(clave)
	if n is Array:
		for b in n:
			if is_instance_valid(b):
				b.call("secar")
	elif n != null and is_instance_valid(n):
		n.call("secar")

func _tick_raices() -> void:
	var arena: ArenaCombate = _tm._arena()
	if arena == null:
		return
	var todos: Array = []
	todos.append_array(_pantalla._aliados)
	todos.append_array(_pantalla._enemies)
	for c in todos:
		# (el Resinado tambien enraiza, pero lo suyo es el cepo de ambar: TacticoTrent)
		var atado: bool = (c as Combatant).is_alive() and _tm.estados_vistos.enraizado(c) and _tm.cuerpo_de(c) != null \
			and not (c as Combatant).has_status(StatusEffects.Id.RESINADO) and not (c as Combatant).has_status(StatusEffects.Id.IMANTADO)
		var n = _tm.dibujos._raices.get(c)
		# EL DEL MICELIO (30/09): lo marca el Latigazo al pegar (_on_dibujo_mapa), con el color del miconido.
		var micelio = _tm.cuerpo_de(c).get_meta("atado_micelio") if _tm.cuerpo_de(c) != null and _tm.cuerpo_de(c).has_meta("atado_micelio") else null
		if atado:
			if n == null or not is_instance_valid(n):
				if micelio is Color:
					# (10/11) en pixel, el de la lamina del miconido (sale, dura en bucle y se va)
					n = PiezaPixel.crear(arena, "miconido", "atado_sale", "atado_dura", "atado_vete", _tm.pies_de(c))
					if n == null:
						n = SimaAire.atado(arena, _tm.bulto_de(c), _tm.pies_de(c), micelio, _tm.huellas_red._cod(c))
				else:
					n = BestiaAire.atado(arena, _tm.bulto_de(c), _tm.pies_de(c), _tm.huellas_red._cod(c))
				_tm.dibujos._raices[c] = n
			n.call("seguir", _tm.bulto_de(c), _tm.pies_de(c))
		elif n != null:
			_tm.dibujos._raices.erase(c)
			if _tm.cuerpo_de(c) != null:
				_tm.cuerpo_de(c).remove_meta("atado_micelio")
			if is_instance_valid(n):
				n.call("secar")


# EL OLOR A SANGRE (30/09, la pasiva del acechador): mientras haya un acechador vivo en la pelea, a cada uno de los
# tuyos que sangra le sube un hilo de vaho rojo (FieraAire.vaho): "a este lo huele". Como las raices, se mira el estado
# cada fotograma (el sangrado ya viaja al espejo) y lo ven todos sin mandar nada.
var _olor: Dictionary = {}   # Combatant -> cuando sale su siguiente mota (ms)
# (20/11, en pixel: la lamina aprobada del acechador) ya no es un hilo de vaho: de quien sangra salen MOTAS ROJAS que vuelan
# ondulando al HOCICO del acechador que lo huele (el mas cercano). Cada pocas decimas, una.
const OLOR_CADA := Vector2(0.35, 0.6)
const OLOR_VUELO := 0.9
const OLOR_ARCO := 9.0

func _tick_olor() -> void:
	var arena: ArenaCombate = _tm._arena()
	if arena == null:
		return
	var huelen: Array = []
	for e in _pantalla._enemies:
		if (e as Combatant).is_alive() and (e as Combatant).olor_sangre_mult != 1.0 and _tm.cuerpo_de(e) != null \
				and not (e as Combatant).en_sombras():
			huelen.append(e)
	var ahora: int = _pantalla.reloj_ms
	for c in _pantalla._aliados:
		var sangra: bool = not huelen.is_empty() and (c as Combatant).is_alive() \
			and _tm.estados_vistos.tiene(c, StatusEffects.Id.SANGRADO) and _tm.cuerpo_de(c) != null
		if not sangra:
			_olor.erase(c)
			continue
		if ahora < int(_olor.get(c, 0)):
			continue
		_olor[c] = ahora + int(randf_range(OLOR_CADA.x, OLOR_CADA.y) * 1000.0)
		var pies_c: Vector2 = _tm.pies_de(c)
		var cerca: Combatant = huelen[0]
		for e in huelen:
			if _tm.pies_de(e).distance_squared_to(pies_c) < _tm.pies_de(cerca).distance_squared_to(pies_c):
				cerca = e
		var b: Rect2 = _tm.bulto_de(cerca)
		var hocico: Vector2 = Vector2(b.end.x if pies_c.x > _tm.pies_de(cerca).x else b.position.x, b.get_center().y)
		var desde: Vector2 = _tm.bulto_de(c).get_center() + Vector2(randf_range(-3.0, 3.0), randf_range(-4.0, 2.0)) * Mod._TPixelBichos.CELDA_PX
		var m: EfectoPixel = EfectoPixel.lanzar(arena, "acechador", "olor_entra", hocico, 0, null, OLOR_VUELO, -1.0, 1.0)
		if m != null:
			m.poner_vuelo("acechador", "olor", desde, hocico, OLOR_ARCO * Mod._TPixelBichos.CELDA_PX * randf_range(0.6, 1.4), OLOR_VUELO)


# LA CARNE QUE SE CIERRA (30/09, la pasiva de la aberracion): cuando se cura (su vida sube), las pustulas sobre ella;
# y mientras la luz le corta la cura (regen_cortada, que viaja al espejo), las grietas doradas. Se mira el estado cada
# fotograma, como el olor: lo ven todos sin mandar nada.
var _carne_vida: Dictionary = {}   # Combatant -> la vida del fotograma anterior
var _grietas: Dictionary = {}      # Combatant -> FieraAire

func _tick_carne() -> void:
	var arena: ArenaCombate = _tm._arena()
	if arena == null:
		return
	for e in _pantalla._enemies:
		var c: Combatant = e
		if c.regen_turno <= 0.0:
			continue
		var vivo: bool = c.is_alive() and _tm.cuerpo_de(c) != null
		var antes: float = float(_carne_vida.get(c, c.current_hp))
		_carne_vida[c] = c.current_hp
		# (13/11) EN PIXEL: las pustulas y las grietas doradas de su lamina, sobre el centro de su sprite y siguiendole.
		var ritmo_c: float = _pantalla._fx.escala_tiempo if _pantalla._fx != null else 1.0
		if vivo and c.current_hp > antes + 0.5:
			EfectoPixel.lanzar(arena, "aberracion", "carne", EfectoPixel.centro_sprite(_tm.cuerpo_de(c), _tm.bulto_de(c).get_center()),
				0, _tm.cuerpo_de(c), 0.0, -1.0, ritmo_c)
		var n = _grietas.get(c)
		if vivo and c.regen_cortada > 0:
			if n == null or not is_instance_valid(n):
				n = EfectoPixel.lanzar(arena, "aberracion", "grietas",
					EfectoPixel.centro_sprite(_tm.cuerpo_de(c), _tm.bulto_de(c).get_center()), 0, _tm.cuerpo_de(c), 0.0, -1.0, ritmo_c)
				_grietas[c] = n
		elif n != null:
			_grietas.erase(c)
			if is_instance_valid(n):
				(n as Node).queue_free()


func _quitar_carne() -> void:
	for c in _grietas.keys():
		var n = _grietas[c]
		if n != null and is_instance_valid(n):
			(n as Node).queue_free()
	_grietas.clear()
	_carne_vida.clear()


func _quitar_olor() -> void:
	_olor.clear()   # (20/11) las motas son efectos sueltos que se acaban solos


func _quitar_raices() -> void:
	for c in _tm.dibujos._raices.keys():
		var n = _tm.dibujos._raices[c]
		if n != null and is_instance_valid(n):
			n.call("secar")
	_tm.dibujos._raices.clear()


# Al acabar la pelea no queda ninguno.
func olvidar_charcos() -> void:
	for clave in _charco_vis.keys():
		_secar_charco_vis(clave)
	_tm._charcos.clear()
	_orden_estrellas.clear()
	_pisado.clear()
	_segados.clear()
	_desde_charco.clear()
