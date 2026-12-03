# ============================================================
# ICONOS DE ESTADO Y EMISORES: pintar estados, emisores de particulas, tintes y pilas
# (tema de combat_fx.gd; llega a la capa por _fx)
# ============================================================
extends RefCounted


var _fx   # la capa que pinta (un Node: no cuenta referencias, no hay circulo)


func _init(capa) -> void:
	_fx = capa


# QUE ESTADO SE VE COMO QUE.
#
# Van por TRES FAMILIAS, y cada una tiene su forma. La forma es lo que hace la lectura: antes
# todos eran el mismo cuadradito brillante con distinto color, asi que el Pegajoso (verde) se leia
# igual que una curacion. Un cuadradito que centellea significa "algo bueno" en TODO el juego (es
# el destello de las vetas y del equipo raro), asi que no puede ser tambien un debuff.
#
#   DAÑO   algo te esta consumiendo    -> motas que SUBEN y se deshacen
#   CAPA   algo te cubre               -> pelicula que se acumula + goterones que escurren
#   AYUDA  algo te esta ayudando       -> CRUCES que suben (curar) o destellos (los demas buffs)
#
# CABE UNA DE CADA FAMILIA A LA VEZ, no dos de la misma: si estas ardiendo Y envenenado se ve el
# fuego (el primero de la lista manda), pero si estas ardiendo Y pringado Y regenerando se ven las
# tres cosas, porque son tres familias distintas y no compiten entre si. Con eso, lo que ves
# siempre responde a tres preguntas separadas: ¿me estan haciendo daño?, ¿llevo algo encima?,
# ¿tengo algo a favor?
#
# Lo que no sale en ninguna lista se sigue viendo, pero solo por el TINTE del recuadro, que es
# informacion suficiente para un "lento" o un "marcado". Con los 31 a la vez esto seria una sopa.
#
# Se guardan los Id (enteros), NUNCA los emojis: el catalogo es la fuente de iconos y colores, y
# asi un estado nuevo entra solo (como "solo tinte", que es el fallback correcto).
# CADA FAMILIA tiene su hueco y su forma. Ojo a las dos curaciones: van en familias SEPARADAS a
# proposito, porque son dos recursos distintos y tienes que poder ver a la vez que te sube la vida
# y que te sube el maná. Juntas, la de vida ganaba siempre y la azul no salia nunca.
const FAMILIAS: Array = [
	# [nombre, forma, ids...] -- el orden dentro de la lista es quien gana el hueco de su familia.
	# ARDE POR ABAJO: una hoguera en el borde inferior de la tarjeta (dibujada, como el agua) mas
	# las llamitas que suben de ella. Un cuadradito naranja subiendo no es una quemadura.
	["fuego", "llama", [StatusEffects.Id.QUEMADURA]],
	# CALAVERITAS subiendo, y mas cuantas mas dosis lleves: el veneno APILA y se tiene que notar.
	["veneno", "veneno", [StatusEffects.Id.VENENO]],
	# SANGRA, y tambien apila: gotas que caen por toda la tarjeta.
	["sangra", "sangre", [StatusEffects.Id.SANGRADO]],
	# UN CORTE ABIERTO dibujado en un sitio fijo, del que gotea sangre. Las motas genericas no
	# dicen "herida"; un tajo que no cierra, si.
	["herida", "raja", [StatusEffects.Id.HERIDA_PROFUNDA]],
	["dano", "ascendente", [StatusEffects.Id.CORROSION]],
	# Te CHORREA encima: pelicula que se acumula + goterones. Es lo unico que pinta CapaEstado.
	["capa", "capa", [
		StatusEffects.Id.PEGAJOSO, StatusEffects.Id.MOJADO,
	]],
	# Algo tuyo ha BAJADO: flechas cayendo despacio.
	["merma", "flecha", [
		StatusEffects.Id.LENTO, StatusEffects.Id.DEBIL, StatusEffects.Id.VULNERABLE, StatusEffects.Id.CONGELACION,
	]],
	# TE HAN SEÑALADO: una diana en el centro de la tarjeta que late. Va dibujada y no con
	# particulas porque es un MARCADOR -- tiene que estar siempre en el mismo sitio y con la misma
	# pinta, o deja de servir para encontrar de un vistazo a quien has marcado.
	["marca", "diana", [StatusEffects.Id.MARCA, StatusEffects.Id.HUECO_SENALADO]],
	# TE TIENEN AGARRADO POR LOS PIES: raices que suben del borde de abajo y no se sueltan. Va en su
	# propia familia y no en "control" porque el Enraizado NO te quita el turno -- te quita media
	# baraja -, y las estrellitas sobre la cabeza dirian justo lo que no es.
	["raices", "raices", [StatusEffects.Id.ENRAIZADO]],
	# Te quitan el turno o te lo capan: el corro de estrellitas girando SOBRE LA CABEZA, tal cual el
	# gag de dibujos animados de toda la vida.
	["control", "estrella", [
		StatusEffects.Id.ATURDIDO, StatusEffects.Id.MIEDO, StatusEffects.Id.SILENCIO, StatusEffects.Id.PARALISIS,
		StatusEffects.Id.CONGELADO,   # (12/11) tambien te quita el turno
	]],
	# No te hace nada por si mismo, esta ahi crepitando y sube lo siguiente que te caiga. Van
	# RAYITOS (zigzags) y no chispas genericas: una X se lee como "algo brilla", un zigzag como
	# "esto esta electrificado".
	["ampli", "rayito", [
		StatusEffects.Id.RAYO,
	]],
	# Las dos curaciones: cruces verdes la vida, azules el maná.
	["vida", "cruz", [StatusEffects.Id.REGENERACION]],
	["mana", "cruz", [StatusEffects.Id.REGEN_MANA]],
	# Algo tuyo ha SUBIDO: las mismas flechas de la merma pero hacia arriba. Al ser el espejo
	# exacto se leen de un vistazo sin tener que aprenderse nada nuevo.
	["buff", "flecha_arriba", [
		StatusEffects.Id.FORTALEZA, StatusEffects.Id.BALUARTE,
	]],
	# VELOCIDAD: lineas de velocidad cruzando la tarjeta. Unos puntitos brillantes no dicen "vas
	# mas rapido"; estas si, y sin tener que explicarlas.
	["veloz", "estela", [StatusEffects.Id.PRESTEZA, StatusEffects.Id.PIES_LIGEROS, StatusEffects.Id.COMPAS,
		StatusEffects.Id.A_CONTRATIEMPO]],
	# TE TAPA: un velo de niebla sobre la tarjeta entera, sin una sola particula. El Sigilo se dice
	# haciendo que cueste verte, no echandote puntitos grises encima.
	["velo", "niebla", [StatusEffects.Id.SIGILO, StatusEffects.Id.VELO_HUMO]],
	# El resto de cosas a tu favor, que no son ni "un numero que sube" ni nada con forma propia:
	# el destello de siempre, que en todo el juego significa "esto es bueno".
	["favor", "destello", [
		StatusEffects.Id.GUARDIA_CARNE, StatusEffects.Id.ESCOLTA, StatusEffects.Id.OPORTUNISTA,
	]],
]
# Los 8 PLATOS se quedan SOLO con el tinte a proposito, y no es un olvido: duran 20 minutos de
# reloj, asi que un emisor suyo estaria encendido toda la partida y no diria nada -- lo que
# informa de un estado es que aparezca y desaparezca.

# CUANTOS se pintan a la vez. NO es uno por familia: eso hacia que dos estados de la misma familia
# se taparan entre si (te ponias Sigilo y Guardia de carne y solo salia uno), que es el mismo tipo
# de mentira que enseñar un estado que no tienes. Se pintan los CUATRO primeros, salgan de donde
# salgan, y el orden es el de FAMILIAS: lo que te esta matando antes que lo que te viene bien.
#
# Cuatro y no mas porque la tarjeta mide 216x120: con cinco o seis emisores encima deja de leerse
# nada. Los que se caen del corte se siguen viendo en su chip y en el tinte del recuadro.
const MAX_EMISORES := 4

# Lo TRANSPARENTES que van todos los efectos de estado. Se pintan encima del nombre, de la barra
# de vida y de los numeros, asi que ninguno puede taparlos: informan de algo, pero lo que hay
# debajo importa mas.
const OPACIDAD := 0.7

const DORADO_BUFF := Color(1.0, 0.85, 0.35)

# icono (String) -> {"tipo": "ascendente"/"destello"/"", "color": Color, "debuff": bool}
# Se construye UNA vez recorriendo el catalogo. Al ir por Id y no por emoji escrito a mano, un
# estado nuevo del catalogo entra solo (como "solo tinte", que es el fallback correcto).
static var _tabla_cache: Dictionary = {}



# ============================================================
#  ESTADOS: tinte + particulas
# ============================================================

# 'chips' = lo que devuelve _chips_de(c): [[etiqueta, tooltip, icono, color], ...]. Los chips de
# MECANICA (cargando, recitando, provocacion, imbuicion) vienen como pares de 2 y se ignoran
# aqui: no son estados y no tienen color de catalogo. Se mira el TAMAÑO y no el tipo por lo
# mismo que _refrescar_chips: un espejo con una instantanea vieja manda pares de 2 y no puede
# reventar por eso.
#
# 'vivo' = false apaga todo. Hace falta explicito porque _update_hp SE SALTA los chips de los
# caidos, asi que sin esta llamada un cadaver se quedaba ardiendo para siempre.
func pintar_estados(bloque: Dictionary, chips: Array, vivo: bool) -> void:
	if bloque.is_empty() or not bloque.has("fx_capa"):
		return
	var quiere: Array[Dictionary] = []      # lo que se pinta al final (como mucho MAX_EMISORES)
	var n_buff := 0
	var n_debuff := 0
	var col_debuff := Color.WHITE
	var col_buff := Color.WHITE
	if vivo:
		var tabla: Dictionary = _tabla()
		for par in chips:
			if par.size() < 4:
				continue
			var col: Color = par[3]
			var info: Dictionary = tabla.get(_clave(String(par[2]), col), {})
			if info.is_empty():
				continue
			# El recuento de buffs/debuffs es para el TINTE del recuadro, y va aparte de las
			# particulas: un estado sin forma (los platos) tiñe igual.
			if bool(info.get("debuff", false)):
				n_debuff += 1
				if col_debuff == Color.WHITE:
					col_debuff = col
			else:
				n_buff += 1
				if col_buff == Color.WHITE:
					col_buff = col
			var fam: String = String(info.get("familia", ""))
			if fam == "":
				continue   # sin forma: se queda solo con el tinte
			quiere.append({"icono": String(par[2]), "color": col,
				"tipo": String(info["tipo"]), "familia": fam,
				"fam_orden": int(info.get("fam_orden", 99)),
				"orden": int(info.get("orden", 99)),
				"stacks": _stacks_de(String(par[0]))})
	# Por FAMILIA primero y por gravedad despues: lo que te esta matando se ve antes que lo que te
	# viene bien. El orden tiene que ser estable ademas de justo, porque de el sale la firma que
	# decide si hay que recrear emisores o no.
	quiere.sort_custom(func(a, b) -> bool:
		if int(a["fam_orden"]) != int(b["fam_orden"]):
			return int(a["fam_orden"]) < int(b["fam_orden"])
		return int(a["orden"]) < int(b["orden"]))
	if quiere.size() > MAX_EMISORES:
		quiere.resize(MAX_EMISORES)

	# FIRMA: la huella de lo que deberia verse. _update_hp llama aqui constantemente (cada golpe,
	# cada tick, cada refresco de red) y casi siempre no ha cambiado nada; sin este corte se
	# estarian recreando 18 emisores por golpe.
	var tinte: Color = _tinte_de(n_buff, n_debuff, col_buff, col_debuff)
	var firma: String = "%d" % tinte.to_rgba32()
	for q in quiere:
		# Los STACKS entran en la firma: si te cae otra dosis de baba, el efecto tiene que crecer,
		# y sin esto el corte por firma decidia que "no ha cambiado nada" y se quedaba igual.
		firma += ";%s,%d,%d" % [q["icono"], (q["color"] as Color).to_rgba32(), int(q["stacks"])]
	if String(bloque.get("fx_firma", "")) == firma:
		return
	bloque["fx_firma"] = firma

	_reconciliar_emisores(bloque, quiere)

	# LA PELICULA de lo que te cubre. Va aparte de los emisores porque no es una particula: es una
	# capa pintada sobre la tarjeta, y es lo que hace que el Pegajoso se lea como "estas cubierto
	# de baba" y no como "algo verde te esta pasando".
	var pelicula: CapaEstado = bloque.get("fx_pelicula")
	if pelicula != null and is_instance_valid(pelicula):
		# Las cuatro capas son INDEPENDIENTES entre si: puedes estar pringado, escondido, marcado
		# y con un tajo abierto a la vez, y cada cosa se pinta en su sitio.
		var pintado: Dictionary = {}   # tipo -> color
		var chorreos: Array = []       # TODAS las que te chorrean (baba y agua pueden ir juntas)
		var stk: Dictionary = {}       # tipo -> dosis, para lo que escala
		for q in quiere:
			var t: String = String(q["tipo"])
			if t == "capa":
				chorreos.append({"col": q["color"], "stacks": int(q.get("stacks", 1))})
			elif not pintado.has(t):
				pintado[t] = q["color"]
				stk[t] = int(q.get("stacks", 1))
		pelicula.pintar_capas(chorreos)
		pelicula.pintar_fuego(pintado.get("llama", Color.TRANSPARENT),
			1.0 if pintado.has("llama") else 0.0)
		pelicula.pintar_niebla(pintado.get("niebla", Color.TRANSPARENT),
			1.0 if pintado.has("niebla") else 0.0)
		pelicula.pintar_diana(pintado.get("diana", Color.TRANSPARENT),
			1.0 if pintado.has("diana") else 0.0)
		pelicula.pintar_raja(pintado.get("raja", Color.TRANSPARENT),
			1.0 if pintado.has("raja") else 0.0)
		pelicula.pintar_raices(pintado.get("raices", Color.TRANSPARENT),
			1.0 if pintado.has("raices") else 0.0)

	if bloque.get("tinte", Color.WHITE) != tinte:
		bloque["tinte"] = tinte
		_fx.tinte_cambiado.emit(bloque)


# Crea los que faltan, deja en paz los que siguen y apaga los que se han ido. Reutilizar importa:
# recrear un CPUParticles2D reinicia su ciclo y el efecto daria un "tirón" en cada refresco.
func _reconciliar_emisores(bloque: Dictionary, quiere: Array[Dictionary]) -> void:
	var capa: Control = bloque["fx_capa"]
	var vivos: Dictionary = bloque.get("fx_emisores", {})
	var quedan: Dictionary = {}
	for q in quiere:
		# La clave lleva los STACKS: si te cae otra dosis, el emisor se rehace con mas cantidad en
		# vez de quedarse con la de antes. Sin ellos en la clave, "el mismo icono" se daba por
		# bueno y el efecto no crecia nunca.
		var ico: String = "%s#%d" % [q["icono"], int(q.get("stacks", 1))]
		var p: CPUParticles2D = vivos.get(ico)
		if p != null and is_instance_valid(p):
			quedan[ico] = p
			vivos.erase(ico)
			continue
		p = _crear_emisor(capa, q["tipo"], q["color"], int(q.get("stacks", 1)))
		if p != null:
			quedan[ico] = p
	# Lo que sobra: se apaga (deja de emitir sin borrar lo ya emitido) y se libera.
	for ico in vivos:
		var viejo: CPUParticles2D = vivos[ico]
		if viejo != null and is_instance_valid(viejo):
			Particulas.apagar(viejo)
			viejo.queue_free()
	bloque["fx_emisores"] = quedan


# 'stacks' = cuantas dosis lleva. Sube la CANTIDAD del efecto (mas gotas, mas calaveras), que es
# la forma honesta de enseñar que te han echado tres capas de baba y no una. Se capa por arriba:
# a partir de la tercera ya no se distingue y solo seria ruido.
func _crear_emisor(capa: Control, tipo: String, color: Color, stacks: int = 1) -> CPUParticles2D:
	var tam: Vector2 = capa.size
	if tam.x <= 0.0 or tam.y <= 0.0:
		tam = Vector2(180, 90)   # todavia sin layout: se recoloca solo en el resized de abajo
	var mult: float = 1.0 + 0.5 * float(clampi(stacks, 1, 4) - 1)
	var p: CPUParticles2D = null
	match tipo:
		"veneno":
			# Calaveritas subiendo, y mas cuantas mas dosis lleve encima.
			p = Particulas.ascendentes(capa, color, 0.85 * mult, tam.y * 0.5,
				Particulas.textura_calavera())
		"sangre":
			p = Particulas.sangre(capa, color, tam, mult)
		"ascendente":
			# 'alto' es el lado del cuerpo para Particulas: aqui el cuerpo es la tarjeta, y con la
			# mitad del alto las llamas suben ~1.5 tarjetas sin taparlo todo.
			p = Particulas.ascendentes(capa, color, 0.85, tam.y * 0.5)
		"cruz":
			p = Particulas.cruces(capa, color, 1.0, tam.y * 0.5)
		"capa":
			p = Particulas.chorretones(capa, color, tam, mult)
		"flecha":
			p = Particulas.flechas(capa, color, tam, 1.0)
		"flecha_arriba":
			p = Particulas.flechas(capa, color, tam, 1.0, true)
		"estrella":
			p = Particulas.orbitan(capa, color, tam, 1.0)
		"llama":
			p = Particulas.ascendentes(capa, color, 0.85, tam.y * 0.5, Particulas.textura_llama())
		"chispa":
			p = Particulas.chispas(capa, color, tam, 1.0)
		"rayito":
			p = Particulas.chispas(capa, color, tam, 1.0, Particulas.textura_rayito())
		"estela":
			p = Particulas.estelas(capa, color, tam, 1.0)
		"raja":
			# El corte lo dibuja CapaEstado; esto son SOLO las gotas que salen de el, asi que la
			# boquilla es diminuta (el tamaño se lo da el ajustar de abajo, en el punto del corte).
			p = Particulas.chorretones(capa, color, Vector2(8.0, 8.0), 0.6)
		"niebla", "diana", "raices":
			return null   # no llevan particulas: los pinta CapaEstado
		_:
			p = Particulas.destellos(capa, color, tam, 0.6, 0.7)
	if p == null:
		return null
	# OBLIGATORIO (ver cabecera): en solitario el arbol esta pausado durante el combate.
	p.process_mode = Node.PROCESS_MODE_ALWAYS
	# NADA opaco encima de la tarjeta. Estos efectos van sobre el nombre, la vida y los numeros, y
	# lo que hay debajo importa mas que ellos: son un aviso, no el contenido. Se baja aqui, en el
	# emisor, y no en las rampas de Particulas -- esas las comparten las vetas y los proyectiles
	# del mundo, donde si tienen que verse a tope.
	p.modulate.a = OPACIDAD
	# El tamaño real no se sabe hasta que el contenedor coloca la tarjeta, asi que la zona de
	# emision sigue al layout en vez de clavarse a un numero. Mismo patron que MenuScaffold._TRunasSets.brillo_en.
	var ajustar := func() -> void:
		if not is_instance_valid(p) or not is_instance_valid(capa):
			return
		p.position = capa.size * 0.5
		match tipo:
			"ascendente", "cruz", "llama":
				# Nacen en una franja ancha y baja: la cosa te sube por todo el cuerpo, no te
				# brota de un punto.
				p.emission_rect_extents = Vector2(capa.size.x * 0.45, capa.size.y * 0.12)
			"capa":
				# Los goterones nacen ARRIBA del todo y bajan por la tarjeta.
				p.position.y = capa.size.y * 0.16
				p.emission_rect_extents = Vector2(capa.size.x * 0.44, capa.size.y * 0.08)
			"flecha", "flecha_arriba":
				# Las de bajar nacen arriba y las de subir abajo, para que se vea el recorrido.
				var signo: float = 1.0 if tipo == "flecha" else -1.0
				p.position.y = capa.size.y * (0.5 - 0.28 * signo)
				p.emission_rect_extents = Vector2(capa.size.x * 0.42, capa.size.y * 0.1)
			"estrella":
				# SOBRE LA CABEZA, no en medio de la tarjeta: el corro va arriba, donde estaria la
				# cabeza del personaje, que es donde lo pone todo dibujo animado desde siempre.
				p.position.y = capa.size.y * 0.2
				p.emission_sphere_radius = minf(capa.size.x * 0.5, capa.size.y) * 0.42
			"raja":
				# Las gotas nacen EN EL CORTE, en el mismo punto donde CapaEstado lo dibuja.
				p.position = capa.size * CapaEstado.POS_RAJA
				p.emission_rect_extents = Vector2(3.0, 2.0)
			"estela":
				# Nacen pegadas al borde izquierdo y cruzan la tarjeta entera.
				p.position.x = 0.0
				p.emission_rect_extents = Vector2(2.0, capa.size.y * 0.38)
				p.initial_velocity_min = capa.size.x * 1.4
				p.initial_velocity_max = capa.size.x * 2.2
			_:
				p.emission_rect_extents = capa.size * 0.5
	capa.resized.connect(ajustar)
	# Y SE SUELTA CUANDO EL EMISOR MUERE. La conexion vive en la TARJETA, que dura toda la pelea,
	# pero 'ajustar' se guarda el emisor, y los emisores se borran cada vez que cambian los estados
	# del bloque (ver _pintar_estados: los que sobran van a queue_free). A partir de ahi, cada vez que
	# la tarjeta cambiaba de tamaño, Godot llamaba a una lambda con un emisor ya borrado: "Lambda
	# capture at index 0 was freed", 42 veces en la sesion del 19/09 y siempre detras de un "[estado]
	# X recibe ...". El is_instance_valid de dentro evita el destrozo, pero el error salta ANTES de
	# entrar, al preparar la llamada.
	#
	# El emisor es HIJO de la tarjeta, asi que no puede sobrevivirla: aqui la tarjeta esta siempre.
	p.tree_exiting.connect(func() -> void:
		if is_instance_valid(capa) and capa.resized.is_connected(ajustar):
			capa.resized.disconnect(ajustar))
	ajustar.call()
	return p


# Buffs = dorado, debuffs = el color del estado pero apagado, empate o nada = blanco (sin tinte).
# Manda EL BANDO QUE MAS PESA y no la suma: un envenenado con Fortaleza tiene que leerse como
# una cosa o la otra, no como un marron a medias.
func _tinte_de(n_buff: int, n_debuff: int, col_buff: Color, col_debuff: Color) -> Color:
	if n_buff == n_debuff:
		return Color.WHITE
	if n_buff > n_debuff:
		var dorado: Color = col_buff.lerp(DORADO_BUFF, 0.5)
		return Color.WHITE.lerp(dorado, clampf(0.35 + 0.15 * float(n_buff), 0.0, 0.8))
	var apagado: Color = col_debuff.darkened(0.35)
	apagado.s = minf(apagado.s, 0.65)
	return Color.WHITE.lerp(apagado, clampf(0.4 + 0.1 * float(n_debuff), 0.0, 0.8))


# El catalogo entero traducido a "que efecto lleva cada icono". 'orden' = prioridad cuando hay
# mas estados que emisores: los DoT primero (arder es lo mas urgente de leer), luego el resto.
static func _tabla() -> Dictionary:
	if not _tabla_cache.is_empty():
		return _tabla_cache
	for id in StatusEffects.all_ids():
		var d: Dictionary = StatusEffects.def(id)
		var ico: String = str(d.get("icono", ""))
		if ico == "":
			continue
		# 'familia' = de que hueco compite (uno por familia); 'orden' = quien gana dentro de ella;
		# 'tipo' = con que forma se pinta.
		var familia := ""
		var tipo := ""
		var orden := 99
		var fam_orden := 99
		for fi in FAMILIAS.size():
			var f: Array = FAMILIAS[fi]
			var i: int = (f[2] as Array).find(id)
			if i >= 0:
				familia = String(f[0])
				tipo = String(f[1])
				orden = i
				fam_orden = fi
				break
		_tabla_cache[_clave(ico, d.get("color", Color.WHITE))] = {
			"tipo": tipo, "familia": familia, "orden": orden, "fam_orden": fam_orden,
			"debuff": bool(d.get("debuff", false))}
	return _tabla_cache


# La clave de la tabla: icono Y COLOR, no solo el icono. HAY EMOJIS REPETIDOS en el catalogo --
# 🔥 lo llevan Quemadura y el plato "Fuerza", 🛡 lo llevan Baluarte y el plato "Aguante"-- asi que
# con la clave solo por icono el que se define despues (el plato, que va al final) pisaba al otro
# y Quemadura y Baluarte se quedaban SIN efecto, mudos, sin un solo error por ningun lado.
#
# El color los separa porque cada entrada del catalogo tiene el suyo, y es el mismo que viaja en
# el chip resuelto: la clave se puede reconstruir igual en el espejo, que es donde no hay Ids.
static func _clave(ico: String, col: Color) -> String:
	return "%s|%d" % [ico, col.to_rgba32()]


# CUANTAS DOSIS lleva encima, sacadas de la etiqueta del chip ("🕸x3 2t" -> 3). Se lee del texto y
# no de c.statuses a proposito, por lo mismo que todo lo demas de aqui: en el espejo de
# multijugador no hay motor de estados y la etiqueta ya resuelta es lo unico que llega.
# Los que no apilan no traen la "xN" y valen 1.
static func _stacks_de(etiqueta: String) -> int:
	var i: int = etiqueta.find("x")
	if i < 0:
		return 1
	var n := ""
	var j: int = i + 1
	while j < etiqueta.length() and etiqueta[j] >= "0" and etiqueta[j] <= "9":
		n += etiqueta[j]
		j += 1
	return maxi(1, int(n)) if n != "" else 1
