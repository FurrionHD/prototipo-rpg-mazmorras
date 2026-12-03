# ============================================================
# LA CABEZA DEL ENEMIGO: a por quien va, por donde y que esquiva
# (tema de combat_tactico.gd: combat.turno_mapa.ia_mapa; llega a el por _tm)
# ============================================================
extends RefCounted

const Pantalla = preload("res://scripts/ui/combat.gd")
const Mod = preload("res://scripts/ui/combat_tactico.gd")

var _pantalla: Pantalla
var _tm:
	get: return _pantalla.turno_mapa


func _init(pantalla: Pantalla) -> void:
	_pantalla = pantalla


# A que paso se acerca el enemigo. Algo mas vivo que tu, porque este lo miras sin tocar nada.
const VEL_ACERCARSE := 150.0
# EL TOPE del acercamiento, en segundos DE PELEA (a x2 dura la mitad). Llegue o no, actua.
const TOPE_ACERCARSE := 1.6
# Se da por atascado al que no avanza ni esto en ATASCO_T segundos: no tiene sentido agotar el tope
# empujando una pared.
const ATASCO_PX := 0.5
const ATASCO_T := 0.25
# El enemigo se arrima hasta esta fraccion de su alcance, no hasta el limite justo: parado en el
# borde exacto, el redondeo de la red podia dejarle a medio pixel de no llegar.
const ARRIMARSE := 0.75
const MAX_PEGADOS := 3
const RADIO_ESPERA := 128.0
const HUECO_ESPERA := 30.0
# Cuantos huecos se prueban alrededor de la presa.
const HUECOS_ANGULOS := 24
var _destino = null   # (06/10) a donde va a apartarse de un area tuya (null = se acerca a su presa como siempre)
var _t_acercar: float = 0.0
var _t_atasco: float = 0.0


# DESDE LEJOS: antes de echar a andar, si tiene lista una habilidad que YA pilla a alguien desde donde esta
# (el escupitajo, la tromba), la tirada de habilidad se hace aqui; si sale, la suelta sin moverse. La tirada
# se guarda para que _enemy_turn no tire otra vez: una por turno, ande o no.
var _tiradas: Dictionary = {}     # Combatant -> bool
var _decididas: Dictionary = {}   # Combatant -> AbilityData

func _decidir_de_lejos(e: Combatant) -> bool:
	if _pantalla._dps_on or e.silenciado() or e.charging != null \
			or _pantalla.enemigos.invocar._invocacion_lista(e) != null:
		return false
	var buenas: Array = []
	for ab in e.habilidades:
		if e.ability_ready(ab) and ab.invoca_cantidad <= 0 and _tm.formas_golpe.usa_huella(ab) and not ab.rayo_mana \
				and int(_tm.ataque_enemigo.mejor_apunte(e, ab)["n"]) > 0:
			buenas.append(ab)
	if buenas.is_empty():
		return false
	var sale: bool = randf() < e.prob_habilidad
	_tiradas[e] = sale
	if not sale:
		return false
	_decididas[e] = buenas[randi() % buenas.size()]
	return true


# La tirada de habilidad de este turno: la de _decidir_de_lejos si la hubo, o una nueva.
func sacar_tirada(e: Combatant) -> bool:
	if _tiradas.has(e):
		var t: bool = _tiradas[e]
		_tiradas.erase(e)
		return t
	return randf() < e.prob_habilidad


func sacar_decidida(e: Combatant) -> AbilityData:
	var ab: AbilityData = _decididas.get(e)
	_decididas.erase(e)
	return ab


# ------------------------------------------------------------
#  LAS ESTRELLAS Y LOS RAYOS (06/10, los mutantes del slime abisal)
# ------------------------------------------------------------
# Al MOVERSE en la pelea deja una ESTRELLA donde estaba (Combatant.deja_estrellas). No hacen nada solas: son las piezas
# de sus ataques. Como mucho estrellas_max (la mas vieja se apaga) y duran la pelea; las de uno que cae se apagan. Viajan
# y se pintan como los charcos (estilo 8), y no se pisan.
const ESTRELLA_PASO_MIN := 12.0   # lo que tiene que haberse movido para dejarla


# ------------------------------------------------------------
#  SU TURNO: el enemigo se acerca y luego actua
# ------------------------------------------------------------

# Lo llama _process en lugar de enemigos._enemy_turn. Si el bicho no tiene por que andar, actua ya.
func turno_enemigo(e: Combatant) -> void:
	_tm._terminar()
	_destino = null
	_ruta.clear()
	_rodeando = false
	var cuerpo: Node2D = _tm.cuerpo_de(e)
	var radio: float = _tm.radio_de(e)
	var presa: Combatant = _presa_de(e)
	_tiradas.erase(e)
	_decididas.erase(e)
	# A MI ESPALDA (31/10, el rey rata): se esconde detras de una rata suya y le cede el turno (CombatEnemigos._a_mi_espalda).
	_tm._cede.erase(e)
	if cuerpo != null and _tm._recular(e):
		_tm._tras_camara(e, cuerpo, _tm._turno_enemigo_de_siempre.bind(e))
		return
	# COLOCARSE FUERA DE TUS AREAS (06/10, lo pidio el jefe: "que los enemigos sean mas o menos inteligentes... si tienes
	# un area delante y te puedes poner fuera de ella SIGUIENDO PUDIENDO PEGAR a tu objetivo, lo haces; no que se salgan
	# siempre sin poder actuar"): si una huella tuya le va a caer ANTES de su proximo turno y hay un sitio a su alcance
	# FUERA de ella desde el que pega a su presa, va ahi y pega. Si no lo hay, lo de siempre (pegar manda). Provocado, no.
	if cuerpo != null and radio > 0.0 and presa != null and not e.aturdido() and not _provocado(e):
		# (10/10) EL TURNO YA ES SUYO al buscar sitio: _puede_estar mira contra quien choca por _quien, y con el del turno
		# anterior (uno de los tuyos) no veia a los tuyos como estorbo -- elegia sitios detras de ellos, se atascaba al
		# primer paso y pegaba desde dentro de tu area (playtest del 09/10).
		_tm._quien = e
		var peligro: Array = formas_peligro(e)
		var en_area: bool = not peligro.is_empty() and _en_peligro(e, _tm.pies_de(e), peligro)
		var llega_ya: bool = _tm.hueco_entre(e, presa) <= _tm.alcance_de(e) * ARRIMARSE
		var sitio = null
		# NO SIEMPRE (10/10, el jefe): con su probabilidad (EnemyData.prob_apartarse, 33 %); si no, a lo suyo.
		if not peligro.is_empty() and (en_area or not llega_ya) and randf() < e.prob_apartarse:
			sitio = _sitio_seguro(e, cuerpo, radio, presa, peligro)
		if sitio != null:
			# (No es a quien pega: al llegar pega por amenaza entre los que alcance, ver _turno_enemigo_de_siempre.)
			print("[ia] %s se coloca fuera de tu area, a tiro de %s" % [e.nombre, presa.nombre])
			_destino = sitio
			_ruta = _ruta_sitio.duplicate()
			_replanteado = false
			_tm._quien = e
			_tm._cuerpo = cuerpo
			_tm._foco = cuerpo
			_tm._presa = presa
			_tm._inicio = cuerpo.global_position
			_tm._radio = radio
			_t_acercar = 0.0
			_t_atasco = 0.0
			_tm._fase = Mod.Fase.ACERCANDO
			_pantalla._state = _pantalla.State.PAUSED
			_pantalla._pause_left = INF
			var arena0: ArenaCombate = _tm._arena()
			if arena0 != null and not _tm.escondidos._escondido(e):
				arena0.poner_circulo(_tm._inicio, _tm._radio, true)
			return
	# Aturdido pierde el turno de todas formas: andar y luego no hacer nada seria contarlo mal. Y el
	# que ya tiene a alguien a tiro no se mueve: pega desde donde esta (con la camara encima PRIMERO).
	if cuerpo == null or presa == null or radio <= 0.0 or e.aturdido() \
			or _tm.hueco_entre(e, presa) <= _tm.alcance_de(e) * ARRIMARSE:
		_tm._tras_camara(e, cuerpo, _tm._turno_enemigo_de_siempre.bind(e))
		return
	# Lo que ya llega desde aqui (un escupitajo) se suelta sin andar, si le sale la tirada.
	if _decidir_de_lejos(e):
		_tm._tras_camara(e, cuerpo, _tm._turno_enemigo_de_siempre.bind(e))
		return
	# RODEAR O ESPERAR (11/10): a un hueco libre alrededor de su presa, o a esperar atras si ya hay MAX_PEGADOS. Va por
	# el mismo camino que el que se aparta de tu area (_destino + _ruta, rodeando a los que estorban). Provocado, no:
	# va derecho a por quien le provoca.
	if not _provocado(e):
		_tm._quien = e
		var hueco = _hueco_alrededor(e, cuerpo, radio, presa)
		if hueco != null:
			_destino = hueco
			_ruta = _ruta_sitio.duplicate()
			_rodeando = true
			_replanteado = true   # no es huir de un area: si se atasca, actua desde donde este
	_tm._quien = e
	_tm._cuerpo = cuerpo
	_tm._foco = cuerpo
	_tm._presa = presa
	_tm._inicio = cuerpo.global_position
	_tm._radio = radio
	_t_acercar = 0.0
	_t_atasco = 0.0
	_tm._fase = Mod.Fase.ACERCANDO
	# El ATB se para mientras anda: es su turno, aunque todavia no haya decidido nada. PAUSED con la
	# cuenta en infinito, y la cuenta no se toca porque este tema se queda el fotograma (ver tick).
	_pantalla._state = _pantalla.State.PAUSED
	_pantalla._pause_left = INF
	var arena: ArenaCombate = _tm._arena()
	if arena != null and not _tm.escondidos._escondido(e):
		arena.poner_circulo(_tm._inicio, _tm._radio, true)


func _tick_acercando(delta: float) -> void:
	var dt: float = delta * _pantalla._vel_pelea
	_t_acercar += dt
	if _destino != null:
		_tick_apartarse(dt, delta)
		return
	if not is_instance_valid(_tm._cuerpo) or _tm._presa == null or not _tm._presa.is_alive():
		_actuar()
		return
	var falta: float = _tm.hueco_entre(_tm._quien, _tm._presa) - _tm.alcance_de(_tm._quien) * ARRIMARSE
	if falta <= 0.0 or _t_acercar >= TOPE_ACERCARSE:
		_actuar()
		return
	var hacia: Vector2 = _tm.pos_de(_tm._presa) - _tm._cuerpo.global_position
	var antes: Vector2 = _tm._cuerpo.global_position
	var quiere: float = minf(VEL_ACERCARSE * dt, falta)
	var nueva: Vector2 = Mod.paso(antes, hacia.normalized() * quiere, _tm._inicio, _tm._radio,
		_tm._dentro(_tm._arena()), _tm._puede_estar.bind(_tm._cuerpo))
	_tm._colocar(_tm._quien, _tm._cuerpo, nueva)
	_tm.gestos._animar(_tm._cuerpo, hacia, true, (nueva - antes) / maxf(delta, 0.0001))
	# ATASCADO (contra roca, o en el borde de su circulo): no se agota el tope empujando.
	if nueva.distance_to(antes) < ATASCO_PX:
		_t_atasco += dt
		if _t_atasco >= ATASCO_T:
			_actuar()
	else:
		_t_atasco = 0.0


# APARTANDOSE: anda hacia _destino (y al llegar, o atascado, hace su turno de siempre: pega si llega a alguien).
var _replanteado: bool = false
var _rodeando: bool = false   # (11/10) el _destino es un hueco alrededor de su presa, no un sitio fuera de tu area
var _ruta: Array = []         # los puntos de paso que le quedan (el ultimo es el sitio): rodea a los que estorban
var _ruta_sitio: Array = []   # la ruta del ultimo sitio que ha encontrado _sitio_seguro

func _tick_apartarse(dt: float, delta: float) -> void:
	if not is_instance_valid(_tm._cuerpo):
		_actuar()
		return
	var antes: Vector2 = _tm._cuerpo.global_position
	# RODEANDO (10/10, el jefe: "si puede rodear a las personas lo hace... si esta dentro de su alcance y lo puede hacer,
	# por que no hacerlo?"): primero al punto de paso, luego al sitio.
	var meta: Vector2 = _ruta[0] if not _ruta.is_empty() else (_destino as Vector2)
	var hacia: Vector2 = meta - antes
	if hacia.length() < 1.5 and not _ruta.is_empty():
		_ruta.pop_front()
		return
	if hacia.length() < 1.5 or _t_acercar >= TOPE_ACERCARSE:
		_destino = null
		_ruta.clear()
		_actuar()
		return
	var nueva: Vector2 = Mod.paso(antes, hacia.normalized() * minf(VEL_ACERCARSE * dt, hacia.length()), _tm._inicio, _tm._radio,
		_tm._dentro(_tm._arena()), _tm._puede_estar.bind(_tm._cuerpo))
	_tm._colocar(_tm._quien, _tm._cuerpo, nueva)
	_tm.gestos._animar(_tm._cuerpo, hacia, true, (nueva - antes) / maxf(delta, 0.0001))
	if nueva.distance_to(antes) < ATASCO_PX:
		_t_atasco += dt
		if _t_atasco >= ATASCO_T:
			# ATASCADO A MEDIO CAMINO y aun dentro (alguien se le ha puesto en medio): otro sitio desde aqui, una vez.
			if not _replanteado and _tm._quien != null:
				_replanteado = true
				var peligro: Array = formas_peligro(_tm._quien)
				if not peligro.is_empty() and _en_peligro(_tm._quien, _tm.pies_de(_tm._quien), peligro):
					var otro = _sitio_seguro(_tm._quien, _tm._cuerpo, maxf(_tm._radio - _tm._inicio.distance_to(_tm._cuerpo.global_position), 0.0),
						_tm._presa, peligro)
					if otro != null:
						_destino = otro
						_ruta = _ruta_sitio.duplicate()
						_t_atasco = 0.0
						return
			_destino = null
			_ruta.clear()
			_actuar()
	else:
		_t_atasco = 0.0


# ------------------------------------------------------------
#  LA IA QUE SE APARTA (06/10)
# ------------------------------------------------------------
# Lo que tus personajes van a soltar y se ve en el suelo: las cargas y habilidades retrasadas con su huella, y los
# conjuros apuntados que ya estan para disparar. Solo lo que le cae ANTES de que vuelva a actuar (si al conjuro le
# quedan frases, o la carga sale despues, no tiene prisa). Las que caen sobre los tuyos (buffs) no cuentan.

func formas_peligro(e: Combatant) -> Array:
	var out: Array = []
	var t_e: float = _pantalla.UMBRAL / maxf(e.spd(), 0.01)   # lo que tarda en volver a actuar
	for c in _pantalla._aliados_vivos():
		var cc: Combatant = c
		var t_c: float = maxf(_pantalla.UMBRAL - float(_pantalla._gauge.get(cc, 0.0)), 0.0) \
			/ maxf(cc.cast_spd() if _pantalla._casteos.has(cc) else cc.spd(), 0.01)
		if t_c > t_e:
			continue   # vuelve a actuar el antes: ya se apartara si hace falta
		# SU CARGA o SU HABILIDAD RETRASADA, si sale en su proximo turno.
		var d: Array = _tm.caidos._cargas.get(cc, [])
		if d.size() >= 2 and cc.charging != null and not cc.charging.forma_a_aliados \
				and (cc.retrasando and cc.charging.carga_turnos <= 0 or not cc.retrasando and cc.charge_left <= 1):
			var f = _tm.formas_golpe.forma_de(d[0], cc, d[1])
			if f != null:
				out.append(f)
		# SU CONJURO, si ya lo tiene recitado (el proximo turno lo suelta) y apuntado.
		if _pantalla._casteos.has(cc):
			var k: Dictionary = _pantalla._casteos[cc]
			var sp = k.get("spell")
			var pt = k.get("punto")
			if sp is SpellData and pt is Vector2 and int(k.get("idx", 0)) >= (sp as SpellData).longitud() \
					and _tm.hechizos_mapa.usa_huella_hechizo(sp) and not (sp as SpellData).forma_a_aliados:
				var fh = _tm.formas_golpe.forma_de(_tm.hechizos_mapa.huella_hechizo(sp), cc, pt)
				if fh != null:
					out.append(fh)
	return out


# ------------------------------------------------------------
#  RODEAR Y ESPERAR ATRAS (11/10)
# ------------------------------------------------------------

# Cuantos enemigos (sin contar a 'sin') tiene ya ENCIMA 'presa': los que le llegan y los que estan a punto (a menos de
# PEGADO_LLEGANDO mas): el que va de camino a su hueco ya ocupa plaza, o el siguiente se metia de cuarto.
const PEGADO_LLEGANDO := 40.0

func _pegados(presa: Combatant, sin: Combatant = null) -> int:
	var n: int = 0
	for o in _pantalla._enemies:
		if o == sin or not (o as Combatant).is_alive() or _tm.cuerpo_de(o) == null:
			continue
		if _tm.hueco_entre(o, presa) <= _tm.alcance_de(o) * ARRIMARSE + PEGADO_LLEGANDO:
			n += 1
	return n


# ¿Cabe la caja de 'cuerpo' con su nodo en 'p' a 'hueco' o mas de la de cualquier otro enemigo vivo?
func _lejos_de_los_suyos(cuerpo: Node2D, p: Vector2, hueco: float) -> bool:
	var caja: Rect2 = _tm._caja_en(cuerpo, p)
	for o in _pantalla._enemies:
		if not (o as Combatant).is_alive():
			continue
		var otro: Node2D = _tm.cuerpo_de(o)
		if not is_instance_valid(otro) or otro == cuerpo:
			continue
		if Cuerpos.hueco_entre(caja, Cuerpos.caja_de(otro)) < hueco:
			return false
	return true


# EL HUECO A DONDE VA (el NODO, no los pies), o null si lo mejor es ir en recto como siempre. Con menos de MAX_PEGADOS
# pegados a la presa: un sitio desde el que le pega, alrededor de ella y apartado de los suyos. Con MAX_PEGADOS: uno a
# RADIO_ESPERA, mas apartado aun. De los que llega andando este turno, el que menos le hace andar; si no llega a
# ninguno, el mas cercano (anda hacia el lo que pueda y se queda a medio camino).
func _hueco_alrededor(e: Combatant, cuerpo: Node2D, radio: float, presa: Combatant):
	if presa == null or cuerpo == null or radio <= 0.0:
		return null
	var esperar: bool = _pegados(presa, e) >= MAX_PEGADOS
	var desde: Vector2 = cuerpo.global_position
	var off: Vector2 = _tm.pies_de(e) - desde
	var dentro: Rect2 = _tm._dentro(_tm._arena())
	var caja_p: Rect2 = _tm.bulto_de(presa)
	var centro: Vector2 = caja_p.get_center()
	var media: Vector2 = caja_p.size * 0.5
	var arrimo: float = _tm.alcance_de(e) * ARRIMARSE
	var hueco_min: float = HUECO_ESPERA if esperar else Mod.HUECO_ENEMIGOS
	# Los huecos libres alrededor de la presa.
	var huecos: Array = []
	for k in HUECOS_ANGULOS:
		var u: Vector2 = Vector2.RIGHT.rotated(TAU * float(k) / float(HUECOS_ANGULOS))
		var pies: Vector2
		if esperar:
			pies = centro + u * RADIO_ESPERA
		else:
			# Del centro de la presa al borde de su caja en esa direccion, y de ahi lo que pisa y medio alcance.
			var al_borde: float = minf(media.x / maxf(absf(u.x), 0.001), media.y / maxf(absf(u.y), 0.001))
			pies = centro + u * (al_borde + _tm.radio_pisa(e) + arrimo * 0.5)
			if _hueco_desde(e, pies, presa) > arrimo:
				continue
		var p: Vector2 = pies - off
		if _tm._puede_estar(p, cuerpo) and _lejos_de_los_suyos(cuerpo, p, hueco_min):
			huecos.append(p)
	if huecos.is_empty():
		return null
	# El que LLEGA este turno y menos le hace andar.
	var mejor = null
	var nota_mejor: float = INF
	var lejano: Vector2 = huecos[0]
	for p in huecos:
		if desde.distance_to(p) < desde.distance_to(lejano):
			lejano = p
		if desde.distance_to(p) > radio:
			continue
		var ruta: Array = _ruta_hasta(desde, p, cuerpo, radio, dentro, nota_mejor)
		if ruta.is_empty():
			continue
		var nota: float = _largo_ruta(desde, ruta)
		if nota < nota_mejor:
			nota_mejor = nota
			mejor = p
			_ruta_sitio = ruta
	# NO LLEGA A NINGUNO este turno: el sitio de su circulo mas cerca del hueco libre mas cercano (rodeando a los que
	# estorban). En recto se quedaba clavado detras del primero de los suyos que tuviera delante.
	if mejor == null:
		var d_mejor: float = desde.distance_to(lejano) - 4.0   # tiene que acercarle algo
		for anillo in [0.4, 0.7, 1.0]:
			for k in 16:
				var q: Vector2 = Mod._acotar(desde + Vector2.RIGHT.rotated(TAU * float(k) / 16.0) * radio * float(anillo),
					desde, radio, dentro)
				var d: float = q.distance_to(lejano)
				# (Solo _puede_estar: el paso intermedio puede quedar cerca de uno de los suyos si no se le ACERCA; con la
				# exigencia del hueco final, el que empieza en fila con los suyos no encontraba ni un sitio a donde ir.)
				if d >= d_mejor or not _tm._puede_estar(q, cuerpo):
					continue
				var ruta2: Array = _ruta_hasta(desde, q, cuerpo, radio, dentro, INF)
				if ruta2.is_empty():
					continue
				d_mejor = d
				mejor = q
				_ruta_sitio = ruta2
	if mejor == null:
		return null
	if esperar:
		print("[ia] %s espera atras: %s ya tiene %d encima" % [e.nombre, presa.nombre, MAX_PEGADOS])
	return mejor


func _provocado(e: Combatant) -> bool:
	for c in _pantalla._aliados_vivos():
		if c.provocar_turnos > 0 and e in c.provocados:
			return true
	return false


# El hueco de 'a' a 'b' si 'a' tuviera los pies en 'pies' (hueco_entre, en un sitio supuesto).
func _hueco_desde(a: Combatant, pies: Vector2, b: Combatant) -> float:
	var r: Rect2 = _tm.bulto_de(b)
	var cerca := Vector2(clampf(pies.x, r.position.x, r.end.x), clampf(pies.y, r.position.y, r.end.y))
	return pies.distance_to(cerca) - _tm.radio_pisa(a)


# ¿Le pilla alguna de 'formas' con los pies en 'pies'? (su cuerpo tal como se ve, movido alli)
# 'holgado' (10/10): con su caja en CUALQUIER orientacion (un cuadrado del lado mas largo, y un poco de margen). Para el
# sitio al que va: llega mirando hacia donde ha andado, y la caja de los alargados gira con la mirada (EnemyData.cuerpo_en);
# medido con la de antes de andar, el Minotauro llegaba "fuera" con la caja tumbada dentro de tu area.
func _en_peligro(e: Combatant, pies: Vector2, formas: Array, holgado: bool = false) -> bool:
	var r: Rect2 = _tm.bulto_de(e)
	r.position += pies - _tm.pies_de(e)
	if holgado:
		var lado: float = maxf(r.size.x, r.size.y) + 12.0
		r = Rect2(r.get_center() - Vector2(lado, lado) * 0.5, Vector2(lado, lado))
	for f in formas:
		if f.toca(r):
			return true
	return false


# EL SITIO SEGURO: de lo que alcanza andando este turno (anillos alrededor de donde esta), los que no pisa ninguna de
# 'formas' Y desde los que LLEGA a su presa; de esos, el que menos le hace andar. null = no hay ninguno.
# Cada cuantos px se prueba un anillo de sitios en _sitio_seguro.
const PASO_ANILLO := 12.0

func _sitio_seguro(e: Combatant, cuerpo: Node2D, radio: float, presa: Combatant, formas: Array):
	var desde: Vector2 = cuerpo.global_position
	var off: Vector2 = _tm.pies_de(e) - desde
	var dentro: Rect2 = _tm._dentro(_tm._arena())
	var mejor = null
	var nota_mejor: float = INF
	# ANILLOS CADA PASO_ANILLO px hasta lo que anda, no al 35/65/100 % de lo que anda (15/10, lo destapo prueba_retraso_barra):
	# el sitio bueno -fuera de tu area y aun a tiro- es una franja estrecha pegada a su presa, y con anillos proporcionales
	# caia entre dos segun su Agilidad. Un slime MAS agil (radio 115: anillos a 40/75/115) no la encontraba y uno mas lento
	# (64: a 22/42) si; se quedaba dentro de tu area teniendo sitio. La nota sigue siendo lo que anda: gana el mas cercano.
	var anillos: Array = []
	var d_anillo: float = PASO_ANILLO
	while d_anillo < radio:
		anillos.append(d_anillo)
		d_anillo += PASO_ANILLO
	anillos.append(radio)
	for anillo in anillos:
		for k in 16:
			var p: Vector2 = desde + Vector2.RIGHT.rotated(TAU * float(k) / 16.0) * float(anillo)
			p = Mod._acotar(p, desde, radio, dentro)
			if not _tm._puede_estar(p, cuerpo) or _en_peligro(e, p + off, formas, true):
				continue
			if presa != null and _hueco_desde(e, p + off, presa) > _tm.alcance_de(e) * ARRIMARSE:
				continue   # desde ahi no le pega: no le vale
			# Y QUE SE PUEDA LLEGAR ANDANDO (10/10, playtest del 09/10: el Minotauro "se colocaba fuera" y se quedaba
			# dentro: el sitio estaba libre, pero para llegar tenia que pasar a traves de uno de los tuyos y se atascaba al
			# primer paso). En recto o RODEANDO por un punto de paso (a la espalda de su presa, si es lo que queda libre),
			# sin pasarse de lo que anda en su turno. La nota es lo que anda.
			var ruta: Array = _ruta_hasta(desde, p, cuerpo, radio, dentro, nota_mejor)
			if ruta.is_empty():
				continue
			var nota: float = _largo_ruta(desde, ruta)
			if nota < nota_mejor:
				nota_mejor = nota
				mejor = p
				_ruta_sitio = ruta
	return mejor


# LA RUTA de 'desde' a 'hasta' (su nodo): [hasta] si va en recto, [paso, hasta] si tiene que rodear por un punto de paso
# (de los de su circulo), o [] si no llega (o le cuesta mas de 'tope', o mas de lo que anda en su turno).
func _ruta_hasta(desde: Vector2, hasta: Vector2, cuerpo: Node2D, radio: float, dentro: Rect2, tope: float) -> Array:
	# (con holgura: rozando con los demas anda algo menos de lo que dice VEL_ACERCARSE, y si no le llega se queda dentro)
	var anda: float = minf(VEL_ACERCARSE * TOPE_ACERCARSE * 0.75, tope)
	if desde.distance_to(hasta) > anda:
		return []
	if _camino_libre(desde, hasta, cuerpo):
		return [hasta]
	var mejor: Array = []
	var largo_mejor: float = anda
	for anillo in [0.5, 0.8, 1.0]:
		for k in 16:
			var w: Vector2 = Mod._acotar(desde + Vector2.RIGHT.rotated(TAU * float(k) / 16.0) * radio * float(anillo),
				desde, radio, dentro)
			var largo: float = desde.distance_to(w) + w.distance_to(hasta)
			if largo >= largo_mejor or not _tm._puede_estar(w, cuerpo):
				continue
			if _camino_libre(desde, w, cuerpo) and _camino_libre(w, hasta, cuerpo):
				largo_mejor = largo
				mejor = [w, hasta]
	return mejor


func _largo_ruta(desde: Vector2, ruta: Array) -> float:
	var largo: float = 0.0
	var a: Vector2 = desde
	for q in ruta:
		largo += a.distance_to(q)
		a = q
	return largo


# ¿Llega de 'desde' a 'hasta' (su nodo) en recto sin toparse con nadie ni con la pared? Como lo anda (paso/_puede_estar),
# y ademas con su caja en CUALQUIER orientacion (_cabe_girado): al echar a andar se gira, la caja de los alargados gira
# con el (tumbada es mas ancha) y se quedaba trabado contra el que tenia a un palmo, sin poder ni seguir ni salir.
func _camino_libre(desde: Vector2, hasta: Vector2, cuerpo: Node2D) -> bool:
	var pasos: int = maxi(1, ceili(desde.distance_to(hasta) / 4.0))
	for k in range(1, pasos + 1):
		var q: Vector2 = desde.lerp(hasta, float(k) / float(pasos))
		if not _tm._puede_estar(q, cuerpo) or not _cabe_girado(q, cuerpo):
			return false
	return true


# Su caja como un cuadrado del lado mas largo (gire hacia donde gire) en 'p' no se mete en la de ninguno de los tuyos mas de
# lo que ya lo este ahora (el que ya esta pegado puede salir).
func _cabe_girado(p: Vector2, cuerpo: Node2D) -> bool:
	var r: Rect2 = _tm._caja_en(cuerpo, p)
	var lado: float = maxf(r.size.x, r.size.y)
	var cuadrado := Rect2(r.get_center() - Vector2(lado, lado) * 0.5, Vector2(lado, lado))
	var r0: Rect2 = Cuerpos.caja_de(cuerpo)
	var cuadrado0 := Rect2(r0.get_center() - Vector2(lado, lado) * 0.5, Vector2(lado, lado))
	for c in _pantalla._aliados:
		if not c.is_alive():
			continue
		var otro: Node2D = _tm.cuerpo_de(c)
		if not is_instance_valid(otro) or otro == cuerpo:
			continue
		var caja_o: Rect2 = Cuerpos.caja_de(otro)
		var h: float = Cuerpos.hueco_entre(cuadrado, caja_o)
		if h < 0.0 and h < Cuerpos.hueco_entre(cuadrado0, caja_o):
			return false
	return true


func _actuar() -> void:
	var e: Combatant = _tm._quien
	var andado: bool = e != null and is_instance_valid(_tm._cuerpo) and _tm._cuerpo.global_position.distance_to(_tm._inicio) > Mod.POSADA_HOLGURA
	# DEJA UNA ESTRELLA donde estaba (06/10, el cielo nocturno y el de mil ojos), si de verdad se ha movido.
	if e != null and e.deja_estrellas and is_instance_valid(_tm._cuerpo) \
			and _tm._cuerpo.global_position.distance_to(_tm._inicio) > ESTRELLA_PASO_MIN:
		_tm.charcos.poner_estrella(e, _tm._inicio + (_tm.pies_de(e) - _tm._cuerpo.global_position))
	if is_instance_valid(_tm._cuerpo):
		var mira: Vector2 = _tm.pos_de(_tm._presa) - _tm._cuerpo.global_position \
			if _tm._presa != null else _tm.gestos._mirada_de(_tm._cuerpo)
		_tm.gestos._animar(_tm._cuerpo, mira, false)
	_tm._terminar()
	# La cuenta a cero: si su turno no la vuelve a poner (casi todos acaban en _pausa_lectura, que
	# si), el siguiente fotograma la pelea sigue sola en vez de quedarse en pausa para siempre.
	_pantalla._pause_left = 0.0
	# (03/12, ballesta) SE HA MOVIDO: los garfios del Virote de clavo y Ya te tengo (Recarga rapida). Si cae, su turno se acaba aqui; si
	# le han disparado, se ve antes de que haga lo suyo.
	if andado and e.is_alive() and _pantalla._state != _pantalla.State.FINISHED:
		var algo: bool = _pantalla.habilidades.tiro.garfios(e)
		if not algo:
			algo = _pantalla.habilidades.tiro.ya_te_tengo(e)
		if not e.is_alive():
			_pantalla.muertes._morir_enemigo(e)
			if _pantalla._vivos().is_empty():
				_pantalla.final_pelea._end(true)
			else:
				_pantalla.salidas._pausa_lectura()
			return
		if algo:
			_tm._tras_verlo(e, _tm._turno_enemigo_de_siempre.bind(e))
			return
	if e != null and e.is_alive() and _pantalla._state != _pantalla.State.FINISHED:
		_tm._tras_camara(e, _tm.cuerpo_de(e), _tm._turno_enemigo_de_siempre.bind(e))


# A QUIEN SE ACERCA: al de los tuyos que tenga mas cerca (por el hueco, como se mide el alcance). No
# es necesariamente a quien pega: eso lo sortea _enemy_turn por amenaza ENTRE LOS QUE ALCANZA al
# acabar de andar (ver objetivos._elegir_objetivo_enemigo). Si no alcanza a nadie, pierde el ataque.
func _presa_de(e: Combatant) -> Combatant:
	var mejor: Combatant = null
	var d_mejor: float = INF
	# PROVOCADO (la Provocacion del escudo, 25/09): va a por quien le provoca, el mas cercano si son varios.
	# Luego, al pegar, el sorteo sigue inclinado hacia el (combat_objetivos._peso_aggro).
	for c in _pantalla._aliados_vivos():
		if c.provocar_turnos > 0 and e in c.provocados:
			var dp: float = _tm.hueco_entre(e, c)
			if dp < d_mejor:
				d_mejor = dp
				mejor = c
	if mejor != null:
		return mejor
	# OLOR A SANGRE (el acechador): se acerca a quien sangra, este donde este (combat_objetivos.presa_por_olor).
	var olor: Combatant = _pantalla.objetivos.presa_por_olor(e, _pantalla._aliados_vivos())
	if olor != null:
		return olor
	# EL DECRETO (07/10, el Rey tirano): sus subditos se acercan al marcado, este donde este.
	var marcado: Combatant = _pantalla.objetivos.presa_por_decreto(e)
	if marcado != null:
		return marcado
	# LA AMENAZA Y LO QUE LE LLEGA ESTE TURNO (30/09, CombatObjetivos): el de mas peso de su tabla ENTRE LOS QUE
	# ALCANZA andando este turno; solo persigue a uno que no le llega si pesa PERSEGUIR_X veces mas. Sin nadie a
	# tiro este turno, el de mas peso. A igual peso, el mas cercano.
	var mejor_llega: Combatant = null
	var w_llega: float = -1.0
	var mejor_todo: Combatant = null
	var w_todo: float = -1.0
	var radio: float = _tm.radio_de(e)
	for c in _pantalla._aliados_vivos():
		var hueco: float = _tm.hueco_entre(e, c)
		var w: float = _pantalla.objetivos._peso_aggro(c, e) / (1.0 + hueco * 0.002)
		# YA TIENE MAX_PEGADOS ENCIMA (11/10) y yo no soy uno de ellos: mejor otro de los tuyos con sitio.
		if hueco > _tm.alcance_de(e) * ARRIMARSE + 6.0 and _pegados(c, e) >= MAX_PEGADOS:
			w *= 0.3
		if w > w_todo:
			w_todo = w
			mejor_todo = c
		if hueco - _tm.alcance_de(e) <= radio and w > w_llega:
			w_llega = w
			mejor_llega = c
	if mejor_llega != null and w_todo < w_llega * _pantalla.objetivos.PERSEGUIR_X:
		return mejor_llega
	return mejor_todo
