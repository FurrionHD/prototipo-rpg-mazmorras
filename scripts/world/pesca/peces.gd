# ============================================================
# LOS PECES: semilla, nacer, sprites, region, tono, colocar, nadar, el cebo
# (tema de fishing_spot.gd; llega a la capa por _lago)
# ============================================================
extends RefCounted

const Mod = preload("res://scripts/world/fishing_spot.gd")

var _lago   # la capa que pinta (un Node: no cuenta referencias, no hay circulo)


func _init(capa) -> void:
	_lago = capa


# Contador de nacimientos, para sembrar cada pez nuevo (ver _rng_pez).
var _nonce: int = 0
var _hondas_px: Array[Vector2] = []         # centros de las celdas hondas, para ahi nacer los peces


# El piso de ESTE charco: en un cliente, Game.current_floor de siempre; en la sala (etapa 2), que lleva varios, el suyo.
func _piso() -> int:
	return PisoVivo.numero_de(_lago)


func _semilla() -> int:
	var piso = PisoVivo.primero_de(_lago, &"dungeon_floor")
	if piso != null and (piso.get("geometria") != null):
		return int(piso.geometria._semilla_del_piso())
	return int(Game.semilla_mundo)


# El RNG del PROXIMO pez que nazca en este charco. Sembrado con (semilla del piso, celda, nonce),
# igual que el material de una veta al reaparecer (ver DungeonFloor._TEstanqueRecolectables._material_del_sitio): asi el
# invitado ve nadar exactamente los mismos bichos que el host sin que viaje nada por el cable, y
# eso sigue siendo cierto DESPUES del primer respawn.
#
# Antes el pez repuesto salia del randf() global y en multi cada uno veia una especie distinta en el
# mismo charco. En solitario no se notaba; en cuanto hay dos, la escena deja de ser la misma.
#
# Y lleva la EPOCA (ver Game.reloj_pisos.epoca_mazmorra): sin ella el charco daba SIEMPRE los mismos peces, en el
# mismo orden y con las mismas tallas, durante toda la partida —el _nonce arranca en 0 en cada
# instancia, asi que el primer pez de cada visita era literalmente el mismo bicho—. Con la epoca,
# cada expedicion estrena banco; dentro de una, subir y bajar sigue dando lo mismo.
func _rng_pez() -> RandomNumberGenerator:
	var r := RandomNumberGenerator.new()
	r.seed = hash([_semilla(), Game.reloj_pisos.epoca_actual(), _lago.celda.x, _lago.celda.y, _nonce])
	_nonce_usado = _nonce   # con cual nacio el pez de este sorteo (lo guarda _nacer_pez)
	_nonce += 1
	return r


# El nonce del ULTIMO sorteo. Es la IDENTIDAD del pez de cara a la red: el espejo solo recibe este
# numero y con el rehace la especie y la talla por su cuenta (ver _nacer_pez_espejo).
var _nonce_usado: int = 0


func _nacer_pez(rng: RandomNumberGenerator = null) -> void:
	var r: RandomNumberGenerator = rng if rng != null else _rng_pez()
	var d: MaterialData
	var cm: float
	var nonce: int = _nonce_usado
	# LOS QUE SE TE ESCAPARON VUELVEN PRIMERO, y vuelven ellos: misma especie y mismos centimetros.
	# Solo entonces se sortea uno nuevo.
	if not _lago.lucha._escapados.is_empty():
		var vuelve: Dictionary = _lago.lucha._escapados.pop_front()
		d = vuelve["data"]
		cm = float(vuelve["cm"])
		# Y vuelve con SU nonce, el de cuando nacio. Es lo que le deja al espejo seguir sacando la
		# misma especie y la misma talla del sorteo sembrado: con un nonce nuevo, al invitado se le
		# convertiria en otro pez justo al reaparecer.
		nonce = int(vuelve.get("nonce", _nonce_usado))
	else:
		d = _lago.tabla.elegir(_piso(), r)
		if d == null:
			return
		cm = d.talla_desde(MaterialData.tirada_talla(r))
	if d == null:
		return
	var tam_agua: Vector2 = _lago.tam_px()
	var largo: float = clampf(cm * Mod.PX_POR_CM, Mod.LARGO_MIN,
		minf(tam_agua.x, tam_agua.y) * Mod.LARGO_MAX_FRAC)
	var alto: float = maxf(2.0, largo / maxf(1.2, d.esbeltez))

	var spr: Sprite2D = _crear_sprite_pez(d, largo)

	# DONDE NACE: en una celda del CORAZON del lago (las que no tocan tierra), que es donde un pez
	# cabe seguro. Se comprueban sus dos puntas y, si no cabe, se prueba otra celda.
	#
	# OJO AL ORDEN DE LAS TIRADAS: todo esto va DESPUES de `tabla.elegir` y de `tirada_talla`, que
	# son las dos que _nacer_pez_espejo repite letra por letra del stream sembrado. Una tirada nueva
	# metida ANTES le cambiaria al invitado la especie y la talla, y sin dar ningun error.
	var ang: float = r.randf() * TAU
	var pos: Vector2 = _lago._centro_agua
	for _intento in 8:
		var base: Vector2 = _hondas_px[r.randi_range(0, _hondas_px.size() - 1)]
		var cl: float = float(DungeonGenerator.CELDA) * 0.5 - 2.0
		var tanteo: Vector2 = base + Vector2(r.randf_range(-cl, cl), r.randf_range(-cl, cl))
		if _cabe(tanteo, Vector2.from_angle(ang), largo):
			pos = tanteo
			break
	# Si ninguna tirada cabia, nace en el centro: con un rumbo que QUEPA ahi (sin tiradas nuevas, ver el OJO
	# de arriba), no con el sorteado, que podia dejarlo atascado desde el primer fotograma.
	if not _cabe(pos, Vector2.from_angle(ang), largo):
		for k in 12:
			if _cabe(pos, Vector2.from_angle(ang + TAU * float(k) / 12.0), largo):
				ang += TAU * float(k) / 12.0
				break
	var vel: float = Mod.VEL_PEZ + r.randf_range(-Mod.VEL_PEZ_VAR, Mod.VEL_PEZ_VAR)
	_lago._peces.append({
		"spr": spr, "data": d, "cm": cm, "largo": largo, "alto": alto,
		"talla": PezSprites.talla_de(largo),
		# El reloj del coleteo. Es SUYO y no global: si todos batieran a la vez, un banco de peces
		# se leeria como un mecanismo y no como cinco bichos.
		"aleteo": r.randf() * float(PezSprites.FRAMES),
		"pos": pos, "vel": Vector2(cos(ang), sin(ang)) * vel,
		"t_giro": r.randf_range(Mod.GIRO_MIN, Mod.GIRO_MAX),
		# ¿Ha olido ya el cebo? Ver _atrae_el_cebo: una vez dentro del radio, viene aunque salga.
		"cebo": false,
		# MULTI: el peer que lo tiene enganchado (0 = libre, nadie lo esta peleando). Es el candado
		# por pez: para los demas corchos este bicho no existe, y en el espejo se pinta mas claro.
		"de": 0,
		# MULTI: su identidad de cara a la red (ver _rng_pez).
		"nonce": nonce,
	})
	_colocar(_lago._peces.back())


# ============================================================
#  EL ASPECTO DE UN PEZ
# ============================================================
# EL UNICO SITIO donde se decide como se ve un pez. Lo llaman _nacer_pez (el dueño, que lo simula) y
# _nacer_pez_espejo (el invitado, que lo recrea desde el nonce). Antes eran dos ColorRect escritos
# por separado, y mientras un pez era un rectangulo liso eso se podia mantener a mano; con una
# silueta, una talla y un coleteo, dos copias es cuestion de tiempo que enseñen bichos distintos en
# cada maquina.
#
# LA TALLA sale de PezSprites.talla_de, que es pura: las dos maquinas parten del mismo `largo` y
# llegan al mismo escalon sin que viaje nada por el cable.
func _crear_sprite_pez(d: MaterialData, largo: float) -> Sprite2D:
	var spr := Sprite2D.new()
	spr.texture = PezSprites.textura(d, Mod.PX_POR_CM, Mod.LARGO_MIN,
		minf(_lago.tam_px().x, _lago.tam_px().y) * Mod.LARGO_MAX_FRAC)
	spr.region_enabled = true
	spr.region_rect = _region_pez(d, PezSprites.talla_de(largo), 0)
	# POR NODO, que el proyecto no lo pone globalmente (misma nota que en enemy.gd y en
	# dungeon_floor). Sin esto el pez sale emborronado justo donde se le mira de cerca.
	spr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_lago.add_child(spr)
	return spr


# La ventana de la hoja que le toca a (especie, talla, frame del coleteo).
func _region_pez(d: MaterialData, talla: int, frame: int) -> Rect2:
	var techo: float = minf(_lago.tam_px().x, _lago.tam_px().y) * Mod.LARGO_MAX_FRAC
	var tallas: Array[int] = PezSprites.tallas_de(d, Mod.PX_POR_CM, Mod.LARGO_MIN, techo)
	var celda: Vector2i = PezSprites.lienzo(tallas.back())
	var fila: int = PezSprites.fila_de(d, talla, Mod.PX_POR_CM, Mod.LARGO_MIN, techo)
	return Rect2(Vector2(float(frame * celda.x), float(fila * celda.y)), Vector2(celda))

func _tono_pez(p: Dictionary) -> Color:
	if int(p.get("de", 0)) != 0:
		return Mod.TONO_OCUPADO
	var h: float = float(int(hash([p.get("nonce", 0), "hondura"])) % 1000) / 1000.0
	var f: float = lerpf(Mod.HONDURA_MIN, 1.0, h)
	# Y ademas se apaga si esta sobre el corazon del lago: es lo que lo ata al agua en vez de
	# dejarlo flotando por encima de ella.
	if _lago.hay_hondo(p.get("pos", Vector2.ZERO)):
		f *= 0.88
	return Color(Mod.TONO_SUMERGIDO.r * f, Mod.TONO_SUMERGIDO.g * f, Mod.TONO_SUMERGIDO.b * f,
		Mod.TONO_SUMERGIDO.a)


# ¿Cabe el pez ahi, con ese rumbo? Se miran el centro y las dos puntas: un pez es un segmento, no
# un punto, y el morro es justo lo que se salia del agua cuando esto se medía por ejes.
func _cabe(pos: Vector2, vel: Vector2, largo: float) -> bool:
	if not _lago.hay_agua(pos):
		return false
	var dir: Vector2 = vel.normalized() * (largo * 0.5)
	return _lago.hay_agua(pos + dir) and _lago.hay_agua(pos - dir)


func _colocar(p: Dictionary) -> void:
	# Un Sprite2D es `centered`: su posicion YA es su centro. Con el ColorRect habia que restarle
	# media caja a mano y ademas fijarle el pivote para que girara sobre si mismo.
	(p["spr"] as Sprite2D).position = p["pos"]

# El centro de la celda de agua HONDA (la que no toca tierra) mas cercana a 'desde'.
func _honda_mas_cercana(desde: Vector2) -> Vector2:
	var mejor: Vector2 = _lago._centro_agua
	var mejor_d: float = INF
	for c in _hondas_px:
		var d: float = desde.distance_squared_to(c)
		if d < mejor_d:
			mejor_d = d
			mejor = c
	return mejor


func _nadar(delta: float) -> void:
	for p in _lago._peces:
		# El pez ENGANCHADO no deambula: se queda forcejeando junto al corcho. Vale tanto para el mio
		# como para el que este peleando un compañero (p["de"] != 0): mientras alguien lo tiene en el
		# anzuelo, ese pez no es del banco.
		if _pez_es(p) and _lago._estado != Mod.ESPERA:
			continue
		if int(p.get("de", 0)) != 0:
			continue
		if _atrae_el_cebo(p) and float(p.get("t_bloqueo", 0.0)) <= 0.0:
			# EL CEBO manda mientras el pez este dentro de su radio: en vez de tirar su dado de rumbo,
			# vira hacia el corcho. Conservando el modulo de la velocidad, o sea que cada uno va a lo
			# suyo y llega cuando llega.
			var atraido: Vector2 = p["vel"]
			var hacia: Vector2 = _lago.pesca_red._corcho_base - (p["pos"] as Vector2)
			if hacia.length() <= Mod.EMBESTIDA:
				p["vel"] = hacia.normalized() * atraido.length()   # ultimo tramo: se tira a por el
			else:
				p["vel"] = atraido.rotated(clampf(angle_difference(atraido.angle(), hacia.angle()),
					-Mod.GIRO_CEBO * delta, Mod.GIRO_CEBO * delta))
			# Se le re-arma el reloj del rumbo: al salir del radio sigue nadando, no da un volantazo
			# en el frame siguiente por un contador que venia vencido de antes.
			p["t_giro"] = randf_range(Mod.GIRO_MIN, Mod.GIRO_MAX)
		else:
			p["t_giro"] = float(p["t_giro"]) - delta
			if float(p["t_giro"]) <= 0.0:
				# Giro SUAVE (no un rumbo nuevo de cero): un pez no da volantazos de 180 grados.
				var v: Vector2 = p["vel"]
				p["vel"] = v.rotated(randf_range(-1.1, 1.1))
				p["t_giro"] = randf_range(Mod.GIRO_MIN, Mod.GIRO_MAX)
		var pos: Vector2 = (p["pos"] as Vector2) + (p["vel"] as Vector2) * delta
		# REBOTE contra la orilla de verdad. Antes era un clamp a los lados del rectangulo con un
		# margen de MEDIO LARGO en los dos ejes -- isotropo porque el pez esta GIRADO y en diagonal
		# su morro ocupa en vertical casi tanto como su largo.
		#
		# Ahora se prueban las DOS PUNTAS del pez contra el agua, que es la pregunta que aquel margen
		# aproximaba. Sale mejor y no solo compatible: la anguila puede acercarse de verdad a la
		# orilla en vez de nadar dentro de un rectangulo encogido medio metro por su propio largo.
		p["t_bloqueo"] = maxf(0.0, float(p.get("t_bloqueo", 0.0)) - delta)
		if not _cabe(pos, p["vel"], float(p["largo"])):
			# EL PASO NO CABE: se busca un RUMBO QUE QUEPA, girando cada vez mas hacia los dos lados, y se nada
			# por el. Antes se invertia la velocidad por ejes, y desde que el lago no es un rectangulo eso
			# temblaba: en un brazo estrecho o en una orilla en diagonal la media vuelta tampoco cabia, al
			# frame siguiente volvia a invertirse y el pez se quedaba girando 180 grados cada fotograma contra
			# la pared (playtest: "los peces se quedan atrapados en las paredes, como temblando").
			var v: Vector2 = p["vel"]
			var desde: Vector2 = p["pos"]
			pos = desde
			var salida := false
			for k in Mod.RUMBOS_DE_ESCAPE:
				var prueba: Vector2 = v.rotated(deg_to_rad(30.0 * float(k)))
				if _cabe(desde + prueba * delta, prueba, float(p["largo"])):
					p["vel"] = prueba
					pos = desde + prueba * delta
					salida = true
					break
			if not salida:
				# NO CABE POR NINGUN LADO (un rincon donde el pez es mas largo que el hueco, o una celda que se
				# ha quedado aislada): se le empuja hacia el agua honda mas cercana en vez de dejarlo vibrando.
				var honda: Vector2 = _honda_mas_cercana(desde)
				p["vel"] = (honda - desde).normalized() * v.length() if honda != desde else v
				pos = desde.move_toward(honda, maxf(1.0, v.length() * delta))
			# Un rato sin que el cebo lo re-apunte: con tierra entre el pez y el corcho, lo metia otra vez contra
			# la orilla en cada fotograma.
			p["t_bloqueo"] = Mod.BLOQUEO_CEBO
		p["pos"] = pos
		# El cuerpo se orienta con el rumbo: asi la anguila se lee como anguila al cruzar el charco.
		var spr: Sprite2D = p["spr"]
		spr.rotation = (p["vel"] as Vector2).angle()
		# EL COLETEO VA CON LA VELOCIDAD. Es una linea y es la mitad de la sensacion de vida: el pez
		# que huye del corcho bate deprisa y el que deambula va suave. A cadencia fija los cinco
		# baten igual y se nota que es un bucle.
		p["aleteo"] = fmod(float(p["aleteo"]) + delta * (p["vel"] as Vector2).length() * Mod.ALETEO_POR_PX,
			float(PezSprites.FRAMES))
		spr.region_rect = _region_pez(p["data"], int(p["talla"]), int(p["aleteo"]))
		spr.modulate = _tono_pez(p)
		_colocar(p)


# ¿Este pez esta oliendo el cebo? Hacen falta las tres cosas: que el corcho este flotando y libre
# (en ESPERA y sin nadie enganchado), que lleves cebo puesto, y que el pez haya ENTRADO en su radio.
# Sin cebo esto devuelve false SIEMPRE y los peces deambulan como toda la vida.
#
# UNA VEZ DENTRO, SE QUEDA ENGANCHADO (el pestillo "cebo" del pez) hasta que recojas o piques. Sin
# ese pestillo el radio no servia de nada: un pez que entraba dandole la espalda al corcho tardaba
# mas de un segundo en dar la vuelta (GIRO_CEBO es un viraje, no un iman) y para entonces ya habia
# salido del radio, asi que rebotaba en el borde y se iba. Medido: entrando a 22 px de un cebo de
# 26, acababa a 55 px. Con el pestillo, lo que el radio decide es QUIEN se entera del cebo, y el que
# se entera viene.
func _atrae_el_cebo(p: Dictionary) -> bool:
	if _lago._estado != Mod.ESPERA or not _lago._pez.is_empty() or Game.consumo.cebo_radio() <= 0.0:
		p["cebo"] = false
		return false
	if bool(p.get("cebo", false)):
		return true
	var r: float = Game.consumo.cebo_radio()
	p["cebo"] = ((p["pos"] as Vector2) - _lago.pesca_red._corcho_base).length_squared() <= r * r
	return bool(p["cebo"])


func _pez_es(p: Dictionary) -> bool:
	return not _lago._pez.is_empty() and p["spr"] == _lago._pez["spr"]
