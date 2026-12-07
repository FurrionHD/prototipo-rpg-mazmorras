# ============================================================
# LOS EFECTOS DE LAS ARMAS: daga, estoque, espada, maza y baston
# (tema de ver_ataques_dirs.gd; llega a la capa por _va)
# ============================================================
extends RefCounted

const Mod = preload("res://tools/ver_ataques_dirs.gd")

var _va   # la capa que pinta (un Node: no cuenta referencias, no hay circulo)


func _init(capa) -> void:
	_va = capa


const APOYO_ALIADOS := ["voto_de_guardia", "voz_de_mando", "cobertura", "escolta", "muro_guardian",
	"grito_de_aliento", "muro_de_aliados", "viento_limpio", "purificar", "chispa_vinculada", "egida_menor"]
const VERDE := Color(0.35, 0.8, 0.45)


# LA DAGA: cada golpe sobre las figuras que pilla su huella, en su instante (como en el juego, donde los
# pinta CombatTactico._on_dibujo_mapa golpe a golpe).
func _efecto_daga(ab: AbilityData, nom: String, f, fila: int, hoja: Image, tiempos: Array, dir_n: String,
		yo: Vector2) -> void:
	BarridoAire.ritmo = 1.0
	var mano: Vector2 = yo + Vector2(0.0, -DagaAire.ALTO_TORSO)
	var cajas: Array = []
	if int(ab.forma) >= 0:
		for p in _va._enemigos:
			var r := Rect2(p - Vector2(7, 26), Vector2(14, 26))
			if f.toca(r):
				cajas.append(r)
	var cu: Vector2 = f.centro_util()
	cajas.sort_custom(func(a, b): return a.get_center().distance_squared_to(cu) < b.get_center().distance_squared_to(cu))
	var piezas: Array = []   # {n, t0}
	var salta_a: Vector2 = Vector2.INF
	var semilla: int = 900 + fila * 13
	match nom:
		"rafaga":
			var g: int = 3 + mini(4, int(floor(1.15 * float(maxi(cajas.size(), 1) - 1))))
			for i in g:
				if cajas.is_empty():
					break
				piezas.append({"n": DagaAire.golpe(_va, DagaAire.Modo.RAFAGA, mano, cajas[i % cajas.size()],
					false, i == 2, i, semilla + i, 0.0, 1.0), "t0": 0.075 * float(i)})
		"punalada":
			for i in mini(cajas.size(), 2):
				piezas.append({"n": DagaAire.golpe(_va, DagaAire.Modo.PUNALADA, mano, cajas[i], false, i == 0, 0,
					semilla + i, 0.0, 1.0), "t0": 0.0})
		"desaparecer":
			piezas.append({"n": SueloRoto.lanzar(_va, f, SueloRoto.Tipo.HUMO, semilla), "t0": 0.0})
			for i in cajas.size():
				piezas.append({"n": DagaAire.golpe(_va, DagaAire.Modo.TAJO, mano, cajas[i], false, false, i,
					semilla + i, 0.0, 1.0), "t0": DagaAire.T_HUMO_ABRE + 0.075 * float(i)})
		"oportunista":
			if not cajas.is_empty():
				var r0: Rect2 = cajas[0]
				var pies_v := Vector2(r0.get_center().x, r0.end.y - 2.0)
				salta_a = pies_v + (pies_v - yo).normalized() * (8.0 + 3.0 + 2.0)
				piezas.append({"n": DagaAire.sombra(_va, yo, salta_a, semilla, 1.0), "t0": 0.0})
				piezas.append({"n": DagaAire.golpe(_va, DagaAire.Modo.PUNALADA, salta_a + Vector2(0.0, -DagaAire.ALTO_TORSO),
					r0, false, true, 0, semilla, 0.0, 1.0), "t0": 0.2})
		"filo_emponzonado":
			piezas.append({"n": DagaAire.ponzona(_va, null, semilla, 0.0, 1.0, mano + Vector2(6.0, 0.0)), "t0": 0.0})
	_va.filos_va._filo_piezas(piezas, f, ab, semilla, yo)
	for pz in piezas:
		(pz["n"] as Node).set_process(false)
	for col in tiempos.size():
		var t: float = float(tiempos[col])
		for pz in piezas:
			var n: Node2D = pz["n"]
			n.set("_t", t - float(pz["t0"]))
			n.queue_redraw()
			var su = n.get("_suelo")
			if su is Node2D:
				(su as Node2D).queue_redraw()
		if salta_a != Vector2.INF:
			_va._yo_fig.position = (salta_a if t >= 0.08 else yo) - Vector2(7, 26)
		await _va.magia_va._viñeta(hoja, col + 1, fila, "%s · %s · %.2f s" % [ab.nombre, dir_n, t])
	for pz in piezas:
		(pz["n"] as Node).queue_free()
	_va._yo_fig.position = yo - Vector2(7, 26)
	await _va.get_tree().process_frame


# EL ESTOQUE: como la daga, y el Paso ligero y la Danza MUEVEN la figura azul (con su rastro).
func _efecto_estoque(ab: AbilityData, nom: String, f, fila: int, hoja: Image, tiempos: Array, dir_n: String,
		yo: Vector2) -> void:
	var semilla: int = 700 + fila * 13
	var alto := Vector2(0.0, -EstoqueAire.ALTO_TORSO)
	var cajas: Array = []
	for p in _va._enemigos:
		var r := Rect2(p - Vector2(7, 26), Vector2(14, 26))
		if f.toca(r):
			cajas.append(r)
	cajas.sort_custom(func(a, b): return a.get_center().distance_squared_to(yo) < b.get_center().distance_squared_to(yo))
	var piezas: Array = []   # {n, t0}
	var camino: Array = []   # [de, a, dur] si la figura se mueve
	var esquiva: EstoqueAire = null
	match nom:
		"en_guardia":
			# La hoja mira hacia la fila; la esquiva, de un golpe que viene de ahi.
			var hacia: Vector2 = (Mod.DIRS[fila][1] as Vector2).normalized()
			var mano: Vector2 = yo + Vector2(5.0, -EstoqueAire.ALTO_TORSO)
			piezas.append({"n": EstoqueAire.postura(_va, EstoqueAire.Modo.GUARDIA, null, yo, hacia, semilla, 0.0, 1.0,
				mano), "t0": 0.0})
			esquiva = EstoqueAire.postura(_va, EstoqueAire.Modo.ESQUIVA, _va._yo_fig, yo, hacia, semilla, 0.0, 1.0, mano,
				true, Rect2(yo - Vector2(7, 26), Vector2(14, 26)))
			piezas.append({"n": esquiva, "t0": 0.6})
		"estocada_penetrante":
			for i in cajas.size():
				piezas.append({"n": EstoqueAire.golpe(_va, EstoqueAire.Modo.PENETRANTE, yo + alto, cajas[i], false,
					i == 0, 0, semilla + i, 0.0, 1.0), "t0": 0.0})
		"fintas":
			var g: int = 2 + int(floor(0.7 * float(maxi(cajas.size(), 1) - 1)))
			for i in g:
				if cajas.is_empty():
					break
				piezas.append({"n": EstoqueAire.golpe(_va, EstoqueAire.Modo.FINTA if i == 0 else EstoqueAire.Modo.PUNZADA,
					yo + alto, cajas[i % cajas.size()],
					false, i == 1, i, semilla + i, 0.0, 1.0), "t0": 0.075 * float(i)})
		"punzada_al_nervio":
			if not cajas.is_empty():
				piezas.append({"n": EstoqueAire.golpe(_va, EstoqueAire.Modo.NERVIO, yo + alto, cajas[0], false, false, 0,
					semilla, 0.0, 1.0), "t0": 0.0})
		"paso_ligero":
			# Nadie a tiro al empezar (el anillo esta lejos): das el paso y le pegas al que quede a tiro.
			var dest: Vector2 = f.centro
			for p in _va._enemigos:
				if dest.distance_to(p) < 22.0:
					dest = p + (dest - p).normalized() * 22.0
			camino = [yo, dest, 0.16]
			piezas.append({"n": EstoqueAire.rastro(_va, yo, dest, 0.16, semilla), "t0": 0.0})
			var mejor: Rect2 = Rect2()
			var d_mejor: float = INF
			for p in _va._enemigos:
				var r2 := Rect2(p - Vector2(7, 26), Vector2(14, 26))
				var cerca := Vector2(clampf(dest.x, r2.position.x, r2.end.x), clampf(dest.y, r2.position.y, r2.end.y))
				var hueco: float = dest.distance_to(cerca) - Mod.PISA
				if hueco <= Mod.ALCANCE["estoque"] and hueco < d_mejor:
					d_mejor = hueco
					mejor = r2
			if mejor.has_area():
				piezas.append({"n": EstoqueAire.golpe(_va, EstoqueAire.Modo.PUNZADA, dest + alto, mejor, false, false, 0,
					semilla, 0.0, 1.0), "t0": 0.2})
		"avance_cubierto":
			# (26/11) Como la Embestida: corres con el rastro hasta pegarte al primero (o al final); al llegar el RODELAZO
			# (el escudazo, con la chapa) y, un golpe despues, la ESTOCADA que atraviesa.
			var fin_a: Vector2 = f.origen + f.dir * f.largo
			var prim_a: Rect2 = cajas[0] if not cajas.is_empty() else Rect2()
			if prim_a.has_area():
				fin_a = Vector2(prim_a.get_center().x, prim_a.end.y) - f.dir * 22.0
			var dur_a: float = 0.16
			camino = [yo, fin_a, dur_a]
			piezas.append({"n": EstoqueAire.rastro(_va, yo, fin_a, dur_a, semilla), "t0": 0.0})
			if prim_a.has_area():
				piezas.append({"n": EscudoAire.golpe(_va, EscudoAire.Modo.ESCUDAZO, fin_a + alto, prim_a, false, false, 0,
					semilla, 0.0, 1.0, true), "t0": dur_a})
				piezas.append({"n": EstoqueAire.golpe(_va, EstoqueAire.Modo.PENETRANTE, fin_a + alto, prim_a, false, true, 1,
					semilla + 1, 0.0, 1.0), "t0": dur_a + EspadaAire.T_ENTRE})
		"danza_de_acero":
			# Cruzas la linea entera (sin acabar encima de nadie) y cada estocada cae al pasar a su lado.
			var fin: Vector2 = f.origen + f.dir * f.largo
			for p in _va._enemigos:
				if fin.distance_to(p) < 22.0:
					fin = p - f.dir * 22.0
			var dur: float = yo.distance_to(fin) / EstoqueAire.V_DANZA
			camino = [yo, fin, dur]
			piezas.append({"n": EstoqueAire.rastro(_va, yo, fin, dur, semilla), "t0": 0.0})
			var g2: int = 3 + int(floor(0.7 * float(maxi(cajas.size(), 1) - 1)))
			for i in g2:
				if cajas.is_empty():
					break
				var r3: Rect2 = cajas[mini(i * cajas.size() / g2, cajas.size() - 1)]
				var cerca3 := Vector2(clampf(yo.x, r3.position.x, r3.end.x), clampf(yo.y, r3.position.y, r3.end.y))
				var t0: float = yo.distance_to(cerca3) / EstoqueAire.V_DANZA + 0.05 * float(i % 2)
				var ahi: Vector2 = yo.lerp(fin, clampf(t0 / maxf(dur, 0.01), 0.0, 1.0))
				piezas.append({"n": EstoqueAire.golpe(_va, EstoqueAire.Modo.DANZA, ahi + alto - f.dir * 12.0, r3, false,
					i == 0, i, semilla + i, 0.0, 1.0), "t0": t0})
	_va.filos_va._filo_piezas(piezas, f, ab, semilla, yo)
	for pz in piezas:
		if pz["n"] != null:
			(pz["n"] as Node).set_process(false)
	for col in tiempos.size():
		var t: float = float(tiempos[col])
		for pz in piezas:
			var n: Node2D = pz["n"]
			if n == null:
				continue
			n.set("_t", t - float(pz["t0"]))
			n.queue_redraw()
			var su = n.get("_suelo")
			if su is Node2D:
				(su as Node2D).queue_redraw()
		if not camino.is_empty():
			var u: float = clampf(t / float(camino[2]), 0.0, 1.0)
			_va._yo_fig.position = (camino[0] as Vector2).lerp(camino[1], u) - Vector2(7, 26)
		# La esquiva mueve la figura (en el juego lo hace su _process, aqui parado).
		if esquiva != null:
			_va._yo_fig.position = esquiva._base_muneco + esquiva._a * esquiva._lado * esquiva._cuanto_fuera(t - 0.6)
		await _va.magia_va._viñeta(hoja, col + 1, fila, "%s · %s · %.2f s" % [ab.nombre, dir_n, t])
	for pz in piezas:
		if pz["n"] != null:
			(pz["n"] as Node).queue_free()
	_va._yo_fig.position = yo - Vector2(7, 26)
	await _va.get_tree().process_frame


# LA ESPADA CORTA: cada golpe sobre las figuras que pilla su huella; Cambio de ritmo MUEVE la figura azul
# (avance, al compas de la Danza) y cada tajo cae al pasar.
func _efecto_espada(ab: AbilityData, nom: String, f, fila: int, hoja: Image, tiempos: Array, dir_n: String,
		yo: Vector2) -> void:
	BarridoAire.ritmo = 1.0
	var semilla: int = 500 + fila * 13
	var alto := Vector2(0.0, -EspadaAire.ALTO_TORSO)
	var cajas: Array = []
	for p in _va._enemigos:
		var r := Rect2(p - Vector2(7, 26), Vector2(14, 26))
		if f.toca(r):
			cajas.append(r)
	cajas.sort_custom(func(a, b): return a.get_center().distance_squared_to(yo) < b.get_center().distance_squared_to(yo))
	var piezas: Array = []   # {n, t0}
	var camino: Array = []
	var hacia_fila: Vector2 = f.dir
	match nom:
		"basico":
			# El basico no tiene huella: le pega al que tengas mas a mano hacia donde miras.
			var mejor: Rect2 = Rect2()
			var d_mejor: float = INF
			for p in _va._enemigos:
				var dd: float = absf(angle_difference((p - yo).angle(), hacia_fila.angle())) * 60.0 + (p - yo).length()
				if dd < d_mejor:
					d_mejor = dd
					mejor = Rect2(p - Vector2(7, 26), Vector2(14, 26))
			if mejor.has_area():
				piezas.append({"n": EspadaAire.golpe(_va, EspadaAire.Modo.TAJO, yo + alto, mejor, false, false, 0,
					semilla, 0.0, 1.0), "t0": 0.0})
		"tajo_quebrantador", "corte_de_tendones", "doble_tajo":
			# El barrido (por el camino del suelo, como el juego) y, en cada cuerpo, lo suyo a su instante.
			var s_b: Node2D = SueloRoto.lanzar(_va, f, ab.suelo_roto, semilla)
			# El Doble tajo acaba su primer barrido EN el golpe: arranca T_BARRE antes.
			piezas.append({"n": s_b, "t0": -EspadaAire.T_BARRE if nom == "doble_tajo" else 0.0})
			var m: int = EspadaAire.Modo.QUEBRANTADOR if nom == "tajo_quebrantador" \
				else (EspadaAire.Modo.TENDONES if nom == "corte_de_tendones" else EspadaAire.Modo.DOBLE)
			var golpes_b: int = 2 if nom == "doble_tajo" else 1
			for i in cajas.size():
				var pies_i: Vector2 = Vector2((cajas[i] as Rect2).get_center().x, (cajas[i] as Rect2).end.y)
				var llega: float = SueloRoto.retraso(f, pies_i, ab.suelo_roto)
				for g in golpes_b:
					var t_g: float = llega + EspadaAire.T_ENTRE * float(g)
					piezas.append({"n": EspadaAire.golpe(_va, m, yo + alto, cajas[i], false, i == 0, g,
						semilla + i * 7 + g, 0.0, 1.0), "t0": t_g})
					SangreMapa.salpicar(_va, (cajas[i] as Rect2).get_center(), pies_i,
						(pies_i - yo).normalized().rotated(PI * 0.5) * 0.85 + (pies_i - yo).normalized() * 0.45,
						0.6, 77 + i + g)
					var n_s: Node2D = _va.get_child(_va.get_child_count() - 1)
					piezas.append({"n": n_s, "t0": t_g, "sangre": true})
		"tajo_pesado", "tajo_desarmante", "guardia_rota":
			# El barrido o la raja (camino del suelo) y, en cada cuerpo, su corte cuando le llega. El Tajo pesado cae
			# T_CAE antes del golpe. La Guardia rota ademas mete el ESCUDAZO por su linea, un golpe despues.
			var s_l: Node2D = SueloRoto.lanzar(_va, f, ab.suelo_roto, semilla)
			piezas.append({"n": s_l, "t0": -EspadaAire.T_CAE if nom == "tajo_pesado" else 0.0})
			var m_l: int = EspadaAire.Modo.PESADO_C if nom == "tajo_pesado" \
				else (EspadaAire.Modo.DESARME if nom == "tajo_desarmante" else EspadaAire.Modo.QUEBRANTADOR)
			for i in cajas.size():
				var pies_l: Vector2 = Vector2((cajas[i] as Rect2).get_center().x, (cajas[i] as Rect2).end.y)
				var llega_l: float = SueloRoto.retraso(f, pies_l, ab.suelo_roto)
				piezas.append({"n": EspadaAire.golpe(_va, m_l, yo + alto, cajas[i], false, i == 0, 0,
					semilla + i * 7, 0.0, 1.0), "t0": llega_l})
				SangreMapa.salpicar(_va, (cajas[i] as Rect2).get_center(), pies_l,
					(pies_l - yo).normalized() if nom == "tajo_pesado"
					else (pies_l - yo).normalized().rotated(PI * 0.5) * 0.85 + (pies_l - yo).normalized() * 0.45,
					0.6, 77 + i)
				piezas.append({"n": _va.get_child(_va.get_child_count() - 1), "t0": llega_l, "sangre": true})
			if nom == "guardia_rota":
				var linea_e = CombatFormas.linea(yo, f.dir, ab.forma_escudo_largo, ShieldData.ANCHO_ESCUDAZO[1])
				for p in _va._enemigos:
					var r_e := Rect2(p - Vector2(7, 26), Vector2(14, 26))
					if linea_e.toca(r_e):
						var t_e: float = SueloRoto.retraso(f, Vector2(r_e.get_center().x, r_e.end.y), ab.suelo_roto) \
							+ EspadaAire.T_ENTRE
						piezas.append({"n": EscudoAire.golpe(_va, EscudoAire.Modo.ESCUDAZO, yo + alto, r_e, false, false, 1,
							semilla + 99, 0.0, 1.0, true), "t0": t_e})
		"estocada_marcial":
			for i in cajas.size():
				piezas.append({"n": EstoqueAire.golpe(_va, EstoqueAire.Modo.PENETRANTE, yo + alto, cajas[i], false,
					i == 0, 0, semilla + i, 0.0, 1.0), "t0": 0.0})
		"golpe_escudo_pequeno", "golpe_escudo_normal", "golpe_escudo_grande":
			# UN escudazo: la onda (con la chapa delante de ti) y el impacto en cada uno cuando le llega.
			piezas.append({"n": SueloRoto.lanzar(_va, f, ab.suelo_roto, semilla), "t0": 0.0})
			for i in cajas.size():
				var llega_z: float = SueloRoto.retraso_caja(f, cajas[i], ab.suelo_roto)
				piezas.append({"n": EscudoAire.golpe(_va, EscudoAire.Modo.ESCUDAZO, yo + alto, cajas[i], false,
					i == 0, 0, semilla + i, 0.0, 1.0), "t0": llega_z})
		"embestida":
			# La carga: corres por la linea hasta pegarte al primero (o al final) con el rastro, y el choque al llegar.
			var fin_c: Vector2 = f.origen + f.dir * f.largo
			var primero: Rect2 = cajas[0] if not cajas.is_empty() else Rect2()
			if primero.has_area():
				fin_c = Vector2(primero.get_center().x, primero.end.y) - f.dir * 22.0   # CombatTactico.SEPARACION
			var dur_c: float = 0.16
			camino = [yo, fin_c, dur_c]
			piezas.append({"n": EstoqueAire.rastro(_va, yo, fin_c, dur_c, semilla), "t0": 0.0})
			if primero.has_area():
				piezas.append({"n": EscudoAire.golpe(_va, EscudoAire.Modo.EMBESTIDA, fin_c + alto, primero, false,
					false, 0, semilla, 0.0, 1.0), "t0": dur_c})
		"voto_de_guardia", "voz_de_mando", "provocacion", "cobertura":
			piezas.append({"n": SueloRoto.lanzar(_va, f, ab.suelo_roto, semilla), "t0": 0.0})
			var m_ap: int = ApoyoAire.Modo.PRESTEZA if nom == "voz_de_mando" \
				else (ApoyoAire.Modo.AMPARO_C if nom == "cobertura" else -1)
			if m_ap >= 0:
				for i in cajas.size():
					piezas.append({"n": ApoyoAire.cuerpo(_va, m_ap, yo + alto, cajas[i], semilla + i, 0.0, 1.0), "t0": 0.03})
		"escolta", "muro_guardian":
			# A uno de los tuyos: el mas cercano a esa direccion.
			var mejor_a: Rect2 = Rect2()
			var d_a: float = INF
			for p in _va._enemigos:
				var dd: float = absf(angle_difference((p - yo).angle(), hacia_fila.angle())) * 60.0 + (p - yo).length()
				if dd < d_a:
					d_a = dd
					mejor_a = Rect2(p - Vector2(7, 26), Vector2(14, 26))
			if mejor_a.has_area():
				var m_u: int = ApoyoAire.Modo.ESCOLTA if nom == "escolta" else ApoyoAire.Modo.MURO
				# El Muro: "su enemigo" hacia fuera del corro.
				var fuera: Vector2 = (mejor_a.get_center() - yo) if nom == "muro_guardian" else Vector2.ZERO
				piezas.append({"n": ApoyoAire.cuerpo(_va, m_u, yo + alto, mejor_a, semilla, 0.0, 1.0, fuera), "t0": 0.0})
				# El Muro MUEVE tu figura: te deslizas junto a el (con el rastro), del lado de "su enemigo".
				if nom == "muro_guardian":
					var pies_a := Vector2(mejor_a.get_center().x, mejor_a.end.y)
					var sitio_m: Vector2 = pies_a + fuera.normalized() * ApoyoAire.MURO_SITIO
					camino = [yo, sitio_m, ApoyoAire.T_MURO_LLEGA]
					piezas.append({"n": EstoqueAire.rastro(_va, yo, sitio_m, ApoyoAire.T_MURO_LLEGA, semilla), "t0": 0.0})
		"guardia_de_carne", "postura_rodela":
			var yo_caja := Rect2(yo - Vector2(7, 26), Vector2(14, 26))
			var m_s: int = ApoyoAire.Modo.CARNE if nom == "guardia_de_carne" else ApoyoAire.Modo.RODELA
			piezas.append({"n": ApoyoAire.cuerpo(_va, m_s, yo + alto, yo_caja, semilla, 0.0, 1.0, hacia_fila), "t0": 0.0})
		"senalar_el_hueco":
			if not cajas.is_empty():
				for g in 2:
					piezas.append({"n": EspadaAire.golpe(_va, EspadaAire.Modo.SENALAR, yo + alto, cajas[0], false, false, g,
						semilla + g, 0.0, 1.0), "t0": 0.09 * float(g)})
		"cambio_de_ritmo":
			var fin: Vector2 = f.origen + f.dir * f.largo
			for p in _va._enemigos:
				if fin.distance_to(p) < 22.0:
					fin = p - f.dir * 22.0
			var dur: float = yo.distance_to(fin) / EstoqueAire.V_DANZA
			camino = [yo, fin, dur]
			piezas.append({"n": EstoqueAire.rastro(_va, yo, fin, dur, semilla), "t0": 0.0})
			for i in cajas.size():
				var r3: Rect2 = cajas[i]
				var cerca3 := Vector2(clampf(yo.x, r3.position.x, r3.end.x), clampf(yo.y, r3.position.y, r3.end.y))
				var t0: float = yo.distance_to(cerca3) / EstoqueAire.V_DANZA
				var ahi: Vector2 = yo.lerp(fin, clampf(t0 / maxf(dur, 0.01), 0.0, 1.0))
				piezas.append({"n": EspadaAire.golpe(_va, EspadaAire.Modo.RITMO, ahi + alto - f.dir * 12.0, r3, false,
					i == 0, i, semilla + i, 0.0, 1.0), "t0": t0})
	_va.filos_va._filo_piezas(piezas, f, ab, semilla, yo)
	for pz in piezas:
		if pz["n"] != null:
			(pz["n"] as Node).set_process(false)
	for fg in _va._figs:
		if fg is ColorRect:   # (07/12: ahora son slimes de verdad; los de apoyo ya no se tiñen)
			(fg as ColorRect).color = VERDE if nom in APOYO_ALIADOS else Mod.ROJO
	for col in tiempos.size():
		var t: float = float(tiempos[col])
		# La Guardia de carne: tu, mas grande y rojizo (en el juego, el muñeco mientras dure).
		if nom == "guardia_de_carne":
			_va._yo_fig.modulate = Color.WHITE.lerp(Color(0.9, 0.45, 0.5), 0.6) if t > 0.0 else Color.WHITE
			_va._yo_fig.scale = Vector2.ONE * (1.12 if t > 0.0 else 1.0)
		for pz in piezas:
			var n: Node2D = pz["n"]
			if n == null:
				continue
			if bool(pz.get("sangre", false)):
				var quiere: float = t - float(pz["t0"])
				var hecho: float = float(pz.get("hecho", 0.0))
				while hecho + 0.01 <= quiere:
					n.call("_process", 0.01)
					hecho += 0.01
				pz["hecho"] = hecho
				n.visible = quiere >= 0.0
				continue
			n.set("_t", t - float(pz["t0"]))
			n.queue_redraw()
			for hijo in ["_suelo", "_atras", "_delante"]:
				var su = n.get(hijo)
				if su is Node2D:
					(su as Node2D).queue_redraw()
		if not camino.is_empty():
			var u: float = clampf(t / float(camino[2]), 0.0, 1.0)
			_va._yo_fig.position = (camino[0] as Vector2).lerp(camino[1], u) - Vector2(7, 26)
		await _va.magia_va._viñeta(hoja, col + 1, fila, "%s · %s · %.2f s" % [ab.nombre, dir_n, t])
	for pz in piezas:
		if pz["n"] != null:
			(pz["n"] as Node).queue_free()
	_va._yo_fig.position = yo - Vector2(7, 26)
	_va._yo_fig.modulate = Color.WHITE
	_va._yo_fig.scale = Vector2.ONE
	for fg in _va._figs:
		if fg is ColorRect:   # (07/12: ahora son slimes de verdad; los de apoyo ya no se tiñen)
			(fg as ColorRect).color = Mod.ROJO
	await _va.get_tree().process_frame


# LA MAZA: el suelo (por SueloRoto, con su variante de dos mazas) y lo de cada cuerpo cuando le llega. El Muro de
# aliados MUEVE las figuras verdes: su paso hacia ti.
func _efecto_maza(ab: AbilityData, nom: String, dual: bool, f, fila: int, hoja: Image, tiempos: Array, dir_n: String,
		yo: Vector2) -> void:
	BarridoAire.ritmo = 1.0
	var semilla: int = 300 + fila * 13
	var alto := Vector2(0.0, -MazaAire.ALTO_TORSO)
	var cajas: Array = []     # [Rect2, indice de su figura]
	for i in _va._enemigos.size():
		var r := Rect2((_va._enemigos[i] as Vector2) - Vector2(7, 26), Vector2(14, 26))
		if f.toca(r):
			cajas.append([r, i])
	cajas.sort_custom(func(a, b): return (a[0] as Rect2).get_center().distance_squared_to(yo) \
		< (b[0] as Rect2).get_center().distance_squared_to(yo))
	var piezas: Array = []    # {n, t0}
	var pasos: Array = []     # {fig, de, a}: las figuras que se arriman (Muro)
	var tipo: int = SueloRoto.con_manos(ab.suelo_roto, 2 if dual else 1)
	match nom:
		"basico":
			var mejor: Rect2 = Rect2()
			var d_mejor: float = INF
			for p in _va._enemigos:
				var dd: float = absf(angle_difference((p - yo).angle(), f.dir.angle())) * 60.0 + (p - yo).length()
				if dd < d_mejor:
					d_mejor = dd
					mejor = Rect2(p - Vector2(7, 26), Vector2(14, 26))
			piezas.append({"n": MazaAire.golpe(_va, MazaAire.Modo.PORRAZO, yo + alto, mejor, false, false, 0,
				semilla, 0.0, 1.0), "t0": 0.0})
		"golpe_demoledor", "aplastamiento":
			# UN solo mazazo al suelo: nada en cada cuerpo (como el Golpe sismico).
			piezas.append({"n": SueloRoto.lanzar(_va, f, tipo, semilla, ab.forma_nucleo), "t0": 0.0})
			if nom == "aplastamiento":
				var linea_e = CombatFormas.linea(yo, f.dir, ab.forma_escudo_largo, ShieldData.ANCHO_ESCUDAZO[1])
				for p in _va._enemigos:
					var r_e := Rect2(p - Vector2(7, 26), Vector2(14, 26))
					if linea_e.toca(r_e):
						piezas.append({"n": EscudoAire.golpe(_va, EscudoAire.Modo.ESCUDAZO, yo + alto, r_e, false, false, 1,
							semilla + 99, 0.0, 1.0, true), "t0": SueloRoto.retraso(f, _va.magia_va._pies_caja(r_e), tipo) + BarridoAire.T_ENTRE})
		"rompepiernas":
			# Con dos mazas la ida ACABA en el primer golpe (como el Doble tajo): arranca T_BARRE antes.
			piezas.append({"n": SueloRoto.lanzar(_va, f, tipo, semilla), "t0": -MazaAire.T_BARRE if dual else 0.0})
			for i in cajas.size():
				var r1: Rect2 = cajas[i][0]
				for g in (2 if dual else 1):
					var t_g: float = (0.0 if dual else SueloRoto.retraso(f, _va.magia_va._pies_caja(r1), tipo)) + MazaAire.T_ENTRE * float(g)
					piezas.append({"n": MazaAire.golpe(_va, MazaAire.Modo.ROMPE_C, yo + alto, r1, false, i == 0, g,
						semilla + i * 7 + g, 0.0, 1.0), "t0": t_g})
		"culatazo":
			if not cajas.is_empty():
				for g in (2 if dual else 1):
					piezas.append({"n": MazaAire.golpe(_va, MazaAire.Modo.CULATAZO, yo + alto, cajas[0][0], false, g == 1, g,
						semilla + g, 0.0, 1.0), "t0": 0.1 * float(g)})
		"grito_de_aliento", "muro_de_aliados":
			piezas.append({"n": SueloRoto.lanzar(_va, f, tipo, semilla), "t0": 0.0})
			var m_a: int = MazaAire.Modo.ALIENTO_C if nom == "grito_de_aliento" else MazaAire.Modo.MURO_C
			for i in cajas.size():
				var r2: Rect2 = cajas[i][0]
				piezas.append({"n": MazaAire.golpe(_va, m_a, yo + alto, r2, false, false, 0, semilla + i, 0.0, 1.0),
					"t0": 0.03})
				if nom == "muro_de_aliados":
					var de: Vector2 = _va._enemigos[int(cajas[i][1])]
					var largo: float = minf(ab.junta_aliados, de.distance_to(yo) - 24.0)
					if largo > 2.0:
						pasos.append({"fig": _va._figs[int(cajas[i][1])], "de": de, "a": de + (yo - de).normalized() * largo})
	_va.filos_va._filo_piezas(piezas, f, ab, semilla, yo)
	for pz in piezas:
		if pz["n"] != null:
			(pz["n"] as Node).set_process(false)
	for fg in _va._figs:
		if fg is ColorRect:   # (07/12: ahora son slimes de verdad; los de apoyo ya no se tiñen)
			(fg as ColorRect).color = VERDE if nom in APOYO_ALIADOS else Mod.ROJO
	for col in tiempos.size():
		var t: float = float(tiempos[col])
		for pz in piezas:
			var n: Node2D = pz["n"]
			if n == null:
				continue
			n.set("_t", t - float(pz["t0"]))
			n.queue_redraw()
			for hijo in ["_suelo", "_atras", "_delante"]:
				var su = n.get(hijo)
				if su is Node2D:
					(su as Node2D).queue_redraw()
		for ps in pasos:
			var u: float = clampf(t / 0.16, 0.0, 1.0)
			(ps["fig"] as Node2D).position = (ps["de"] as Vector2).lerp(ps["a"], u) - Vector2(0, 8)
		await _va.magia_va._viñeta(hoja, col + 1, fila, "%s%s · %s · %.2f s" % [ab.nombre, " (dos mazas)" if dual else "", dir_n, t])
	for pz in piezas:
		if pz["n"] != null:
			(pz["n"] as Node).queue_free()
	for ps in pasos:
		(ps["fig"] as Node2D).position = (ps["de"] as Vector2) - Vector2(0, 8)
	for fg in _va._figs:
		if fg is ColorRect:   # (07/12: ahora son slimes de verdad; los de apoyo ya no se tiñen)
			(fg as ColorRect).color = Mod.ROJO
	await _va.get_tree().process_frame


# EL BASTON Y LA VARITA: el suelo (por SueloRoto) y lo de cada cuerpo cuando le llega. El Bastonazo EMPUJA las
# figuras que pilla (su tiron en negativo); lo que te echas encima (Velo, Foco) va sobre tu figura; las de un aliado,
# al mas cercano a esa direccion.
func _efecto_baston(ab: AbilityData, nom: String, f, fila: int, hoja: Image, tiempos: Array, dir_n: String,
		yo: Vector2, hacia_fila: Vector2) -> void:
	BarridoAire.ritmo = 1.0
	var semilla: int = 500 + fila * 13
	var alto := Vector2(0.0, -BastonAire.ALTO_TORSO)
	var cajas: Array = []     # [Rect2, indice de su figura]
	if int(ab.forma) >= 0:
		for i in _va._enemigos.size():
			var r := Rect2((_va._enemigos[i] as Vector2) - Vector2(7, 26), Vector2(14, 26))
			if f.toca(r):
				cajas.append([r, i])
	cajas.sort_custom(func(a, b): return (a[0] as Rect2).get_center().distance_squared_to(f.centro_util()) 		< (b[0] as Rect2).get_center().distance_squared_to(f.centro_util()))
	var yo_caja := Rect2(yo - Vector2(7, 26), Vector2(14, 26))
	var piezas: Array = []    # {n, t0}
	var pasos: Array = []     # {fig, de, a, t0}: las figuras que se apartan (Bastonazo)
	match nom:
		"basico":
			var mejor: Rect2 = Rect2()
			var d_mejor: float = INF
			for p in _va._enemigos:
				var dd: float = absf(angle_difference((p - yo).angle(), f.dir.angle())) * 60.0 + (p - yo).length()
				if dd < d_mejor:
					d_mejor = dd
					mejor = Rect2(p - Vector2(7, 26), Vector2(14, 26))
			piezas.append({"n": BastonAire.golpe(_va, BastonAire.Modo.GOLPE, yo + alto, mejor, false, false, 0,
				semilla, 0.0, 1.0), "t0": 0.0})
		"bastonazo":
			piezas.append({"n": SueloRoto.lanzar(_va, f, ab.suelo_roto, semilla), "t0": 0.0})
			for i in cajas.size():
				var r1: Rect2 = cajas[i][0]
				var t1: float = SueloRoto.retraso(f, _va.magia_va._pies_caja(r1), ab.suelo_roto)
				piezas.append({"n": BastonAire.golpe(_va, BastonAire.Modo.BASTONAZO_C, yo + alto, r1, false, i == 0, 0,
					semilla + i, 0.0, 1.0), "t0": t1})
				var de: Vector2 = _va._enemigos[int(cajas[i][1])]
				pasos.append({"fig": _va._figs[int(cajas[i][1])], "de": de, "a": de + (de - yo).normalized() * -ab.tiron, "t0": t1})
		"sello_arcano":
			# Se cierra en el suelo y alcanza a todos a la vez: nada en cada cuerpo.
			piezas.append({"n": SueloRoto.lanzar(_va, f, ab.suelo_roto, semilla), "t0": 0.0})
		"viento_limpio":
			piezas.append({"n": SueloRoto.lanzar(_va, f, ab.suelo_roto, semilla), "t0": 0.0})
			for i in cajas.size():
				var r2: Rect2 = cajas[i][0]
				piezas.append({"n": BastonAire.golpe(_va, BastonAire.Modo.VIENTO_C, yo + alto, r2, false, false, 0,
					semilla + i, 0.0, 1.0), "t0": SueloRoto.retraso(f, _va.magia_va._pies_caja(r2), ab.suelo_roto)})
		"velo_umbrio", "canalizar", "canalizar_varita":
			var m_s: int = BastonAire.Modo.VELO if nom == "velo_umbrio" else BastonAire.Modo.FOCO
			piezas.append({"n": BastonAire.golpe(_va, m_s, yo + alto, yo_caja, false, false, 0, semilla, 0.0, 1.0,
				Vector2.ZERO, 0.7 if nom == "canalizar_varita" else 1.0), "t0": 0.0})
		"purificar", "chispa_vinculada", "egida_menor":
			if not cajas.is_empty():
				var m_v: int = {"purificar": BastonAire.Modo.PURIFICAR, "chispa_vinculada": BastonAire.Modo.CHISPA,
					"egida_menor": BastonAire.Modo.EGIDA}[nom]
				# La Egida, hacia fuera del corro (su "enemigo mas cercano").
				var r3: Rect2 = cajas[0][0]
				var mano: Vector2 = yo + alto + (hacia_fila as Vector2).normalized().orthogonal() * 5.0
				piezas.append({"n": BastonAire.golpe(_va, m_v, mano, r3, false, false, 0, semilla, 0.0, 1.0,
					r3.get_center() - yo), "t0": 0.0})
	_va.filos_va._filo_piezas(piezas, f, ab, semilla, yo)
	for pz in piezas:
		if pz["n"] != null:
			(pz["n"] as Node).set_process(false)
	for fg in _va._figs:
		if fg is ColorRect:   # (07/12: ahora son slimes de verdad; los de apoyo ya no se tiñen)
			(fg as ColorRect).color = VERDE if nom in APOYO_ALIADOS else Mod.ROJO
	for col in tiempos.size():
		var t: float = float(tiempos[col])
		# El Velo: tu figura medio transparente en cuanto la sombra te ha tapado (el Sigilo, en el juego).
		if nom == "velo_umbrio":
			_va._yo_fig.modulate = Color(1.0, 1.0, 1.0, 0.45 if t > BastonAire.T_CAE_VELO else 1.0)
		for pz in piezas:
			var n: Node2D = pz["n"]
			if n == null:
				continue
			n.set("_t", t - float(pz["t0"]))
			n.queue_redraw()
			for hijo in ["_suelo", "_atras", "_delante"]:
				var su = n.get(hijo)
				if su is Node2D:
					(su as Node2D).queue_redraw()
		for ps in pasos:
			var u: float = clampf((t - float(ps["t0"])) / 0.12, 0.0, 1.0)
			(ps["fig"] as Node2D).position = (ps["de"] as Vector2).lerp(ps["a"], u) - Vector2(0, 8)
		await _va.magia_va._viñeta(hoja, col + 1, fila, "%s · %s · %.2f s" % [ab.nombre, dir_n, t])
	for pz in piezas:
		if pz["n"] != null:
			(pz["n"] as Node).queue_free()
	for ps in pasos:
		(ps["fig"] as Node2D).position = (ps["de"] as Vector2) - Vector2(0, 8)
	for fg in _va._figs:
		if fg is ColorRect:   # (07/12: ahora son slimes de verdad; los de apoyo ya no se tiñen)
			(fg as ColorRect).color = Mod.ROJO
	_va._yo_fig.modulate = Color.WHITE
	await _va.get_tree().process_frame
