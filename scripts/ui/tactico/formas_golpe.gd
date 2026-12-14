# ============================================================
# LAS FORMAS DE LAS HABILIDADES y a quien pillan
# (tema de combat_tactico.gd: combat.turno_mapa.formas_golpe; llega a el por _tm)
# ============================================================
extends RefCounted

const Pantalla = preload("res://scripts/ui/combat.gd")
const Mod = preload("res://scripts/ui/combat_tactico.gd")

var _pantalla: Pantalla
var _tm:
	get: return _pantalla.turno_mapa


func _init(pantalla: Pantalla) -> void:
	_pantalla = pantalla


# Donde arrancan los conos y las lineas de un enemigo: esta fraccion de su frente (ver forma_de).
const FRENTE_METIDO := 0.85


# ¿Esta habilidad se resuelve con su huella del mapa?
func usa_huella(ab: AbilityData) -> bool:
	return ab != null and int(ab.forma_apunte) >= 0 and int(ab.forma) >= 0


# La forma de 'ab' lanzada por 'c' hacia 'hacia', desde SUS PIES y con 'c' donde la PELEA dice.
func forma_de(ab: AbilityData, c: Combatant, hacia: Vector2) -> RefCounted:
	var f
	if _pantalla._enemies.has(c) and _tm._marcado(c):
		var cu0: Node2D = _tm.cuerpo_de(c)
		var ref: Rect2 = ancho_de_dibujo(cu0) if (cu0.get("data") as EnemyData).golpe_ancho_dibujo else _tm.bulto_de(c)
		f = forma_enemigo(ab, _tm.pies_de(c), _tm.bulto_de(c), ref, _tm.alcance_de(c), hacia)
	else:
		var pisa: float = _tm.radio_pisa(c)
		var sale: float = 0.0
		# UN ENEMIGO SIN MARCAR golpea desde el FRENTE de su dibujo hacia alli (frente_dibujo): de ahi salen sus conos y
		# lineas (un pelo metidos bajo el morro) y de ahi se cuenta su alcance.
		if _pantalla._enemies.has(c):
			var frente: float = frente_dibujo(_tm.cuerpo_de(c), _tm.pies_de(c), hacia - _tm.pies_de(c))
			pisa = maxf(pisa, frente)
			sale = frente * FRENTE_METIDO
		var pies0: Vector2 = _tm.pies_de(c)
		# ENTRAR BAILANDO (24/11, Rafaga): la huella sale de donde acabas tras acercarte (ver pies_tras_acercarse).
		if ab.acercarse > 0.0 and not _pantalla._enemies.has(c):
			pies0 = _tm.deslices.pies_tras_acercarse(ab, c, hacia)
			if hacia.distance_to(pies0) < 1.0:
				hacia = pies0 + (hacia - _tm.pies_de(c)).normalized()
		f = CombatFormas.de_habilidad_mapa(ab, pies0, pisa, _tm.alcance_de(c), hacia, sale)
	if ab.muro_hab == 4:
		f = _tm.muros_hab.forma_encauzada(c)   # (14/12) el Pisoton encauzado: a lo largo de su pasillo
	if ab.rey_hab > 0:
		f = _tm.rey_hab.forma(ab, c, hacia, f)   # (14/12) el Rey inmortal: sus circulos, con su medida exacta
	_tm.muros.recortar_forma(f, _tm.pies_de(c))   # (14/12) lo que apuntas choca con los muros de la pelea
	# A DISTANCIA (arco, ballesta): la linea se para en la PARED, como el disparo del basico.
	if c.a_distancia and f.tipo == CombatFormas.Tipo.LINEA:
		var hasta_pared: float = _tm.disparos._largo_hasta_pared(f.origen, f.dir, f.largo)
		if hasta_pared < f.largo:
			f.largo = hasta_pared
			f.radio = hasta_pared
			f.centro = f.origen + f.dir * hasta_pared * 0.5
	# EL PASO y EL AVANCE enseñan lo que va a pasar de verdad: el circulo donde acabas y la linea hasta
	# donde llegas (recortados por pared, borde o un cuerpo en el sitio).
	if ab.paso:
		f.centro = _tm.deslices._sitio_libre_hacia(c, f.centro) + Vector2(0.0, PoseJugador.PIES_BAJO_NODO)
	elif ab.avance and f.tipo == CombatFormas.Tipo.LINEA:
		# (25/11, el jefe) LA DANZA PEGA ENTERA: su linea solo la cortan la pared y el borde, no los cuerpos (con un grupo
		# apiñado no habia sitio libre al final, la linea se quedaba en 0 y no pegaba a nadie). Donde ACABAS va aparte
		# (fin_avance: detras del grupo si cabes).
		var fin: Vector2 = _tm.deslices._tope_suelo(c, _tm.pos_de(c), f.origen + f.dir * f.largo - _tm.deslices._bajo_de(c)) + _tm.deslices._bajo_de(c)
		f.largo = maxf(0.0, (fin - f.origen).dot(f.dir))
		f.radio = f.largo   # lo que leen la red y el compas (SueloRoto)
		f.centro = f.origen + f.dir * f.largo * 0.5
	return f


# EL ANCHO DE SU DIBUJO DE FRENTE (el minotauro): un cuadrado de ese lado, para que su golpe mida eso hacia donde vaya. El
# alto del dibujo no vale: mirando de lado es profundidad de pantalla, no anchura en el suelo.
static func ancho_de_dibujo(cuerpo: Node2D) -> Rect2:
	var w: float = rect_dibujo(cuerpo, &"idle_0").size.x
	return Rect2(0, 0, w, w)


# LA HUELLA DE UN ENEMIGO CON SU CUERPO MARCADO (09/10, el jefe), en UN sitio: la usan la pelea (forma_de) y la lamina
# de golpes (tools/lamina_golpes_enemigos). 'pies' = su centro (el puntito azul), 'caja' = su cuerpo, 'ref' = lo que
# mide de ancho su golpe (su cuerpo; el dibujo en el minotauro), 'alcance' = el marcado.
#   - Sale del BORDE de su cuerpo hacia alli ("empieza desde su cabeza, ninguna logica").
#   - Una LINEA suya (embestidas) mide por lo menos su ancho ("no cubre la anchura de su cuerpo").
#   - Lo que lanza ALREDEDOR de si empieza en su borde y los anillos se cuentan desde ahi ("si no, nunca va a golpear").
#   - El alcance ya va de su centro a la raya: no se le suma lo que pisa. Y ninguna llega menos que el basico.
static func forma_enemigo(ab: AbilityData, pies: Vector2, caja: Rect2, ref: Rect2, alcance: float, hacia: Vector2):
	var d0: Vector2 = (hacia - pies).normalized() if hacia.distance_squared_to(pies) > 0.0001 else Vector2.DOWN
	var sale: float = _hasta_el_borde(pies, d0, caja)
	var f = CombatFormas.de_habilidad_mapa(ab, pies, 0.0, alcance, hacia, sale)
	# NUNCA MAS CORTA QUE SU BASICO (09/10, el jefe sobre el Barrido de hacha del minotauro): un cono o una linea suya
	# llega por lo menos hasta donde llega su golpe normal (la raya azul, su alcance desde el centro).
	if f.tipo == CombatFormas.Tipo.CONO and sale + f.radio < alcance:
		f.radio = alcance - sale
	elif f.tipo == CombatFormas.Tipo.LINEA and sale + f.largo < alcance:
		f.largo = alcance - sale
		f.radio = f.largo
		f.centro = f.origen + f.dir * f.largo * 0.5
	if f.tipo == CombatFormas.Tipo.LINEA:
		f.ancho = maxf(f.ancho, absf(d0.y) * ref.size.x + absf(d0.x) * ref.size.y)
	if f.tipo == CombatFormas.Tipo.CIRCULO and int(ab.forma_apunte) == CombatFormas.Apunte.ALREDEDOR:
		var borde: float = maxf(caja.size.x, caja.size.y) * 0.5
		f.radio += borde
		f.dentro = borde
	return f


# De 'p' (dentro de 'r') hasta el borde de 'r' en la direccion 'd'.
static func _hasta_el_borde(p: Vector2, d: Vector2, r: Rect2) -> float:
	var tx: float = INF
	var ty: float = INF
	if absf(d.x) > 0.0001:
		tx = ((r.end.x if d.x > 0.0 else r.position.x) - p.x) / d.x
	if absf(d.y) > 0.0001:
		ty = ((r.end.y if d.y > 0.0 else r.position.y) - p.y) / d.y
	return maxf(0.0, minf(tx, ty))


# A QUIEN PEGA y con cuanto: [{c, escala}], sin tope (en el mapa le da a todo lo que la huella toque:
# el cuerpo de cada uno tal como se ve, ver bulto_de). Con NUCLEO, los que el nucleo toca van al daño entero y
# el resto a area_secundario; un cono con TRAMOS baja forma_tramo_baja por tramo; si no, todos a
# forma_escala (1.0 = entero). Ordenados por cercania
# al centro y, a igualdad, por indice en _enemies: el mismo orden en todas las maquinas. Vacio =
# golpea el suelo.
func reparto_habilidad(ab: AbilityData, c: Combatant) -> Array:
	var out: Array = []
	if not _tm._hay_apunte:
		return out
	if ab.paso:
		var plan: Dictionary = _tm.deslices.plan_paso(ab, c)
		if plan["v"] != null:
			out.append({"c": plan["v"], "escala": 1.0})
			# (03/12) DOS CUERDAS (Salto atras): y al segundo mas cercano que tenga a tiro desde el mismo sitio.
			if ab.paso_dos:
				var dos: Combatant = _tm.deslices._mas_cercano_al_alcance(c, _tm.pies_de(c) if int(plan["modo"]) == Mod.Desliz.TRAS \
					else Vector2(plan["hasta"]) + Vector2(0.0, PoseJugador.PIES_BAJO_NODO), plan["v"])
				if dos != null:
					out.append({"c": dos, "escala": 1.0})
		# (25/11) PASAR CORTANDO: los que cruzas, un corte (su escala).
		if ab.corte_al_pasar > 0.0:
			for e in _tm.deslices.cruzados_paso(c, Vector2(plan["hasta"]) + _tm.deslices._bajo_de(c), plan["v"]):
				out.append({"c": e, "escala": ab.corte_al_pasar})
		return out
	if ab.forma_a_aliados:
		return out   # lo que pilla son de los tuyos: ver aliados_de_huella
	out = _reparto_en(ab, c, forma_de(ab, c, _tm.apunte))
	# (25/11) CADENA NERVIOSA (Punzada): salta al mas cercano al primero, con su escala.
	if ab.salto_cadena > 0.0 and not out.is_empty():
		var sig: Combatant = salto_de_cadena(out[0]["c"], out.map(func(o): return o["c"]))
		if sig != null:
			out.append({"c": sig, "escala": ab.salto_cadena})
	return out


# (25/11) CADENA NERVIOSA: el enemigo vivo mas cercano a 'de' (de cuerpo a cuerpo), sin los de 'menos', hasta CADENA_RADIO.
const CADENA_RADIO := 90.0

func salto_de_cadena(de: Combatant, menos: Array) -> Combatant:
	if de == null or _tm.cuerpo_de(de) == null:
		return null
	var mejor: Combatant = null
	var d_mejor: float = CADENA_RADIO
	for e in _pantalla._vivos():
		if menos.has(e) or e.no_elegible() or _tm.cuerpo_de(e) == null:
			continue
		var d: float = _tm.hueco_entre(de, e)
		if d <= d_mejor:
			d_mejor = d
			mejor = e
	return mejor


# EL ESCUDAZO de la Guardia rota (AbilityData.forma_escudo_largo): a quien le cae, con la misma regla.
func reparto_escudazo(ab: AbilityData, c: Combatant) -> Array:
	if not _tm._hay_apunte or ab.forma_escudo_largo <= 0.0:
		return []
	# (26/11) en la carga (Arrollar) el escudo pilla a TODOS los de su linea, aunque la estocada vaya solo al primero
	return _reparto_en(ab, c, forma_escudazo(ab, c, _tm.apunte), ab.carga)


# La LINEA del escudazo: sale de tus pies hacia donde apuntas, y su ancho lo pone tu escudo.
func forma_escudazo(ab: AbilityData, c: Combatant, hacia: Vector2) -> RefCounted:
	var f = forma_de(ab, c, hacia)
	var tam: int = clampi(c.fx_escudo, 0, ShieldData.ANCHO_ESCUDAZO.size() - 1)
	# (26/11) EN UNA CARGA (Arrollar, del Avance cubierto) el escudo va delante TODA la carrera: su linea es la de la carga
	# y esto de mas.
	var largo: float = ab.forma_escudo_largo + (f.largo if ab.carga and f.tipo == CombatFormas.Tipo.LINEA else 0.0)
	return CombatFormas.linea(_tm.pies_de(c), f.dir, largo, float(ShieldData.ANCHO_ESCUDAZO[tam]))


# LOS TUYOS QUE PILLA LA HUELLA (AbilityData.forma_a_aliados), del mas cercano al centro al mas lejano, y a
# igualdad por su sitio en _aliados (el mismo orden en todas las maquinas). Con el lanzador si queda dentro,
# salvo que la habilidad no valga sobre uno mismo (el Muro).
# (09/11) LOS APOYOS DE TU PERSONAJE FLORECIDO a SU bando (los bichos): a quien le caeria su huella apuntando a cada uno
# de ellos, y se queda con la mejor. De UNO (Égida, Chispa, Purificar): el que mas lo necesita (para limpiar, el de mas
# estados malos; si no, el de menos vida en proporcion), si le llega. De GRUPO (Grito de aliento, Viento limpio): donde pille
# a mas. Devuelve los de la huella, el principal el primero ([] = no hay a quien ayudar).
func apoyo_de_enemigo(e: Combatant, ab: AbilityData) -> Array:
	var suyos: Array = _pantalla._enemies.filter(func(o: Combatant) -> bool:
		return o.is_alive() and not (ab.excluye_al_lanzador() and o == e))
	if suyos.is_empty():
		return []
	var de_uno: bool = ab.objetivo_aliado == AbilityData.Objetivo.ALIADO
	var mejor: Array = []
	var nota_mejor: float = -INF
	for apunta in suyos:
		var f = forma_de(ab, e, _tm.bulto_de(apunta).get_center())
		var dentro: Array = []
		for o in suyos:
			if f.toca(_tm.bulto_de(o)):
				dentro.append({"c": o, "d": _tm.bulto_de(o).get_center().distance_squared_to(f.centro_util()),
					"i": _pantalla._enemies.find(o)})
		dentro.sort_custom(func(x, y):
			if is_equal_approx(float(x["d"]), float(y["d"])):
				return int(x["i"]) < int(y["i"])
			return float(x["d"]) < float(y["d"]))
		var lista: Array = dentro.map(func(x): return x["c"])
		if de_uno:
			if not lista.has(apunta):
				continue
			lista.erase(apunta)
			lista.push_front(apunta)
		if lista.is_empty():
			continue
		var nota: float = float(lista.size())
		if de_uno:
			nota = float(apunta.debuffs_count()) if ab.limpia_debuffs > 0 \
				else 1.0 - apunta.current_hp / maxf(1.0, apunta.max_hp)
		if nota > nota_mejor:
			nota_mejor = nota
			mejor = lista
	# Para limpiar hace falta alguien con algo que limpiar.
	if ab.limpia_debuffs > 0 and not mejor.any(func(o): return (o as Combatant).debuffs_count() > 0):
		return []
	return mejor


func aliados_de_huella(ab: AbilityData, c: Combatant) -> Array:
	if not _tm._hay_apunte:
		return []
	var f = forma_de(ab, c, _tm.apunte)
	var lista: Array = []
	for al in _pantalla._aliados_vivos():
		if ab.excluye_al_lanzador() and al == c:
			continue
		var r: Rect2 = _tm.bulto_de(al)
		if not f.toca(r):
			continue
		lista.append({"c": al, "d": r.get_center().distance_squared_to(f.centro_util()),
			"i": _pantalla._aliados.find(al)})
	lista.sort_custom(func(x, y):
		if is_equal_approx(float(x["d"]), float(y["d"])):
			return int(x["i"]) < int(y["i"])
		return float(x["d"]) < float(y["d"]))
	return lista.map(func(x): return x["c"])


# A quien pilla la forma 'f' que lanza 'c': los del OTRO bando. Si la lanza un enemigo, los tuyos (ver
# LAS HABILIDADES DEL ENEMIGO); el orden de desempate, su sitio en su lista, igual en todas las maquinas.
func _reparto_en(ab: AbilityData, c: Combatant, f, todos: bool = false) -> Array:
	var out: Array = []
	var nucleo = CombatFormas.circulo(f.centro, ab.forma_nucleo) if ab.forma_nucleo > 0.0 else null
	var lista: Array = []
	var de_enemigo: bool = _pantalla._enemies.has(c)
	var bando: Array = _pantalla._enemies if not de_enemigo else _pantalla._aliados
	for e in (_pantalla._vivos() if not de_enemigo else _pantalla._aliados_vivos()):
		var r: Rect2 = _tm.bulto_de(e)
		if not (_tm.muros.toca_entidad(f, e) if e.es_muro else f.toca(r)):
			continue   # (14/12) al trozo de muro le toca lo que toque su SEGMENTO, no su caja
		if not _tm.muros.ve(c, e):
			continue   # (14/12) un area solo pega a quien VE el que la lanza (los muros de la pelea)
		var esc: float = ab.forma_escala
		if nucleo != null:
			esc = 1.0 if nucleo.toca(r) else ab.area_secundario
		elif f.tramos > 1 and ab.tramo_cerca > 0.0:
			# (02/12) TRAMO EXTRA (Onda expansiva): el primero, pegado a ti, pega tramo_cerca; los demas, como antes.
			var t_c: int = f.tramo_de(r)
			esc = ab.tramo_cerca if t_c == 0 else maxf(0.0, ab.forma_escala - ab.forma_tramo_baja * float(t_c - 1))
		elif f.tramos > 1:
			# El cono a TROZOS (la Onda): cada tramo mas lejos, forma_tramo_baja menos.
			esc = maxf(0.0, ab.forma_escala - ab.forma_tramo_baja * float(f.tramo_de(r)))
		# EN ABANICO (el Vendaval de cortes): una por linea que le toque; donde se cruzan, varias.
		if f.abanico > 1 and ab.rey_hab == 0:   # (los Espectros no se suman donde se juntan: uno por cabeza)
			esc *= float(f.veces(r))
		# SOLO AL PRIMERO: manda lo cerca que este de quien pega, no del centro de la huella. Y en el
		# AVANCE tambien: los golpes caen en el orden en que te los cruzas.
		# (El IMAN de un circulo, huella_apunte_hechizo: al mas cercano al CENTRO.)
		var iman_circulo: bool = f.tipo == CombatFormas.Tipo.CIRCULO and ab.has_meta(&"iman")
		var ref: Vector2 = _tm.pies_de(c) if (ab.forma_solo_primero and not iman_circulo) or ab.avance or ab.atraviesa or ab.carga 			else f.centro_util()
		lista.append({"c": e, "escala": esc, "d": r.get_center().distance_squared_to(ref),
			"i": bando.find(e)})
	lista.sort_custom(func(x, y):
		if is_equal_approx(float(x["d"]), float(y["d"])):
			return int(x["i"]) < int(y["i"])
		return float(x["d"]) < float(y["d"]))
	if ab.forma_solo_primero and lista.size() > 1 and not todos:
		lista = lista.slice(0, 1)
	# (02/12) EL BARRIDO (Molinete, Segar; memoria area-golpea-a-todos): pega a todos los de dentro, pero cuantos mas pilla, menos
	# a cada uno (x area_falloff por cada uno de mas). Antes en el mapa no se aplicaba (solo en la fila). Solo lo tuyo.
	if not de_enemigo and ab.area_modo == AbilityData.AreaModo.BARRIDO and lista.size() > 1:
		var caida: float = pow(ab.area_falloff, float(lista.size() - 1))
		for d in lista:
			d["escala"] = float(d["escala"]) * caida
	# (25/11) ENSARTAR (Estocada penetrante): por orden de cercania a quien la lanza, cada uno de detras del primero pega
	# bonus_tras_primero mas que el anterior.
	if ab.bonus_tras_primero > 0.0 and lista.size() > 1:
		var desde_pies: Vector2 = _tm.pies_de(c)
		var por_cerca: Array = lista.duplicate()
		por_cerca.sort_custom(func(x, y): return _tm.pies_de(x["c"]).distance_squared_to(desde_pies) \
			< _tm.pies_de(y["c"]).distance_squared_to(desde_pies))
		for k in range(1, por_cerca.size()):
			por_cerca[k]["escala"] = float(por_cerca[k]["escala"]) * (1.0 + (ab.bonus_tras_primero * float(k) \
				if ab.bonus_tras_tope <= 0.0 else minf(ab.bonus_tras_tope, ab.bonus_tras_primero * float(k))))   # (03/12) con tope: Ensartados
	# LA QUE ATRAVIESA (la Embestida rodante): el primero que se cruza, entero; los de detras, area_secundario,
	# hasta area_max.
	if ab.atraviesa:
		if ab.area_max > 0 and lista.size() > ab.area_max:
			lista = lista.slice(0, ab.area_max)
		for k in range(1, lista.size()):
			lista[k]["escala"] = float(lista[k]["escala"]) * ab.area_secundario
		# EL PISOTON DEL FINAL: a los que pille, el golpe entero (esten o no en la linea), detras de los de la linea.
		var pis = pisoton_de(ab, f)
		if pis != null:
			for e in (_pantalla._vivos() if not de_enemigo else _pantalla._aliados_vivos()):
				if not pis.toca(_tm.bulto_de(e)):
					continue
				var ya: bool = false
				for d in lista:
					if d["c"] == e:
						d["escala"] = ab.forma_escala
						ya = true
				if not ya:
					lista.append({"c": e, "escala": ab.forma_escala})
	for d in lista:
		out.append({"c": d["c"], "escala": d["escala"]})
	return out


# EL PISOTON DEL FINAL de una carga que atraviesa (AbilityData.pisoton_final): el circulo donde acaba su linea, o null.
func pisoton_de(ab: AbilityData, f) -> RefCounted:
	if ab == null or f == null or ab.pisoton_final <= 0.0 or f.tipo != CombatFormas.Tipo.LINEA:
		return null
	return FieraAire.circulo_pisoton(f, ab.pisoton_final)


func _clave_pisoton(c: Combatant) -> String:
	return "pisoton_%d" % _tm.huellas_red._cod(c)
const TOPE_CACHE_DIBUJO := 20000

# LO PINTADO DE TODAS LAS CAPAS de un muñeco (cuerpo, cabeza, pelo, ropa, arma...), juntas: rect_dibujo se queda en la
# primera. Lo usa la burbuja del escudo de agua (09/10), que tiene que envolver al personaje entero.
static func rect_dibujo_entero(nodo: Node2D) -> Rect2:
	var r := Rect2()
	if nodo == null:
		return r
	for hijo in nodo.get_children():
		if hijo is AnimatedSprite2D and (hijo as CanvasItem).visible and (hijo as AnimatedSprite2D).sprite_frames != null:
			var spr: AnimatedSprite2D = hijo
			var local: Rect2 = _pintado_local(spr, spr.animation, spr.frame)
			# (una capa casi vacia trae a veces UN pixel suelto lejos del cuerpo: estiraba la burbuja hasta fuera)
			if local.get_area() < 12.0:
				continue
			var t: Transform2D = spr.get_global_transform()
			var esc: Vector2 = t.get_scale().abs()
			var ri := Rect2(t.origin + local.position * esc, local.size * esc)
			r = ri if not r.has_area() else r.merge(ri)
	return r


static func rect_dibujo(cuerpo: Node2D, anim: StringName = &"") -> Rect2:
	if cuerpo == null:
		return Rect2()
	for hijo in cuerpo.get_children():
		if hijo is AnimatedSprite2D and (hijo as CanvasItem).visible \
				and (hijo as AnimatedSprite2D).sprite_frames != null:
			var spr: AnimatedSprite2D = hijo
			# 'anim': el de ESA animacion (su primer marco) en vez del que se ve ahora (ver frente_dibujo).
			var usa: bool = anim != &"" and spr.sprite_frames.has_animation(anim)
			var local: Rect2 = _pintado_local(spr, anim if usa else spr.animation, 0 if usa else spr.frame)
			if not local.has_area():
				return Rect2()
			var t: Transform2D = spr.get_global_transform()
			var esc: Vector2 = t.get_scale().abs()
			return Rect2(t.origin + local.position * esc, local.size * esc)
		if hijo is ColorRect and (hijo as CanvasItem).visible:
			var cr: ColorRect = hijo
			var tc: Transform2D = cr.get_global_transform()
			return Rect2(tc.origin, cr.size * tc.get_scale().abs())
	return Rect2()


# Lo pintado del fotograma que se ve, en px de la textura y relativo al ORIGEN del sprite (su punto de
# dibujo, con 'centered' y 'offset' ya dentro). Cacheado por textura: las de una especie se generan una
# vez y son las mismas para todos los suyos, asi que get_image solo se paga la primera vez.
# EL FRENTE DE UN ENEMIGO hacia 'dir' (29/09, lo pidio el: "ten en cuenta el tamaño y la forma del enemigo, los
# conos no pueden salir de la misma posicion en todas las direcciones"): cuanto hay de sus pies al borde de su
# dibujo MIRANDO HACIA ALLI (su 'idle' en esa direccion, no lo que se vea ahora). El dibujo se toma como la elipse
# de su caja: un jabalí de lado tiene el morro lejos, de frente cerca. Estatica: la usan tambien las hojas.
static func frente_dibujo(cuerpo: Node2D, pies: Vector2, dir: Vector2) -> float:
	if cuerpo == null or dir.length_squared() < 0.0001:
		return 0.0
	var d: Vector2 = dir.normalized()
	var r: Rect2 = rect_dibujo(cuerpo, StringName("idle_%d" % SpriteLienzo.dir8(d)))
	if not r.has_area():
		return 0.0
	var a: float = r.size.x * 0.5
	var b: float = r.size.y * 0.5
	return maxf((r.get_center() - pies).dot(d) + sqrt(a * d.x * a * d.x + b * d.y * b * d.y), 0.0)


static func _pintado_local(spr: AnimatedSprite2D, anim: StringName, marco: int) -> Rect2:
	var tex: Texture2D = spr.sprite_frames.get_frame_texture(anim, marco)
	if tex == null:
		return Rect2()
	var clave: int = tex.get_instance_id()
	var r: Rect2
	if Mod._cache_dibujo.has(clave):
		r = Mod._cache_dibujo[clave]
	else:
		# CON TOPE (19/11): ver TOPE_CACHE en combat_figuras_mapa.gd (las texturas de los bichos vuelven con otro id y lo viejo se quedaba).
		if Mod._cache_dibujo.size() >= TOPE_CACHE_DIBUJO:
			Mod._cache_dibujo.clear()
		r = Rect2(Vector2.ZERO, tex.get_size())   # sin recorte: el lienzo entero
		if tex is AtlasTexture:
			var at: AtlasTexture = tex
			r = Rect2(at.margin.position, at.region.size)
		var usado: Rect2i = SpriteLienzo.caja_pintada(tex)["caja"]
		if usado.size.x > 0 and usado.size.y > 0:
			r = Rect2(r.position + Vector2(usado.position), Vector2(usado.size))
		r.position -= tex.get_size() * 0.5   # relativo al centro del lienzo
		Mod._cache_dibujo[clave] = r
	if not spr.centered:
		r.position += tex.get_size() * 0.5
	r.position += spr.offset
	return r
