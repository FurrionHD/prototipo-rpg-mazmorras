# ============================================================
# SALTOS, PASOS, EMBESTIDAS y demas desplazamientos
# (tema de combat_tactico.gd: combat.turno_mapa.deslices; llega a el por _tm)
# ============================================================
extends RefCounted

const Pantalla = preload("res://scripts/ui/combat.gd")
const Mod = preload("res://scripts/ui/combat_tactico.gd")
const _TFuera := preload("res://scripts/ui/tactico/fuera_del_cuerpo.gd")

var _pantalla: Pantalla
var _tm:
	get: return _pantalla.turno_mapa


func _init(pantalla: Pantalla) -> void:
	_pantalla = pantalla


# ESCABULLIRSE (24/11): el SEGUNDO clic, adonde se retira tras los golpes. Viaja con el apunte (apunte_para_red).
# '_eligiendo_retirada' = ya se dio el primer clic (el golpe, en 'apunte') y falta el del sitio.
var apunte_mueve: Vector2 = Vector2.ZERO


# ------------------------------------------------------------
#  EL TIRON (Desgarro, 24/09)
# ------------------------------------------------------------
# Lo pide quien RESUELVE la habilidad (AbilityData.tiron) y se hace cuando la cola ENSEÑA el golpe
# (CombatFX.golpe_encajado): el hacha entra y se lo trae. Solo en quien lleva la pelea; las demas
# pantallas lo ven como el paso de un bicho (el tick de enemigos de la sala). Si el
# golpe no llega a verse (sin capa de efectos), se hace igual al cabo de T_TIRON_ESPERA.
# Nunca hasta meterselo encima: se para a ALCANCE_MINIMO de quien tira, en una pared o en el borde.
const T_TIRON := 0.18


# ------------------------------------------------------------
#  EL SALTO A LA ESPALDA (Oportunista de la daga, 24/09)
# ------------------------------------------------------------
# El que lo hace APARECE detras del enemigo, del otro lado de 'desde' (el mismo, con la habilidad; el
# compañero que acaba de pegarle, al entrar detras). El SITIO lo decide quien lleva la pelea con sus
# posiciones y viaja al espejo en el paquete de impactos, delante de los golpes (espejo.impactos_red._apuntar_salto_red).
# Cada maquina lo hace cuando ARRANCA su gesto de golpear (CombatFX.gesto_iniciado): primero aparece,
# despues apuñala. Solo mueve el cuerpo quien lo mueve siempre (_es_mio); quien lleva la pelea apunta
# ademas el sitio en _pos, que es donde la pelea cuenta que esta el personaje de otro humano.
const T_SALTO_ESPERA := 3.0   # si el gesto no llega a verse (sin capa de efectos), se hace igual
const HUECO_ESPALDA := 2.0
const SEPARA_ESPALDAS := 16.0   # lo minimo entre dos que aparecen a la espalda (un cuerpo de ancho)
var _saltos: Array = []   # {c, hasta (el nodo), hacia (los pies del enemigo), espera}

func pedir_salto(c: Combatant, victima: Combatant, desde: Combatant) -> void:
	if _pantalla._espejo or c == null or victima == null:
		return
	var p = sitio_a_la_espalda(c, victima, desde)
	if p == null:
		return
	var hacia: Vector2 = _tm.pies_de(victima)
	if not _tm._es_mio(c):
		_tm._pos[c] = p
	_pantalla.espejo.impactos_red._apuntar_salto_red(c, p, victima)
	anotar_salto(c, p, hacia)


# EL MISMO SALTO SIN NADIE (el Oportunista cuyo enemigo ha muerto, 29/10): al sitio libre mas cerca de 'punto', mirando
# hacia donde salta. Viaja como el otro, con la victima vacia (el espejo mira hacia el salto).
func pedir_salto_al_sitio(c: Combatant, punto: Vector2) -> void:
	if _pantalla._espejo or c == null or _tm.cuerpo_de(c) == null:
		return
	var p: Vector2 = _sitio_libre_hacia(c, punto)
	var hacia: Vector2 = punto + (punto - _tm.pies_de(c))
	if not _tm._es_mio(c):
		_tm._pos[c] = p
	_pantalla.espejo.impactos_red._apuntar_salto_red(c, p, null)
	anotar_salto(c, p, hacia)


# EN EL ESPEJO, al contestar (17/12): los desplazamientos de 'c' que aun esperaban a verse se dejan. La sala te apunta donde
# estas al elegir; si luego salian, tu cuerpo se iba a otro sitio y tu golpe cargado se quedaba atras.
func dejar_pendientes(c: Combatant) -> void:
	_saltos = _saltos.filter(func(s): return s["c"] != c)
	var quedan: Array = _tm.crias._deslices.filter(func(d): return d["c"] != c or float(d.get("arco", 0.0)) > 0.0)
	_tm.crias._deslices.assign(quedan)


# Tambien en el espejo, al leer el paquete de impactos.
func anotar_salto(c: Combatant, hasta: Vector2, hacia: Vector2) -> void:
	if c == null:
		return
	_saltos.append({"c": c, "hasta": hasta, "hacia": hacia, "espera": 0.0})


# DONDE SE PONE (el nodo, no los pies), o null si no hay sitio. Pegado al enemigo por detras: sus pies, mas
# lo que pisa el enemigo y medio de lo que pisa el que salta. Si detras hay pared o se sale de la arena,
# prueba a los lados, cada vez mas abiertos hacia el frente.
func sitio_a_la_espalda(c: Combatant, victima: Combatant, desde: Combatant):
	var cuerpo: Node2D = _tm.cuerpo_de(c)
	if cuerpo == null or _tm.cuerpo_de(victima) == null:
		return null
	var pv: Vector2 = _tm.pies_de(victima)
	var dir: Vector2 = pv - _tm.pies_de(desde if desde != null else c)
	if dir.length_squared() < 0.01:
		dir = Vector2.RIGHT
	dir = dir.normalized()
	var largo: float = maxf(_tm.radio_pisa(victima), 8.0) + _tm.radio_pisa(c) * 0.5 + HUECO_ESPALDA
	return _sitio_en_abanico(c, pv, dir, largo, false, _TFuera.cajas_de(_tm, victima, dir))


# EL SITIO junto a 'pv' (unos pies) en la direccion 'dir' a 'largo' px, o null. Si no cabe, abre en abanico
# (cada vez mas a los lados) y, si se llena, un palmo mas lejos. 'sin_pisar' = ademas no puede quedar encima
# de NADIE (enemigos incluidos): el Muro se pone entre los suyos y el enemigo, no dentro de el.
# 'fuera_de' (17/12) = las cajas del cuerpo de quien no se puede pisar: en cada direccion se aleja lo justo para no quedar dentro.
func _sitio_en_abanico(c: Combatant, pv: Vector2, dir: Vector2, largo: float, sin_pisar: bool, fuera_de: Array = []):
	var cuerpo: Node2D = _tm.cuerpo_de(c)
	# VARIOS A LA ESPALDA DEL MISMO (lo vio el jefe: dos con Oportunista caian uno encima del otro). Los
	# sitios ya cogidos -- los cuerpos de los tuyos y los saltos que aun no se han hecho -- no valen: se
	# abre en ABANICO detras del enemigo (cada vez mas a los lados) y, si se llena, un palmo mas atras.
	var ocupados: Array = []
	for al in _pantalla._aliados:
		if al != c and al.is_alive() and _tm.cuerpo_de(al) != null:
			ocupados.append(_tm.pos_de(al))
	for sp in _saltos:
		if sp["c"] != c:
			ocupados.append(sp["hasta"])
	for anillo in 3:
		var r: float = largo + float(anillo) * SEPARA_ESPALDAS
		for giro in [0.0, 0.5, -0.5, 1.0, -1.0, 1.5, -1.5, 2.0, -2.0]:
			var d_giro: Vector2 = dir.rotated(float(giro) * PI * 0.25)
			var r_giro: float = r if fuera_de.is_empty() else maxf(r, _TFuera.distancia(pv, d_giro, _bajo_de(c),
				_tm._caja_en(cuerpo, Vector2.ZERO), fuera_de) + float(anillo) * SEPARA_ESPALDAS)
			var nodo: Vector2 = pv + d_giro * r_giro - Vector2(0.0, PoseJugador.PIES_BAJO_NODO)
			if not _tm._sobre_suelo(nodo, cuerpo) or not _tm._en_arena(nodo):
				continue
			if sin_pisar and _hay_otro_en(c, nodo):
				continue
			if not fuera_de.is_empty() and _TFuera.dentro_de_otro(_tm, _pantalla._enemies, cuerpo, nodo):
				continue   # (17/12) ni dentro del que tiene al lado
			var libre: bool = true
			for o in ocupados:
				if nodo.distance_to(o) < SEPARA_ESPALDAS:
					libre = false
					break
			if libre:
				return nodo
	return null


func _on_gesto_salto(b: Dictionary, _dir: int, _dur: float, _anim: StringName, _mano: int = -1) -> void:
	if _saltos.is_empty():
		return
	var c: Combatant = _tm.dibujos._de_bloque(b)
	for s in _saltos:
		if s["c"] == c:
			_hacer_salto(s)
			return


func _hacer_salto(s: Dictionary) -> void:
	_saltos.erase(s)
	var c: Combatant = s["c"]
	var cuerpo: Node2D = _tm.cuerpo_de(c)
	if cuerpo == null or not c.is_alive():
		return
	# LA SOMBRA se ve en todas las pantallas; el cuerpo solo lo mueve quien lo mueve siempre.
	var arena: ArenaCombate = _tm._arena()
	if arena != null:
		var bajo := Vector2(0.0, PoseJugador.PIES_BAJO_NODO)
		DagaAire.sombra(arena, cuerpo.global_position + bajo, Vector2(s["hasta"]) + bajo,
			int(Vector2(s["hasta"]).x * 31.0) | 1, _pantalla._fx.escala_tiempo if _pantalla._fx != null else 1.0)
	if not _tm._es_mio(c):
		return
	_tm._colocar(c, cuerpo, s["hasta"])
	# Mirando al enemigo: el gesto que arranca ahora mismo lee esta mirada (ver gesto_en_mapa).
	_tm.gestos._animar(cuerpo, Vector2(s["hacia"]) - Vector2(s["hasta"]) - Vector2(0.0, PoseJugador.PIES_BAJO_NODO), false)
	# El circulo de andar de su turno ya no vale: se quedaria pintado donde estaba.
	if _tm._quien == c and _tm._fase == Mod.Fase.MOVIENDO:
		_tm._inicio = cuerpo.global_position


func _tick_saltos(delta: float) -> void:
	for s in _saltos.duplicate():
		s["espera"] = float(s["espera"]) + delta * _pantalla._vel_pelea   # (14/12) a x2, el tope tambien a la mitad
		if float(s["espera"]) >= T_SALTO_ESPERA:
			_hacer_salto(s)
const T_PASO := 0.16           # lo que tarda el paso de lado, en tiempo de la pelea

# EL PLAN DEL PASO LIGERO con las posiciones de ahora: {v: a quien pega (o null), hasta: el nodo, modo}.
func plan_paso(ab: AbilityData, c: Combatant) -> Dictionary:
	var f = _tm.formas_golpe.forma_de(ab, c, _tm.apunte)
	var hasta: Vector2 = Vector2(f.centro) - Vector2(0.0, PoseJugador.PIES_BAJO_NODO)
	if ab.dano_mult <= 0.0:   # (03/12) RECARGAR CORRIENDO: solo te mueves, no hay a quien pegar
		return {"v": null, "hasta": hasta, "modo": Mod.Desliz.YA}
	var v: Combatant = _mas_cercano_al_alcance(c, _tm.pies_de(c))
	if v != null:
		return {"v": v, "hasta": hasta, "modo": Mod.Desliz.TRAS}
	v = _mas_cercano_al_alcance(c, f.centro)
	return {"v": v, "hasta": hasta, "modo": Mod.Desliz.ANTES if v != null else Mod.Desliz.YA}


# (25/11) PASAR CORTANDO: los enemigos que cruza 'c' yendo de sus pies a 'pies_fin' (su cuerpo, con el ancho del de 'c'),
# sin 'menos' (el de la estocada). Por orden de paso.
func cruzados_paso(c: Combatant, pies_fin: Vector2, menos: Combatant = null) -> Array:
	var out: Array = []
	var ini: Vector2 = _tm.pies_de(c)
	var pasos: int = maxi(1, ceili(ini.distance_to(pies_fin) / 4.0))
	var ancho: float = _tm.radio_pisa(c)
	for k in range(0, pasos + 1):
		var p: Vector2 = ini.lerp(pies_fin, float(k) / float(pasos))
		for e in _pantalla._vivos():
			if e == menos or out.has(e) or e.no_elegible():
				continue
			if _tm.bulto_de(e).grow(ancho).has_point(p):
				out.append(e)
	return out


# (25/11) AL COSTADO: ¿le entra a 'obj' de lado o por la espalda? Desde DONDE GOLPEA 'c' (el paso: donde acaba si da el
# paso antes de la estocada; ver _pies_golpe), fuera del frente de 90 grados hacia donde mira 'obj'.
const FRENTE_COSTADO := 90.0
var _pies_golpe: Dictionary = {}   # Combatant -> los pies desde los que pega su ultimo paso

func golpe_de_costado(c: Combatant, obj: Combatant) -> bool:
	if c == null or obj == null or _tm.cuerpo_de(obj) == null:
		return false
	if obj.has_status(StatusEffects.Id.DERRIBADO):
		return true   # (01/12) en el suelo no tiene frente
	var desde: Vector2 = _pies_golpe.get(c, _tm.pies_de(c))
	var mira: Vector2 = _tm.gestos._mirada_de(_tm.cuerpo_de(obj))
	var hacia: Vector2 = desde - _tm.pies_de(obj)
	if hacia.length_squared() < 0.01 or mira.length_squared() < 0.01:
		return false
	return mira.normalized().dot(hacia.normalized()) < cos(deg_to_rad(FRENTE_COSTADO * 0.5))


# El enemigo vivo mas cercano al que 'c' llegaria con su arma estando con los pies en 'pies'.
func _mas_cercano_al_alcance(c: Combatant, pies: Vector2, menos: Combatant = null) -> Combatant:
	var mejor: Combatant = null
	var d_mejor: float = INF
	for e in _pantalla._vivos():
		if e.no_elegible() or e == menos:
			continue   # (30/10) en las sombras no se le apunta
		var r: Rect2 = _tm.bulto_de(e)
		var cerca := Vector2(clampf(pies.x, r.position.x, r.end.x), clampf(pies.y, r.position.y, r.end.y))
		var hueco: float = pies.distance_to(cerca) - _tm.radio_pisa(c)
		if hueco <= _tm.alcance_de(c) and hueco < d_mejor:
			d_mejor = hueco
			mejor = e
	return mejor


# HASTA DONDE LLEGA 'c' yendo en recto hacia 'pies_fin' (los pies): el ultimo sitio del camino que pisa
# suelo y no se sale de la arena, y de ahi hacia atras hasta uno donde no quede encima de nadie. Devuelve
# el NODO. Sin sitio, donde esta.
# 'excluir' = los que no cuentan para no acabar encima (los que la embestida aparta de su raya al cruzarlos).
func _sitio_libre_hacia(c: Combatant, pies_fin: Vector2, excluir: Array = []) -> Vector2:
	return _sitio_libre_desde(c, _tm.pos_de(c), pies_fin, excluir)


# Lo mismo saliendo de 'ini' (su nodo), no de donde esta ahora.
func _sitio_libre_desde(c: Combatant, ini: Vector2, pies_fin: Vector2, excluir: Array = []) -> Vector2:
	var cuerpo: Node2D = _tm.cuerpo_de(c)
	var bajo: Vector2 = _bajo_de(c)
	if cuerpo == null:
		return ini
	var fin: Vector2 = pies_fin - bajo
	var largo: float = ini.distance_to(fin)
	var pasos: int = maxi(1, ceili(largo / 4.0))
	# Por el camino: donde se acabe el suelo, se para.
	var tope: int = 0
	for k in range(1, pasos + 1):
		var p: Vector2 = ini.lerp(fin, float(k) / float(pasos))
		if not _tm._sobre_suelo(p, cuerpo) or not _tm.cabe_en_arena(c, cuerpo, p):
			break
		tope = k
	# Y de ahi hacia atras, hasta no pisar a nadie (se ATRAVIESA, pero no se acaba encima).
	for k in range(tope, 0, -1):
		var p2: Vector2 = ini.lerp(fin, float(k) / float(pasos))
		if not _hay_otro_en(c, p2, excluir):
			return p2
	return ini


# DE SU NODO A SUS PIES: los tuyos, PoseJugador.PIES_BAJO_NODO; un enemigo, lo que diga su dibujo (ver pies_de).
func _bajo_de(c: Combatant) -> Vector2:
	if _pantalla._enemies.has(c):
		return _tm.pies_de(c) - _tm.pos_de(c)
	return Vector2(0.0, PoseJugador.PIES_BAJO_NODO)


# ¿Queda el nodo 'p' encima de alguien vivo que no sea 'c' (enemigo o de los tuyos)?
const MARGEN_PISAR := 3.0

func _hay_otro_en(c: Combatant, p: Vector2, excluir: Array = []) -> bool:
	var mi_caja: Rect2 = Rect2()
	if _tm.cuerpo_de(c) != null:
		mi_caja = _tm.bulto_de(c)
		mi_caja.position += p - _tm.pos_de(c)
	for grupo in [_pantalla._enemies, _pantalla._aliados]:
		for o in grupo:
			if o == c or excluir.has(o) or not (o as Combatant).is_alive() or _tm.cuerpo_de(o) == null:
				continue
			if p.distance_to(_tm.pos_de(o)) < Mod.SEPARACION:
				return true
			# (20/11, el jefe: el Cazador "se mete fisicamente dentro del personaje") Y POR LAS CAJAS DE LOS CUERPOS: con
			# solo los 22 px entre nodos, un bicho largo (el lobo) caia del salto encima de su presa. Su caja en 'p' no puede
			# pisar la del otro (con un margen de tolerancia, para que pegados de lado si quepan).
			if mi_caja.size.x > 0.0 and mi_caja.grow(-MARGEN_PISAR).intersects(_tm.bulto_de(o).grow(-MARGEN_PISAR)):
				return true
	return false


# Lo que mueve una habilidad con PASO o AVANCE, con el apunte de la accion. 'golpes' = los que va a dar
# (0 = no pega a nadie).
func pedir_movimiento(ab: AbilityData, c: Combatant, golpes: int) -> void:
	if ab.paso:
		var plan: Dictionary = plan_paso(ab, c)
		var desde: Vector2 = _tm.pos_de(c)
		# (25/11) desde donde pega (Al costado): el paso de ANTES, alli; si no, aqui
		_pies_golpe[c] = Vector2(plan["hasta"]) + _bajo_de(c) if int(plan["modo"]) == Mod.Desliz.ANTES else _tm.pies_de(c)
		pedir_desliz(c, plan["hasta"], int(plan["modo"]), golpes)
		# (25/11) IDA Y VUELTA: acabados los golpes, de vuelta a donde estaba (sin golpes no hay nada que volver).
		if ab.vuelve and golpes > 0 and desde.distance_to(Vector2(plan["hasta"])) >= 2.0:
			pedir_desliz(c, desde, Mod.Desliz.VUELTA, golpes)
	elif ab.avance:
		var f = _tm.formas_golpe.forma_de(ab, c, _tm.apunte)
		pedir_desliz(c, fin_avance(c, f.origen + f.dir * f.largo - _bajo_de(c), f.dir), Mod.Desliz.AVANCE, golpes)


# (25/11) DONDE ACABA LA DANZA (su nodo), con la linea ya hasta 'fin' (el nodo al final de la linea): alli si cabe; si no,
# un poco MAS ALLA (hasta AVANCE_DE_MAS: sales por detras del grupo); si tampoco, el ultimo hueco libre del camino.
const AVANCE_DE_MAS := 40.0

func fin_avance(c: Combatant, fin: Vector2, dir: Vector2) -> Vector2:
	if _tm.cuerpo_de(c) == null or not _hay_otro_en(c, fin):
		return fin
	var k: float = 4.0
	while k <= AVANCE_DE_MAS:
		var p: Vector2 = fin + dir * k
		if not _tm._sobre_suelo(p, _tm.cuerpo_de(c)) or not _tm._en_arena(p):
			break
		if not _hay_otro_en(c, p):
			return p
		k += 4.0
	return _sitio_libre_hacia(c, fin + _bajo_de(c))


# Hasta donde llega 'c' yendo en recto de 'ini' a 'fin' (nodos) sin salirse del suelo ni de la arena, PASE POR ENCIMA DE
# QUIEN PASE (la parte de _sitio_libre_desde que no mira los cuerpos).
func _tope_suelo(c: Combatant, ini: Vector2, fin: Vector2) -> Vector2:
	var cuerpo: Node2D = _tm.cuerpo_de(c)
	if cuerpo == null:
		return fin
	var pasos: int = maxi(1, ceili(ini.distance_to(fin) / 4.0))
	var tope: Vector2 = ini
	for k in range(1, pasos + 1):
		var p: Vector2 = ini.lerp(fin, float(k) / float(pasos))
		if not _tm._sobre_suelo(p, cuerpo) or not _tm._en_arena(p):
			break
		tope = p
	return tope


# ENTRAR BAILANDO (24/11, Rafaga, el jefe: "hacia el raton, y el cono desde alli"): DONDE ACABAN SUS PIES si da hasta
# ab.acercarse px hacia 'hacia', sin pasar del punto, sin salirse del suelo y sin acabar encima de nadie. Enraizado o
# enroscado no se mueve (pedir_desliz tampoco le moveria): la huella sale de donde esta.
func pies_tras_acercarse(ab: AbilityData, c: Combatant, hacia: Vector2) -> Vector2:
	var p: Vector2 = _tm.pies_de(c)
	if ab == null or ab.acercarse <= 0.0 or _tm.cuerpo_de(c) == null or c.enraizado() or c.enroscado():
		return p
	var d: Vector2 = hacia - p
	if d.length() < 1.0:
		return p
	return _sitio_libre_hacia(c, p + d.normalized() * minf(ab.acercarse, d.length())) + _bajo_de(c)


# Y el paso de verdad, antes de los golpes ('golpes' = los que va a dar; 0 = sale ya).
func pedir_acercarse(ab: AbilityData, c: Combatant, golpes: int) -> void:
	if _pantalla._espejo or c == null or _tm.cuerpo_de(c) == null:
		return
	var hasta: Vector2 = pies_tras_acercarse(ab, c, _tm.apunte) - _bajo_de(c)
	if hasta.distance_to(_tm.pos_de(c)) >= 2.0:
		pedir_desliz(c, hasta, Mod.Desliz.ANTES if golpes > 0 else Mod.Desliz.YA, golpes)


# ESCABULLIRSE (24/11, Desaparecer, el jefe: "dos clics al lanzarla, primero el golpe y luego la posicion a la que
# retirarse"): el SEGUNDO clic (apunte_mueve) dice adonde; se va hasta ab.se_mueve px hacia alli cuando acaban los golpes.
func sitio_escabullirse(ab: AbilityData, c: Combatant, punto: Vector2) -> Vector2:
	var p: Vector2 = _tm.pies_de(c)
	var d: Vector2 = punto - p
	if d.length() < 1.0 or _tm.cuerpo_de(c) == null:
		return _tm.pos_de(c)
	return _sitio_libre_hacia(c, p + d.normalized() * minf(ab.se_mueve, d.length()))


func pedir_escabullirse(ab: AbilityData, c: Combatant, golpes: int) -> void:
	if _pantalla._espejo or c == null or not _tm._hay_apunte_mueve or ab.se_mueve <= 0.0:
		return
	var hasta: Vector2 = sitio_escabullirse(ab, c, apunte_mueve)
	if hasta.distance_to(_tm.pos_de(c)) >= 2.0:
		pedir_desliz(c, hasta, Mod.Desliz.TRAS if golpes > 0 else Mod.Desliz.YA, golpes)


# LA CARGA (Embestida, 25/09): corres por la linea hasta pegarte al primero que pilla ('victima') y le das
# al llegar; sin nadie, hasta el final de la linea y ya. 'golpes' = los que va a dar.
# (26/11) PESO DE LA CARRERA (Avance cubierto): cuanto de su linea corre 'c' hasta chocar con 'victima', de 0 a 1 (sin
# victima, la linea entera). Lo mismo que mide pedir_carga, sin moverle.
func carrera_de_carga(ab: AbilityData, c: Combatant, victima: Combatant) -> float:
	if c == null or _tm.cuerpo_de(c) == null:
		return 0.0
	var f = _tm.formas_golpe.forma_de(ab, c, _tm.apunte)
	if f.largo <= 0.0:
		return 0.0
	if victima == null:
		return 1.0
	var fin: Vector2 = _tm.pies_de(victima) - f.dir * (maxf(_tm.radio_pisa(victima), 8.0) + _tm.radio_pisa(c))
	return clampf(_tm.pies_de(c).distance_to(fin) / f.largo, 0.0, 1.0)


const V_CARGA_JUGADOR := 220.0      # px por segundo de pelea (a velocidad normal, x0,7: ~150 px por segundo de verdad)
const T_CARGA_JUGADOR_MIN := 0.3    # aunque este al lado, que se vea arrancar

func pedir_carga(ab: AbilityData, c: Combatant, victima: Combatant, golpes: int) -> void:
	var f = _tm.formas_golpe.forma_de(ab, c, _tm.apunte)
	var fin: Vector2 = f.origen + f.dir * f.largo
	if victima != null:
		fin = _tm.pies_de(victima) - f.dir * (maxf(_tm.radio_pisa(victima), 8.0) + _tm.radio_pisa(c))
	# (26/11, el jefe: "es jodidamente rapida, no da tiempo a apreciar nada") la carrera va a V_CARGA_JUGADOR, no en el paso
	# de 0,16 s: con el Avance cubierto y la Embestida se ve correr hasta el y chocar.
	var hasta: Vector2 = _sitio_libre_hacia(c, fin)
	pedir_desliz(c, hasta, Mod.Desliz.ANTES if victima != null else Mod.Desliz.YA,
		golpes if victima != null else 0, maxf(hasta.distance_to(_tm.pos_de(c)) / V_CARGA_JUGADOR, T_CARGA_JUGADOR_MIN))


# EL MURO (25/09): te pones junto a quien cubres, DEL LADO DEL ENEMIGO MAS CERCANO A EL (no "delante" suyo:
# de donde le viene el golpe). Sin enemigos, no te mueves. Sale ya: no hay golpe que esperar.
# 'rivales' (09/11): de quien le tapa. Por defecto los enemigos; tu personaje florecido tapa a un bicho de los TUYOS.
func pedir_ponerse_delante(c: Combatant, aliado: Combatant, rivales: Array = []) -> void:
	if _pantalla._espejo or c == null or aliado == null or _tm.cuerpo_de(aliado) == null:
		return
	var enemigo: Combatant = null
	var d_mejor: float = INF
	for e in (rivales if not rivales.is_empty() else _pantalla._vivos()):
		if e.no_elegible():
			continue
		var d: float = _tm.hueco_entre(aliado, e)
		if d < d_mejor:
			d_mejor = d
			enemigo = e
	if enemigo == null:
		return
	var pa: Vector2 = _tm.pies_de(aliado)
	var dir: Vector2 = _tm.pies_de(enemigo) - pa
	if dir.length_squared() < 0.01:
		dir = Vector2.RIGHT
	var largo: float = maxf(maxf(_tm.radio_pisa(aliado), 8.0) + _tm.radio_pisa(c) + HUECO_ESPALDA, Mod.SEPARACION + 2.0)
	var p = _sitio_en_abanico(c, pa, dir.normalized(), largo, true)
	if p != null:
		pedir_desliz(c, p, Mod.Desliz.YA, 0)


# CERRAR FILAS (Muro de aliados de la maza, 25/09): 'c' da un paso de 'px' hacia 'hacia', sin acabar
# encima de el ni de nadie. Sale ya: no hay golpe que esperar.
func pedir_juntar(c: Combatant, hacia: Combatant, px: float) -> void:
	if _pantalla._espejo or c == null or hacia == null or c == hacia \
			or _tm.cuerpo_de(c) == null or _tm.cuerpo_de(hacia) == null:
		return
	var pc: Vector2 = _tm.pies_de(c)
	var ph: Vector2 = _tm.pies_de(hacia)
	var largo: float = minf(px, pc.distance_to(ph) - Mod.SEPARACION - 2.0)
	if largo < 2.0:
		return
	var hasta: Vector2 = _sitio_libre_hacia(c, pc + (ph - pc).normalized() * largo)
	if not hasta.is_equal_approx(_tm.pos_de(c)):
		pedir_desliz(c, hasta, Mod.Desliz.YA, 0)


# 'dur' (> 0) = lo que tarda, en tiempo de la pelea (si no, el paso de siempre); 'arco' = lo alto que va por el aire
# (el salto de un enemigo: su dibujo sube y baja, sus pies van por el suelo).
# 'red' = false: ya viajo antes por su cuenta (la cria, ver lanzar_cria).
func pedir_desliz(c: Combatant, hasta: Vector2, modo: int, golpes: int, dur: float = -1.0, arco: float = 0.0,
		red: bool = true) -> void:
	# ENRAIZADO NO SE MUEVE DEL SITIO (29/09): ni por sus habilidades (el paso, la carga, el salto) ni porque le
	# empujen o le tiren. Las raices le sujetan; el golpe entra igual.
	if c != null and (c.enraizado() or c.enroscado() or (c.pegado() and _pantalla._enemies.has(c))):
		return
	if _pantalla._espejo or c == null:
		return
	if not _tm._es_mio(c):
		_tm._pos[c] = hasta
	if red:
		_pantalla.espejo.impactos_red._apuntar_desliz_red(c, hasta, modo, golpes, dur, arco)
	anotar_desliz(c, hasta, modo, golpes)
	(_tm.crias._deslices.back() as Dictionary)["dur"] = dur   # (como siempre: aqui manda lo pedido, tambien en el empujon)
	(_tm.crias._deslices.back() as Dictionary)["arco"] = arco
	_apuntar_embestida(_tm.crias._deslices.back())


# LA EMBESTIDA (Desliz.EMBISTE): su gesto tiene que durar lo que tarda en cruzar (CombatFX.alargar_embestida).
func _apuntar_embestida(d: Dictionary) -> void:
	if int(d["modo"]) == Mod.Desliz.EMBISTE and _pantalla._fx != null:
		_pantalla._fx.alargar_embestida(_pantalla._bloque_de(d["c"]), _dur_desliz(d))


# EN EL ESPEJO: lo que tarda y lo alto que va por el aire el ultimo desliz que ha llegado por red. Sin duracion en el
# paquete se queda la suya (la del empujon, T_TIRON, la pone anotar_desliz).
func ajustar_ultimo_desliz(dur: float, arco: float) -> void:
	if _tm.crias._deslices.is_empty():
		return
	if dur > 0.0 or int((_tm.crias._deslices.back() as Dictionary)["modo"]) != Mod.Desliz.EMPUJON:
		(_tm.crias._deslices.back() as Dictionary)["dur"] = dur
	(_tm.crias._deslices.back() as Dictionary)["arco"] = arco
	_apuntar_embestida(_tm.crias._deslices.back())


# Tambien en el espejo, al leer el paquete de impactos.
func anotar_desliz(c: Combatant, hasta: Vector2, modo: int, golpes: int) -> void:
	if c == null:
		return
	# Sin golpes no hay gesto que esperar: sale ya.
	var ya: bool = modo == Mod.Desliz.YA or golpes <= 0
	_tm.crias._deslices.append({"c": c, "hasta": hasta, "modo": modo, "golpes": maxi(1, golpes), "espera": 0.0,
		"tope": 0.0 if ya else T_SALTO_ESPERA, "armado": ya, "t": -1.0, "desde": Vector2.ZERO})
	# El empujon va al ritmo del tiron (el paquete de red no lleva la duracion).
	if modo == Mod.Desliz.EMPUJON:
		(_tm.crias._deslices.back() as Dictionary)["dur"] = T_TIRON
	# LA CRIA: no la mueve ningun gesto suyo. La del Rey espera a su escupitajo (_soltar_cria); la del brotado sale ya.
	# Mientras no cae va escondida (_tick_deslices), aqui y en el espejo.
	if modo == Mod.Desliz.CRIA:
		var d: Dictionary = _tm.crias._deslices.back()
		d["cria"] = true
		d["armado"] = true
		d["tope"] = INF if golpes > 0 else 0.0
		d["nace"] = _pantalla.reloj_ms
		# LAS DEL BROTADO (08/12, el jefe: "salieron las bolas volando sin bajar la vida ni animacion de morir"): no esperan a
		# ningun golpe, y su paquete llega ANTES de que se vea el que lo mata. Esperan a que acabe la cola de golpes (entra
		# el golpe, baja la barra, empieza a morirse) y un pelin de su muerte (_tick_deslices).
		if golpes <= 0:
			d["tras_cola"] = true


# Su gesto ha arrancado: el paso de ANTES y el avance salen ya; el de TRAS espera a que acaben los golpes.
func _on_gesto_desliz(b: Dictionary, _dir: int, dur: float, _anim: StringName, _mano: int = -1) -> void:
	if _tm.crias._deslices.is_empty():
		return
	var c: Combatant = _tm.dibujos._de_bloque(b)
	for d in _tm.crias._deslices:
		# El avance no va con el gesto: va al compas de sus golpes (_on_suelo_lanzado).
		if d["c"] == c and not bool(d["armado"]) and int(d["modo"]) not in [Mod.Desliz.AVANCE, Mod.Desliz.EMPUJON]:
			d["armado"] = true
			d["espera"] = 0.0
			d["tope"] = dur * float(d["golpes"]) if int(d["modo"]) in [Mod.Desliz.TRAS, Mod.Desliz.VUELTA] else 0.0
			# (25/11) IDA Y VUELTA: la vuelta se arma con la ida (un solo gesto para las dos)
			for d2 in _tm.crias._deslices:
				if d2["c"] == c and not bool(d2["armado"]) and int(d2["modo"]) == Mod.Desliz.VUELTA:
					d2["armado"] = true
					d2["espera"] = 0.0
					d2["tope"] = dur * float(d2["golpes"])
			# LA EMBESTIDA arranca cuando pega: lo que falta para el golpe lo dice la cola de efectos.
			if int(d["modo"]) == Mod.Desliz.EMBISTE and _pantalla._fx != null:
				d["tope"] = maxf(0.0, _pantalla._fx.gestos_fx.t_al_impacto(b))
			# EL SALTO de un enemigo: se infla durante su gesto y CAE justo cuando PEGA (07/10, su aviso: el Reventon
			# y el salto de la rata pegaban antes de caer). Lo que falta para el golpe lo dice la cola de efectos; si el
			# salto no cabe entero, va mas rapido para llegar a tiempo.
			if float(d.get("arco", 0.0)) > 0.0:
				# (solo el de IDA, el que acaba en golpe: la vuelta del Picado va tras los golpes, a su ritmo de siempre)
				var falta: float = _pantalla._fx.gestos_fx.t_al_impacto(b) 					if _pantalla._fx != null and int(d["modo"]) == Mod.Desliz.ANTES else -1.0
				if falta < 0.0:
					d["tope"] = maxf(0.0, dur - _dur_desliz(d))
					# LA VUELTA (el Picado): sale tras el ULTIMO golpe, no tras el que la ha armado.
					if int(d["modo"]) == Mod.Desliz.TRAS and _pantalla._fx != null:
						d["tope"] = maxf(float(d["tope"]), _pantalla._fx.gestos_fx.t_al_ultimo_golpe(b) + 0.05)
				else:
					if _dur_desliz(d) > falta:
						var ritmo: float = _pantalla._fx.escala_tiempo
						d["dur"] = maxf(falta, 0.08) * maxf(ritmo, 0.05)
					d["tope"] = maxf(0.0, falta - _dur_desliz(d))
			return


# EL COMPAS DE LA DANZA ha salido (SueloRoto.Tipo.DANZA): el avance arranca con su frente, a su velocidad.
func _on_suelo_lanzado(tipo: int, espera: float) -> void:
	_rastro_sigue_al_cuerpo()
	if tipo != SueloRoto.Tipo.DANZA:
		return
	for d in _tm.crias._deslices:
		if int(d["modo"]) == Mod.Desliz.AVANCE and not bool(d["armado"]):
			d["armado"] = true
			d["espera"] = 0.0
			d["tope"] = espera
			return


# EL RASTRO DE LA RODANTE SIGUE A LA BOLA (08/12, el jefe: "sale primero la marca completa y luego ya sale el bicho
# rodando detras"): el trazo se dibuja con lo que avanza el cuerpo de quien embiste (efecto_pixel_avance.gd), no con su
# reloj. En el espejo el cuerpo lo mueve la sala y llega por red un pelin tarde: asi el rastro va siempre detras.
const _RASTROS_QUE_SIGUEN := ["rodada"]

func _rastro_sigue_al_cuerpo() -> void:
	var fx = _pantalla._fx
	var e = fx.suelo_fx.ultimo if fx != null else null
	if not (e is EfectoPixel) or not _RASTROS_QUE_SIGUEN.has(String(e.get_meta("hoja", ""))):
		return
	for i in range(_tm.crias._deslices.size() - 1, -1, -1):
		var d: Dictionary = _tm.crias._deslices[i]
		var cuerpo: Node2D = _tm.cuerpo_de(d["c"])
		if int(d["modo"]) == Mod.Desliz.EMBISTE and float(d["t"]) < 0.0 and cuerpo != null:
			(e as EfectoPixel).avance = _TAvance.new(cuerpo, cuerpo.global_position, Vector2(d["hasta"]))
			return


# Lo que dura un desliz, en segundos de verdad. El avance, lo que tarda el compas de la Danza en
# recorrerlo; el paso, al ritmo de los efectos (que ya lleva dentro la velocidad de la pelea).
func _dur_desliz(d: Dictionary) -> float:
	if int(d["modo"]) == Mod.Desliz.AVANCE:
		# (14/12) a x2, al doble (la velocidad elegida; sin el ritmo de los aliados: a x1 queda como estaba)
		return maxf(Vector2(d["desde"]).distance_to(Vector2(d["hasta"])) / EstoqueAire.V_DANZA / maxf(_pantalla._vel_pelea, 0.1), 0.05)
	var ritmo: float = _pantalla._fx.escala_tiempo if _pantalla._fx != null else 1.0
	return float(d.get("dur", -1.0) if float(d.get("dur", -1.0)) > 0.0 else T_PASO) / maxf(ritmo, 0.05)


# ¿Tiene el de 'd' otro desliz pedido ANTES que 'd' sin acabar?
func _desliz_antes(d: Dictionary) -> bool:
	for o in _tm.crias._deslices:
		if o == d:
			return false
		if o["c"] == d["c"]:
			return true
	return false


func _tick_deslices(delta: float) -> void:
	for d in _tm.crias._deslices.duplicate():
		var c: Combatant = d["c"]
		var cuerpo: Node2D = _tm.cuerpo_de(c)
		var cria: bool = bool(d.get("cria", false))
		# (31/10) la rata de la Llamada: sale de la grieta de un salto, a la vista (sin bola de baba).
		var de_grieta: bool = cria and int(d["golpes"]) == 2
		# EN EL ESPEJO el cuerpo de la cria puede llegar un pelin despues que su vuelo: se le espera (un rato).
		if cria and cuerpo == null and c.is_alive() and _pantalla.reloj_ms - int(d.get("nace", 0)) < 3000:
			continue
		if cuerpo == null or not c.is_alive():
			_tm.crias._deslices.erase(d)
			# Si cae en pleno salto, el dibujo vuelve al suelo.
			if cuerpo != null and d.has("sp0") and cuerpo.get("_sprite") is Node2D:
				(cuerpo.get("_sprite") as Node2D).position = Vector2(d["sp0"])
			continue
		# LA CRIA NO SE VE hasta caer: lo que vuela es su bola de baba (aqui y en el espejo, aunque su cuerpo llegue tarde).
		if cria and cuerpo.visible and not (de_grieta and float(d["t"]) >= 0.0):
			_tm.crias._esconder_cria(cuerpo, true)
		if float(d["t"]) < 0.0:
			if bool(d.get("tras_cola", false)):
				var fx = _pantalla._fx
				if fx != null and fx.ocupada() and _pantalla.reloj_ms - int(d.get("nace", 0)) < T_TRAS_COLA_TOPE_MS:
					continue
				d["tras_cola"] = false
				d["tope"] = T_TRAS_MUERTE
				d["espera"] = 0.0
			# (14/12) Sin armar, el tope es el de por si acaso (T_SALTO_ESPERA): a x2, a la mitad. Armado, su tope ya sale de
			# los efectos en segundos de verdad.
			d["espera"] = float(d["espera"]) + delta * (1.0 if bool(d.get("armado", true)) else _pantalla._vel_pelea)
			# EN EL ESPEJO la del Rey espera a su escupitajo; si ese ya paso (o no llega), sale igual (13/10, C3: se
			# quedaba escondida toda la pelea). Quien lleva la pelea ya tiene lo suyo (_por_nacer).
			if cria and _pantalla._espejo and is_inf(float(d["tope"])) and float(d["espera"]) >= T_ESPERA_GOTA_RED:
				d["tope"] = 0.0
			if float(d["espera"]) < float(d["tope"]):
				continue
			# (25/11) LA VUELTA va en cola: no sale hasta que acabe la ida de ese mismo.
			if int(d["modo"]) == Mod.Desliz.VUELTA and _desliz_antes(d):
				continue
			d["t"] = 0.0
			d["desde"] = cuerpo.global_position
			var sp0 = cuerpo.get("_sprite")
			if sp0 is Node2D:
				d["sp0"] = (sp0 as Node2D).position
			# Su BOLA DE BABA sale ahora: de la boca del Rey y de su color si la escupe el (_soltar_cria), si no de donde
			# esta ella y del suyo (las del brotado).
			if de_grieta:
				_tm.crias._esconder_cria(cuerpo, false)
			elif cria:
				_tm.crias._bola_cria(c, d, Vector2(d.get("desde_bola", cuerpo.global_position)), d.get("col", c.color_visual))
				# EN EL ESPEJO, ya en su sitio (escondida): su posicion por red llega tarde (ver remote_enemy.fijar_en).
				if not _tm._es_mio(c) and cuerpo.has_method("fijar_en"):
					cuerpo.fijar_en(Vector2(d["hasta"]))
			# EL RASTRO (polvo y aire) se ve en todas las pantallas, lo mueva quien lo mueva. Por el aire no deja.
			var arena: ArenaCombate = _tm._arena()
			if arena != null and float(d.get("arco", 0.0)) <= 0.0:
				var bajo: Vector2 = _bajo_de(c)
				EstoqueAire.rastro(arena, Vector2(d["desde"]) + bajo, Vector2(d["hasta"]) + bajo, _dur_desliz(d),
					int(Vector2(d["hasta"]).x * 31.0) | 1)
		var dur: float = _dur_desliz(d)
		# A una cria por el aire, un tiron de fotograma (el de crear su cuerpo) no le come el vuelo: se veria aparecer.
		d["t"] = float(d["t"]) + (minf(delta, 1.0 / 30.0) if cria else delta)
		var u: float = clampf(float(d["t"]) / dur, 0.0, 1.0)
		# El paso arranca rapido y frena; el avance va parejo, que es donde caen los golpes.
		var k: float = u if int(d["modo"]) in [Mod.Desliz.AVANCE, Mod.Desliz.EMBISTE] else 1.0 - (1.0 - u) * (1.0 - u)
		# El cuerpo solo lo mueve quien lo mueve siempre (como el salto); quien lleva la pelea ya lo
		# apunto en _pos al pedirlo.
		if _tm._es_mio(c):
			_tm._colocar(c, cuerpo, Vector2(d["desde"]).lerp(Vector2(d["hasta"]), k))
		# POR EL AIRE: el dibujo sube y baja (en todas las pantallas); los pies siguen por el suelo.
		var arco: float = float(d.get("arco", 0.0))
		var sp = cuerpo.get("_sprite")
		if arco > 0.0 and sp is Node2D and d.has("sp0"):
			(sp as Node2D).position = Vector2(d["sp0"]) - Vector2(0.0, sin(PI * u) * arco)
		if u >= 1.0:
			_tm.crias._deslices.erase(d)
			# LA CRIA SE LEVANTA AL CAER (09/10): el escupitajo del Rey es solo dibujo y no tiene impacto, asi que la
			# cria se quedaba de charco hasta T_NACER_MAX.
			# (En el espejo no hay _por_nacer: se levanta igual, al caer.)
			if cria:
				_tm.crias._cria_cae(c)
				if _tm.caidos._por_nacer.has(c) or _pantalla._espejo:
					_tm.crias._nacer_cria(c)
			if _tm._es_mio(c) and _tm._quien == c and _tm._fase == Mod.Fase.MOVIENDO:
				_tm._inicio = cuerpo.global_position
const T_ESPERA_GOTA_RED := 6.0
const _TAvance := preload("res://scripts/fx/efecto_pixel_avance.gd")
const T_TRAS_MUERTE := 0.3          # lo que se le ve morir al brotado antes de que salgan sus crias (s)
const T_TRAS_COLA_TOPE_MS := 4000   # si la cola no acaba (o no hay pantalla), salen igual
