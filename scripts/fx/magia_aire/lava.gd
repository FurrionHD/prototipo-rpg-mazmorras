# ============================================================
# LA LAVA y sus franjas
# (tema de magia_aire.gd; llega a la capa por _ma)
# ============================================================
extends RefCounted

const Mod = preload("res://scripts/fx/magia_aire.gd")

var _ma   # la capa que pinta (un Node: no cuenta referencias, no hay circulo)


func _init(capa) -> void:
	_ma = capa


const FUEGO_BLANCO := Color(1.0, 0.97, 0.78)
const FUEGO_AMARILLO := Color(1.0, 0.82, 0.3)
const FUEGO_NARANJA := Color(1.0, 0.5, 0.1)
const FUEGO_ROJO := Color(0.85, 0.16, 0.04)
const LAVA_CLARA := Color(1.0, 0.85, 0.35)
const COSTRA := Color(0.16, 0.06, 0.04)


# ------------------------------------------------------------
#  LA LAVA: el suelo se raja y arde
# ------------------------------------------------------------
func _en_franja(u: float, v: float) -> Vector2:
	return _ma._o + _ma._dir * _ma._largo * u + _ma._lat * _ma._ancho * v


# Lo enfriado (0 al rojo .. 1 costra negra) y lo que queda (1 .. 0 deshecho) del trozo a la fraccion 'u' del largo.
func _enfria_en(u: float) -> float:
	return clampf((_ma._t - u * Mod.T_LAVA - Mod.T_VIVE_LAVA) / Mod.T_ENFRIA_LAVA, 0.0, 1.0)


func _queda_en(u: float) -> float:
	return 1.0 - clampf((_ma._t - u * Mod.T_LAVA - Mod.T_VIVE_LAVA - Mod.T_ENFRIA_LAVA) / Mod.T_DESHACE_LAVA, 0.0, 1.0)


func _lava(capa: Node2D) -> void:
	if _ma._t < 0.0:
		return
	var frente: float = clampf(_ma._t / Mod.T_LAVA, 0.0, 1.0)
	var enfria: float = _enfria_en(0.5)   # el de en medio, para lo que no va por trozos
	var vida: float = _queda_en(1.0)
	if capa == _ma._suelo:
		# LA SUPERFICIE: una malla a lo largo y a lo ancho de la franja, hasta donde ha llegado; cada vertice con su
		# color de lava (el ruido se mueve despacio: se ve fluir) y los bordes irregulares y difuminados.
		var cols: int = 12
		var filas: int = int(clampf(_ma._largo / 9.0, 10.0, 22.0))
		var pv := PackedVector2Array()
		var pc := PackedColorArray()
		var pi := PackedInt32Array()
		var paso_t: float = floor(_ma._t * 6.0)
		for j in cols + 1:
			var v: float = lerpf(-0.5, 0.5, float(j) / float(cols))
			for f in filas + 1:
				var u: float = float(f) / float(filas)
				var dentro: float = clampf((frente - u) * 5.0, 0.0, 1.0)
				var orilla: float = 0.42 + 0.06 * sin(u * 23.0 + float(j)) + 0.04 * Mod._ruido(float(f), 11.0)
				var lado: float = 1.0 - smoothstep(orilla - 0.08, orilla, absf(v))
				var n: float = 0.5 + 0.5 * sin(u * 13.0 + v * 9.0 + _ma._t * 2.2) * cos(v * 7.0 - u * 5.0 - _ma._t * 1.6)
				var vivo: Color = FUEGO_ROJO.lerp(Mod.LAVA, smoothstep(0.2, 0.6, n)).lerp(LAVA_CLARA, smoothstep(0.7, 0.95, n))
				# El borde del frente, al blanco: la lava recien salida.
				vivo = vivo.lerp(FUEGO_BLANCO, 0.6 * (1.0 - clampf(absf(frente - u) * 12.0, 0.0, 1.0)) * (1.0 - frente * frente))
				var frio: Color = COSTRA.lerp(FUEGO_ROJO, 0.5 * smoothstep(0.8, 1.0, n))   # vetas que aun brillan
				pv.append(_en_franja(u, v))
				var arranca: float = smoothstep(0.0, 0.1, u + 0.02 * sin(v * 17.0))   # a tus pies se funde, sin corte
				pc.append(Color(vivo.lerp(frio, _enfria_en(u)), 0.95 * dentro * lado * _queda_en(u) * arranca))
		for j in cols:
			for f in filas:
				var a0: int = j * (filas + 1) + f
				var b0: int = (j + 1) * (filas + 1) + f
				pi.append_array([a0, a0 + 1, b0, a0 + 1, b0 + 1, b0])
		RenderingServer.canvas_item_add_triangle_array(capa.get_canvas_item(), pi, pv, pc)
		# LAS LOSAS: se abren cuando pasa el frente (suben un poco y se separan); piedra oscura con la cara de arriba
		# algo mas clara y su canto en sombra. Lo que queda entre ellas es la grieta con la lava.
		for pl in _ma._charcos:
			var t_pl: float = _ma._t - float(pl["u"]) * Mod.T_LAVA
			if t_pl < 0.0:
				continue
			var sube: float = clampf(t_pl / 0.14, 0.0, 1.0)
			var enf_l: float = _enfria_en(float(pl["u"]))
			var queda: float = _queda_en(float(pl["u"]))
			if queda <= 0.0:
				continue
			var alto_l: float = 2.2 * sube * (1.0 - 0.4 * enf_l) - 2.5 * (1.0 - queda)   # al deshacerse, se hunde
			var cen: Vector2 = pl["cen"]
			var tono: float = float(pl["tono"])
			var canto := Color(0.06, 0.05, 0.05, queda)
			var cara_c := Color(0.17 + tono, 0.15 + tono, 0.16 + tono, queda)
			var cara_b := Color(0.09 + tono, 0.08 + tono, 0.09 + tono, queda)
			var encoge: float = 0.55 + 0.45 * queda   # y se desmorona hacia su centro
			var pts: Array = pl["pts"]
			var n_l: int = pts.size()
			# El canto (sombra, abajo) y la cara (arriba, un pelo mas alta), cada una en abanico desde su centro.
			for capa_l in 2:
				var off: Vector2 = Vector2(0.0, 1.4) if capa_l == 0 else Mod._alto(alto_l)
				var pv3 := PackedVector2Array([_ma.manto_miasma._en_losa(cen) + off])
				var pc3 := PackedColorArray([canto if capa_l == 0 else cara_c])
				var pi3 := PackedInt32Array()
				for q in pts:
					pv3.append(_ma.manto_miasma._en_losa(cen + ((q as Vector2) - cen) * encoge) + off)
					pc3.append(canto if capa_l == 0 else cara_b)
				for k3 in n_l:
					pi3.append_array([0, 1 + k3, 1 + (k3 + 1) % n_l])
				RenderingServer.canvas_item_add_triangle_array(capa.get_canvas_item(), pi3, pv3, pc3)
			if queda < 1.0:
				BarridoAire.brillo(capa, _ma.manto_miasma._en_losa(cen) + Mod._alto(4.0 * (1.0 - queda)), float(pl["r"]) * (0.8 + 0.6 * (1.0 - queda)),
					Color(SueloRoto.POLVO, 0.45 * sin((1.0 - queda) * PI)))
		# ASCUAS que quedan latiendo sobre la costra.
		for a in _ma._ascuas:
			var u3: float = float(a["u"])
			var enf_a: float = _enfria_en(u3)
			if u3 > frente or enf_a <= 0.0:
				continue
			var late: float = 0.6 + 0.4 * sin(_ma._t * 9.0 + float(a["fase"]))
			var pa: Vector2 = _en_franja(u3, float(a["v"]))
			BarridoAire.brillo(capa, pa, float(a["tam"]) * 2.2, Color(FUEGO_NARANJA, 0.5 * enf_a * _queda_en(u3) * late))
		return
	if capa == _ma._delante:
		# EL FRENTE que avanza: una erupcion de punta a punta de la franja (llamas altas y seguidas) mientras corre.
		if frente < 1.0:
			for j3 in 7:
				var v3: float = lerpf(-0.36, 0.36, float(j3) / 6.0)
				var kf: float = fmod(_ma._t * 3.0 + float(j3) * 0.37, 1.0)
				var cf: Vector2 = _en_franja(frente, v3) + Mod._alto(4.0 + 20.0 * kf)
				_ma.formas_aire._bocanada(capa, cf + Mod._alto(6.0 * kf), 6.0 + 9.0 * sin(kf * PI), kf * 0.6, float(j3) * 9.0 + floor(_ma._t * 3.0))
		# LAS PIEDRAS que salta al abrirse: trozos de costra que vuelan y caen.
		for pz in _ma._chispas:
			var tz: float = _ma._t - float(pz["u"]) * Mod.T_LAVA
			if tz < 0.0 or tz > 0.6:
				continue
			var vz: Vector2 = pz["vel"]
			var pz0: Vector2 = _en_franja(float(pz["u"]), float(pz["v"]))
			var pos: Vector2 = pz0 + _ma._dir * vz.x * tz + Vector2(0.0, vz.y * tz + 160.0 * tz * tz)
			if pos.y > pz0.y + 1.0:
				continue
			if bool(pz["piedra"]):
				capa.draw_circle(pos, float(pz["tam"]), Color(COSTRA, 0.95))
				capa.draw_circle(pos + Vector2(-0.4, -0.4), float(pz["tam"]) * 0.45, Color(FUEGO_ROJO, 0.9))
			else:
				BarridoAire.cometa(capa, pos + Vector2(0.0, 5.0), pos, 1.6, Color(FUEGO_AMARILLO, 1.0 - tz / 0.6))
		# LOS GEISERES: chorros de gotas de lava que saltan de las grietas al pasar el frente y caen.
		for gz in _ma._gotas:
			var tg: float = _ma._t - float(gz["u"]) * Mod.T_LAVA - float(gz["t0"])
			if tg < 0.0 or tg > 0.75:
				continue
			var base_g: Vector2 = _en_franja(float(gz["u"]), float(gz["v"]))
			for k4 in 7:
				var tk: float = tg - float(k4) * 0.035
				if tk < 0.0 or tk > 0.55:
					continue
				var ang_g: float = -PI * 0.5 + (float(k4) - 3.0) * 0.14 + float(gz["giro"])
				var vel_g: float = float(gz["fuerza"]) * (0.85 + 0.05 * float(k4 % 3))
				var pg: Vector2 = base_g + Vector2(cos(ang_g) * vel_g * 0.35, sin(ang_g) * vel_g) * tk + Vector2(0.0, 150.0 * tk * tk)
				if pg.y > base_g.y + 1.0:
					continue
				var tam_g: float = 2.6 - 0.2 * float(k4)
				BarridoAire.brillo(capa, pg, tam_g * 2.0, Color(Mod.LAVA, 0.6 * (1.0 - tk / 0.55)))
				capa.draw_circle(pg, tam_g, Color(LAVA_CLARA.lerp(Mod.LAVA, tk / 0.55), 1.0 - tk / 0.55))
		# EL MURO DE LLAMAS: bocanadas grandes que suben de toda la superficie mientras esta viva.
		for bo in _ma._bocanadas:
			var u4: float = float(bo["u"])
			if _enfria_en(u4) > 0.4:
				continue
			var tf: float = _ma._t - u4 * Mod.T_LAVA - float(bo["t0"])
			if tf < 0.0:
				continue
			var k: float = tf / float(bo["vida"])
			if k >= 1.0:
				continue
			var c: Vector2 = _en_franja(u4, float(bo["v"])) + Mod._alto(3.0 + 26.0 * k)
			_ma.formas_aire._bocanada(capa, c, (3.0 + 5.0 * sin(k * PI)) * float(bo["tam"]), k, float(bo["fase"]))
		return
	if capa == _ma._brillo:
		# EL ESTALLIDO donde nace la grieta (a tus pies, delante), como en su referencia: una estrella de lava.
		if _ma._t < 0.4:
			var ke: float = _ma._t / 0.4
			var pe: Vector2 = _en_franja(0.08, 0.0)
			BarridoAire.brillo(capa, pe, 40.0 * (1.0 - ke), Color(LAVA_CLARA, 0.55 * (1.0 - ke)))
			BarridoAire.destello(capa, pe, 34.0 * (1.0 - ke * 0.6), Color(LAVA_CLARA, 1.0 - ke), 0.3)
			_ma.formas_aire._anillo(capa, pe, 6.0 + 40.0 * (1.0 - pow(1.0 - ke, 2.0)), 4.0, Color(Mod.LAVA, 0.7 * (1.0 - ke)), Mod.K)
		# Cada losa, al abrirse, suelta un resplandor por sus bordes.
		for pl2 in _ma._charcos:
			var t2: float = _ma._t - float(pl2["u"]) * Mod.T_LAVA
			if t2 < 0.0 or t2 > 0.35:
				continue
			BarridoAire.brillo(capa, _ma.manto_miasma._en_losa(pl2["cen"]), float(pl2["r"]) * 1.2, Color(Mod.LAVA, 0.35 * (1.0 - t2 / 0.35)))
		# EL CALOR: un resplandor naranja sobre la franja mientras esta al rojo.
		var n2: int = int(clampf(_ma._largo / 25.0, 4.0, 8.0))
		for j2 in n2:
			var u5: float = (float(j2) + 0.5) / float(n2)
			if u5 > frente:
				continue
			BarridoAire.brillo(capa, _en_franja(u5, 0.0) + Mod._alto(6.0), _ma._ancho * 0.6, Color(Mod.LAVA, 0.3 * (1.0 - _enfria_en(u5)) * _queda_en(u5)))
