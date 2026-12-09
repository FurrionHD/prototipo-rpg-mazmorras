# ============================================================
# LA MAGIA Y LOS SLIMES: viñetas, efectos de magia y hojas de slimes
# (tema de ver_ataques_dirs.gd; llega a la capa por _va)
# ============================================================
extends RefCounted

const Mod = preload("res://tools/ver_ataques_dirs.gd")

var _va   # la capa que pinta (un Node: no cuenta referencias, no hay circulo)


func _init(capa) -> void:
	_va = capa


func _pies_caja(r: Rect2) -> Vector2:
	return Vector2(r.get_center().x, r.end.y)


func _viñeta(hoja: Image, col: int, fila: int, texto: String) -> void:
	if _va._vivo:
		_va._rotulo.text = texto.get_slice(" · ", 0)
		_va._rotulo.position = Vector2(24, 18)
		_va._rotulo.add_theme_font_size_override("font_size", 30)
		if col == 0:
			await _va.get_tree().create_timer(0.7).timeout   # la huella, un momento
		else:
			await _va.get_tree().process_frame
		return
	if _va._filo_on:
		var m := RegEx.create_from_string("([0-9]+[.][0-9]+) s$").search(texto)
		if col == 0:
			_va.filos_va._filo_limpiar()
		elif m != null:
			_va.filos_va._filo_en(float(m.get_string(1)))
	var tam: Vector2 = _va.get_viewport().get_visible_rect().size
	_va._rotulo.text = texto
	_va._rotulo.position = tam * 0.5 - Vector2(_va.LADO, _va.LADO) * 0.5 + Vector2(8, 4)
	await _va.get_tree().process_frame
	await RenderingServer.frame_post_draw
	var img: Image = _va.get_viewport().get_texture().get_image()
	var cen: Vector2i = img.get_size() / 2
	hoja.blit_rect(img, Rect2i(cen - Vector2i(_va.LADO, _va.LADO) / 2, Vector2i(_va.LADO, _va.LADO)),
		Vector2i(col * _va.LADO, fila * _va.LADO))


# LAS MAGIAS: el efecto por el suelo con la forma que le da la pelea (los proyectiles, hasta el primero que pillan)
# y los ARCOS de la cadena de la Descarga, cada uno en su instante (como en el juego, uno tras otro).
func _efecto_magia(sp: SpellData, f, fila: int, hoja: Image, tiempos: Array, dir_n: String, yo: Vector2) -> void:
	BarridoAire.ritmo = 1.0
	var pillados: Array = []
	for p in _va._enemigos:
		var caja := Rect2(p - Vector2(7, 26), Vector2(14, 26))
		if f.toca(caja):
			pillados.append(caja)
	pillados.sort_custom(func(x, y): return (x as Rect2).get_center().distance_squared_to(yo) < (y as Rect2).get_center().distance_squared_to(yo))
	if sp.forma_solo_primero and pillados.size() > 1:
		pillados = pillados.slice(0, 1)
	var tipo: int = sp.suelo_mapa
	var f_ef = f
	# LAS SIN GOLPE: la maldicion en cada figura del circulo, la fortaleza en las de alrededor (y en ti) y el filo
	# de ti a la figura mas cercana a la huella.
	var sueltos: Array = []   # {n, t0}
	if sp.tipo == SpellData.TipoEfecto.DEBUFF:
		# La MIASMA por el suelo y, a cada uno, su maldicion cuando le llega.
		if sp.suelo_mapa >= 0:
			BarridoAire.ritmo = 1.0
			sueltos.append({"n": SueloRoto.lanzar(_va, f, sp.suelo_mapa, 4321 + fila), "t0": 0.0})
		for cj in pillados:
			var llega: float = SueloRoto.retraso_caja(f, cj, sp.suelo_mapa) if sp.suelo_mapa >= 0 else 0.0
			sueltos.append({"n": MagiaAire.sobre_cuerpo(_va, MagiaAire.Modo.MALDICION, cj, Color.WHITE, 9, 0.0, 1.0), "t0": llega})
	elif sp.forma_a_aliados and int(sp.forma_apunte) == CombatFormas.Apunte.ALREDEDOR:
		var cajas_f: Array = [Rect2(yo - Vector2(7, 26), Vector2(14, 26))]
		for p in _va._enemigos:
			var cjf := Rect2(p - Vector2(7, 26), Vector2(14, 26))
			if f.toca(cjf):
				cajas_f.append(cjf)
		if sp.suelo_mapa >= 0:
			BarridoAire.ritmo = 1.0
			sueltos.append({"n": SueloRoto.lanzar(_va, f, sp.suelo_mapa, 4321 + fila), "t0": 0.0})
		for cj2 in cajas_f:
			var llega2: float = SueloRoto.retraso_caja(f, cj2, sp.suelo_mapa) if sp.suelo_mapa >= 0 else 0.0
			# La cura de grupo: su columna de luz en cada uno; el resto (la Fortaleza), su aura.
			if sp.tipo == SpellData.TipoEfecto.CURACION:
				sueltos.append({"n": MagiaMayor._TLuzMayor.columna_luz(_va, cj2, 9, 0.0, 1.0), "t0": llega2})
			elif sp.imbue_prisma:
				# El prismatico: su chorro de petalos del pecho del mago a cada uno (sale tras la carga).
				sueltos.append({"n": MagiaMayor._TPrisma.petalos_prisma(_va, yo + Vector2(0, -13), cj2, 9, 0.6, 1.0), "t0": MagiaMayor.T_CARGA_PRISMA + 0.6})
			else:
				sueltos.append({"n": MagiaAire.sobre_cuerpo(_va, MagiaAire.Modo.FORTALECER, cj2, Color.WHITE, 9, 0.0, 1.0), "t0": llega2})
	elif sp.imbue_tipo > 0:
		var caja_i: Rect2 = Rect2()
		var d_i: float = INF
		for p in _va._enemigos:
			var cji := Rect2(p - Vector2(7, 26), Vector2(14, 26))
			if cji.get_center().distance_to(f.centro) < d_i:
				d_i = cji.get_center().distance_to(f.centro)
				caja_i = cji
		var col_i: Color = Elementos.color(sp.elemento) if Elementos.tiene_color(sp.elemento) else MagiaAire._TAndanadaOla.ARCANO
		sueltos.append({"n": MagiaAire.filo(_va, yo + Vector2(0, -13), caja_i, col_i, 9, 0.6, 1.0, sp.elemento,
			sp.imbue_tipo == 2), "t0": 0.6})
	if not sueltos.is_empty():
		for su in sueltos:
			(su["n"] as Node).set_process(false)
		for col in tiempos.size():
			for su in sueltos:
				(su["n"] as Node2D).set("_t", float(tiempos[col]) - float(su["t0"]))
				for hijo in ["_suelo", "_delante", "_brillo"]:
					var hn = (su["n"] as Node2D).get(hijo)
					if hn is Node2D:
						(hn as Node2D).queue_redraw()
			await _viñeta(hoja, col + 1, fila, "%s · %s · %.2f s" % [sp.nombre, dir_n, float(tiempos[col])])
		for su in sueltos:
			(su["n"] as Node).queue_free()
		await _va.get_tree().process_frame
		return
	# EL VENDAJE: la luz sobre la figura que tenga la huella encima (en el juego, uno de los tuyos).
	if sp.forma_a_aliados:
		var caja_c: Rect2 = Rect2()
		var d_c: float = INF
		for p in _va._enemigos:
			var cj := Rect2(p - Vector2(7, 26), Vector2(14, 26))
			var dd: float = cj.get_center().distance_to(f.centro)
			if dd < d_c:
				d_c = dd
				caja_c = cj
		var cu := MagiaAire.cura(_va, caja_c, 55 + fila, 0.0, 1.0)
		cu.set_process(false)
		for col in tiempos.size():
			cu.set("_t", float(tiempos[col]))
			for hijo in ["_suelo", "_brillo"]:
				(cu.get(hijo) as Node2D).queue_redraw()
			await _viñeta(hoja, col + 1, fila, "%s · %s · %.2f s" % [sp.nombre, dir_n, float(tiempos[col])])
		cu.queue_free()
		await _va.get_tree().process_frame
		return
	var proyectil: bool = tipo in [SueloRoto.Tipo.MAGIA_ORBE, SueloRoto.Tipo.MAGIA_BOLA, SueloRoto.Tipo.MAGIA_HELICE,
		SueloRoto.Tipo.MAGIA_JABALINA]
	if proyectil:
		var dir: Vector2 = f.dir if f.tipo == CombatFormas.Tipo.LINEA else (f.centro - yo)
		var largo: float = f.largo if f.tipo == CombatFormas.Tipo.LINEA else yo.distance_to(f.centro)
		if not pillados.is_empty():
			var c0: Rect2 = pillados[0]
			if f.tipo != CombatFormas.Tipo.LINEA:
				dir = Vector2(c0.get_center().x, c0.end.y) - yo
			var cerca := Vector2(clampf(yo.x, c0.position.x, c0.end.x), clampf(yo.y, c0.position.y, c0.end.y))
			largo = maxf((cerca - yo).dot(dir.normalized()), 4.0)
		else:
			tipo = {SueloRoto.Tipo.MAGIA_ORBE: SueloRoto.Tipo.MAGIA_ORBE_FALLA, SueloRoto.Tipo.MAGIA_BOLA: SueloRoto.Tipo.MAGIA_BOLA_FALLA,
				SueloRoto.Tipo.MAGIA_HELICE: SueloRoto.Tipo.MAGIA_HELICE_FALLA,
				SueloRoto.Tipo.MAGIA_JABALINA: SueloRoto.Tipo.MAGIA_JABALINA_FALLA}[tipo]
		f_ef = CombatFormas.linea(yo, dir, largo, 8.0)
	if tipo == SueloRoto.Tipo.MAGIA_RAYO:
		f_ef = CombatFormas.circulo(Vector2(pillados[0].get_center().x, pillados[0].end.y) if not pillados.is_empty() else f.centro, 8.0)
	var s: Node2D = SueloRoto.lanzar(_va, f_ef, tipo, 1234 + fila)
	s.set_process(false)
	# LA CADENA: del primero al mas cercano que no haya recibido (60 px), hasta 3 saltos.
	var arcos: Array = []   # {n, t0}
	# LA TORMENTA: sus rayos de muestra, uno a cada figura de dentro, escalonados como sus golpes.
	var rayos_t: Array = []   # {n, t0}
	if tipo == SueloRoto.Tipo.MAGIA_TORMENTA and not pillados.is_empty():
		var t_r0: float = MagiaMayor.retraso(MagiaMayor.Modo.TORMENTA, f_ef, f_ef.centro)
		for i in pillados.size() * 2:
			var rt := MagiaMayor._TTormenta.rayo_tormenta(_va, pillados[i % pillados.size()], 90 + i, 0.0, 1.0)
			rt.set_process(false)
			rayos_t.append({"n": rt, "t0": t_r0 + 0.14 * float(i)})
	if sp.forma_cadena > 0.0 and not pillados.is_empty():
		var t_llega: float = MagiaAire.retraso(tipo - SueloRoto.Tipo.MAGIA_ALIENTO, f_ef, Vector2(pillados[0].get_center().x, pillados[0].end.y))
		var ya: Array = [pillados[0]]
		var desde: Rect2 = pillados[0]
		for i in sp.rebotes:
			var mejor: Rect2 = Rect2()
			var d_m: float = INF
			for p in _va._enemigos:
				var caja2 := Rect2(p - Vector2(7, 26), Vector2(14, 26))
				if ya.has(caja2):
					continue
				var d: float = caja2.get_center().distance_to(desde.get_center()) - 14.0
				if d <= sp.forma_cadena and d < d_m:
					d_m = d
					mejor = caja2
			if not mejor.has_area():
				break
			var a := MagiaAire.arco(_va, desde.get_center(), mejor.get_center(), MagiaAire.RAYO, 77 + i, 0.0, 1.0)
			a.set_process(false)
			arcos.append({"n": a, "t0": t_llega + 0.075 * float(i + 1)})
			ya.append(mejor)
			desde = mejor
	for col in tiempos.size():
		var t: float = float(tiempos[col])
		# (21/11) en vivo, con su reloj: las magias MAS DESPACIO (MagiaAire/MagiaMayor.LENTO) van a su ritmo
		s.set("_t", t * float(s.get("_ritmo")) if _va._vivo and s.get("_ritmo") != null else t)
		s.queue_redraw()
		for hijo in ["_suelo", "_delante", "_brillo", "_lluvia"]:
			var hn = s.get(hijo)
			if hn is Node2D:
				(hn as Node2D).queue_redraw()
		for ar in arcos:
			(ar["n"] as Node2D).set("_t", t - float(ar["t0"]))
			((ar["n"] as Node2D).get("_brillo") as Node2D).queue_redraw()
		for rt2 in rayos_t:
			(rt2["n"] as Node2D).set("_t", t - float(rt2["t0"]))
			for hijo2 in ["_suelo", "_brillo"]:
				((rt2["n"] as Node2D).get(hijo2) as Node2D).queue_redraw()
		await _viñeta(hoja, col + 1, fila, "%s · %s · %.2f s" % [sp.nombre, dir_n, t])
	s.queue_free()
	for ar in arcos:
		(ar["n"] as Node).queue_free()
	for rt3 in rayos_t:
		(rt3["n"] as Node).queue_free()
	await _va.get_tree().process_frame


# ------------------------------------------------------------
#  LOS ENEMIGOS (28/09): los SLIMES
# ------------------------------------------------------------
# El slime de verdad en el centro (su dibujo, mirando a cada direccion) y los tuyos en AZUL alrededor. Cada
# habilidad con su forma de la ficha (el alcance de los enemigos, 15) y su efecto del mapa (SlimeAire), del color
# de ESE slime. Una carpeta por slime: la misma habilidad sale en cada uno que la tiene, con su color.
const SLIMES := [["comun", "slime"], ["venenoso", "slime_veneno"], ["fuego", "slime_fuego"],
	["abisal", "slime_abisal"], ["profundo", "slime_profundo"], ["rey", "rey_slime"],
	# LAS MUTACIONES del slime normal (06/10): su sprite y SUS ataques (el tercero = la mutacion).
	["brotado", "slime", &"brotado"], ["punzante", "slime", &"punzante"],
	["brotado_punzante", "slime", &"brotado_punzante"],
	# LOS DEL VENENOSO (06/10): el miasma y el pestilente.
	["miasma", "slime_veneno", &"miasma"], ["pestilente", "slime_veneno", &"pestilente"],
	# LOS DEL DE FUEGO (06/10): la ceniza y brasa y la obsidiana.
	["ceniza", "slime_fuego", &"ceniza"], ["obsidiana", "slime_fuego", &"obsidiana"],
	# LOS DEL ABISAL (06/10): el cielo nocturno y el de mil ojos.
	["cielo", "slime_abisal", &"cielo"], ["ojos", "slime_abisal", &"ojos"],
	# LOS DEL PROFUNDO (07/10): el arrecife y la escarcha.
	["arrecife", "slime_profundo", &"arrecife"], ["escarcha", "slime_profundo", &"escarcha"],
	# LOS DEL REY SLIME (07/10): el tirano y el destronado (el Decreto, el Tributo y las piezas: ATAQUES_REY=1).
	["tirano", "rey_slime", &"tirano"], ["destronado", "rey_slime", &"destronado"],
	# (07/12) EL APAGALUCES (el chillon mutante): su Chillido de oscuridad, para el pixel grueso.
	["apagaluces", "chillon", &"apagaluces"]]
const ALCANCE_ENEMIGO := 15.0
# Los momentos de cada efecto (segundos desde el golpe; los negativos, lo que viaja antes de llegar).
const MOMENTOS_SLIME := {
	"basico": [-0.02, 0.03, 0.1, 0.2, 0.4],
	"slime_placaje_viscoso": [0.04, 0.1, 0.2, 0.3, 0.6],
	"slime_placaje_corrosivo": [0.04, 0.1, 0.2, 0.3, 0.6],
	"slime_doble_embate": [0.05, 0.12, 0.25, 0.32, 0.5],
	"slime_reventon": [0.02, 0.08, 0.16, 0.35, 1.2],
	"slime_reventon_pegajoso": [0.02, 0.08, 0.16, 0.35, 1.2],
	"slime_triple_embate": [0.05, 0.12, 0.25, 0.32, 0.5],
	"slime_placaje_baboso": [0.04, 0.1, 0.2, 0.3, 0.6],
	"slime_placaje_espinoso": [0.04, 0.1, 0.2, 0.3, 0.6],
	"slime_expandir_puas": [0.03, 0.09, 0.16, 0.3, 0.9],
	"slime_rociada_corrosiva": [0.05, 0.12, 0.22, 0.35, 0.9],
	"slime_placaje_miasmatico": [0.04, 0.1, 0.2, 0.3, 0.6],
	"slime_rociada_miasma": [0.05, 0.12, 0.22, 0.35, 0.9],
	"slime_rociada_pestilente": [0.05, 0.12, 0.22, 0.35, 0.9],
	"slime_escupitajo_miasma": [-0.18, -0.08, 0.02, 0.15, 0.5],
	"slime_escupitajo_pestilente": [-0.18, -0.08, 0.02, 0.15, 0.5],
	"slime_exhalar_miasma": [0.03, 0.09, 0.16, 0.3, 0.9],
	"slime_exhalar_pestilente": [0.03, 0.09, 0.16, 0.3, 0.9],
	"slime_escupitajo_brasas": [-0.18, -0.08, 0.02, 0.15, 0.5],
	"slime_sacudida_ceniza": [0.05, 0.12, 0.22, 0.4, 0.9],
	"slime_nube_ceniza": [0.03, 0.1, 0.2, 0.4, 0.9],
	"slime_embestida_cortante": [0.04, 0.1, 0.2, 0.3, 0.6],
	"slime_esquirlas": [0.05, 0.12, 0.22, 0.35, 0.9],
	"slime_estallido_agujas": [0.03, 0.09, 0.16, 0.3, 0.9],
	"slime_lluvia_estrellas": [0.15, 0.4, 0.6, 0.8, 1.1],
	"slime_lluvia_estrellas_mil": [0.15, 0.4, 0.6, 0.9, 1.4],
	"slime_eclipse": [0.1, 0.3, 0.6, 1.0, 1.6],
	"slime_eclipse_mil": [0.1, 0.3, 0.6, 1.0, 1.6],
	"slime_agujero_negro": [0.1, 0.3, 0.6, 1.0, 1.5],
	"slime_agujero_negro_mil": [0.1, 0.3, 0.6, 1.0, 1.5],
	"slime_parpadeo_cegador": [0.03, 0.1, 0.2, 0.35, 0.55],
	"slime_escupitajo_toxico": [-0.18, -0.08, 0.02, 0.15, 0.5],
	"slime_llamarada": [0.1, 0.22, 0.36, 0.55, 0.85],
	"slime_salpicadura_ardiente": [0.05, 0.12, 0.22, 0.4, 0.9],
	"slime_combustion": [0.03, 0.1, 0.2, 0.4, 0.9],
	"slime_ignicion": [0.05, 0.2, 0.4, 0.7, 1.1],
	"slime_presion_abismo": [0.12, 0.28, 0.45, 0.7, 1.4],
	"slime_tromba_abisal": [-0.08, 0.02, 0.15, 0.35, 0.6],
	"rey_slime_aplastamiento": [0.03, 0.1, 0.22, 0.45, 1.2],
	"rey_slime_escision": [-0.12, 0.02, 0.2, 0.4, 0.62],
	"rey_slime_marea": [0.1, 0.3, 0.5, 0.75, 1.3],
	"slime_reventon_marea": [0.02, 0.1, 0.2, 0.35, 0.7],
	"slime_chorro_presion": [0.04, 0.1, 0.2, 0.32, 0.5],
	"slime_esquirlas_coral": [0.05, 0.12, 0.2, 0.3, 0.45],
	"slime_estallido_helado": [0.03, 0.1, 0.2, 0.45, 0.85],
	"slime_aliento_gelido": [0.06, 0.15, 0.28, 0.45, 0.7],
	"slime_carambanos": [0.15, 0.3, 0.45, 0.6, 0.85],
	"rey_slime_esquirlas_corona": [0.04, 0.1, 0.17, 0.26, 0.45],
	"rey_slime_escision_destronado": [-0.12, 0.02, 0.2, 0.4, 0.62],
}

func _hojas_slimes(salida: String, pedidas: String) -> void:
	BarridoAire.ritmo = 1.0
	var yo := Vector2.ZERO
	_va._yo_fig.visible = false
	_va._color_huella = Color(1.0, 0.3, 0.25)
	for fg in _va._figs:
		if fg is ColorRect:   # (07/12: ahora son slimes de verdad; los de apoyo ya no se tiñen)
			(fg as ColorRect).color = Mod._TBestiasVa.AZUL
	var solo: String = OS.get_environment("ATAQUES_SLIME")   # ATAQUES_SLIME=rey -> solo ese
	for sl in SLIMES:
		if solo != "" and sl[0] != solo:
			continue
		var ed: EnemyData = load("res://scenes/actors/enemy/%s.tres" % sl[1])
		var col: Color = ed.color_visual(0.5)
		var mut: StringName = sl[2] if sl.size() > 2 else &""
		# SU DIBUJO: un cuerpo con su sprite, con los pies (su centro en el suelo) en el centro de la hoja.
		var cuerpo := Node2D.new()
		cuerpo.z_index = 1000
		cuerpo.z_as_relative = false
		_va.add_child(cuerpo)
		var spr := AnimatedSprite2D.new()
		spr.sprite_frames = SpritesEnemigo.frames_de(ed, 0.5, mut != &"", mut)
		spr.scale = Vector2.ONE * SpritesEnemigo.escala_de(ed)
		spr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		cuerpo.add_child(spr)
		spr.play(&"idle_0")
		spr.pause()
		var rd: Rect2 = load("res://scripts/ui/combat_tactico.gd")._TFormasGolpe.rect_dibujo(cuerpo)
		spr.position = yo - Vector2(rd.get_center().x, rd.position.y + rd.size.y * ed.centro_suelo_real())
		var pisa: float = maxf(rd.size.x * 0.33, 4.0)
		var bulto: Rect2 = Rect2(rd.position + spr.position, rd.size)
		var habs: Array = ["basico"]
		var mdat: MutacionData = ed.mutacion_de(mut)
		if mdat != null and mdat.color_fx.a > 0.0:
			col = mdat.color_fx   # (06/10) el color de los efectos de su mutacion (la obsidiana, negra)
		for h in (mdat.habilidades if mdat != null and not mdat.habilidades.is_empty() else ed.habilidades):
			habs.append((h as AbilityData).resource_path.get_file().get_basename())
		for nom in habs:
			if pedidas != "" and not (String(nom) in pedidas.split(",")):
				continue
			var ab: AbilityData
			if nom == "basico":
				ab = AbilityData.new()
				ab.nombre = "Basico"
				ab.forma = CombatFormas.Tipo.CIRCULO
				ab.forma_apunte = CombatFormas.Apunte.DELANTE
				ab.forma_radio = 8.0
			else:
				ab = load("res://resources/abilities/%s.tres" % nom)
			if ab.burbujas_max > 0:
				await _va.nubes_va._hoja_burbujas(salida, sl[0], ed, ab, col, yo, bulto)
				continue
			if ab.constelacion or ab.mirada:
				await _va.nubes_va._hoja_rayos(salida, sl[0], ed, ab, yo, spr)
				continue
			if int(ab.forma) < 0 and nom != "slime_ignicion":
				continue   # sin huella (el Brote): no hay nada que enseñar aqui
			var tiempos: Array = MOMENTOS_SLIME.get(nom, [0.05, 0.15, 0.3, 0.5, 0.9])
			var f0 = CombatFormas.de_habilidad_mapa(ab, yo, pisa, ALCANCE_ENEMIGO, yo + Vector2(70, 0)) if int(ab.forma) >= 0 else null
			var medida: float = 70.0 if f0 == null else maxf(maxf(f0.radio, f0.largo), 40.0)
			if f0 != null and int(ab.forma_apunte) == CombatFormas.Apunte.LIBRE:
				medida = maxf(medida, f0.radio + 70.0 * 0.7)
			medida = maxf(medida, 90.0)
			var zoom: float = float(_va.LADO) / (2.0 * (medida + 30.0))
			_va._cam.zoom = Vector2(zoom, zoom) if not _va._vivo else Vector2.ONE * Mod.ZOOM_JUEGO
			# (+1 columna: el CHARCO o el RASTRO que se queda, si lo deja)
			var extra: int = 1 if ab.charco_turnos > 0 else 0
			var hoja := Image.create(_va.LADO * (1 + tiempos.size() + extra), _va.LADO * Mod.DIRS.size(), false, Image.FORMAT_RGBA8)
			for fila in Mod.DIRS.size():
				if _va._vivo and fila != Mod.DIR_VIVO:
					continue
				var dvec: Vector2 = (Mod.DIRS[fila][1] as Vector2).normalized()
				var dir_n: String = Mod.DIRS[fila][0]
				var hacia: Vector2 = yo + dvec * 70.0
				spr.animation = StringName("idle_%d" % SpriteLienzo.dir8(dvec))
				# EL FRENTE de su cuerpo hacia alli, como en el juego (CombatTactico.forma_de; 07/10: aqui no estaba y los
				# conos de los slimes grandes salian del centro y parecian sin alcance -el Doble embate del arrecife-).
				var frente: float = load("res://scripts/ui/combat_tactico.gd")._TFormasGolpe.frente_dibujo(cuerpo, yo, dvec)
				var f = CombatFormas.de_habilidad_mapa(ab, yo, maxf(pisa, frente), ALCANCE_ENEMIGO, hacia,
					frente * 0.85) if int(ab.forma) >= 0 else null
				var hacia_cam: float = 0.0 if f == null or int(ab.forma_apunte) == CombatFormas.Apunte.ALREDEDOR else 0.3
				_va._cam.global_position = yo + dvec * medida * hacia_cam
				# 1) La huella, en ROJO (es de enemigo).
				_va._forma_huella = f if nom != "basico" else null
				_va._huella.queue_redraw()
				await _viñeta(hoja, 0, fila, "%s · %s · %s · apuntando" % [ed.enemy_name, ab.nombre, dir_n])
				_va._forma_huella = null
				_va._huella.queue_redraw()
				# 2) Los tuyos que pilla (en el orden de cercania al centro de la huella).
				var cajas: Array = []
				for p in _va._enemigos:
					var r := Rect2((p as Vector2) - Vector2(7, 26), Vector2(14, 26))
					if f != null and f.toca(r):
						cajas.append(r)
				if f != null:
					var cu: Vector2 = f.centro_util()
					cajas.sort_custom(func(x, y): return (x as Rect2).get_center().distance_squared_to(cu) < (y as Rect2).get_center().distance_squared_to(cu))
				if nom == "basico":
					cajas = [Rect2(yo + dvec * 26.0 - Vector2(7, 13), Vector2(14, 26))]
				var boca: Vector2 = bulto.get_center() - Vector2(0.0, bulto.size.y * 0.15)
				var col_ab: Color = ab.color_fx if ab.color_fx.a > 0.0 else col
				var semilla: int = SlimeAire.semilla_con_color(700 + fila * 31, col_ab)
				var piezas: Array = []   # {n, t0}
				var antes: int = _va.get_child_count()
				if ab.suelo_roto >= 0 and f != null:
					# (los que lanza desde lejos, la Voragine del Agujero negro: el orbe sale de el, como en el juego)
					if f.tipo == CombatFormas.Tipo.CIRCULO and int(ab.forma_apunte) == CombatFormas.Apunte.LIBRE:
						f.ancho = f.centro.distance_to(yo)
					SueloRoto.lanzar(_va, f, ab.suelo_roto, semilla, ab.pisoton_final if ab.pisoton_final > 0.0
						else (float(ab.estrellas_fugaces) if ab.estrellas_fugaces > 0 else ab.forma_nucleo))
					for i in range(antes, _va.get_child_count()):
						piezas.append({"n": _va.get_child(i), "t0": 0.0})
				elif nom == "slime_ignicion":
					piezas.append({"n": SlimeAire.sobre_cuerpo(_va, SlimeAire.Modo.IGNICION, bulto.get_center(), bulto, col, semilla, 0.0, 1.0), "t0": 0.0})
				else:
					var modo_s: int = SlimeAire.Modo.GOLPE
					var vuelo: float = 0.05
					match int(ab.fx_estilo_mapa):
						CombatFX.Estilo.SLIME_ESCUPE:
							modo_s = SlimeAire.Modo.ESCUPE
							vuelo = 0.26
						CombatFX.Estilo.SLIME_TROMBA:
							modo_s = SlimeAire.Modo.TROMBA
							vuelo = 0.16
						CombatFX.Estilo.SLIME_TROZO:
							modo_s = SlimeAire.Modo.TROZO
							vuelo = 0.22
					var golpes: int = maxi(ab.golpes_max, 1) if ab.forma_reparte else 1
					if ab.forma_reparte and not cajas.is_empty():
						for g in golpes:
							var rg: Rect2 = cajas[g % cajas.size()]
							piezas.append({"n": SlimeAire.sobre_cuerpo(_va, modo_s, boca, rg, col, semilla + g, vuelo, 1.0),
								"t0": 0.2 * float(g)})
					else:
						for i in cajas.size():
							piezas.append({"n": SlimeAire.sobre_cuerpo(_va, modo_s, boca, cajas[i], col, semilla + i, vuelo, 1.0),
								"t0": 0.0})
				# LA NUBE DE MIASMA (06/10): en el juego nace en el momento del golpe y se abre desde su centro (el Exhalar
				# es eso: el gas que le sale de golpe); aqui tambien, en las columnas de tiempo.
				if (ab.charco_estilo == 5 or ab.charco_estilo == 7) and f != null:
					var fn2 = CombatFormas.circulo(f.centro, ab.charco_radio if ab.charco_radio > 0.0 else f.radio)
					# (en pixel art, como en el juego: la hoja de cuando sale; lo que dura se ve en su columna)
					piezas.append({"n": EfectoPixel.lanzar(_va, "slime", _va.nubes_va._base_nube(ab.charco_estilo, fn2.radio) + "_sale", fn2.centro, 0, null, 0.0, -1.0, 1.0,
						PackedColorArray() if ab.charco_estilo == 7 else SlimeAire.paleta_pixel(col)), "t0": 0.0})
				# EL EMPUJON de la Marea: los que pilla se apartan cuando les llega.
				var pasos: Array = []
				if not is_zero_approx(ab.tiron) and f != null and ab.suelo_roto >= 0:
					for i in _va._enemigos.size():
						var r2 := Rect2((_va._enemigos[i] as Vector2) - Vector2(7, 26), Vector2(14, 26))
						if f.toca(r2):
							var de: Vector2 = _va._enemigos[i]
							pasos.append({"fig": _va._figs[i], "de": de, "a": de + (de - yo).normalized() * -ab.tiron,
								"t0": SueloRoto.retraso(f, _pies_caja(r2), ab.suelo_roto)})
				for pz in piezas:
					if pz["n"] != null:
						(pz["n"] as Node).set_process(false)
				for c in tiempos.size():
					var t: float = float(tiempos[c])
					for pz in piezas:
						var n: Node2D = pz["n"]
						if n == null or not is_instance_valid(n):
							continue
						# Lo que viaja (el escupitajo, el trozo) arranca en -vuelo: su _t cuenta desde ahi.
						n.set("_t", t - float(pz["t0"]))
						n.queue_redraw()
						for hijo in ["_suelo", "_delante", "_brillo", "_atras", "_aire", "_geiser"]:
							var su = n.get(hijo)
							if su is Node2D:
								(su as Node2D).queue_redraw()
					for ps in pasos:
						var u: float = clampf((t - float(ps["t0"])) / 0.15, 0.0, 1.0)
						(ps["fig"] as Node2D).position = (ps["de"] as Vector2).lerp(ps["a"], u) - Vector2(0, 8)
					await _viñeta(hoja, c + 1, fila, "%s · %s · %s · %.2f s" % [ed.enemy_name, ab.nombre, dir_n, t])
				for pz in piezas:
					if pz["n"] != null and is_instance_valid(pz["n"]):
						(pz["n"] as Node).queue_free()
				for ps in pasos:
					(ps["fig"] as Node2D).position = (ps["de"] as Vector2) - Vector2(0, 8)
				# EL CHARCO / RASTRO que se queda (06/10): como lo pone CombatTactico.poner_charco, ya asentado.
				if extra > 0 and f != null:
					var charcos: Array = []
					var fs: Array = []
					if ab.charco_estilo == 5 or ab.charco_estilo == 7:
						# LA NUBE DE MIASMA (06/10), de su color y con su radio (el del Escupitajo, mas grande que su golpe).
						var fn = CombatFormas.circulo(f.centro, ab.charco_radio if ab.charco_radio > 0.0 else f.radio)
						var nb: EfectoPixel = EfectoPixel.lanzar(_va, "slime", _va.nubes_va._base_nube(ab.charco_estilo, fn.radio) + "_dura", fn.centro, 0, null, 0.0, -1.0, 1.0,
							PackedColorArray() if ab.charco_estilo == 7 else SlimeAire.paleta_pixel(col))
						nb.set_process(false)
						charcos.append(nb)
					elif ab.charco_estilo == 3 or ab.charco_estilo == 4:
						# La BABA del slime: una sola mancha (BabaSuelo), como en el juego.
						var fb = CombatFormas.linea(f.origen, f.dir, f.largo, f.ancho) if (ab.rastro and f.tipo == CombatFormas.Tipo.LINEA) 							else CombatFormas.circulo(f.centro, f.radio)
						var es_l: bool = fb.tipo == CombatFormas.Tipo.LINEA
						var bs: EfectoPixel = EfectoPixel.lanzar(_va, "slime", ("baba_l" if es_l else "baba_c") + ("_p" if ab.charco_estilo == 4 else "") + "_dura",
							fb.origen if es_l else fb.centro, SpriteLienzo.dir8(fb.dir) if es_l else 0, null, 0.0, -1.0, 1.0, SlimeAire.paleta_pixel(col))
						bs.set_process(false)
						charcos.append(bs)
					elif ab.rastro and f.tipo == CombatFormas.Tipo.LINEA:
						var r_c: float = maxf(f.ancho * 0.45, 6.0)
						var n_c: int = maxi(1, ceili(f.largo / (r_c * 0.75)))
						for i in n_c:
							fs.append(CombatFormas.circulo(f.origen + f.dir * f.largo * (float(i) + 0.5) / float(n_c), r_c))
					else:
						fs.append(CombatFormas.circulo(f.centro, f.radio))
					for i in fs.size():
						var b: EfectoPixel = EfectoPixel.lanzar(_va, "trent", "charco_13_dura", fs[i].centro, 0, null, 0.0, -1.0, 1.0,
							SlimeAire.paleta_pixel(col) if (ab.charco_estilo == 3 or ab.charco_estilo == 4) else BestiaAire.PAL_SAVIA)
						b.set_process(false)
						charcos.append(b)
					await _viñeta(hoja, 1 + tiempos.size(), fila, "%s · %s · %s · lo que se queda (%d turnos)"
						% [ed.enemy_name, ab.nombre, dir_n, ab.charco_turnos])
					for b in charcos:
						b.queue_free()
				await _va.get_tree().process_frame
			var carpeta: String = "%s/enemigos/slimes/%s" % [salida, sl[0]]
			DirAccess.make_dir_recursive_absolute(carpeta)
			var ruta: String = "%s/%s.png" % [carpeta, nom]
			if not _va._vivo:
				hoja.save_png(ruta)
			print("[hoja] ", ruta)
		cuerpo.queue_free()
		await _va.get_tree().process_frame
