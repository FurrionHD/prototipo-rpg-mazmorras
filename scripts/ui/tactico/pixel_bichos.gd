# ============================================================
# LOS DIBUJOS PIXEL DE CADA BICHO: miconidos, aberraciones, polillas, chupasimas, acechadores y chillones
# (tema de combat_tactico.gd: combat.turno_mapa.pixel_bichos; llega a el por _tm)
# ============================================================
extends RefCounted

const Pantalla = preload("res://scripts/ui/combat.gd")
const _RAYO_MANA_AB := preload("res://resources/abilities/chupasimas_rayo_mana.tres")
const Mod = preload("res://scripts/ui/combat_tactico.gd")

var _pantalla: Pantalla
var _tm:
	get: return _pantalla.turno_mapa


func _init(pantalla: Pantalla) -> void:
	_pantalla = pantalla


# Los colores del cordon de micelio (borde, cuerpo, luz): los de la lamina (miconido_efectos_pixel.CARNE).
const _CARNE_MICELIO := [Color8(40, 32, 26), Color8(160, 146, 120), Color8(244, 238, 222)]


# ¿Es del micónido (el normal, la Campana o el Florecido)? Los tres tienen el Latigazo de micelio en su hoja.
func _de_los_miconidos(cuerpo: Node2D) -> bool:
	return cuerpo != null and _tm.gestos._tiene_anim_bicho(cuerpo, "micelio")


# Cual de los tres: "florecido" (lleva la Estocada), "campana" (el Destello) o "normal".
func _cual_miconido(cuerpo: Node2D) -> String:
	if _tm.gestos._tiene_anim_bicho(cuerpo, "estocada"):
		return "florecido"
	return "campana" if _tm.gestos._tiene_anim_bicho(cuerpo, "destello") else "normal"


# (10/11) LOS EFECTOS DEL MICONIDO SOBRE QUIEN RECIBE, en pixel y sin rejilla (los de su lamina aprobada):
#   PORRAZO  el basico: el aplaston de esporas (normal), el latigazo de luz (Campana) o el golpe de la espada (Florecido)
#   TOS      la tos de esporas en la cara: parda, de luz o de seta
#   LATIGO   el cordon de micelio de su mano a la espinilla (CintaPixel: lo que mide lo dice la pelea) y lo que ata
#   ESTOCADA esquirlas por detras y el agujero; DESTELLO el velo de Ciego; ATRAE las motas que vuelven a su campana
func _miconido_pixel(arena: Node, estilo: int, a: Combatant, v: Combatant, vuelo: float, ritmo: float) -> void:
	var cu_a: Node2D = _tm.cuerpo_de(a)
	var cual: String = _cual_miconido(cu_a)
	var pies_v: Vector2 = _tm.pies_de(v)
	var espera: float = maxf(vuelo, 0.0)
	match estilo:
		CombatFX.Estilo.SIMA_PORRAZO:
			var nombre: String = {"normal": "porrazo", "campana": "filamentos_golpe", "florecido": "tajo_golpe"}[cual]
			EfectoPixel.lanzar(arena, "miconido", nombre, pies_v, 0, null, espera, -1.0, ritmo)
		CombatFX.Estilo.SIMA_TOS:
			var tos: String = {"normal": "tos_espora", "campana": "tos_luz", "florecido": "tos_seta"}[cual]
			EfectoPixel.lanzar(arena, "miconido", tos, pies_v, 0, null, espera, -1.0, ritmo)
		CombatFX.Estilo.SIMA_ESTOCADA:
			var hacia: Vector2 = pies_v - _tm.pies_de(a)
			EfectoPixel.lanzar(arena, "miconido", "estocada_golpe", pies_v,
				SpriteLienzo.dir8(hacia) if hacia.length_squared() > 1.0 else 0, null, espera, -1.0, ritmo)
		CombatFX.Estilo.SIMA_DESTELLO:
			EfectoPixel.lanzar(arena, "miconido", "destello_golpe", pies_v, 0, null, espera, -1.0, ritmo)
		CombatFX.Estilo.SIMA_ATRAE:
			# una vez por turno suyo aunque tire de varios
			var f_now: int = Engine.get_process_frames()
			if int(cu_a.get_meta(&"atrae_visto", -1)) != f_now:
				cu_a.set_meta(&"atrae_visto", f_now)
				EfectoPixel.lanzar(arena, "miconido", "atrae", EfectoPixel.centro_sprite(cu_a, _tm.pies_de(a)), 0, cu_a, espera, -1.0, ritmo)
		CombatFX.Estilo.SIMA_LATIGO:
			# LA MANO: la del brazo que lanza (la de siempre, MiconidoSprites.mano_del_latigo, escalada con el ancho de su
			# dibujo); hasta la espinilla.
			var caja_a: Rect2 = _tm.bulto_de(a)
			var eje: Vector2 = (pies_v - _tm.pies_de(a)).normalized() if pies_v.distance_squared_to(_tm.pies_de(a)) > 1.0 else Vector2.RIGHT
			var px: float = caja_a.size.x / (2.0 * MiconidoSprites.ALA_R.x) if caja_a.has_area() else 2.0
			var mano: Vector2 = _tm.pies_de(a) + MiconidoSprites.mano_del_latigo(eje) * px
			var espinilla: Vector2 = pies_v - Vector2(0.0, _tm.bulto_de(v).size.y * 0.2)
			var cinta: CintaPixel = CintaPixel.lanzar(arena, mano, espinilla, PackedColorArray(_CARNE_MICELIO),
				espera, 0.35, 0.25, 0.0, ritmo)
			if cinta != null:
				cinta.forma(1, 0.0, 1.6, 0.45, 2.0, 3.0)
			_tm.cuerpo_de(v).set_meta("atado_micelio", a.color_visual)
			var viejo = _tm.dibujos._raices.get(v)
			if viejo is BestiaAire:
				_tm.dibujos._raices.erase(v)
				if is_instance_valid(viejo):
					(viejo as BestiaAire).secar()
# El rayo: [cuerpo, medio, nucleo] (RayoPixel) y su borde. El tentaculo: [borde, cuerpo, luz] (CintaPixel).
const _RAYO_ABERRACION := [Color8(150, 72, 228), Color8(110, 235, 255), Color8(236, 255, 255)]
const _RAYO_ABERRACION_B := Color8(34, 8, 66)
const _TENT_ABERRACION := [Color8(31, 10, 31), Color8(92, 46, 105), Color8(204, 158, 204)]
const _TENT_GALVANICA := [Color8(31, 10, 31), Color8(142, 100, 175), Color8(110, 235, 255)]


# ¿Es una aberracion (la normal o sus mutantes)? Solo ellas gritan (alarido) o cuelgan los tentaculos.
func _de_las_aberraciones(cuerpo: Node2D) -> bool:
	return cuerpo != null and (_tm.gestos._tiene_anim_bicho(cuerpo, "alarido") or _tm.gestos._tiene_anim_bicho(cuerpo, "tentaculos"))


func _rayo_aberracion(arena: Node, desde: Vector2, hasta: Vector2, grueso: float, espera: float, ritmo: float) -> void:
	RayoPixel.lanzar(arena, desde, hasta, grueso, PackedColorArray(_RAYO_ABERRACION), 0.06, 0.1, 0.18, espera, ritmo,
		_RAYO_ABERRACION_B)


func _aberracion_pixel(arena: Node, estilo: int, a: Combatant, v: Combatant, vuelo: float, ritmo: float) -> void:
	var pies_v: Vector2 = _tm.pies_de(v)
	var espera: float = maxf(vuelo, 0.0)
	var cu_a: Node2D = _tm.cuerpo_de(a)
	var pecho: Vector2 = _tm.bulto_de(v).get_center()
	match estilo:
		CombatFX.Estilo.FIERA_TENTACULO:
			var galv: bool = a.mutacion == &"galvanica"
			var desde: Vector2 = Aberracion3DSprites.punta(cu_a, _tm.bulto_de(a).get_center(), &"galvanica" if galv else &"")
			var cinta: CintaPixel = CintaPixel.lanzar(arena, desde, pecho,
				PackedColorArray(_TENT_GALVANICA if galv else _TENT_ABERRACION), maxf(vuelo, 0.08), 0.12, 0.25, 0.0, ritmo)
			if cinta != null:
				cinta.forma(1, 0.0, 2.2, 0.5, 6.0, 2.0)
			var hacia: Vector2 = pies_v - _tm.pies_de(a)
			EfectoPixel.lanzar(arena, "aberracion", "latigo_golpe", pies_v,
				SpriteLienzo.dir8(hacia) if hacia.length_squared() > 1.0 else 0, null, espera, -1.0, ritmo)
			if galv:
				EfectoPixel.lanzar(arena, "aberracion", "chispas", pies_v, 0, null, espera, -1.0, ritmo)
		CombatFX.Estilo.FIERA_MIRADA:
			EfectoPixel.lanzar(arena, "aberracion", "mirada_ojo", pies_v, 0, null, espera, -1.0, ritmo)
		CombatFX.Estilo.ABERRACION_CHISPAZO:
			_rayo_aberracion(arena, Aberracion3DSprites.punta(cu_a, _tm.bulto_de(a).get_center(), &"ojo"), pecho, 2.2,
				maxf(espera - 0.06, 0.0), ritmo)
			EfectoPixel.lanzar(arena, "aberracion", "chispas", pies_v, 0, null, espera, -1.0, ritmo)
		CombatFX.Estilo.ABERRACION_CUELGAN:
			var abajo: Vector2 = Aberracion3DSprites.punta(cu_a, _tm.pies_de(a), &"cuelgan")
			abajo.x = lerpf(abajo.x, pecho.x, 0.5)
			_rayo_aberracion(arena, abajo, pecho, 1.6, maxf(espera - 0.04, 0.0), ritmo)
			EfectoPixel.lanzar(arena, "aberracion", "chispas", pies_v, 0, null, espera, -1.0, ritmo)
		CombatFX.Estilo.ABERRACION_CONDUCTORA:
			_rayo_aberracion(arena, _tm.bulto_de(a).get_center(), pecho, 2.0, maxf(espera - 0.04, 0.0), ritmo)
			EfectoPixel.lanzar(arena, "aberracion", "chispas", pies_v, 0, null, espera, -1.0, ritmo)
		CombatFX.Estilo.ABERRACION_RAYO, CombatFX.Estilo.ABERRACION_CHISPAS:
			EfectoPixel.lanzar(arena, "aberracion", "chispas", pies_v, 0, null, espera, -1.0, ritmo)


# ¿Es una polilla (la normal, la de luto o una de sus mutantes)? Todas, y solo ellas, aletean.
func _de_las_polillas(cuerpo: Node2D) -> bool:
	return cuerpo != null and _tm.gestos._tiene_anim_bicho(cuerpo, "aletear")


# El color de sus efectos, por su mutacion.
static func color_polilla(c: Combatant) -> String:
	if c == null:
		return "polvo"
	match c.mutacion:
		&"vigilia":
			return "oro"
		&"mortaja":
			return "ceniza"
		&"insomne":
			return "rojo"
	return "polvo"


func _polilla_pixel(arena: Node, estilo: int, a: Combatant, v: Combatant, vuelo: float, ritmo: float) -> void:
	var col: String = color_polilla(a)
	var pies_v: Vector2 = _tm.pies_de(v)
	var espera: float = maxf(vuelo, 0.0)
	match estilo:
		CombatFX.Estilo.SIMA_ALA:
			var hacia: Vector2 = pies_v - _tm.pies_de(a)
			EfectoPixel.lanzar(arena, "polilla", "roce_" + col, pies_v,
				SpriteLienzo.dir8(hacia) if hacia.length_squared() > 1.0 else 0, null, espera, -1.0, ritmo)
		CombatFX.Estilo.SIMA_POLVO:
			EfectoPixel.lanzar(arena, "polilla", "polvo_" + col, pies_v, 0, null, espera, -1.0, ritmo)
		CombatFX.Estilo.SIMA_VELO:
			EfectoPixel.lanzar(arena, "polilla", "velo", pies_v, 0, null, espera, -1.0, ritmo)
		CombatFX.Estilo.SIMA_ATRAE:
			# una vez por turno suyo aunque tire de varios
			var cu_a: Node2D = _tm.cuerpo_de(a)
			var f_now: int = Engine.get_process_frames()
			if cu_a != null and int(cu_a.get_meta(&"atrae_visto", -1)) != f_now:
				cu_a.set_meta(&"atrae_visto", f_now)
				EfectoPixel.lanzar(arena, "polilla", "insomnio", EfectoPixel.centro_sprite(cu_a, _tm.pies_de(a)), 0, cu_a, espera,
					-1.0, ritmo)
const _RAYO_MANA := [Color8(40, 100, 220), Color8(84, 168, 255), Color8(226, 242, 255)]
const _RAYO_MANA_B := Color8(16, 40, 110)
const _GOTA_FPS := 12.0          # el ritmo de su lamina: una gota cada 0,9 marcos, 4 marcos de vuelo, 9 celdas de arco
const _GOTA_CADA := 0.9
const _GOTA_VUELO := 4.0
const _GOTA_ARCO := 9.0
const _VENTOSA_CIERRA := 2.0     # el marco en que la ventosa se cierra (el que tiene que caer con el golpe)
const _CUAJA_SALE := 2.0         # la costra se empieza a cuajar dos marcos despues de la chupada (a 11 fps)
const _CUAJA_LISTA := 10.0       # y en el marco 10 ya esta marron: ahi se le pone la hoja con la costra
const CELDA_PX: float = SpriteLienzo.UNIDADES_POR_CELDA   # una celda de sus laminas, en el mundo


# ¿Es una chupasimas (la normal o sus mutantes)? Por su ficha: la garrapata tambien usa la ventosa y la chupada.
func _de_las_chupasimas(cuerpo: Node2D) -> bool:
	if cuerpo == null:
		return false
	var ed = cuerpo.get("data")
	return ed is EnemyData and (ed as EnemyData).sprite_gen == &"chupasimas"


# Cual de las dos con costra es (sus hojas de cuajar/chorrear/postillas se midieron en su cuerpo).
static func _costra_de(c: Combatant) -> String:
	return "madre" if c.mutacion == &"madre" else "coagulo"


# SU BOCA: el borde de su dibujo hacia 'hacia' (lo de su lamina: chupasimas_efectos_pixel.frente).
func _boca_chupasimas(a: Combatant, hacia: Vector2) -> Vector2:
	var caja: Rect2 = _tm.bulto_de(a)
	var d: Vector2 = hacia.normalized() if hacia.length_squared() > 0.01 else Vector2.DOWN
	return caja.get_center() + Vector2(d.x * caja.size.x, d.y * caja.size.y) * 0.45 - Vector2(0.0, 2.0 * CELDA_PX)


# Las gotas de 'desde' (la victima) a 'hasta' (su boca), una tras otra, cada una en su arco. 'pal' = sangre | mana.
func _gotas_chupasimas(arena: Node, desde: Vector2, hasta: Vector2, pal: String, n: int, espera: float, ritmo: float,
		semilla: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = semilla
	var vuelo: float = _GOTA_VUELO / _GOTA_FPS
	for i in n:
		var sale: float = espera + (float(i) * _GOTA_CADA + rng.randf_range(0.0, 0.4)) / _GOTA_FPS
		var o := Vector2(rng.randf_range(-4.0, 4.0), rng.randf_range(-3.0, 3.0)) * CELDA_PX
		var g: EfectoPixel = EfectoPixel.lanzar(arena, "chupasimas", "gota_entra_" + pal, hasta, 0, null, sale + vuelo, -1.0,
			ritmo)
		if g != null:
			g.poner_vuelo("chupasimas", "gota_" + pal, desde + o, hasta, _GOTA_ARCO * CELDA_PX, vuelo)


# ¿Bebe mana este golpe suyo? Todo lo de la Vidriada; de la Madre, todo menos el Adherirse (fisico). Sale de su mutacion y
# de la animacion del golpe, que viajan: se ve igual en el espejo.
static func _bebe_mana_vis(a: Combatant, anim: StringName) -> bool:
	return a.mutacion == &"vidriada" or (a.mutacion == &"madre" and anim != &"adherirse")


func _chupasimas_pixel(arena: Node, ev: Dictionary, estilo: int, a: Combatant, v: Combatant, vuelo: float,
		ritmo: float) -> void:
	var cu_a: Node2D = _tm.cuerpo_de(a)
	var pies_v: Vector2 = _tm.pies_de(v)
	var espera: float = maxf(vuelo, 0.0)
	var semilla: int = int(ev.get("semilla", 1)) ^ (int(ev.get("pos_tanda", 0)) * 7919)
	var hacia: Vector2 = pies_v - _tm.pies_de(a)
	var boca: Vector2 = _boca_chupasimas(a, hacia)
	# de donde salen las gotas: la cabeza de quien recibe (la de su lamina: 16 celdas sobre los pies)
	var cabeza: Vector2 = pies_v - Vector2(0.0, 16.0 * CELDA_PX)
	match estilo:
		CombatFX.Estilo.SIMA_VENTOSA:
			var mana: bool = _bebe_mana_vis(a, StringName(ev.get("anim", &"")))
			EfectoPixel.lanzar(arena, "chupasimas", "ventosa_mana" if mana else "ventosa_dientes", pies_v, 0, null,
				maxf(espera - _VENTOSA_CIERRA / _GOTA_FPS, 0.0), -1.0, ritmo)
			if mana:
				_gotas_chupasimas(arena, cabeza, boca, "mana", 4, espera, ritmo, semilla)
		CombatFX.Estilo.SIMA_CHUPADA:
			var pals: Array = ["sangre"]
			if a.mutacion == &"vidriada":
				pals = ["mana"]
			elif a.mutacion == &"madre":
				pals = ["sangre", "mana"]
			for j in pals.size():
				_gotas_chupasimas(arena, cabeza + Vector2(0.0, 3.0 * CELDA_PX), boca, pals[j], 6,
					espera + float(j) * 0.6 / _GOTA_FPS, ritmo, semilla + j * 7)
			# LA COSTRA SE CUAJA (una vez por chupada aunque el Drenaje toque a varios): gotas rojas que le suben por el lomo
			# y se oscurecen. La hoja con la costra se le pone cuando ya esta marron (_tick_costra mira 'cuaja_hasta').
			var f_now: int = Engine.get_process_frames()
			if a.costra_sangre > 0.0 and cu_a != null and int(cu_a.get_meta(&"cuaja_visto", -1)) != f_now:
				cu_a.set_meta(&"cuaja_visto", f_now)
				var sale: float = espera + _CUAJA_SALE / 11.0
				EfectoPixel.lanzar(arena, "chupasimas", "cuaja_" + _costra_de(a), EfectoPixel.centro_sprite(cu_a, _tm.pies_de(a)),
					SpriteLienzo.dir8(_tm.gestos._mirada_de(cu_a)), cu_a, sale, -1.0, ritmo)
				cu_a.set_meta(&"cuaja_hasta", _pantalla.reloj_ms
					+ int((sale + _CUAJA_LISTA / 11.0) * 1000.0 / maxf(ritmo, 0.05)))
		CombatFX.Estilo.ABERRACION_RAYO:
			# UN HAZ POR RAYO aunque la linea pille a varios
			var f_r: int = Engine.get_process_frames()
			if cu_a == null or int(cu_a.get_meta(&"rayo_visto", -1)) == f_r:
				return
			cu_a.set_meta(&"rayo_visto", f_r)
			var carga: float = AbilityData.carga_de_peso(float(ev.get("peso", 1.0)))
			var dir_r: Vector2 = hacia.normalized() if hacia.length_squared() > 1.0 else _tm.gestos._mirada_de(cu_a).normalized()
			var hasta: Vector2 = _tm.pies_de(a) + dir_r * _RAYO_MANA_AB.forma_radio
			hasta.y -= 16.0 * CELDA_PX * 0.6   # a la altura del pecho, como sale de su boca
			var antes: float = 2.0 / 11.0      # los dos marcos en que se le junta el mana en la boca
			var t0: float = maxf(espera - antes, 0.0)
			EfectoPixel.lanzar(arena, "chupasimas", "rayo_boca_%d" % clampi(int(round(carga * 2.0)), 0, 2), boca, 0, null, t0,
				-1.0, ritmo)
			RayoPixel.lanzar(arena, boca, hasta, 1.2 + 3.6 * carga, PackedColorArray(_RAYO_MANA), 0.05, 0.27, 0.36,
				t0 + antes, ritmo, _RAYO_MANA_B)
			# LLENO: chispas a lo largo del haz
			if carga > 0.6:
				var rng := RandomNumberGenerator.new()
				rng.seed = semilla
				for i in int(4.0 * carga):
					var s: float = rng.randf_range(0.2, 1.0)
					var p: Vector2 = boca.lerp(hasta, s) + Vector2(rng.randf_range(-4.0, 4.0), rng.randf_range(-4.0, 4.0)) * CELDA_PX
					EfectoPixel.lanzar(arena, "chupasimas", "chispa_mana", p, 0, null, t0 + antes + rng.randf_range(0.0, 0.2),
						-1.0, ritmo)


# LO QUE LE PASA A LA COSTRA DE SANGRE AL RECIBIR (18/11): un golpe de AGUA con la costra puesta la hace CHORREAR (el x1,3).
# Del elemento del golpe y de la costra que se ve, que viajan: igual en el espejo.
func _chupasimas_recibe(arena: Node, ev: Dictionary, v: Combatant, vuelo: float, ritmo: float) -> void:
	if v == null or v.costra_sangre <= 0.0 or v.costra_vista() <= 0.0 or bool(ev.get("evadido", false)):
		return
	if int(ev.get("elem", -1)) != Elementos.Elemento.AGUA:
		return
	var cu: Node2D = _tm.cuerpo_de(v)
	var f_now: int = Engine.get_process_frames()
	if cu == null or int(cu.get_meta(&"chorrea_visto", -1)) == f_now:
		return
	cu.set_meta(&"chorrea_visto", f_now)
	EfectoPixel.lanzar(arena, "chupasimas", "chorrea_" + _costra_de(v), EfectoPixel.centro_sprite(cu, _tm.pies_de(v)),
		SpriteLienzo.dir8(_tm.gestos._mirada_de(cu)), cu, maxf(vuelo - 1.0 / 12.0, 0.0), -1.0, ritmo)
const _ACECHADOR_TOCA := {"fauces": 3.0 / 16.0, "fauces_sangre": 3.0 / 14.0, "zarpa": 2.0 / 16.0}
const _ESTELA_SALTO := 6.0 / 14.0   # de que despega a que muerde, en la hoja de la estela


# ¿Es un acechador (el normal o sus mutantes)? Por su ficha.
func _de_los_acechadores(cuerpo: Node2D) -> bool:
	if cuerpo == null:
		return false
	var ed = cuerpo.get("data")
	return ed is EnemyData and (ed as EnemyData).sprite_gen == &"acechador"


func _acechador_pixel(arena: Node, ev: Dictionary, estilo: int, a: Combatant, v: Combatant, vuelo: float,
		ritmo: float) -> void:
	var pies_v: Vector2 = _tm.pies_de(v)
	var hacia: Vector2 = pies_v - _tm.pies_de(a)
	var dir: int = SpriteLienzo.dir8(hacia) if hacia.length_squared() > 1.0 else 0
	var espera: float = maxf(vuelo, 0.0)
	match estilo:
		CombatFX.Estilo.FIERA_FAUCES:
			EfectoPixel.lanzar(arena, "acechador", "fauces", pies_v, dir, null,
				maxf(espera - float(_ACECHADOR_TOCA["fauces"]), 0.0), -1.0, ritmo)
		CombatFX.Estilo.FIERA_ZARPA:
			var hoja: String = "zarpa_i" if int(ev.get("tanda", 0)) % 2 == 0 else "zarpa_d"
			EfectoPixel.lanzar(arena, "acechador", hoja, pies_v, 0, null,
				maxf(espera - float(_ACECHADOR_TOCA["zarpa"]), 0.0), -1.0, ritmo)
		CombatFX.Estilo.FIERA_YUGULAR:
			EfectoPixel.lanzar(arena, "acechador", "estela", _tm.pies_de(a), dir, null, maxf(espera - _ESTELA_SALTO, 0.0), -1.0, ritmo)
			EfectoPixel.lanzar(arena, "acechador", "fauces_sangre", pies_v, dir, null,
				maxf(espera - float(_ACECHADOR_TOCA["fauces_sangre"]), 0.0), -1.0, ritmo)
		CombatFX.Estilo.FIERA_DENTELLADA:
			EfectoPixel.lanzar(arena, "acechador", "fauces_sangre", pies_v, dir, null,
				maxf(espera - float(_ACECHADOR_TOCA["fauces_sangre"]), 0.0), -1.0, ritmo)


const UNA_POR_ACCION_MS := 1200   # los golpes de UNA accion llegan dentro de este rato
var _media_luna_hecha: Dictionary = {}   # "quien:semilla" -> ms (una hoja por accion, no una por cada uno que pilla)


# (20/11) LA LUNA DEL CIELO (LunaCielo): mientras haya un Cazador lunar vivo (su pasiva FASES_LUNA, que viaja), flota sobre
# el centro de la pelea con su fase y los puntos de su Paciencia (los dos viajan al espejo: combat_espejo, campo 12).
var _luna: LunaCielo = null

func _tick_luna() -> void:
	var arena: ArenaCombate = _tm._arena()
	if arena == null:
		return
	var caz: Combatant = null
	for e in _pantalla._enemies:
		if (e as Combatant).is_alive() and (e as Combatant).has_status(StatusEffects.Id.FASES_LUNA):
			caz = e
			break
	if caz == null:
		_quitar_luna()
		return
	if _luna == null or not is_instance_valid(_luna):
		var r: Rect2 = arena.rect
		_luna = LunaCielo.crear(arena, Vector2(r.get_center().x, r.position.y + r.size.y * 0.22))
	_luna.poner_fase(maxi(caz.fase_luna, 0))
	_luna.poner_puntos(caz.paciencia_carga)
	# (20/11, el jefe: "que la luna empiece a temblar en cuanto aulle, para que se sepa que va a caer") mientras CARGA la
	# Caida, la luna tiembla. 'charging' viaja al espejo con su estado: tiembla en todas las pantallas.
	_luna.temblar(caz.charging != null and int(caz.charging.fx_estilo) == CombatFX.Estilo.LUNA_CAIDA)


func _quitar_luna() -> void:
	if _luna != null and is_instance_valid(_luna):
		_luna.irse()
	_luna = null


# LA CAIDA DE LA LUNA (su idea): la luna de la pelea cae sobre ellos justo cuando pega y vuelve flotando. Una por accion.
func _caida_luna(ev: Dictionary, a: Combatant, v: Combatant, vuelo: float) -> void:
	# UNA POR ACCION aunque pille a varios: cada golpe trae su semilla, asi que va por quien la lanza y un rato (no por
	# la semilla, que con tres alcanzados la hacia caer tres veces)
	var clave: String = "caida:%d" % a.get_instance_id()
	var ahora: int = _pantalla.reloj_ms
	for k in _media_luna_hecha.keys():
		if ahora - int(_media_luna_hecha[k]) > UNA_POR_ACCION_MS:
			_media_luna_hecha.erase(k)
	if _media_luna_hecha.has(clave):
		return
	_media_luna_hecha[clave] = ahora
	_tick_luna()
	if _luna == null or not is_instance_valid(_luna):
		return
	# 'vuelo' es tiempo de la pelea: en segundos reales, partido por escala_tiempo (y la luna, a su ritmo)
	var esc: float = _pantalla._fx.escala_tiempo if _pantalla._fx != null else CombatFX.RITMO_BASE
	var r: float = _tm.gestos._ritmo_cuerpo()
	_luna.caer(_tm.pies_de(v), maxf(vuelo / maxf(esc, 0.01) - (LunaCielo.T_ALZA + LunaCielo.T_CAE) / r, 0.0), r)


func _media_luna_pixel(arena: Node, ev: Dictionary, a: Combatant, v: Combatant, vuelo: float, ritmo: float) -> void:
	var clave: String = "media:%d" % a.get_instance_id()   # (una por accion: ver _caida_luna)
	var ahora: int = _pantalla.reloj_ms
	for k in _media_luna_hecha.keys():
		if ahora - int(_media_luna_hecha[k]) > UNA_POR_ACCION_MS:
			_media_luna_hecha.erase(k)
	if _media_luna_hecha.has(clave):
		return
	_media_luna_hecha[clave] = ahora
	var hacia: Vector2 = _tm.pies_de(v) - _tm.pies_de(a)
	var n: Vector2 = hacia.normalized() if hacia.length_squared() > 1.0 else Vector2.RIGHT
	# de su frente: un poco por delante de su bulto y a la altura del pecho
	var frente: Vector2 = _tm.pies_de(a) + n * _tm.bulto_de(a).size.x * 0.3 - Vector2(0.0, 8.0 * CELDA_PX)
	EfectoPixel.lanzar(arena, "acechador", "media_luna", frente, SpriteLienzo.dir8(n), null,
		maxf(vuelo - 2.0 / 18.0, 0.0), -1.0, ritmo)


# (20/11) LA MARCA DE LA LUNA a la vista: mientras alguien la lleve (el estado viaja al espejo), la creciente sobre su
# cabeza (la B de su lamina), pegada a el. Se mira cada fotograma, como el olor.
var _marcas: Dictionary = {}   # Combatant -> EfectoPixel
var sello_visual = preload("res://scripts/ui/tactico/sello_visual.gd").new()   # (07/12) la corona del Sello arcano
var cristal_visual = preload("res://scripts/ui/tactico/cristal_visual.gd").new()   # (13/12) el Cristal (Shock termico)

const MARCA_ALTO := 8.0   # celdas de su lamina por encima de la cabeza (la creciente mide ~13 de alto)

func _tick_marcas() -> void:
	var arena: ArenaCombate = _tm._arena()
	if arena == null:
		return
	sello_visual.tick(_pantalla, _tm, arena)
	cristal_visual.tick(_pantalla, _tm, arena)
	for c in _pantalla._aliados + _pantalla._enemies:
		var cb: Combatant = c
		var lleva: bool = cb.is_alive() and _tm.estados_vistos.tiene(cb, StatusEffects.Id.MARCA_LUNA) and _tm.cuerpo_de(cb) != null
		var n = _marcas.get(cb)
		if lleva and (n == null or not is_instance_valid(n)):
			# (20/11, lo vio el jefe) sobre la CABEZA del DIBUJO (bulto_visual), no sobre lo que recibe los golpes (bulto_de,
			# en los marcados a mano son los pies: quedaba a media altura). La luna va centrada en su ancla: un radio arriba.
			var b: Rect2 = _tm.bulto_visual(cb)
			var tope: float = b.position.y
			# LOS TUYOS: su caja (PoseJugador.CAJA_CUERPO) es la de los pies; la cabeza esta a ALTO_MUNDO sobre ellos
			if _pantalla._aliados.has(cb):
				tope = _tm.pies_de(cb).y - PoseJugador.ALTO_MUNDO
			n = EfectoPixel.lanzar(arena, "acechador", "marca", Vector2(b.get_center().x, tope - MARCA_ALTO * CELDA_PX), 0,
				_tm.cuerpo_de(cb))
			_marcas[cb] = n
		elif not lleva and n != null:
			_marcas.erase(cb)
			if is_instance_valid(n):
				(n as Node).queue_free()


func _quitar_marcas() -> void:
	sello_visual.quitar()
	cristal_visual.quitar()
	for c in _marcas:
		if is_instance_valid(_marcas[c]):
			(_marcas[c] as Node).queue_free()
	_marcas.clear()


# (20/11) FUNDIRSE Y EMERGER de los mutantes del acechador (la A de su lamina): al esconderse, su animacion de fundirse y
# el charco de humo (la Sombra) o de niebla azul (el Cazador), y no desaparece hasta acabarla; al salir, los ojos se
# encienden en el charco y se abre. Al empezar la pelea ya escondido, nada (no se ha fundido: ya estaba).
const FUNDIRSE_MS := 850

func _variante_sombra(e: Combatant) -> String:
	return "cazador" if e.mutacion == &"cazador" else "sombra"


func _al_fundirse(e: Combatant, cu: Node2D) -> void:
	# (20/11, lo vio el jefe en multi: se escondia "sin transicion") por su PASIVA A LA VISTA (PACIENCIA), que viaja: en el
	# espejo el bicho es un maniqui y paciencia_turnos (de su ficha) vale 0.
	if not e.has_status(StatusEffects.Id.PACIENCIA) or not _de_los_acechadores(cu):
		return
	if not cu.has_meta(&"ya_peleando"):
		cu.set_meta(&"ya_peleando", true)
		return
	var arena: ArenaCombate = _tm._arena()
	if arena != null:
		EfectoPixel.lanzar(arena, "acechador", "charco_" + _variante_sombra(e), _tm.pies_de(e))
	if _tm.gestos._tiene_anim_bicho(cu, "fundirse") or _tm.gestos._tiene_anim_bicho(cu, "fundirse_0"):
		_tm.gestos.gesto_bicho_en_mapa(e, &"fundirse", -1.0)
		cu.set_meta(&"fundiendo_hasta", _pantalla.reloj_ms + FUNDIRSE_MS)


func _al_emerger(cu: Node2D) -> void:
	cu.remove_meta(&"fundiendo_hasta")
	cu.set_meta(&"ya_peleando", true)
	for e in _pantalla._enemies:
		if _tm.cuerpo_de(e) == cu:
			if (e as Combatant).is_alive() and (e as Combatant).has_status(StatusEffects.Id.PACIENCIA) and _de_los_acechadores(cu):
				var arena: ArenaCombate = _tm._arena()
				if arena != null:
					EfectoPixel.lanzar(arena, "acechador", "emerge_" + _variante_sombra(e), _tm.pies_de(e))
			return
const _CHILLON_FPS := 12.0
const _PALETOS_TOCA := 2.0     # el marco en que se clavan (el que cae con el golpe)
const _FAROL_APAGA := 6.0      # el marco en que la luz ya se ha apagado: ahi salen las motas
const _MOTA_VUELO := 4.0       # marcos de vuelo de cada mota, y el arco (celdas)
const _MOTA_ARCO := 10.0


# ¿Es un chillon (el normal, sus mutantes o la cria de la Piña)? Por su ficha.
func _de_los_chillones(cuerpo: Node2D) -> bool:
	if cuerpo == null:
		return false
	var ed = cuerpo.get("data")
	return ed is EnemyData and (ed as EnemyData).sprite_gen == &"chillon"


func _chillon_pixel(arena: Node, ev: Dictionary, estilo: int, a: Combatant, v: Combatant, vuelo: float, ritmo: float,
		semilla: int) -> void:
	var pies_v: Vector2 = _tm.pies_de(v)
	var espera: float = maxf(vuelo, 0.0)
	match estilo:
		CombatFX.Estilo.SIMA_PALETOS:
			# LA ECOLOCALIZACION (30/09): al que va en sigilo le llega su eco y se le ve entero un momento.
			if a.ecolocaliza and v.en_sigilo():
				var eco: PasivaAire = PasivaAire.sobre_cuerpo(arena, PasivaAire.Modo.ECO, _tm.bulto_de(a), _tm.bulto_de(v), pies_v,
					semilla, vuelo, ritmo)
				if eco != null:
					_tm.cuerpo_de(v).set_meta(&"revelado_hasta", _pantalla.reloj_ms
						+ int((eco._viaje - vuelo + Mod._TDibujos.REVELADO_ECO) * 1000.0 / maxf(ritmo, 0.05)))
			var hacia: Vector2 = pies_v - _tm.pies_de(a)
			EfectoPixel.lanzar(arena, "chillon", "paletos", pies_v,
				SpriteLienzo.dir8(hacia) if hacia.length_squared() > 1.0 else 0, null,
				maxf(espera - _PALETOS_TOCA / _CHILLON_FPS, 0.0), -1.0, ritmo)
		CombatFX.Estilo.SIMA_OIDOS:
			if StringName(ev.get("anim", &"")) != &"chillido_oscuro":
				EfectoPixel.lanzar(arena, "chillon", "oidos", pies_v, 0, null, espera, -1.0, ritmo)
				_tm.agarres._temblar_presa(v, vuelo)
				return
			# A OSCURAS: solo a quien de verdad se ha quedado (el estado ya esta puesto, y viaja: igual en el espejo).
			if not v.has_status(StatusEffects.Id.A_OSCURAS):
				return
			EfectoPixel.lanzar(arena, "chillon", "farol", pies_v, 0, null, espera, -1.0, ritmo)
			# BEBE LA LUZ: las motas, de su luz (9 celdas sobre la cabeza) al cuerpo del bicho. Por el ESTADO (su pasiva a la
			# vista), que viaja: en el espejo el bicho es un maniqui sin los numeros de su ficha.
			if not a.has_status(StatusEffects.Id.BEBE_LUZ):
				return
			var cu_a: Node2D = _tm.cuerpo_de(a)
			var hasta: Vector2 = EfectoPixel.centro_sprite(cu_a, _tm.pies_de(a))
			var luz: Vector2 = pies_v - Vector2(0.0, 25.0 * CELDA_PX)
			var rng := RandomNumberGenerator.new()
			rng.seed = semilla
			var dur: float = _MOTA_VUELO / _CHILLON_FPS
			for i in 4:
				var sale: float = espera + (_FAROL_APAGA - 3.0 + float(i) * 0.7 + rng.randf_range(0.0, 0.3)) / _CHILLON_FPS
				var o := Vector2(rng.randf_range(-3.0, 3.0), rng.randf_range(-3.0, 3.0)) * CELDA_PX
				var m: EfectoPixel = EfectoPixel.lanzar(arena, "chillon", "mota_entra", hasta, 0, null, sale + dur, -1.0, ritmo)
				if m != null:
					m.poner_vuelo("chillon", "mota", luz + o, hasta, _MOTA_ARCO * CELDA_PX, dur)
