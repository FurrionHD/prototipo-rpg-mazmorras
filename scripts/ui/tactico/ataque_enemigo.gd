# ============================================================
# LAS HABILIDADES DEL ENEMIGO EN EL MAPA: donde apunta, su carga y lo que lo mueve
# (tema de combat_tactico.gd: combat.turno_mapa.ataque_enemigo; llega a el por _tm)
# ============================================================
extends RefCounted

const Pantalla = preload("res://scripts/ui/combat.gd")
const Mod = preload("res://scripts/ui/combat_tactico.gd")
const _TRegistroGolpe := preload("res://scripts/ui/tactico/registro_golpe.gd")

var _pantalla: Pantalla
var _tm:
	get: return _pantalla.turno_mapa


func _init(pantalla: Pantalla) -> void:
	_pantalla = pantalla


# EN QUIEN LLEVA LA PELEA: el punto sellado con la habilidad de otro humano. No se valida contra
# nada: la huella se rehace aqui con SU posicion sellada y SU alcance, asi que un punto lejisimos
# solo pone el centro en la punta de su arma, que es lo mas lejos que puede caer.
func anotar_apunte(p: Array) -> void:
	_tm._hay_apunte = p.size() >= 2
	_tm.apunte = Vector2(float(p[0]), float(p[1])) if _tm._hay_apunte else Vector2.ZERO
	_tm._hay_apunte_mueve = p.size() >= 4
	_tm.deslices.apunte_mueve = Vector2(float(p[2]), float(p[3])) if _tm._hay_apunte_mueve else Vector2.ZERO

func guardar_carga(c: Combatant, ab: AbilityData) -> void:
	if c == null or not _tm._hay_apunte:
		return
	# (24/11) y el sitio de Escabullirse, si lo eligio: Desaparecer se prepara y sale al volver a la barra.
	_tm.caidos._cargas[c] = [ab, _tm.apunte, _tm.deslices.apunte_mueve if _tm._hay_apunte_mueve else null]
	var f = _tm.formas_golpe.forma_de(ab, c, _tm.apunte)
	_TRegistroGolpe.marca(_tm, c, ab, f)
	var arena: ArenaCombate = _tm._arena()
	if arena != null:
		arena.poner_huella(c, f, ab.forma_nucleo, Mod._THuellasRed.COLOR_CARGA, "mapa")
	_tm.huellas_red._anotar_huella_red(c, Mod._THuellasRed.CLASE_CARGA, f, ab.forma_nucleo)
	# Y se queda con el arma en alto mientras carga (ver _animar).
	var cu: Node2D = _tm.cuerpo_de(c)
	if cu != null:
		_tm.gestos._animar(cu, _tm.gestos._mirada_de(cu), false)


func tiene_carga(c: Combatant) -> bool:
	return _tm.caidos._cargas.has(c)


# Pone el sitio guardado como el apunte de la accion y borra la huella: lo que queda es soltarla.
func recuperar_carga(c: Combatant) -> void:
	var d: Array = _tm.caidos._cargas.get(c, [])
	_TRegistroGolpe.suelto(_tm, c, d)
	_tm.caidos._cargas.erase(c)
	_tm.huellas_red._anotar_huella_red(c, Mod._THuellasRed.CLASE_CARGA, null, 0.0)
	_tm.huellas_red._anotar_huella_red(c, CLASE_PISOTON, null, 0.0)
	var arena: ArenaCombate = _tm._arena()
	if arena != null:
		arena.quitar_huella(c)
		arena.quitar_huella(_tm.formas_golpe._clave_pisoton(c))
	if d.size() >= 2:
		_tm.apunte = d[1]
		_tm._hay_apunte = true
	_tm._hay_apunte_mueve = d.size() >= 3 and d[2] is Vector2   # (las de los enemigos llevan ahi su forma)
	if _tm._hay_apunte_mueve:
		_tm.deslices.apunte_mueve = d[2]


# Si le interrumpen la carga (aturdido) o cae, la huella se va con ella.
func olvidar_carga(c: Combatant) -> void:
	_tm.charcos._presas_carga.erase(c)
	if not _tm.caidos._cargas.has(c):
		return
	_tm.caidos._cargas.erase(c)
	_tm.huellas_red._anotar_huella_red(c, Mod._THuellasRed.CLASE_CARGA, null, 0.0)
	_tm.huellas_red._anotar_huella_red(c, CLASE_PISOTON, null, 0.0)
	var arena: ArenaCombate = _tm._arena()
	if arena != null:
		arena.quitar_huella(c)
		arena.quitar_huella(_tm.formas_golpe._clave_pisoton(c))


# ------------------------------------------------------------
#  LAS HABILIDADES DEL ENEMIGO EN EL MAPA (28/09, empezando por los slimes)
# ------------------------------------------------------------
# Con su forma en la ficha (forma/forma_apunte, como las tuyas) el enemigo APUNTA: busca el sitio o la
# direccion que pilla a MAS de los tuyos a la vez (lo pidio el usuario: "el reventon es el slime
# hinchandose y saltando sobre los personajes: intentara caer sobre varios"). Las CARGADAS eligen el sitio
# al empezar y su huella se queda ROJA en el suelo toda la carga: al soltar cae ahi, y el que se haya
# salido se ha librado. Todo esto corre solo en quien lleva la pelea (la IA es suya); a los espejos les
# llegan la huella de la carga (por el paquete de huellas) y los golpes (por los impactos).

# EL MEJOR SITIO: {punto, n, valor}. Prueba a apuntar a cada uno de los tuyos, al punto medio de cada pareja
# y al centro de todos (lo que importa en un circulo es donde cae), y se queda con el que mas pilla, pesando
# cada uno por lo que le entra (el nucleo cuenta entero, el anillo menos). A igualdad, el que pilla a su
# PRESA ('preferido', el que eligio el sorteo por aggro), y si no el primero: el mismo en todas las maquinas.
# n = 0: desde aqui no pilla a nadie.
# PROVOCADO (04/12, el jefe: "a lo que le provoca, pero pegando a todo lo que pueda; los monstruos no son tontos"): un sitio
# que pilla al que le provoca va SIEMPRE por delante de uno que no, y de esos, el que mas pilla. Si desde aqui no le alcanza,
# a los mas posibles, como sin provocar. Antes la Provocacion solo desempataba: dejaba al tanque por dos que fueran juntos.
const PESO_PROVOCA := 1000.0

func mejor_apunte(e: Combatant, ab: AbilityData, preferido: Combatant = null) -> Dictionary:
	var del_rey = _tm.rey_hab.apunte(e, ab)   # (14/12) el Lanzamiento corto del Rey inmortal, al mas lejano
	if del_rey != null:
		return del_rey
	var vivos: Array = _pantalla._aliados_vivos()
	var pies: Vector2 = _tm.pies_de(e)
	var puntos: Array = []
	for a in vivos:
		puntos.append(_tm.bulto_de(a).get_center())
	var cae_en_un_sitio: bool = int(ab.forma) in [CombatFormas.Tipo.CIRCULO, CombatFormas.Tipo.PUNTO] \
		and int(ab.forma_apunte) != CombatFormas.Apunte.ALREDEDOR
	if cae_en_un_sitio and vivos.size() > 1:
		var suma := Vector2.ZERO
		for i in puntos.size():
			suma += puntos[i]
			for j in range(i + 1, puntos.size()):
				puntos.append(((puntos[i] as Vector2) + (puntos[j] as Vector2)) * 0.5)
		if vivos.size() > 2:
			puntos.append(suma / float(vivos.size()))
	# SIN NADIE A TIRO, hacia quien iba a por el (o el mas cercano de los tuyos), lo mas lejos que llegue: la forma se
	# recorta a su alcance. Antes era un pixel a la derecha de sus pies y el Reventon que no pillaba a nadie botaba en el
	# sitio (29/10, el jefe: "debe saltar igual y llegar a su sitio").
	var hacia: Vector2 = pies + Vector2.RIGHT
	if preferido != null and preferido.is_alive() and _tm.cuerpo_de(preferido) != null:
		hacia = _tm.bulto_de(preferido).get_center()
	elif not puntos.is_empty():
		hacia = puntos[0]
		for i in vivos.size():
			if (puntos[i] as Vector2).distance_squared_to(pies) < hacia.distance_squared_to(pies):
				hacia = puntos[i]
	var prov: Combatant = _pantalla.objetivos.provocador_de(e)
	var mejor: Dictionary = {"punto": hacia, "n": 0, "valor": 0.0}
	for p in puntos:
		var rep: Array = _tm.formas_golpe._reparto_en(ab, e, _tm.formas_golpe.forma_de(ab, e, p))
		if rep.is_empty():
			continue
		var valor: float = 0.0
		for d in rep:
			valor += float(d["escala"])
			if d["c"] == preferido:
				valor += 0.001
			if prov != null and d["c"] == prov:
				valor += PESO_PROVOCA
		if valor > float(mejor["valor"]) + 0.0001:
			mejor = {"punto": p, "n": rep.size(), "valor": valor}
	return mejor


# ¿Puede usar 'ab' en el mapa este turno? Con huella, si desde aqui pilla a alguien; sin huella, si tiene a
# quien pegar ('obj', ya filtrado por alcance) o si es de las que solo se echa encima (la Ignicion).
func sirve_en_mapa(e: Combatant, ab: AbilityData, obj: Combatant) -> bool:
	# (14/12) EL SEÑOR DEL LABERINTO: la Encerrona y los Pasillos miran lo suyo; el Pisoton, en su pasillo, por las bocas.
	if ab.muro_hab == 1 or ab.muro_hab == 2:
		return _tm.muros_hab.sirve(e, ab)
	ab = _tm.muros_hab.sustituir(e, ab, false)
	var rey = _tm.rey_hab.sirve(e, ab)   # (14/12) los Anillos del Rey inmortal
	if rey != null:
		return rey
	# (06/10, el abisal) LA CONSTELACION, si tiene estrellas y algun rayo pilla a alguien; LA MIRADA, siempre (no falla).
	if ab.constelacion:
		return _tm.charcos.constelacion_pilla(e, ab)
	if ab.mirada:
		return not _pantalla._aliados_vivos().is_empty()
	# (07/10) EL DECRETO del Rey tirano: no hace falta tener a nadie a tiro (es una orden).
	if ab.decreto_turnos > 0:
		return not _pantalla._aliados_vivos().is_empty()
	if _tm.formas_golpe.usa_huella(ab):
		return int(mejor_apunte(e, ab, obj)["n"]) > 0
	return obj != null or solo_a_si_mismo(ab)


static func solo_a_si_mismo(ab: AbilityData) -> bool:
	if ab == null or ab.dano_mult > 0.0 or ab.invoca_cantidad > 0:
		return false
	for a in ab.efectos:
		if a.en_objetivo:
			return false
	return true

func forma_para_soltar(e: Combatant, ab: AbilityData, preferido: Combatant = null) -> RefCounted:
	var f = null
	var d: Array = _tm.caidos._cargas.get(e, [])
	var presa = _tm.charcos._presas_carga.get(e)
	if presa != null and d.size() >= 1 and d[0] == ab:
		# EL ENSARTE sale hacia donde este su presa AHORA (si sigue en pie; si no, a lo mejor que tenga).
		olvidar_carga(e)
		var hacia: Vector2 = _tm.bulto_de(presa).get_center() if (presa as Combatant).is_alive() \
			else mejor_apunte(e, ab, preferido)["punto"]
		f = _tm.formas_golpe.forma_de(ab, e, hacia)
	elif d.size() >= 3 and d[0] == ab and d[2] != null:
		f = d[2]
		olvidar_carga(e)
	else:
		f = _tm.formas_golpe.forma_de(ab, e, mejor_apunte(e, ab, preferido)["punto"])
	_tm.tirones.ultima_forma_enemigo = f
	_encarar(e, f.centro_util())
	return f


# A quien le cae y con cuanto: [{c, escala}], el primero el principal (el mas cercano al centro).
func reparto_enemigo(e: Combatant, ab: AbilityData, preferido: Combatant = null) -> Array:
	return _tm.formas_golpe._reparto_en(ab, e, forma_para_soltar(e, ab, preferido))


# LO QUE MUEVE AL ENEMIGO su habilidad, con la huella que acaba de soltar (forma_para_soltar):
#   salta   el Reventon, el Aplastamiento: por el aire hasta el centro del circulo (sin caer encima de nadie)
#   carga   el Placaje, la Presion: embiste por su linea hasta pegarse al primero que pilla (sin nadie, al final)
# Lo decide quien lleva la pelea y sale con el gesto, como el paso del estoque (pedir_desliz).
const T_SALTO_BICHO := 0.4
const T_EMBESTIDA_BICHO := 0.2
var _por_la_espalda: Dictionary = {}   # Combatant (el que salta a la espalda) -> su presa, si cayo detras de ella

# ¿'e' le pega a 't' POR LA ESPALDA con su ultimo salto? (AbilityData.extra_espalda)
# (01/12) Al que esta DERRIBADO (boca abajo en el suelo) todo le entra por la espalda.
func por_la_espalda(e: Combatant, t: Combatant) -> bool:
	return _por_la_espalda.get(e) == t or (t != null and t.has_status(StatusEffects.Id.DERRIBADO))

# (09/11) ¿El PASO de tu personaje florecido le pone a 'obj' a tiro de su arma? Con arco desde donde esta (dispara y luego
# salta); cuerpo a cuerpo, contando lo que da el paso (forma_rango).
func paso_llega(e: Combatant, ab: AbilityData, obj: Combatant) -> bool:
	if obj == null or not obj.is_alive() or _tm.cuerpo_de(e) == null:
		return false
	var r: Rect2 = _tm.bulto_de(obj)
	var p: Vector2 = _tm.pies_de(e)
	var cerca := Vector2(clampf(p.x, r.position.x, r.end.x), clampf(p.y, r.position.y, r.end.y))
	var hueco: float = p.distance_to(cerca) - _tm.radio_pisa(e)
	return hueco <= _tm.alcance_de(e) + (0.0 if e.a_distancia else ab.forma_rango)


func mover_enemigo(e: Combatant, ab: AbilityData, lista: Array, golpes: int) -> void:
	var f = _tm.tirones.ultima_forma_enemigo
	if f == null or _tm.cuerpo_de(e) == null or _pantalla._espejo:
		return
	var hasta: Vector2 = _tm.pos_de(e)
	var dur: float = T_EMBESTIDA_BICHO
	var arco: float = 0.0
	_por_la_espalda.erase(e)
	var modo_paso: int = -1
	# (09/11) TU PERSONAJE FLORECIDO usa estas mismas: el Oportunista (salto_espalda sin 'salta') salta como el Mordisco a
	# traicion, y la Danza de acero (avance) cruza su linea como la que recorre.
	if ab.salta or ab.salto_espalda:
		hasta = _tm.deslices._sitio_libre_hacia(e, f.centro)
		if ab.cae_encima:
			var caida: Dictionary = preload("res://scripts/ui/tactico/caer_encima.gd").plan(_tm, e, f.centro)
			if not caida.is_empty():
				hasta = caida["hasta"]
				for o in caida["apartar"]:
					_tm.tirones.pedir_desplazar(o, e, caida["apartar"][o])
		# A LA ESPALDA (30/10, el Mordisco a traicion): cae detras de su presa, del otro lado de donde venia.
		if ab.salto_espalda and not lista.is_empty():
			var presa: Combatant = lista[0]["c"]
			var p = _tm.deslices.sitio_a_la_espalda(e, presa, e)
			if p != null:
				var de_donde: Vector2 = (_tm.pies_de(presa) - _tm.pies_de(e)).normalized()
				hasta = p
				# Por la espalda de verdad si ha caido en la mitad de atras (sin sitio detras, el abanico le abre a un lado).
				if ((p as Vector2) + _tm.deslices._bajo_de(e) - _tm.pies_de(presa)).normalized().dot(de_donde) > 0.5:
					_por_la_espalda[e] = presa
		dur = T_SALTO_BICHO
		arco = Mod._TDibujos.ALTO_SALTO_BICHO * clampf(_tm.radio_pisa(e) / 10.0, 1.0, 2.5)   # el Rey salta mas alto
	elif ab.paso:
		# (09/11) EL PASO de tu personaje florecido: el Paso ligero le planta junto a su presa y le pega; el Salto atras
		# (arco, ballesta) dispara y despues salta hacia atras, lejos de ella, lo que deje su rango.
		if lista.is_empty():
			return
		var presa_p: Combatant = lista[0]["c"]
		var hacia_p: Vector2 = _tm.pies_de(presa_p) - _tm.pies_de(e)
		var dir_p: Vector2 = hacia_p.normalized() if hacia_p.length() > 0.5 else Vector2.DOWN
		if e.a_distancia:
			hasta = _tm.deslices._sitio_libre_hacia(e, _tm.pies_de(e) - dir_p * maxf(ab.forma_rango, 20.0))
			modo_paso = Mod.Desliz.TRAS
		else:
			# lo justo para quedar pegado a ella, sin pasar de lo que da el paso
			var avanza: float = clampf(hacia_p.length() - _tm.radio_pisa(presa_p) - _tm.radio_pisa(e) - 4.0, 0.0, ab.forma_rango)
			hasta = _tm.deslices._sitio_libre_hacia(e, _tm.pies_de(e) + dir_p * avanza)
	elif (ab.carga or ab.recorre or ab.avance) and f.tipo == CombatFormas.Tipo.LINEA:
		# LAS EMBESTIDAS RECORREN SU LINEA ENTERA (10/10, el jefe: "se desplazara de todas formas aunque no haya nadie
		# dentro"): con el frente hasta el final de la raya (la linea sale del borde de su cuerpo: sus pies + el largo),
		# sin acabar encima de nadie. A los que cruza les llega el golpe cuando su frente les pasa (SueloRoto.V_EMBESTIDA).
		var fin: Vector2 = _tm.pies_de(e) + f.dir * f.largo if ab.carga else f.origen + f.dir * f.largo
		# El primero que se cruza (el mas cercano a sus pies).
		var v: Combatant = null
		for d in lista:
			if v == null or _tm.pies_de(d["c"]).distance_squared_to(f.origen) < _tm.pies_de(v).distance_squared_to(f.origen):
				v = d["c"]
		# Solo se para en alguien la de UN objetivo (forma_solo_primero: el Ensarte de la segadora, la Yugular del rey rata;
		# "las de enemigos pequeños si que se pueden quedar para 1 objetivo").
		if v != null and ab.forma_solo_primero and not ab.atraviesa and not ab.recorre and not ab.avance:
			# EL ENSARTE se para con la CABEZA delante de su presa, no con los pies: la segadora es larga y con su
			# radio de pisada acababa con los brazos encima de ella (30/09). Su frente real, como los conos.
			if _tm._marcado(e):
				# CON LOS CUERPOS MARCADOS (09/10): se para cuando SU caja toca la de su presa (los dos bordes en esa direccion).
				var mio: float = _tm.formas_golpe._hasta_el_borde(_tm.pies_de(e), f.dir, _tm.bulto_de(e))
				var suyo: float = _tm.formas_golpe._hasta_el_borde(_tm.pies_de(v), -f.dir, _tm.bulto_de(v))
				fin = _tm.pies_de(v) - f.dir * (suyo + mio + 2.0)
			else:
				var delante: float = _tm.radio_pisa(e)
				if ab.carga_persigue:
					delante = maxf(delante, _tm.formas_golpe.frente_dibujo(_tm.cuerpo_de(e), _tm.pies_de(e), f.dir))
				fin = _tm.pies_de(v) - f.dir * (maxf(_tm.radio_pisa(v), 8.0) + delante)
		# LA QUE RECORRE (la Oleada de patas): hasta el final, a lo que tarda en cruzar (InsectoAire.T_OLEADA).
		if ab.recorre:
			dur = InsectoAire.T_OLEADA
		# Los que cruza y aparta de su raya no le paran: para cuando llega al final ya no estan ahi.
		var apartados: Array = []
		if ab.carga and ab.aparta_lados > 0.0 and not ab.forma_solo_primero:
			for d2 in lista:
				var o: Combatant = d2["c"]
				# (al que no se le puede mover, si: el imparable, el enraizado, y el que tiene pared a los dos lados)
				if not o.imparable and not o.enraizado() and not o.enroscado() 						and _tm.tirones._cabe_apartado(o, _tm.tirones._apartado_de(o, e, ab.aparta_lados, true)):
					apartados.append(o)
		hasta = _tm.deslices._sitio_libre_hacia(e, fin, apartados)
		# LA EMBESTIDA va a SueloRoto.V_EMBESTIDA, pareja, y arranca cuando pega (Desliz.EMBISTE).
		if ab.carga:
			dur = maxf(hasta.distance_to(_tm.pos_de(e)) / SueloRoto.V_EMBESTIDA, SueloRoto.T_EMBESTIDA_MIN)
	else:
		return
	# El salto se ve aunque caiga casi en el sitio (los tuyos le tapan el hueco): bota en el aire.
	if hasta.distance_to(_tm.pos_de(e)) < 2.0 and not (ab.salta or ab.salto_espalda):
		return
	var desde: Vector2 = _tm.pos_de(e)
	_tm.deslices.pedir_desliz(e, hasta, modo_paso if modo_paso >= 0 else (Mod.Desliz.EMBISTE if ab.carga and not ab.salta else Mod.Desliz.ANTES),
		maxi(1, golpes), dur, arco)
	# PICA Y SE VA (el Picado del chillon, 30/09): acabados los golpes, de otro salto a donde estaba.
	if ab.vuelve:
		_tm.deslices.pedir_desliz(e, desde, Mod.Desliz.TRAS, maxi(1, golpes), dur, arco)


# EMPIEZA A CARGAR: elige el sitio YA y lo deja pintado en ROJO hasta que suelte.
func guardar_carga_enemigo(e: Combatant, ab: AbilityData, preferido: Combatant = null) -> void:
	# LA QUE PERSIGUE (el Ensarte): no hay sitio fijo, hay PRESA. Se le marca a ella y la marca la sigue.
	if ab.carga_persigue:
		var presa: Combatant = _tm.agarres._presa_ensarte(e, ab)
		if presa != null:
			_tm.charcos._presas_carga[e] = presa
			_tm.caidos._cargas[e] = [ab, _tm.pies_de(presa), null]
			_tm.agarres._marcar_presa(e, presa)
			_encarar(e, _tm.pies_de(presa))
			return
	var f = _tm.formas_golpe.forma_de(ab, e, mejor_apunte(e, ab, preferido)["punto"])
	_tm.caidos._cargas[e] = [ab, f.centro, f]
	var arena: ArenaCombate = _tm._arena()
	if arena != null:
		arena.poner_huella(e, f, ab.forma_nucleo, Mod._THuellasRed.COLOR_ENEMIGO, "enemigos")
	_tm.huellas_red._anotar_huella_red(e, Mod._THuellasRed.CLASE_CARGA, f, ab.forma_nucleo)
	var pis = _tm.formas_golpe.pisoton_de(ab, f)
	if pis != null:
		if arena != null:
			arena.poner_huella(_tm.formas_golpe._clave_pisoton(e), pis, 0.0, Mod._THuellasRed.COLOR_ENEMIGO, "enemigos")
		_tm.huellas_red._anotar_huella_red(e, CLASE_PISOTON, pis, 0.0)
	_encarar(e, f.centro_util())


# Se gira hacia donde va a soltar, y se lo cuenta al dueño del bicho si es de otra maquina.
# SE GIRA A MIRAR HACIA 'dir' justo antes de su gesto (12/10, ver combat_figuras._on_gesto_iniciado). En CADA maquina,
# con la direccion que saca su propio CombatFX: no hace falta mandar nada por red. Sin direccion (gestos sin victima,
# como un grito al aire), no se toca.
func encarar_hacia(c: Combatant, dir: Vector2) -> void:
	if c == null or dir.length() < 0.5:
		return
	var cu: Node2D = _tm.cuerpo_de(c)
	if cu == null or cu.has_meta(Mod._TCaidos.MARCA_CAIDO):
		return
	_tm.gestos._animar(cu, dir, false)


func _encarar(e: Combatant, p: Vector2) -> void:
	var cu: Node2D = _tm.cuerpo_de(e)
	if cu == null or p.distance_squared_to(cu.global_position) < 1.0:
		return
	_tm.gestos._animar(cu, p - cu.global_position, false)


# DE DONDE SALE lo que un enemigo lanza a un CIRCULO (la Telaraña vuela desde la araña): el circulo no guarda su origen
# y por red solo viaja el centro, asi que en su 'ancho' (que el circulo no usa) va lo lejos que esta de el, hacia atras
# por su 'dir' (como los hechizos, forma_hechizo). Solo para los efectos que lo leen (InsectoAire).
func desde_quien_lanza(e: Combatant, f) -> void:
	if f != null and f.tipo == CombatFormas.Tipo.CIRCULO:
		f.ancho = roundf(_tm.pies_de(e).distance_to(f.centro) * 16.0) / 16.0
const CLASE_PISOTON := 4    # el circulo del final de una carga que atraviesa (AbilityData.pisoton_final)
