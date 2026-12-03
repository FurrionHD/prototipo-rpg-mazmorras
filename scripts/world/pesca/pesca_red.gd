# ============================================================
# LA PESCA EN RED: choques, mordidas remotas, publicar el corcho, sedales, candados, peces de red y el espejo
# (tema de fishing_spot.gd; llega a la capa por _lago)
# ============================================================
extends RefCounted

const Mod = preload("res://scripts/world/fishing_spot.gd")

var _lago   # la capa que pinta (un Node: no cuenta referencias, no hay circulo)


func _init(capa) -> void:
	_lago = capa


var _corcho_base: Vector2 = Vector2.ZERO   # donde flota (sin el temblor encima)
var _corcho_ultimo_pos: Vector2 = Vector2.INF
var _corcho_ultimo_modo: int = 0   # lo ultimo publicado (ver _publicar_mi_corcho)
var _t_corcho: float = 0.0

# Los sedales de los demas pescadores: peer -> {hilo, corcho, pos}. Ver corcho_de.
var _sedales: Dictionary = {}
var _t_cabeceo: float = 0.0


# El pez LIBRE que choca con un corcho puesto en 'donde' (coordenadas locales del charco), o null.
# Suelto porque lo usan las dos mordidas: la mia (_paso_espera) y la de cada pescador remoto
# (_mordidas_remotas). Una sola regla de colision para todos, que es justo lo que hace que las dos
# maquinas no puedan discrepar sobre quien ha picado.
func _pez_que_choca(donde: Vector2) -> Dictionary:
	for p in _lago._peces:
		if int(p.get("de", 0)) != 0 or _lago.peces._pez_es(p):
			continue   # ya lo esta peleando alguien
		var d: Vector2 = (p["pos"] as Vector2) - donde
		if absf(d.x) < float(p["largo"]) * 0.5 + 6.0 and absf(d.y) < float(p["alto"]) * 0.5 + 6.0:
			return p
	return {}   # {} = ninguno, el mismo convenio que _pez en todo el archivo


# DUEÑO: resuelve la mordida de los pescadores remotos. Corre en cada frame porque los peces se
# mueven en cada frame; es una pasada por una lista de seis como mucho.
func _mordidas_remotas() -> void:
	if _lago._corchos.is_empty():
		return
	for peer in _lago._corchos:
		var c: Dictionary = _lago._corchos[peer]
		if not bool(c.get("activo", false)):
			continue
		var p: Dictionary = _pez_que_choca(c["pos"])
		if p.is_empty():
			continue
		# Se le reserva AQUI, antes de avisarle. Si esperase a su respuesta, en ese viaje de ida y
		# vuelta el mismo pez podria picarle tambien a otro.
		p["de"] = peer
		p["de_t"] = Game.reloj_pisos.reloj_mundo()   # cuando se le reservo (ver _caducar_candados)
		c["activo"] = false   # ya tiene pieza: su corcho deja de pescar hasta que resuelva
		Net.pesca.avisar_mordida(peer, int(p.get("nonce", 0)))

func _publicar_mi_corcho(delta: float) -> void:
	var pescando: bool = _lago._estado == Mod.ESPERA and _lago._pez.is_empty() and not _lago._espero_mordida
	var modo: int = Mod.CORCHO_PESCANDO if pescando else \
		(Mod.CORCHO_VISIBLE if _lago._estado in [Mod.ESPERA, Mod.PICANDO, Mod.TIRON, Mod.LUCHA, Mod.COBRO] else Mod.CORCHO_NADA)
	# NI PESCO NI PESCABA: no hay nada que contar. Sin esto, ahora que esto corre tambien para el dueño
	# y con la pesca cerrada, cada charco del piso mandaria un "no estoy pescando" cada CORCHO_LATIDO
	# para siempre.
	if modo == Mod.CORCHO_NADA and _corcho_ultimo_modo == Mod.CORCHO_NADA:
		return
	_t_corcho -= delta
	if modo == _corcho_ultimo_modo and _corcho_base.distance_to(_corcho_ultimo_pos) < 1.0 \
			and _t_corcho > 0.0:
		return
	_t_corcho = Mod.CORCHO_LATIDO
	_corcho_ultimo_modo = modo
	_corcho_ultimo_pos = _corcho_base
	Net.pesca.publicar_corcho(_corcho_base, modo)


# EL SEDAL DE OTRO: su hilo y su corcho en el agua. Se guarda la posicion y se repinta cada frame en
# _pintar_sedales, porque el ORIGEN (su cuerpo) se mueve aunque el corcho no.
func _corcho_visual(peer: int, pos: Vector2, activo: bool) -> void:
	if not activo:
		var viejo: Dictionary = _sedales.get(peer, {})
		if not viejo.is_empty():
			(viejo["hilo"] as Node).queue_free()
			(viejo["corcho"] as Node).queue_free()
			_sedales.erase(peer)
		return
	if not _sedales.has(peer):
		# Su caña y su sedal, con el mismo dibujo que el tuyo (ver CanaPesca). 'corcho' es la caña: se
		# queda la clave para no tocar a quien los libera.
		var hilo := CanaPesca.new()
		hilo.parte = CanaPesca.Parte.SEDAL
		hilo.color_hilo = Mod.COLOR_HILO_AJENO
		_lago.add_child(hilo)
		var corcho := CanaPesca.new()
		_lago.add_child(corcho)
		_sedales[peer] = {"hilo": hilo, "corcho": corcho, "pos": pos}
	_sedales[peer]["pos"] = pos


# Repinta los sedales ajenos. El arco del hilo es el MISMO de _pintar_hilo (misma parabola de tres
# puntos), solo que colgando de SU cuerpo en vez del mio.
#
# Y el corcho CABECEA cuando ese pescador tiene un pez enganchado -- se sabe sin mandar nada nuevo:
# el 'de' de cada pez ya viaja en la foto del charco y es su peer id. Ese cabeceo es todo el aviso
# visual de "a tu compañero le ha picado".
func _pintar_sedales(delta: float) -> void:
	if _sedales.is_empty():
		return
	_t_cabeceo += delta
	for peer in _sedales:
		var s: Dictionary = _sedales[peer]
		var cuerpo = Net.pesca.cuerpo_de(peer)
		var hilo: CanaPesca = s["hilo"]
		var cana: CanaPesca = s["corcho"]
		if cuerpo == null:
			hilo.visible = false
			cana.visible = false
			continue
		hilo.visible = true
		cana.visible = true
		var fin: Vector2 = s["pos"]
		if _tiene_pieza(peer):
			fin += Vector2(0.0, sin(_t_cabeceo * Mod.CABECEO_VEL) * Mod.CABECEO_ALTO)
		var dir: Vector2 = (fin - (_lago.to_local(cuerpo.global_position) + Vector2(0.0, -10.0))).normalized()
		if cuerpo.has_method("mirar_hacia"):
			cuerpo.mirar_hacia(dir)
		var mano: Vector2 = cuerpo.global_position + Vector2(0.0, -10.0)
		if cuerpo.has_method("mano_global"):
			mano = cuerpo.mano_global(CanaPesca.mano_izquierda(dir))
		cana.base = _lago.to_local(mano)
		cana.dir = dir
		cana.actualizar()
		hilo.base = cana.base
		hilo.dir = dir
		hilo.corcho = fin
		hilo.actualizar()


# ¿Ese pescador tiene un pez enganchado? El 'de' de cada pez es su peer id y viaja en la foto, asi
# que esto vale igual en el dueño y en un espejo.
func _tiene_pieza(peer: int) -> bool:
	for p in _lago._peces:
		if int(p.get("de", 0)) == peer:
			return true
	return false


func _caducar_candados() -> void:
	for p in _lago._peces:
		if int(p.get("de", 0)) == 0:
			continue
		if Game.reloj_pisos.reloj_mundo() - float(p.get("de_t", 0.0)) > Mod.CANDADO_MAX:
			p["de"] = 0


func _idx_por_nonce(nonce: int) -> int:
	for i in _lago._peces.size():
		if int(_lago._peces[i].get("nonce", 0)) == nonce:
			return i
	return -1


# DUEÑO: suelta lo que tuviera reservado un peer (recoge el sedal, se va del piso, se desconecta).
func _soltar_peces_de(peer: int) -> void:
	for p in _lago._peces:
		if int(p.get("de", 0)) == peer:
			p["de"] = 0


# ESPEJO: crea el rectangulo de un pez que aun no tenia. La especie y la talla NO viajan: salen del
# mismo sorteo sembrado que uso el dueño (semilla del piso + epoca + celda + nonce), asi que las dos
# maquinas sacan exactamente el mismo bicho sin gastar un byte en ello.
#
# LA FORMULA TIENE QUE SER LA MISMA QUE LA DE _rng_pez, letra por letra. Si se le añade algo alli y
# aqui no, el invitado ve otra especie y otra talla en el mismo pez y no da ni un error.
func _nacer_pez_espejo(nonce: int, pos: Vector2) -> Dictionary:
	if _lago.tabla == null:
		return {}
	var r := RandomNumberGenerator.new()
	r.seed = hash([_lago.peces._semilla(), Game.reloj_pisos.epoca_actual(), _lago.celda.x, _lago.celda.y, nonce])
	var d: MaterialData = _lago.tabla.elegir(_lago.peces._piso(), r)
	if d == null:
		return {}
	var cm: float = d.talla_desde(MaterialData.tirada_talla(r))
	var tam_agua: Vector2 = _lago.tam_px()
	var largo: float = clampf(cm * Mod.PX_POR_CM, Mod.LARGO_MIN,
		minf(tam_agua.x, tam_agua.y) * Mod.LARGO_MAX_FRAC)
	var alto: float = maxf(2.0, largo / maxf(1.2, d.esbeltez))
	# EL MISMO constructor que usa el dueño: es lo que garantiza que el invitado vea el mismo bicho.
	var spr: Sprite2D = _lago.peces._crear_sprite_pez(d, largo)
	var p: Dictionary = {
		"spr": spr, "data": d, "cm": cm, "largo": largo, "alto": alto,
		"talla": PezSprites.talla_de(largo), "aleteo": 0.0,
		"pos": pos, "vel": Vector2.RIGHT, "t_giro": 0.0, "cebo": false, "de": 0, "nonce": nonce,
	}
	_lago.peces._colocar(p)
	return p


# ESPEJO: entre foto y foto (10 Hz) los peces se acercan a su ultimo destino conocido. Sin esto se
# moverian a tirones de diez por segundo, que es exactamente lo que se ve mal.
func _interpolar_peces(delta: float) -> void:
	var t: float = 1.0 - exp(-Mod.SUAVIZADO_RED * delta)
	for i in mini(_lago._peces.size(), _lago._destinos.size()):
		var p: Dictionary = _lago._peces[i]
		# EL QUE TENGO ENGANCHADO NO. Ese lo lleva el minijuego (esta clavado en la punta del sedal),
		# y perseguir su destino de la foto era lo que le hacia pasearse por el charco mientras
		# forcejeabas con el. Con el candado arreglado el dueño ya no lo mueve, pero la ultima foto
		# antes de la mordida sigue de camino: esto lo remata.
		if _lago.peces._pez_es(p):
			continue
		var destino: Vector2 = _lago._destinos[i][0]
		p["pos"] = (p["pos"] as Vector2).lerp(destino, t)
		var spr: Sprite2D = p["spr"]
		spr.rotation = lerp_angle(spr.rotation, float(_lago._destinos[i][1]), t)
		# El espejo NO simula, pero el coleteo si es suyo: bate por su cuenta a la velocidad a la
		# que le ve moverse. Sin esto los peces del invitado se deslizarian tiesos.
		p["aleteo"] = fmod(float(p["aleteo"]) + delta * (destino - (p["pos"] as Vector2)).length()
			* Mod.SUAVIZADO_RED * Mod.ALETEO_POR_PX, float(PezSprites.FRAMES))
		spr.region_rect = _lago.peces._region_pez(p["data"], int(p["talla"]), int(p["aleteo"]))
		_lago.peces._colocar(p)
