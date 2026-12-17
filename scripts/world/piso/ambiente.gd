# ============================================================
# LA AMBIENTACION DEL PISO (08/12, el jefe: "que la mazmorra no este vacia"; "que tengan que ver con lo que vive en el
# piso"; "un hueso en un suelo con musgo tendra musgo, si no sera normal"; "vale asi si, metelo en el juego"; "los
# pilares y otras cosas tienen hitbox?"). Los dibujos aprobados (tools/hornear_ambiente.py, assets/sprites/ambiente/):
#   GRANDES (chocan): estalagmita, cofre podrido, rodal de setas. Su celda se hace ROCA en el generador como las
#     formaciones (actores._sembrar_formaciones): choca, tapa la luz, la IA y el combate tactico la rodean; y con la misma
#     comprobacion: si al ponerla se corta el unico paso, se quita. No se pinta la estalagmita de piedra encima (geometria).
#   SUELTOS (se pisan): piedras, restos (de rata en los pisos 1-6; caparazones de bicho en la cueva), restos de aventurero,
#     arma rota, helecho, cristales en su piedra.
#   DE PARED: raices colgando de la pared de arriba; en la cueva, la telaraña con su capullo en las esquinas.
# Sobre MUSGO sale su version musgosa; el rodal de setas y los cristales no van sobre el musgo ("quedan raro").
# Dos fases: sembrar() antes de construir el piso (las grandes son roca), pintar() al final de los recolectables (ya se
# sabe donde hay musgo y que celdas estan cogidas). Todo sale de la semilla: el invitado y la sala ven lo mismo.
# (tema de dungeon_floor.gd y de piso/estanque_recolectables.gd; sin class_name, por preload)
# ============================================================
extends RefCounted

const _Trozos := preload("res://scripts/world/piso/a_trozos.gd")

const _TMena := preload("res://scripts/world/mena_aspecto.gd")   # (su _borde: el contorno de la roca suave)
const _TBulto := preload("res://scripts/world/piso/ambiente_bulto.gd")
const RUTA := "res://assets/sprites/ambiente/%s/%s.png"
const ARTE := 2.0
const PIES := 3.0   # px de arte del borde de abajo del dibujo a sus pies

const GRANDES := ["estalagmita", "cofre_podrido", "rodal_setas"]
# (08/12, el jefe: "has puesto una aglomeracion loca, eso es infumable: tiene que haber DE VEZ EN CUANDO algo, segun
# pegue en el sitio") Pocas, separadas, y cada una DONDE TIENE SENTIDO:
#   "pared"  = junto a la pared (lo que se cae de ella, lo que se arrincona: piedras, cristales, restos de bicho)
#   "humedo" = sobre musgo o junto al agua (el helecho)
#   el aventurero muerto, como mucho UNO por piso, con su arma rota al lado
const SUELTOS := {
	"roca": [["piedras", "pared"], ["cristales_roca", "pared"], ["restos_rata", "pared"], ["helecho", "humedo"]],
	"cueva": [["piedras", "pared"], ["cristales_roca", "pared"], ["caparazon", "pared"], ["helecho", "humedo"]],
}
const CONTRA_PARED := ["cofre_podrido", "rodal_setas"]   # los grandes que van arrimados a la pared de arriba
const SEPARA := 5                  # celdas entre una cosa de ambientacion y otra (en ajedrez)
const PROB_SUELTO := 0.5           # salas con una cosa suelta
const PROB_AVENTURERO := 0.4       # pisos con el aventurero muerto
const CON_MUSGO := ["piedras", "estalagmita", "restos_rata", "restos_aventurero", "caparazon", "arma_rota", "cofre_podrido"]
const NO_EN_MUSGO := ["rodal_setas", "cristales_roca"]
const CHOCAN := ["cristales_roca"]   # los sueltos que, aun pequeños, son roca: chocan (lo demas se pisa)
const PROB_GRANDE := 0.33          # salas con un objeto grande
const PROB_RAICES := 0.3
const PROB_TELARANA := 0.25

static var _cache: Dictionary = {}


# FASE 1 (justo despues de las formaciones, antes de la geometria): los GRANDES, que son roca en el generador.
static func sembrar(piso) -> void:
	piso.ambiente_celdas.clear()
	var gen: DungeonGenerator = piso.gen
	if gen == null or gen.salas.size() < 3:
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = piso.geometria._semilla_del_piso() + 7707
	var entrada: Rect2i = gen.salas[0]
	var fondo: Rect2i = piso.zonas_piso._sala_mas_lejana(entrada)
	var central: Rect2i = piso.estanque_recolectables._sala_central()
	var referencia: Vector2i = entrada.get_center()
	var antes: int = gen.alcanzables(referencia)
	for sala in gen.salas:
		await _Trozos.pausa()
		if sala == entrada or sala == fondo or sala == central or rng.randf() > PROB_GRANDE:
			continue
		var cual: String = GRANDES[rng.randi_range(0, GRANDES.size() - 1)]
		var c: Vector2i = _sitio_contra_pared(piso, sala, rng) if CONTRA_PARED.has(cual) else _sitio_aislado(piso, sala, rng)
		if c == Vector2i.MAX:
			continue
		gen.poner_roca(c)
		if gen.alcanzables(referencia) != antes - 1:   # tapaba el unico paso: fuera (como las formaciones)
			gen.solido[c.y * gen.ancho + c.x] = 0
			gen.zona_de[c.y * gen.ancho + c.x] = gen.zona_en(sala.get_center())
			(gen.zonas[gen.zona_en(sala.get_center())]["celdas"] as Array).append(c)
			continue
		antes -= 1
		piso.ambiente_celdas[c] = cual
		piso._es_formacion[c] = true   # (asi la roca suave no la pinta y su caja de choque es la de una piedra suelta)


# Una celda en medio de la sala con sus 8 vecinas de suelo, lejos del centro (ahi puede ir el lago) y de otras piedras.
static func _sitio_aislado(piso, sala: Rect2i, rng: RandomNumberGenerator) -> Vector2i:
	var gen: DungeonGenerator = piso.gen
	if sala.size.x < 6 or sala.size.y < 6:
		return Vector2i.MAX
	var centro: Vector2i = sala.get_center()
	for _i in 24:
		var c := Vector2i(rng.randi_range(sala.position.x + 2, sala.end.x - 3), rng.randi_range(sala.position.y + 2, sala.end.y - 3))
		if absi(c.x - centro.x) <= 3 and absi(c.y - centro.y) <= 2:
			continue
		var vale: bool = true
		for dy in range(-2, 3):
			for dx in range(-2, 3):
				var v := c + Vector2i(dx, dy)
				if absi(dx) <= 1 and absi(dy) <= 1 and gen.es_solido(v):
					vale = false
		for v in piso._es_formacion:   # ni pegada a otra piedra ni a otra cosa grande
			if maxi(absi(v.x - c.x), absi(v.y - c.y)) < SEPARA:
				vale = false
		if vale:
			return c
	return Vector2i.MAX


# Una celda de la fila de arriba de la sala, con la pared encima y suelo a los lados y debajo (lo arrimado: el cofre).
static func _sitio_contra_pared(piso, sala: Rect2i, rng: RandomNumberGenerator) -> Vector2i:
	var gen: DungeonGenerator = piso.gen
	for _i in 16:
		var c := Vector2i(rng.randi_range(sala.position.x + 1, sala.end.x - 2), sala.position.y)
		if gen.es_solido(c) or not gen.es_solido(c + Vector2i.UP):
			continue
		if gen.es_solido(c + Vector2i.LEFT) or gen.es_solido(c + Vector2i.RIGHT) or gen.es_solido(c + Vector2i.DOWN):
			continue
		var vale: bool = true
		for v in piso._es_formacion:
			if maxi(absi(v.x - c.x), absi(v.y - c.y)) < SEPARA:
				vale = false
				break
		if vale:
			return c
	return Vector2i.MAX


# FASE 2 (al final de los recolectables): se pinta todo. 'ocupada' = las celdas ya cogidas (recolectables, agua...).
static func pintar(piso) -> void:
	var gen: DungeonGenerator = piso.gen
	if gen == null or gen.salas.is_empty() or piso._geo == null:
		return
	var tramo: String = "cueva" if TerrenoSprites.tramo_de(piso._piso_estilo()) == "cueva" else "roca"
	var musgo: Dictionary = piso.geometria._celdas_musgo
	var ocupada: Dictionary = piso.salon_jefe._ocupada
	var rng := RandomNumberGenerator.new()
	rng.seed = piso.geometria._semilla_del_piso() + 7717
	# los GRANDES
	for c in piso.ambiente_celdas:
		await _Trozos.pausa()
		var cual: String = piso.ambiente_celdas[c]
		if not GRANDES.has(cual):
			continue   # (09/12) los de las ruinas los pinta piso/ruinas_ambiente.gd
		var verde: bool = _en_musgo(musgo, c)
		if verde and NO_EN_MUSGO.has(cual):
			cual = "estalagmita"
		var b := Node2D.new()
		b.set_script(_TBulto)
		piso._geo.add_child(b)
		b.global_position = gen.centro_px(c) + Vector2(0.0, 10.0)
		_dibujo(b, tramo, cual + ("_musgo" if verde and CON_MUSGO.has(cual) else ""), Vector2.ZERO, rng.randf() < 0.5)
	# los SUELTOS: de vez en cuando, separados de todo, y cada uno donde pega (ver SUELTOS)
	var fondo: Rect2i = piso.zonas_piso._sala_mas_lejana(gen.salas[0])
	var puestos: Array = piso.ambiente_celdas.keys()
	var agua: Dictionary = piso.avisos_piso._celdas_agua
	var lejos := func(c: Vector2i) -> bool:
		for q in puestos:
			if maxi(absi(q.x - c.x), absi(q.y - c.y)) < SEPARA:
				return false
		return true
	var libre := func(c: Vector2i) -> bool:
		return not gen.es_solido(c) and not ocupada.has(c) and not piso.estanque_recolectables.celda_en_estanque(c, 1) and lejos.call(c)
	var junto_pared := func(c: Vector2i) -> bool:
		for d in [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]:
			if gen.es_solido(c + d) and not piso._es_formacion.has(c + d):
				return true
		return false
	var humedo := func(c: Vector2i) -> bool:
		if _en_musgo(musgo, c):
			return true
		for dy in range(-2, 3):
			for dx in range(-2, 3):
				if agua.has(c + Vector2i(dx, dy)):
					return true
		return false
	var poner := func(c: Vector2i, cual: String) -> void:
		ocupada[c] = true
		puestos.append(c)
		var verde: bool = _en_musgo(musgo, c)
		var desvio := Vector2(rng.randf_range(-6.0, 6.0), rng.randf_range(-3.0, 5.0))
		_dibujo(piso._geo, tramo, cual + ("_musgo" if verde and CON_MUSGO.has(cual) else ""), gen.centro_px(c) + Vector2(0, 10) + desvio, rng.randf() < 0.5)
		if CHOCAN.has(cual):   # (08/12, el jefe: "quizas esto deberia tener hitbox") los cristales en su piedra chocan
			var cuerpo := StaticBody2D.new()
			var col := CollisionShape2D.new()
			var forma := CircleShape2D.new()
			forma.radius = 13.0
			col.shape = forma
			cuerpo.add_child(col)
			piso._geo.add_child(cuerpo)
			cuerpo.global_position = gen.centro_px(c) + Vector2(0, 4) + desvio
	var salas: Array = []
	for sala in gen.salas:
		if sala != fondo:
			salas.append(sala)
	# el AVENTURERO muerto (uno por piso como mucho), arrimado a una pared y con su arma rota al lado
	if rng.randf() < PROB_AVENTURERO and not salas.is_empty():
		var sala: Rect2i = salas[rng.randi_range(0, salas.size() - 1)]
		for _i in 30:
			var c := Vector2i(rng.randi_range(sala.position.x + 1, sala.end.x - 3), rng.randi_range(sala.position.y + 1, sala.end.y - 2))
			var lado := c + Vector2i(1, 0)
			if libre.call(c) and libre.call(lado) and junto_pared.call(c):
				poner.call(c, "restos_aventurero")
				poner.call(lado, "arma_rota")
				break
	var lista: Array = SUELTOS[tramo]
	for sala in salas:
		await _Trozos.pausa()
		if rng.randf() > PROB_SUELTO:
			continue
		var pieza: Array = lista[rng.randi_range(0, lista.size() - 1)]
		var cual: String = pieza[0]
		for _i in 30:
			var c := Vector2i(rng.randi_range(sala.position.x, sala.end.x - 1), rng.randi_range(sala.position.y, sala.end.y - 1))
			if not libre.call(c):
				continue
			if pieza[1] == "pared" and not junto_pared.call(c):
				continue
			if pieza[1] == "humedo" and not humedo.call(c):
				continue
			if NO_EN_MUSGO.has(cual) and _en_musgo(musgo, c):
				continue
			poner.call(c, cual)
			break
	await preload("res://scripts/world/piso/paredes_detalle.gd").pintar(piso)   # (08/12) musgo, grietas y piedras en la roca
	# DE PARED: raices colgando de la de arriba; en la cueva, telaraña en las esquinas
	for sala in gen.salas:
		if rng.randf() < PROB_RAICES:
			var c := Vector2i(rng.randi_range(sala.position.x, sala.end.x - 1), sala.position.y)
			# (08/12, el jefe: unas raices colgaban en el aire bajo una pared en diagonal) solo donde el borde de arriba es
			# casi PLANO a todo su ancho, y naciendo metidas en la roca
			var techo: float = _techo(gen, gen.centro_px(c)) if not gen.es_solido(c) and gen.es_solido(c + Vector2i.UP) else INF
			var plano: bool = techo != INF
			for dx in [-20.0, 20.0]:
				if plano and absf(_techo(gen, gen.centro_px(c) + Vector2(dx, 0.0)) - techo) > 5.0:
					plano = false
			if plano:
				var p := Vector2(gen.centro_px(c).x, techo)
				var s := _dibujo(piso._geo, tramo, "raices_pared", p, rng.randf() < 0.5)
				if s != null:
					s.position = p - Vector2(s.texture.get_width() * ARTE * 0.5, 14.0)
					s.set_meta("raices", true)   # (para tools/ver_piso_cosas.gd, VER_RAICES=1)
		if tramo == "cueva" and rng.randf() < PROB_TELARANA:
			var e: Vector2i = sala.position
			if not gen.es_solido(e) and gen.es_solido(e + Vector2i.UP) and gen.es_solido(e + Vector2i.LEFT):
				var p2: Vector2 = gen.centro_px(e) + _TMena._borde(gen, e, Vector2(-1, -1).normalized())
				var s2 := _dibujo(piso._geo, tramo, "capullo_telarana", p2, false)
				if s2 != null:
					s2.position = p2 - Vector2(14.0, 14.0)


# La y del borde de la roca subiendo desde 'desde' (px de mundo); INF si no hay campo o no lo encuentra en celda y media.
static func _techo(gen: DungeonGenerator, desde: Vector2) -> float:
	var campo: Image = preload("res://scripts/world/piso/roca_suave.gd")._ultimo_campo
	if campo == null:
		return INF
	for i in 48:
		var q: Vector2 = desde + Vector2(0.0, -float(i))
		if _TMena._suelo_en(campo, q) < 0.5:
			return q.y
	return INF


static func _en_musgo(musgo: Dictionary, c: Vector2i) -> bool:
	if musgo.has(c):
		return true
	var n: int = 0
	for d in [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]:
		if musgo.has(c + d):
			n += 1
	return n >= 2


# El dibujo con los PIES en 'pies' (abajo en el centro, como en la lamina). Devuelve el sprite, o null si falta.
static func _dibujo(padre: Node2D, tramo: String, nombre: String, pies: Vector2, espejo: bool) -> Sprite2D:
	var ruta: String = RUTA % [tramo, nombre]
	if not _cache.has(ruta):
		_cache[ruta] = load(ruta) if ResourceLoader.exists(ruta) else null
	var tex: Texture2D = _cache[ruta]
	if tex == null:
		return null
	var s := Sprite2D.new()
	s.texture = tex
	s.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	s.scale = Vector2(ARTE, ARTE)
	s.centered = false
	s.flip_h = espejo
	s.position = pies - Vector2(tex.get_width() * ARTE * 0.5, (tex.get_height() - PIES) * ARTE)
	padre.add_child(s)
	return s
