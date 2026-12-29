# ============================================================
# EL GESTO DE CADA CUERPO en el mapa
# (tema de combat_tactico.gd: combat.turno_mapa.gestos; llega a el por _tm)
# ============================================================
extends RefCounted

const Pantalla = preload("res://scripts/ui/combat.gd")
const Mod = preload("res://scripts/ui/combat_tactico.gd")

var _pantalla: Pantalla
var _tm:
	get: return _pantalla.turno_mapa


func _init(pantalla: Pantalla) -> void:
	_pantalla = pantalla


# ------------------------------------------------------------
#  EL GESTO DEL CUERPO en el mapa (24/09)
# ------------------------------------------------------------
# Cuando la pelea avisa de que uno de los tuyos hace su gesto (CombatFX.gesto_iniciado), lo hace SU
# CUERPO DEL MAPA, mirando hacia donde golpea (su _facing: apuntando ya se giro hacia el raton). La
# animacion la dice el estilo de la habilidad (CombatFX.ANIM_CUERPO_MAPA); sin ella, el golpe de su
# arma. Al acabar vuelve a la guardia (o a la pose de carga, si esta cargando).
# El MOLINETE no es una animacion sino un GIRO: la pose de espada extendida pasando por las ocho
# direcciones, dos vueltas en el sentido de las agujas como su estela (BarridoAire.GIRO).
const T_VUELTA_MOLINETE := 0.2    # = BarridoAire.T_ENTRE: una vuelta por golpe
# Los gestos que se REPITEN en cada golpe, y su version con la mano izquierda (dos dagas).
const _GESTOS_QUE_DEFIENDEN := ["defensa", "voto_larga", "golpe_escudo", "embestida_escudo", "provoca_escudo",
	"amparo_escudo", "rodela_escudo"]
# El gesto que es LA VUELTA de otro (el reves, del tajo): empieza un fotograma mas adelante. Su IMPACTO_ANIM_MAPA ya lo cuenta.
const _TEfectosSdf = preload("res://scripts/fx/efectos_sdf.gd")   # (27/12) los efectos nuevos de los personajes nuevos
const SIGUE_DE := {"reves_espada": "tajo_espada"}
const _REPITE_POR_GOLPE := {"tajo_daga": "tajo_daga_izq", "punalada_daga": "punalada_daga_izq",
	# El estoque (una mano siempre): la finta y el pinchazo de la Danza, uno por golpe.
	"finta_estoque": "finta_estoque", "pinchazo_estoque": "pinchazo_estoque",
	# (26/11) y sus estocadas: la Estocada doble del arbol (Estocada penetrante, Avance cubierto) pincha dos veces.
	"estocada_honda": "estocada_honda", "estocada_estoque": "estocada_estoque",
	# Las puñaladas de tras la bomba (CombatFX las avisa ya con su nombre: ANIM_SIGUIENTE_MAPA).
	"tajo_daga_solo": "tajo_daga_solo",
	# La espada corta (25/09): con una, siempre la derecha; con dos, alternando (MunecoJugador los cambia
	# por los de las dos espadas).
	"tajo_espada": "tajo_espada_izq", "reves_espada": "reves_espada_izq", "barrido_espada": "barrido_espada_izq", "tajo_bajo_espada": "tajo_bajo_espada_izq", "tajo_paso_espada": "tajo_paso_espada_izq",
	# La maza (26/09): igual que la espada corta. El Demoledor con dos NO: es un gesto de las dos manos a la vez.
	"mazazo_maza": "mazazo_maza_izq", "rompe_maza": "rompe_maza_izq", "culatazo_maza": "culatazo_maza_izq",
	# La Andanada de la ballesta (03/10): un disparo por virote.
	"andanada_ballesta": "andanada_ballesta"}

# 'mano': la del golpe (0 derecha, 1 izquierda; -1 = no se sabe y se alterna como antes).
# (27/12) el enemigo vivo mas cercano a un punto de la arena: [cuerpo, combatiente] (la X de Señalar se le queda puesta)
func _enemigo_cerca(p: Vector2) -> Array:
	var mejor: Array = []
	var md: float = INF
	for e in _pantalla._enemies:
		if not (e as Combatant).is_alive():
			continue
		var cu: Node2D = _tm.cuerpo_de(e)
		var dd: float = _tm.pies_de(e).distance_to(p)
		if cu != null and dd < md:
			md = dd
			mejor = [cu, e]
	return mejor


func gesto_en_mapa(c: Combatant, anim: String, dur: float, mano: int = -1) -> bool:
	var cuerpo: Node2D = _tm.cuerpo_de(c)
	if cuerpo == null:
		return false
	var m = cuerpo.get("_muneco")
	if not (m is MunecoJugador) or not (m as MunecoJugador).hay_dibujo():
		return false
	if cuerpo.has_meta(Mod._TCaidos.MARCA_CAIDO):
		return true   # en el suelo no se gesticula (true: que nadie le busque otro gesto)
	if anim == "":
		anim = _pantalla.figuras._anim_golpe_de(c)
	var en_curso: String = String(_tm._gestos_mapa[cuerpo]["anim"]) if _tm._gestos_mapa.has(cuerpo) else ""
	# LA DAGA REPITE SU GESTO EN CADA GOLPE (24/09, lo pidio el jefe: "no ataca una vez por puñalada").
	# Con dos dagas, alternando de mano. Y la bomba de Desaparecer: tras tirarla, cada aviso es una
	# puñalada a una mano (su otra daga sigue envainada).
	if anim == "lanzar_humo" and en_curso in ["lanzar_humo", "tajo_daga_solo"]:
		anim = "tajo_daga_solo"
	elif _REPITE_POR_GOLPE.has(anim):
		if (m as MunecoJugador).lleva_arma_izq():
			# LA MANO DE VERDAD (la del golpe que resolvio la pelea): con daga + espada corta cada golpe sale
			# con el arma que pega. Solo si no se sabe, alternando.
			var izq: bool = mano == 1 if mano >= 0 else bool(_tm._mano_izq_toca.get(cuerpo, false))
			_tm._mano_izq_toca[cuerpo] = not izq
			if izq:
				anim = String(_REPITE_POR_GOLPE[anim])
	# UN GESTO POR ACCION para el resto: la pelea vuelve a avisar en cada impacto (uno por golpe y
	# victima), y con su animacion entera ya cubriendo todos los golpes, reiniciarla la cortaba a medias.
	elif en_curso == anim:
		_TEfectosSdf.apuntar(cuerpo, _mirada_de(cuerpo))   # (29/12) la cadena: el golpe siguiente, hacia su enemigo
		return true
	var d: int = SpriteLienzo.dir8(_mirada_de(cuerpo))
	var escala: float = _pantalla._fx.escala_tiempo if _pantalla._fx != null else 1.0
	(m as MunecoJugador).velocidad = escala
	# EN GUARDIA: ponerse en guardia la enciende (su quieta pasa a ser la defensiva) y dura hasta su
	# siguiente turno (la apaga empezar_turno; sus contraataques no). Sale del gesto, que ven todas las maquinas.
	if anim == "ponerse_en_guardia":
		(m as MunecoJugador).guardia_defensiva = true
	# Y el DEFENDER, igual: se queda en su postura de defensa hasta su turno. Tambien las que te dejan EN GUARDIA
	# (bloqueo_turnos: el Voto, los golpes de escudo, la Embestida, la Provocacion, el Muro, la rodela).
	if anim in _GESTOS_QUE_DEFIENDEN:
		(m as MunecoJugador).postura_defensa = true
	# Los que se repiten por golpe, DESDE EL PRINCIPIO cada vez (con una sola mano se llaman igual en todos los golpes).
	if _REPITE_POR_GOLPE.values().has(anim) or _REPITE_POR_GOLPE.has(anim):
		(m as MunecoJugador).reanimar("%s_%d" % [anim, d])
		# (13/12, el jefe: "el Doble tajo solo hace un hit visualmente") ENTERO: el aviso trae lo que falta hasta el golpe siguiente,
		# y en el ultimo el cuerpo volvia a la guardia nada mas tocar (4 fotogramas de 8). Si viene otro golpe, ya lo corta el.
		if SIGUE_DE.get(anim.trim_suffix("_izq"), "") == en_curso.trim_suffix("_izq") and en_curso != "":
			(m as MunecoJugador)._reloj = 1.0 / maxf((m as MunecoJugador)._fps, 1.0)   # sale de donde acabo el otro, sin pasar por la guardia
		dur = maxf(dur, float((m as MunecoJugador)._marcos) / maxf((m as MunecoJugador)._fps * escala, 0.1))
	else:
		(m as MunecoJugador).animar("%s_%d" % [anim, d])
		# (27/12) LOS PERSONAJES NUEVOS: su gesto trae ya TODOS los golpes, asi que dura ENTERO (no hasta el primer golpe).
		var cfg_n: String = JugadorSprites.CapasSdf.config_del_muneco(m)
		if cfg_n != "":
			# LO QUE HACE DE VERDAD (el nombre viejo ya traducido: "tajo_2m" -> "atacar", "lanzar_alzar" -> "h_alzar")
			var real: String = (m as MunecoJugador)._base_de((m as MunecoJugador).anim_actual())
			if JugadorSprites.CapasSdf.es_gesto_nuevo(m, "%s_%d" % [anim, d]):
				dur = maxf(dur, float((m as MunecoJugador)._marcos) / maxf((m as MunecoJugador)._fps * escala, 0.1))
			# y SUS EFECTOS NUEVOS (paso 5, efectos_sdf.gd), con el elemento de su arma. Los de lanzar no tapan los del hechizo.
			_TEfectosSdf.lanzar(_tm._arena(), cuerpo, cfg_n, real, _tm.pies_de(c), d, _TEfectosSdf.elem_de(c),
				not anim.begins_with("lanzar"), _enemigo_cerca)
	cuerpo.set_meta(MARCA_GESTO, true)   # que su propio _physics_process (jugador remoto) no se lo pise
	_tm._gestos_mapa[cuerpo] = {"t": 0.0, "dur": maxf(dur, 0.3), "anim": anim, "d0": d, "m": m,
		"escala": escala}
	return true
# LAS QUE NO SE AJUSTAN AL GOLPE: el gesto dura lo que va del arranque al ultimo golpe mas un pelin, y estas tienen su
# propio reloj. La rodada del escarabajo cruza la linea en InsectoAire.T_RODADA (los golpes le van llegando por el
# camino) y luego se desenrosca; el Caparazon se aplasta a 0,44 s, que es cuando sale el reflejo.
const _CARGA_UNA_VEZ := ["aullido"]
const _GESTO_A_SU_RITMO :=["rodar", "caparazon", "arremeter", "embestir", "pasada"]
# LAS EMBESTIDAS CON SU HOJA EN TRES TRAMOS (10/10, el jefe: "primero se agacha que de tiempo a verlo... y luego embiste
# y cuando termina ya se levanta"): hasta que pega, quieto en el primer marco; mientras cruza su linea (Desliz.EMBISTE),
# los marcos de 'bucle' en bucle; al llegar, de 'levanta' al final a su ritmo. La hoja de la Cornada ya los trae: 0-1
# a cuatro patas con los cuernos al frente, 2-7 se levanta y saca el hacha (el jefe: "la animacion de levantarse existe").
const _EMBESTIDA_MARCOS := {"mino_cornada": {"bucle": [0, 1], "levanta": 2}}

func gesto_bicho_en_mapa(c: Combatant, pide: StringName, dur: float, encaje: bool = false,
		sostener: bool = false) -> void:
	var cuerpo: Node2D = _tm.cuerpo_de(c)
	if cuerpo == null or not c.is_alive():
		return
	if encaje and _tm.caidos._gestos_bicho.has(cuerpo) and not bool(_tm.caidos._gestos_bicho[cuerpo]["encaje"]):
		return
	var partes: PackedStringArray = String(pide).split(">", false)
	var base: String = "encaje" if encaje else _base_de_gesto(cuerpo, partes)
	# (20/11, el jefe: "aulla dos veces el lunar para tirar la luna") SOLTAR LO QUE YA HIZO AL CARGAR: si su pose de carga es
	# esta misma animacion (el aullido de la Caida), al soltar no la repite: deja la pose y lo que se ve es lo que suelta.
	if not encaje and not sostener and _tm.caidos._gestos_bicho.has(cuerpo):
		var g0: Dictionary = _tm.caidos._gestos_bicho[cuerpo]
		if bool(g0["sostener"]) and String(g0.get("carga", "")) == base:
			_tm.caidos._gestos_bicho.erase(cuerpo)
			_soltar_gesto_bicho(cuerpo)
			return
	# LOS QUE ALTERNAN DE BRAZO (30/09, la segadora): si tiene 'basico_der', un basico con cada brazo. El lado se queda
	# apuntado en el cuerpo para que el efecto salga de esa mano (_on_dibujo_mapa, INSECTO_TAJO).
	if base == "basico" and _tiene_anim_bicho(cuerpo, "basico_der"):
		var der: bool = float(cuerpo.get_meta("lado_basico", 1.0)) < 0.0
		cuerpo.set_meta("lado_basico", 1.0 if der else -1.0)
		if der:
			base = "basico_der"
	# LA EMBESTIDA con su hoja en tramos (_EMBESTIDA_MARCOS): la lleva _tick_gestos_bicho marco a marco.
	var emb: Dictionary = {} if encaje else _embestida_en_curso(c)
	if not emb.is_empty() and _EMBESTIDA_MARCOS.has(base) and _gesto_embestida(c, cuerpo, base, emb, partes, sostener):
		return
	# Las que van A SU RITMO digan lo que digan los golpes (_GESTO_A_SU_RITMO). Salvo embistiendo: entonces su gesto
	# dura lo que tarda en cruzar (CombatFX.alargar_embestida).
	# (20/11) Y TODOS LOS DEMAS TAMBIEN: el golpe espera a la hoja (CombatFX._TGestosFx._hoja_del_cuerpo), asi que la hoja ya no se
	# aprieta al hueco del gesto. Solo el encaje (la sacudida del que recibe) se ajusta a lo suyo.
	if not encaje and emb.is_empty():
		dur = -1.0
	var natural: float = _poner_anim_bicho(cuerpo, base, dur, not encaje)
	if natural < 0.0:
		return
	cuerpo.set_meta("gesto_pelea", true)
	_tm.caidos._gestos_bicho[cuerpo] = {"t": 0.0, "dur": maxf(dur if dur > 0.0 else natural / _ritmo_cuerpo(), 0.2), "encaje": encaje,
		"cola": partes.slice(1) if not encaje else PackedStringArray(), "sostener": sostener,
		"carga": base if sostener else ""}
	if not encaje and _tm._pixel != null:
		_tm._pixel.al_gesto(c, cuerpo, base, float(_tm.caidos._gestos_bicho[cuerpo]["dur"]))


# Su embestida pendiente o en curso (el desliz EMBISTE que acaba de pedir, aqui o leido por red), o {}.
func _embestida_en_curso(c: Combatant) -> Dictionary:
	for d in _tm.crias._deslices:
		if d["c"] == c and int(d["modo"]) == Mod.Desliz.EMBISTE:
			return d
	return {}


# Arranca la embestida en tres tramos (ver _EMBESTIDA_MARCOS). false = no tiene la hoja (hace la de siempre).
func _gesto_embestida(c: Combatant, cuerpo: Node2D, base: String, emb: Dictionary, partes: PackedStringArray,
		sostener: bool) -> bool:
	if _poner_anim_bicho(cuerpo, base, -1.0, false) < 0.0:
		return false
	var sp: AnimatedSprite2D = cuerpo.get("_sprite")
	var escala: float = _pantalla._fx.escala_tiempo if _pantalla._fx != null else 1.0
	var fps: float = maxf(sp.sprite_frames.get_animation_speed(sp.animation), 0.1) * maxf(escala, 0.05)
	var n: int = sp.sprite_frames.get_frame_count(sp.animation)
	var m: Dictionary = _EMBESTIDA_MARCOS[base]
	var imp: float = _pantalla._fx.gestos_fx.t_al_impacto(_pantalla._bloque_de(c)) if _pantalla._fx != null else 0.0
	var cruza: float = _tm.deslices._dur_desliz(emb)
	var levanta: float = float(n - int(m["levanta"])) / fps
	sp.speed_scale = 0.0
	sp.frame = int(m["bucle"][0])
	cuerpo.set_meta("gesto_pelea", true)
	_tm.caidos._gestos_bicho[cuerpo] = {"t": 0.0, "dur": maxf(imp, 0.0) + cruza + levanta, "encaje": false,
		"cola": partes.slice(1), "sostener": sostener,
		"marcos": {"imp": maxf(imp, 0.0), "cruza": cruza, "fps": fps, "n": n, "bucle": m["bucle"],
			"levanta": int(m["levanta"])}}
	return true


# El marco de la embestida en tramos a los 't' segundos de su gesto.
func _marco_embestida(sp: AnimatedSprite2D, m: Dictionary, t: float) -> void:
	var a: int = int(m["bucle"][0])
	var b: int = int(m["bucle"][1])
	var fps: float = float(m["fps"])
	var f: int = a
	if t >= float(m["imp"]) + float(m["cruza"]):
		f = mini(int(m["levanta"]) + int((t - float(m["imp"]) - float(m["cruza"])) * fps), int(m["n"]) - 1)
	elif t >= float(m["imp"]):
		f = a + int((t - float(m["imp"])) * fps) % (b - a + 1)
	sp.speed_scale = 0.0
	if sp.frame != f:
		sp.frame = f


# LA ANIMACION CON QUE HARA 'pide' (partida por '>': la primera). Sin animacion pedida (el ataque basico): la 'basico' del
# bicho si la tiene (29/09, el cabezazo de la rata); si no, _poner_anim_bicho cae a su embestida de siempre.
# UN NOMBRE QUE SOLO DICE SU TIEMPO (30/09, EnemyData.anim_basico, "golpe_6_8"...): si el sprite no tiene esa animacion, hace
# la de siempre -- su 'basico' (y la alternancia de brazos) o su embestida --; su tiempo de golpe es el de ese nombre
# (CombatFX.IMPACTO_ANIM_MAPA).
func _base_de_gesto(cuerpo: Node2D, partes: PackedStringArray) -> String:
	var base: String = partes[0] if not partes.is_empty() else "basico"
	if base != "basico" and not _tiene_anim_bicho(cuerpo, base) and not _tiene_anim_bicho(cuerpo, base + "_0"):
		base = "basico"
	return base


# A QUE RITMO VA EL CUERPO: a sus fps a velocidad normal, y al doble a x2 (la pelea corre a escala_tiempo, que a velocidad
# normal es RITMO_BASE).
func _ritmo_cuerpo() -> float:
	var esc: float = _pantalla._fx.escala_tiempo if _pantalla._fx != null else CombatFX.RITMO_BASE
	return maxf(esc / CombatFX.RITMO_BASE, 0.05)


# PARA CombatFX._TGestosFx.hoja_cuerpo (20/11, "que el golpe llegue con la animacion"): de la hoja con que el bicho de 'b' hara 'pide',
# CUANDO TOCA y CUANTO DURA (segundos de la hoja, a sus fps). -1 si no es un bicho con cuerpo y hoja, o si embiste (esa la
# lleva su desliz en tramos). Cuando toca:
#   - si su nombre tiene tiempo apuntado (CombatFX.IMPACTO_ANIM_MAPA), ese;
#   - si no tiene la animacion y cae a su EMBESTIDA, al 0,55 de ella (los generadores la descargan ahi: slime, miconido...);
#   - si la tiene sin tiempo apuntado, CombatFX._TGestosFx.T_ANIM_ADELANTO (a lo que se dibujaron los basicos: "muerde a 0,16").
const TOCA_EMBESTIDA := 0.55

func hoja_de_gesto(b: Dictionary, pide: String) -> Vector2:
	var nada := Vector2(-1.0, -1.0)
	var c: Combatant = _tm.dibujos._de_bloque(b)
	if c == null or not _pantalla._enemies.has(c) or not _embestida_en_curso(c).is_empty():
		return nada
	var cuerpo: Node2D = _tm.cuerpo_de(c)
	if cuerpo == null:
		return nada
	var sp = cuerpo.get("_sprite")
	if not (sp is AnimatedSprite2D) or (sp as AnimatedSprite2D).sprite_frames == null:
		return nada
	var frames: SpriteFrames = (sp as AnimatedSprite2D).sprite_frames
	var partes: PackedStringArray = pide.split(">", false)
	var base: String = _base_de_gesto(cuerpo, partes)
	if base in _GESTO_A_SU_RITMO:
		return nada
	var anim: StringName = &""
	var de_embestida: bool = false
	for nombre in [base, "embestida"]:
		for d in 8:
			if frames.has_animation(StringName("%s_%d" % [nombre, d])):
				anim = StringName("%s_%d" % [nombre, d])
				break
		if anim != &"":
			de_embestida = nombre == "embestida"
			break
	if anim == &"":
		return nada
	var natural: float = float(frames.get_frame_count(anim)) / maxf(frames.get_animation_speed(anim), 0.1)
	var primera: String = partes[0] if not partes.is_empty() else ""
	var toca: float = CombatFX._TGestosFx.T_ANIM_ADELANTO
	if CombatFX.IMPACTO_ANIM_MAPA.has(primera):
		toca = float(CombatFX.IMPACTO_ANIM_MAPA[primera])
	elif de_embestida:
		toca = natural * TOCA_EMBESTIDA
	return Vector2(minf(toca, natural), natural)


func _tiene_anim_bicho(cuerpo: Node2D, base: String) -> bool:
	var sp = cuerpo.get("_sprite")
	return sp is AnimatedSprite2D and (sp as AnimatedSprite2D).sprite_frames != null \
		and (sp as AnimatedSprite2D).sprite_frames.has_animation(StringName("%s_0" % base))


# Pone la animacion 'base' hacia donde mira, ajustada a 'dur' (<= 0: a su ritmo). Devuelve lo que dura a su
# ritmo, o -1 si no la tiene. 'o_embestida' = si no la tiene, su embestida.
func _poner_anim_bicho(cuerpo: Node2D, base: String, dur: float, o_embestida: bool) -> float:
	var sp = cuerpo.get("_sprite")
	if not (sp is AnimatedSprite2D) or (sp as AnimatedSprite2D).sprite_frames == null:
		return -1.0
	var frames: SpriteFrames = (sp as AnimatedSprite2D).sprite_frames
	var d: int = SpriteLienzo.dir8(_mirada_de(cuerpo))
	var anim := StringName("%s_%d" % [base, d])
	# Las que solo tienen la direccion 0 valen igual: un slime es una bola.
	if not frames.has_animation(anim):
		anim = StringName("%s_0" % base)
	if not frames.has_animation(anim) and o_embestida:
		anim = StringName("embestida_%d" % d)
	if not frames.has_animation(anim):
		return -1.0
	var fps: float = maxf(frames.get_animation_speed(anim), 0.1)
	var natural: float = float(frames.get_frame_count(anim)) / fps
	(sp as AnimatedSprite2D).speed_scale = clampf(natural / dur, 0.25, 6.0) if dur > 0.0 else _ritmo_cuerpo()
	(sp as AnimatedSprite2D).play(anim)
	(sp as AnimatedSprite2D).frame = 0
	if cuerpo.get("_anim_actual") != null:
		cuerpo.set("_anim_actual", String(anim))
	return natural


func _tick_gestos_bicho(delta: float) -> void:
	_tick_cargas_bicho(delta)
	_tick_volcadas()
	_tm.agarres._tick_vis_enrosque()
	_tm.crias._tick_crias(delta)
	for cuerpo in _tm.caidos._gestos_bicho.keys():
		if not is_instance_valid(cuerpo):
			_tm.caidos._gestos_bicho.erase(cuerpo)
			continue
		var g: Dictionary = _tm.caidos._gestos_bicho[cuerpo]
		g["t"] = float(g["t"]) + delta
		if g.has("marcos") and cuerpo.get("_sprite") is AnimatedSprite2D:
			_marco_embestida(cuerpo.get("_sprite"), g["marcos"], float(g["t"]))
		if float(g["t"]) < float(g["dur"]):
			continue
		# La siguiente de la cadena, a su ritmo.
		var cola: PackedStringArray = g["cola"]
		if not cola.is_empty():
			var natural: float = _poner_anim_bicho(cuerpo, cola[0], -1.0, false)
			g["cola"] = cola.slice(1)
			g["t"] = 0.0
			g["dur"] = maxf(natural, 0.05)   # si no la tiene, pasa a la siguiente
			continue
		# LA POSE DE CARGA se queda: si la animacion no es de bucle (la ignicion), vuelve a empezar. Salvo las que se hacen
		# UNA VEZ (_CARGA_UNA_VEZ, el aullido: aullar sin parar hasta su turno parecia un bucle): despues, quieto esperando.
		if bool(g["sostener"]):
			var sp = cuerpo.get("_sprite")
			if String(g.get("carga", "")) in _CARGA_UNA_VEZ:
				if sp is AnimatedSprite2D and not (sp as AnimatedSprite2D).is_playing():
					_poner_anim_bicho(cuerpo, "idle", -1.0, false)
				continue
			if sp is AnimatedSprite2D and not (sp as AnimatedSprite2D).is_playing():
				(sp as AnimatedSprite2D).play()
				(sp as AnimatedSprite2D).frame = 0
			continue
		_tm.caidos._gestos_bicho.erase(cuerpo)
		_soltar_gesto_bicho(cuerpo)


# LA POSE DE CARGA (Reventon hinchado, Presion encogida, Combustion al rojo). Se mira 'charging' cada
# fotograma, y no se engancha a _enemy_begin_charge, porque 'charging' ya viaja al espejo con el estado:
# asi la ven igual todas las pantallas sin mandar nada. Al soltar la pisa el gesto de la habilidad. Si se
# le va la carga y NO llega ese gesto (aturdido, o no llega en T_CARGA_SUELTA), hace su 'interrumpe'.
const T_CARGA_SUELTA := 1.5

func _tick_cargas_bicho(delta: float) -> void:
	for e in _pantalla._enemies:
		var ab: AbilityData = e.charging if e.is_alive() else null
		# (tumbado, la carga que aun no se le ha cortado no le vuelve a poner en pose: se la corta la pelea en este fotograma)
		if ab != null and ab.fx_anim_carga != &"" and not _tm.caidos._poses_carga.has(e) and not _volcadas.has(e) and _tm.cuerpo_de(e) != null:
			_tm.caidos._poses_carga[e] = {"ab": ab, "t": 0.0}
			gesto_bicho_en_mapa(e, ab.fx_anim_carga, -1.0, false, true)
	for e in _tm.caidos._poses_carga.keys():
		var p: Dictionary = _tm.caidos._poses_carga[e]
		if e.is_alive() and e.charging == p["ab"]:
			continue
		var cuerpo: Node2D = _tm.cuerpo_de(e)
		var g = _tm.caidos._gestos_bicho.get(cuerpo) if cuerpo != null else null
		# Muerto, o ya salio el gesto de soltarla: nada que hacer.
		if not e.is_alive() or g == null or not bool(g["sostener"]):
			_tm.caidos._poses_carga.erase(e)
			continue
		p["t"] = float(p["t"]) + delta
		if not e.aturdido() and float(p["t"]) < T_CARGA_SUELTA:
			continue
		_tm.caidos._poses_carga.erase(e)
		var ab_ido: AbilityData = p["ab"]
		if ab_ido.fx_anim_interrumpe != &"":
			gesto_bicho_en_mapa(e, ab_ido.fx_anim_interrumpe, -1.0)
		else:
			_tm.caidos._gestos_bicho.erase(cuerpo)
			_soltar_gesto_bicho(cuerpo)


# EL VOLTEO DE LA ACORAZADA (30/09, su pasiva: EnemyData.volteo_mult): aturdida se vuelca y se queda PATAS ARRIBA
# ('volcar>volcada', sostenida) mientras le dure; al pasarsele, 'enderezarse'. Se mira el estado cada fotograma (viaja al
# espejo con los estados), asi que la ven igual todas las pantallas. Si estaba cargando, la pose de carga se va: el
# volteo es la interrupcion.
# (04/11) LOS QUE VUELAN (el saeta y el iman errante, los que tienen hoja 'volteado'): lo mismo, 'caer>volteado' y 'recolocarse'.
# Bajado del aire SIN aturdir no se queda tumbado: su fx_anim_interrumpe es 'caer>recolocarse'.
var _volcadas: Dictionary = {}   # Combatant -> como se levanta

# (04/12) Y EL DERRIBADO, para todos los que tienen sus hojas (derribo_hojas.gd): 'derribar>derribado' y 'levantarse'.
func _tick_volcadas() -> void:
	for e in _pantalla._enemies:
		var c: Combatant = e
		var cae: bool = c.is_alive() and (_tm.estados_vistos.aturdido(c) or _tm.estados_vistos.tiene(c, StatusEffects.Id.DERRIBADO))   # (06/12) cuando se VE
		if not cae and not _volcadas.has(e):
			continue
		var cu: Node2D = _tm.cuerpo_de(e)
		if cu == null:
			continue
		var pose: Array = _pose_en_el_suelo(c, cu) if cae else []
		if pose.is_empty() == not _volcadas.has(e):
			continue
		if not pose.is_empty():
			_volcadas[e] = pose[1]
			_tm.caidos._poses_carga.erase(e)
			gesto_bicho_en_mapa(e, pose[0], -1.0, false, true)
		else:
			var arriba: StringName = _volcadas[e]
			_volcadas.erase(e)
			if c.is_alive():
				gesto_bicho_en_mapa(e, arriba, -1.0)


# [como cae y se queda, como se levanta], o vacio si lo que le pasa no lo tumba.
func _pose_en_el_suelo(c: Combatant, cu: Node2D) -> Array:
	if _tiene_anim_bicho(cu, "volteado"):
		return [&"caer>volteado", &"recolocarse"]
	if c.volteo_mult != 1.0:
		return [&"volcar>volcada", &"enderezarse"]
	if _tm.estados_vistos.tiene(c, StatusEffects.Id.DERRIBADO) and _tiene_anim_bicho(cu, "derribado"):
		return [&"derribar>derribado", &"levantarse"]
	return []


func _soltar_gesto_bicho(cuerpo: Node2D) -> void:
	cuerpo.remove_meta("gesto_pelea")
	var sp = cuerpo.get("_sprite")
	if sp is AnimatedSprite2D:
		(sp as AnimatedSprite2D).speed_scale = 1.0
	if cuerpo.get("_anim_actual") != null:
		cuerpo.set("_anim_actual", "")
	_animar(cuerpo, _mirada_de(cuerpo), false)


# AL CERRARSE LA PELEA (17/12, playtest 16/12: tras huir, el Rey Slime andaba con la animacion clavada hacia el este): los
# gestos a medias de los enemigos se sueltan, o la marca 'gesto_pelea' se quedaba y su cuerpo no volvia a cambiar de
# animacion. Aqui solo se le devuelve el mando: la que toca la pone el en su siguiente fotograma. Los muertos, como estan.
func soltar_bichos() -> void:
	for cuerpo in _tm.caidos._gestos_bicho.keys():
		if not is_instance_valid(cuerpo) or (cuerpo as Node).has_meta("muerto_en_pelea"):
			continue
		(cuerpo as Node).remove_meta("gesto_pelea")
		var sp = cuerpo.get("_sprite")
		if sp is AnimatedSprite2D:
			(sp as AnimatedSprite2D).speed_scale = 1.0
		if cuerpo.get("_anim_actual") != null:
			cuerpo.set("_anim_actual", "")
	_tm.caidos._gestos_bicho.clear()
	_tm.caidos._poses_carga.clear()


# EL CUERPO ESTA GESTICULANDO PARA LA PELEA (playtest 08/10: "un monton de animaciones no se hacen"). El jugador de
# OTRA maquina se anima solo cada frame (remote_player._physics_process, andar/quieto) y en multi el arbol no se pausa:
# le pisaba el gesto al frame siguiente. Con esta marca se aparta mientras dura (remote_player la lee por su nombre).
const MARCA_GESTO := &"gesto_en_pelea"

func _quitar_gesto(cuerpo) -> void:
	_tm._gestos_mapa.erase(cuerpo)
	if is_instance_valid(cuerpo):
		(cuerpo as Node).remove_meta(MARCA_GESTO)


func _tick_gestos(delta: float) -> void:
	_tick_gestos_bicho(delta)
	for cuerpo in _tm._gestos_mapa.keys():
		var g: Dictionary = _tm._gestos_mapa[cuerpo]
		# El reloj del gesto va en tiempo REAL (su 'dur' viene asi); el giro del Molinete, en el de la pelea.
		g["t"] = float(g["t"]) + delta
		if not is_instance_valid(cuerpo) or not is_instance_valid(g["m"]):
			_quitar_gesto(cuerpo)
			continue
		var t: float = float(g["t"])
		if String(g["anim"]) == "molinete":
			# Las direcciones van 0 = S, 1 = SE, 2 = E...: al reves de las agujas en pantalla. Restar es girar
			# como la estela. 8 pasos por vuelta, dos vueltas, y se queda mirando a donde empezo.
			var paso: int = mini(int(t * float(g["escala"]) / (T_VUELTA_MOLINETE / 8.0)), 16)
			(g["m"] as MunecoJugador).animar("molinete_%d" % posmod(int(g["d0"]) - paso, 8))
		if t >= float(g["dur"]) and (String(g["anim"]) != "molinete"
				or t * float(g["escala"]) >= 2.0 * T_VUELTA_MOLINETE):
			_quitar_gesto(cuerpo)
			(g["m"] as MunecoJugador).velocidad = 1.0
			_animar(cuerpo, _mirada_de(cuerpo), false)


# EL CORTE DEL BASICO DEL MANDOBLE sobre 'obj' (BarridoAire.TAJO): centrado en su cuerpo tal como se ve,
# de su tamaño (sin pasarse: "no tan grande") y en diagonal hacia abajo, hacia el lado al que golpeas.
# 'fallo' (esquivado): el corte pasa AL LADO, tenue. Viaja en la apertura (1 = fallo), que la red ya lleva.
func forma_corte(a: Combatant, obj: Combatant, fallo: bool = false) -> CombatFormas.Forma:
	var r: Rect2 = _tm.bulto_de(obj)
	var centro: Vector2 = r.get_center() if r.has_area() else _tm.pos_de(obj)
	var largo: float = clampf(r.size.y * 0.95, 18.0, 32.0) if r.has_area() else 26.0
	var cu: Node2D = _tm.cuerpo_de(a)
	var lado: float = -1.0 if cu != null and _mirada_de(cu).x < 0.0 else 1.0
	if fallo:
		centro += Vector2(-lado * r.size.x * 0.75, 0.0) if r.has_area() else Vector2(-lado * 14.0, 0.0)
	return CombatFormas.cono(centro, Vector2(0.45 * lado, 1.0), largo, 1.0 if fallo else 0.0)


# El combatiente de uno de los cuerpos de los tuyos (null si no es de ninguno).
func _aliado_de_cuerpo(cuerpo: Node2D) -> Combatant:
	for c in _pantalla._aliados:
		if _tm.cuerpo_de(c) == cuerpo:
			return c
	return null


func _mirada_de(cuerpo: Node2D) -> Vector2:
	var f = cuerpo.get("_facing")
	if f is Vector2 and f != Vector2.ZERO:
		return f
	# La copia de red de un bicho no lleva _facing: mira por un angulo (remote_enemy._mira).
	var ang = cuerpo.get("_mira")
	if ang is float:
		return Vector2.RIGHT.rotated(ang)
	return Vector2.DOWN


# Pone la pose de andar o de quieto. Con el arbol en pausa el cuerpo no se anima solo (su
# _physics_process no corre), asi que hay que decirselo aqui.
#   Los tuyos: el muñeco, en GUARDIA (andar con el arma en alto: es una pelea).
#   Los bichos: su propio _actualizar_animacion, que ya sabe elegir walk/idle por velocidad.
func _animar(cuerpo: Node2D, dir: Vector2, moviendose: bool, vel: Vector2 = Vector2.ZERO) -> void:
	if not is_instance_valid(cuerpo) or dir == Vector2.ZERO:
		return
	if cuerpo.get("_facing") != null:
		cuerpo.set("_facing", dir.normalized())
	var muneco = cuerpo.get("_muneco")
	if muneco is MunecoJugador and (muneco as MunecoJugador).hay_dibujo():
		# En pleno gesto (el Molinete girando, un tajo bajando) no se le pisa con la guardia. Y el que ha
		# caido se queda en el suelo (ver caer_en_mapa).
		if _tm._gestos_mapa.has(cuerpo) or cuerpo.has_meta(Mod._TCaidos.MARCA_CAIDO):
			return
		# Andar y estar quieto, al ritmo de la pelea (a x2, las piernas tambien): fuera de un gesto el muñeco
		# iba siempre a 1. El gesto pone el suyo (gesto_en_mapa) y al acabar vuelve por aqui.
		(muneco as MunecoJugador).velocidad = _pantalla._vel_pelea
		# CARGANDO, quieto: el arma en alto hasta soltarla (lo pidio el jefe: "que mantenga el martillo en
		# alto hasta que golpea el suelo").
		var c: Combatant = _aliado_de_cuerpo(cuerpo)
		if not moviendose and c != null and (_tm.caidos._cargas.has(c) or c.charging != null):
			(muneco as MunecoJugador).animar("en_alto_%d" % SpriteLienzo.dir8(dir))
			return
		(muneco as MunecoJugador).animar(PoseJugador.animacion(dir, 1, moviendose, false, true, 0))
		return
	# LA COPIA DE RED de un bicho no lleva _facing ni velocidad: su pose sale de un ANGULO y de un "se
	# mueve", que normalmente le llegan por la red, y su _actualizar_animacion no tiene argumentos.
	if cuerpo.get("_mira") != null and cuerpo.get("_mov") != null:
		cuerpo.set("_mira", dir.angle())
		cuerpo.set("_mov", moviendose)
		cuerpo.call("_actualizar_animacion")
		return
	if cuerpo.has_method("_actualizar_animacion") and cuerpo.get("_sprite") != null:
		cuerpo.call("_actualizar_animacion", vel if moviendose else Vector2.ZERO)
