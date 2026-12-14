# ============================================================
# LAS PASIVAS QUE SE VEN en el mapa: posadas, runas, barro, estatua, costras...
# (tema de combat_tactico.gd: combat.turno_mapa.pasivas_vista; llega a el por _tm)
# ============================================================
extends RefCounted

const Pantalla = preload("res://scripts/ui/combat.gd")
const _RABIA_MINO := preload("res://shaders/rabia_minotauro.gdshader")
const _TINTE_CONSTRUCTO := preload("res://shaders/tinte_constructo.gdshader")
const _OJOS_CAMADA := preload("res://shaders/ojos_camada.gdshader")
const Mod = preload("res://scripts/ui/combat_tactico.gd")
const _TGeiser = preload("res://scripts/fx/geiser_lava.gd")   # (11/12) el Geiser de Mar de brasas
const _TVenablo = preload("res://scripts/fx/venablo_rayos.gd")   # (11/12) los del Venablo de tormenta

var _pantalla: Pantalla
var _tm:
	get: return _pantalla.turno_mapa


func _init(pantalla: Pantalla) -> void:
	_pantalla = pantalla


const AVISO_INTERRUMPIDO_C := Color(1.0, 0.55, 0.35)
const AVISO_RETRASO_C := Color(0.72, 0.74, 0.8)

# La EMBOSCADA: 'a' es de las que cazan en su tela y 'v' esta pegado en ella (en todas las maquinas: el estado viaja).
func emboscada(a: Combatant, v: Combatant) -> bool:
	return a != null and v != null and a.emboscada_mult != 1.0 and v.has_status(StatusEffects.Id.PEGAJOSO)


# La marca del numero (CombatFX._TNumerosFx.marca_numero): la ✱ si el golpe es de la Emboscada.
func marca_numero(ev: Dictionary) -> String:
	if bool(ev.get("evadido", false)):
		return ""
	var estilo: int = int(ev.get("estilo", 0))
	if estilo not in [CombatFX.Estilo.INSECTO_QUELICEROS, CombatFX.Estilo.INSECTO_PONZONA]:
		return ""
	return " ✱" if emboscada(_tm.dibujos._de_bloque(ev["ba"]), _tm.dibujos._de_bloque(ev["bv"])) else ""


func _dibujo_pasiva(ev: Dictionary, vuelo: float) -> void:
	var arena: ArenaCombate = _tm._arena()
	var v: Combatant = _tm.dibujos._de_bloque(ev["bv"])
	var a: Combatant = _tm.dibujos._de_bloque(ev["ba"])
	if arena == null or v == null or _tm.cuerpo_de(v) == null:
		return
	var estilo: int = int(ev.get("estilo", 0))
	var ritmo: float = _pantalla._fx.escala_tiempo if _pantalla._fx != null else 1.0
	var semilla: int = (int(ev.get("semilla", 1)) ^ (int(ev.get("pos_tanda", 0)) * 7919)) | 1
	var caja_a: Rect2 = _tm.bulto_de(a) if a != null and _tm.cuerpo_de(a) != null else Rect2()
	if estilo >= CombatFX.Estilo.ARBOL_TRUENO and estilo <= CombatFX.Estilo.ARBOL_CLAVADA:   # (11/12) Trueno, Chispa, Lanza clavada
		_TVenablo.desde_evento(estilo - CombatFX.Estilo.ARBOL_TRUENO, arena, _tm, a, v, semilla, vuelo, float(ev.get("peso", 1.0)))
		return
	if estilo == CombatFX.Estilo.ARBOL_GUSANO:   # (13/12) Fauces del Vacío: un gusanito que salta y muerde
		var muerde: Vector2 = _tm.pies_de(v)
		# del que ha caido (Hambre) o, sin nadie detras, de la grieta del suelo, a su lado
		var sale: Vector2 = muerde + Vector2(44.0 if (semilla & 2) == 0 else -44.0, 8.0)
		if a != null and a != v and _tm.cuerpo_de(a) != null:
			sale = _tm.pies_de(a)
		load("res://scripts/fx/magia_mayor/eclipse_abismo.gd").salto(arena, sale, muerde, semilla, vuelo, ritmo)
		return
	if estilo == CombatFX.Estilo.ARBOL_MANTO:   # (12/12) el estallido del Manto al acabarse (lo manda la sala como un golpe)
		preload("res://scripts/ui/magia/nodos_mantos.gd").dibujar_estallido(_pantalla, arena, v, int(ev.get("elem", 0)), semilla,
			float(ev.get("peso", 1.0)), a)
		return
	if estilo >= CombatFX.Estilo.ARBOL_SOL and estilo <= CombatFX.Estilo.ARBOL_HALO:   # (12/12) el cielo del Estallido solar
		_pantalla.magia.nodos_magia.estallido.vista.dibujar(ev, a, estilo)
		return
	if estilo == CombatFX.Estilo.ARBOL_GEISER:   # (11/12) el Geiser de Mar de brasas, la Columna (la 1, el jefe)
		_TGeiser.crear(arena, _tm.pies_de(v), semilla, 1, 58.0, vuelo)
		return
	if estilo >= CombatFX.Estilo.ARBOL_EXPLOSION and estilo <= CombatFX.Estilo.ARBOL_ANILLO:   # (04/12) los nodos de los arboles
		ArbolAire.sobre_cuerpo(arena, estilo - CombatFX.Estilo.ARBOL_EXPLOSION, caja_a, _tm.bulto_de(v), _tm.pies_de(v), semilla, vuelo, ritmo, float(ev.get("peso", 1.0)))
		return
	match estilo:
		CombatFX.Estilo.PASIVA_LLAMADA:
			# El rey (a) llama a su camada al pegar a su victima (v).
			PasivaAire.sobre_cuerpo(arena, PasivaAire.Modo.LLAMADA, caja_a, _tm.bulto_de(v), _tm.pies_de(v), semilla, vuelo, ritmo)
		CombatFX.Estilo.PASIVA_ARDE:
			# Del slime (a) a quien le pego (v).
			PasivaAire.sobre_cuerpo(arena, PasivaAire.Modo.ARDE, caja_a, _tm.bulto_de(v), _tm.pies_de(v), semilla, vuelo, ritmo)
		CombatFX.Estilo.PASIVA_DESTELLO:
			# Sobre la segadora (a), del lado de quien le pega (v).
			if caja_a.has_area():
				PasivaAire.sobre_cuerpo(arena, PasivaAire.Modo.DESTELLO, _tm.bulto_de(v), caja_a, _tm.pies_de(a), semilla, vuelo, ritmo)
		CombatFX.Estilo.AVISO_INTERRUMPIDO:
			# (04/11) Ya se sabe que no va a soltarla: su 'interrumpe' sale ahora, sin esperar a T_CARGA_SUELTA (bajado del aire
			# se quedaba 1,5 s flotando). El aviso llega a todas las pantallas.
			if _tm.caidos._poses_carga.has(v):
				_tm.caidos._poses_carga[v]["t"] = Mod._TGestos.T_CARGA_SUELTA
			# El peso dice que era: 1 la carga de un arma, 0,5 un conjuro (su circulo se rompe aparte, circulo_acaba).
			PasivaAire.sobre_cuerpo(arena, PasivaAire.Modo.ESQUIRLAS, Rect2(), _tm.bulto_de(v), _tm.pies_de(v), semilla, vuelo, ritmo,
				1.0 if float(ev.get("peso", 1.0)) > 0.75 else 0.0)
			if _pantalla._fx != null:
				_pantalla._fx.numeros_fx.texto_sobre(ev["bv"], "¡INTERRUMPIDO!", AVISO_INTERRUMPIDO_C, 16)
		CombatFX.Estilo.AVISO_RETRASO:
			# EL EMPUJON PEQUEÑO: el peso lleva cuanto y hacia donde (0,5 + px / 48; px > 0 = hacia quien tira).
			var px: float = (float(ev.get("peso", 0.5)) - 0.5) * 2.0 * _pantalla.control_golpe.DESPLAZA_CORTA
			var hacia: Vector2 = (_tm.pies_de(a) - _tm.pies_de(v)).normalized() if a != null and a != v and _tm.cuerpo_de(a) != null \
				else Vector2.RIGHT
			var p0: Vector2 = _tm.pies_de(v)
			PasivaAire.arrastre(arena, p0, p0 + hacia * px, _tm.radio_pisa(v) * 2.0, semilla, ritmo)
			_tm.agarres._temblar_presa(v, PasivaAire.T_ARRASTRE)
			if _pantalla._fx != null:
				_pantalla._fx.numeros_fx.texto_sobre(ev["bv"], "RETRASADO", AVISO_RETRASO_C, 13)
			# Y su ficha en la barra: estaba donde esta ahora mas lo que ha perdido.
			if _pantalla._timeline != null and _pantalla._timeline.has_method("retrasar"):
				var perdida: float = _pantalla.control_golpe.DESPLAZA_ATB_MAX * clampf(absf(px) / _pantalla.control_golpe.DESPLAZA_CORTA, 0.0, 1.0)
				_pantalla._timeline.retrasar(v, _pantalla.control_golpe.ratio_de(v) + perdida)
		CombatFX.Estilo.AVISO_INMUNE:
			if _pantalla._fx != null:
				_pantalla._fx.numeros_fx.texto_sobre(ev["bv"], _tm.agarres._texto_aviso_inmune(ev), Mod._TDibujos.AVISO_INMUNE_C, 14)
		CombatFX.Estilo.AVISO_REACCION:
			_tm.agarres._dibujo_reaccion(ev, arena, a, v, caja_a, semilla, vuelo, ritmo)


func _tick_posadas() -> void:
	var dt: float = delta_posadas()
	_t_posadas = _pantalla.reloj_ms
	for e in _pantalla._enemies:
		if e.posada_mult == 1.0 or _tm.cuerpo_de(e) == null:
			continue
		if not _tm._inicio_turno.has(e):
			_tm._inicio_turno[e] = _tm.pies_de(e)
		e.posada = _tm.pies_de(e).distance_to(_tm._inicio_turno[e]) <= Mod.POSADA_HOLGURA
		_tick_estatua(e, dt)


# LAS RUNAS DEL COLOSO (01/10, paso 2): al hacerse la Muralla (Fortaleza) se le encienden las runas con su pulso y
# brotan los sillares (ConstructoAire.MURALLA), y mientras le dure le brillan (shader tinte_constructo 'runas'). Mira
# el estado, que viaja al espejo: lo ven igual todas las pantallas. El estallido sale RUNAS_ESPERA despues de ponerse el
# estado, que es cuando acaba de plantarse en su animacion.
const RUNAS_ESPERA := 0.3
var _runas: Dictionary = {}   # Combatant -> true si ya brillaba

func _tick_runas() -> void:
	var arena: ArenaCombate = _tm._arena()
	for e in _pantalla._enemies:
		if not e.imparable:
			continue
		var cu: Node2D = _tm.cuerpo_de(e)
		if cu == null:
			continue
		var ahora: bool = e.is_alive() and _tm.estados_vistos.tiene(e, StatusEffects.Id.FORTALEZA)
		var antes: bool = bool(_runas.get(e, false))
		if ahora and not antes and arena != null:
			ConstructoAire.sobre_cuerpo(arena, ConstructoAire.Modo.MURALLA, Vector2.ZERO, _tm.bulto_de(e), _tm.pies_de(e),
				e.color_visual, _tm.huellas_red._cod(e) + randi() % 97, RUNAS_ESPERA, _pantalla._fx.escala_tiempo if _pantalla._fx != null else 1.0)
		_runas[e] = ahora
		var spr = cu.get("_sprite")
		if not (spr is CanvasItem):
			continue
		var mat: ShaderMaterial = (spr as CanvasItem).material as ShaderMaterial
		if mat == null or mat.shader != _TINTE_CONSTRUCTO:
			if not ahora:
				continue
			mat = ShaderMaterial.new()
			mat.shader = _TINTE_CONSTRUCTO
			(spr as CanvasItem).material = mat
		mat.set_shader_parameter("fuerza", 1.0 if ahora else 0.0)
		mat.set_shader_parameter("tinte", Vector3.ONE)
		mat.set_shader_parameter("humedo", 0.0)
		mat.set_shader_parameter("piedra", 0.0)
		mat.set_shader_parameter("runas", 1.0 if ahora else 0.0)
const _CARGA_ESCARBA := &"mino_agacharse>mino_agazapado"
var _escarbas: Dictionary = {}   # Combatant -> MinotauroAire (ESCARBA)
var _rabias: Dictionary = {}     # Combatant -> MinotauroAire (RABIOSO) o null; esta = ya entro en rabia

# Hacia donde mira su cuerpo en el mapa: su _facing si lo tiene; si no (el espejo), el sufijo de su animacion.
func _mira_de(cu: Node2D) -> Vector2:
	var f = cu.get("_facing")
	if f is Vector2 and (f as Vector2).length_squared() > 0.0001:
		return (f as Vector2).normalized()
	var spr = cu.get("_sprite")
	if spr is AnimatedSprite2D:
		var partes: PackedStringArray = String((spr as AnimatedSprite2D).animation).rsplit("_", true, 1)
		if partes.size() == 2 and partes[1].is_valid_int():
			var ang: float = PI * 0.5 - float(int(partes[1])) * PI * 0.25
			return Vector2(cos(ang), sin(ang))
	return Vector2.DOWN


func _tick_minotauro() -> void:
	var arena: ArenaCombate = _tm._arena()
	for e in _pantalla._enemies:
		var cu: Node2D = _tm.cuerpo_de(e)
		if cu == null or arena == null:
			continue
		# ESCARBA (cargando la Cornada).
		var ab: AbilityData = e.charging if e.is_alive() else null
		var escarba: bool = ab != null and ab.fx_anim_carga == _CARGA_ESCARBA
		var n_e = _escarbas.get(e)
		if escarba:
			if n_e == null or not is_instance_valid(n_e):
				n_e = MinotauroAire.sobre_el(arena, MinotauroAire.Modo.ESCARBA, _tm.bulto_de(e), _tm.pies_de(e), _mira_de(cu),
					_tm.huellas_red._cod(e) + randi() % 97)
				_escarbas[e] = n_e
			(n_e as MinotauroAire).seguir(_tm.bulto_de(e), _tm.pies_de(e), _mira_de(cu))
		elif n_e != null:
			if is_instance_valid(n_e):
				(n_e as MinotauroAire).secar()
			_escarbas.erase(e)
		# LA RABIA.
		if e.rabia_umbral <= 0.0:
			continue
		var rabia: bool = e.en_rabia()
		if rabia and not _rabias.has(e):
			MinotauroAire.sobre_el(arena, MinotauroAire.Modo.RABIA, _tm.bulto_de(e), _tm.pies_de(e), _mira_de(cu), _tm.huellas_red._cod(e) + 31)
			_rabias[e] = MinotauroAire.sobre_el(arena, MinotauroAire.Modo.RABIOSO, _tm.bulto_de(e), _tm.pies_de(e), _mira_de(cu),
				_tm.huellas_red._cod(e) + 37)
			_sprite_roto(cu)
		elif not rabia and _rabias.has(e):
			var n_r = _rabias[e]
			if n_r != null and is_instance_valid(n_r):
				(n_r as MinotauroAire).secar()
			_rabias.erase(e)
		var n_r2 = _rabias.get(e)
		if n_r2 != null and is_instance_valid(n_r2):
			(n_r2 as MinotauroAire).seguir(_tm.bulto_de(e), _tm.pies_de(e), _mira_de(cu))
		# Los ojos y el rojizo.
		var spr = cu.get("_sprite")
		if not (spr is CanvasItem):
			continue
		var mat: ShaderMaterial = (spr as CanvasItem).material as ShaderMaterial
		if mat == null or mat.shader != _RABIA_MINO:
			if not rabia:
				continue
			mat = ShaderMaterial.new()
			mat.shader = _RABIA_MINO
			(spr as CanvasItem).material = mat
		mat.set_shader_parameter("encendido", 1.0 if rabia else 0.0)


# EL CUERNO PARTIDO: su sprite pasa a la variante rota, en la misma animacion y fotograma.
func _sprite_roto(cu: Node2D) -> void:
	var ed = cu.get("data")
	if not (ed is EnemyData):
		return
	# (14/12) el mutante con dibujo propio, SU cuerpo roto (si no, volvia al minotauro normal)
	var mut = cu.get("mutacion")
	if mut != null and SpritesEnemigo.mutante_propio(ed, StringName(mut)):
		_poner_frames(cu, SpritesEnemigo.frames_variante(ed, StringName(mut), &"roto"))
		return
	var t_v = cu.get("current_t")
	_poner_frames(cu, SpritesEnemigo.frames_roto_de(ed, float(t_v) if t_v != null else 0.5))


# Le cambia los fotogramas a su sprite SIN cortarle lo que estaba haciendo (misma animacion, fotograma y avance). Lo usan
# el cuerno partido del Minotauro y las variantes del jabali (colmillos rotos, musgo quemado).
func _poner_frames(cu: Node2D, roto: SpriteFrames) -> void:
	var spr = cu.get("_sprite")
	if not (spr is AnimatedSprite2D):
		return
	var sp: AnimatedSprite2D = spr
	if roto == null or sp.sprite_frames == roto:
		return
	var anim: StringName = sp.animation
	var fr: int = sp.frame
	var prog: float = sp.frame_progress
	var sonando: bool = sp.is_playing()
	sp.sprite_frames = roto
	if roto.has_animation(anim):
		sp.animation = anim
		if sonando:
			sp.play(anim)
		sp.set_frame_and_progress(fr, prog)


# LOS MUTANTES DEL JABALI EN EL MAPA (31/10, jabali-mutante). Salen de sus ESTADOS, que viajan a todos los espejos, asi
# que cada pantalla lo pinta por su cuenta sin mandar nada:
#  - COLMILLOS ROTOS: al acabar la Cornada (su gesto), el ESTALLIDO de cristal (JabaliAire) y su sprite pasa a la
#    variante rota; al acabarse el estado, vuelve el entero.
#  - MUSGO QUEMADO (el ancestral): su animacion 'quemandose' con las LLAMAS por el lomo (JabaliAire.QUEMA) y, al acabar,
#    la variante pelada (y pelada y rota si lo esta).
var _jabali_var: Dictionary = {}     # cuerpo -> la variante que lleva puesta ("", "rotos", "pelado", "pelado_rotos")
var _jabali_quema: Dictionary = {}   # cuerpo -> msec en que acaba de quemarse (hasta entonces, su animacion)

func _tick_jabali() -> void:
	var arena: ArenaCombate = _tm._arena()
	if arena == null:
		return
	for e in _pantalla._enemies:
		var cu: Node2D = _tm.cuerpo_de(e)
		if cu == null or not e.is_alive() or not e.mutante:
			continue
		var ed = cu.get("data")
		if not (ed is EnemyData) or (ed as EnemyData).sprite_gen != &"jabali":
			continue
		var rotos: bool = _tm.estados_vistos.tiene(e, StatusEffects.Id.COLMILLOS_ROTOS)
		var pelado: bool = _tm.estados_vistos.tiene(e, StatusEffects.Id.MUSGO_QUEMADO)
		var antes: String = String(_jabali_var.get(cu, ""))
		var spr = cu.get("_sprite")
		var en_cornada: bool = spr is AnimatedSprite2D and String((spr as AnimatedSprite2D).animation).begins_with("cornada") \
			and (spr as AnimatedSprite2D).is_playing()
		var caja: Rect2 = _tm.bulto_de(e)
		var mira: Vector2 = _mira_de(cu)
		var sem: int = _tm.huellas_red._cod(e) + randi() % 97
		# LE ARDE EL MUSGO: su animacion y las llamas; la variante pelada, al acabar.
		if pelado and not antes.begins_with("pelado") and not _jabali_quema.has(cu):
			var ritmo: float = maxf(BarridoAire.ritmo, 0.05)
			_jabali_quema[cu] = _pantalla.reloj_ms + int(JabaliAire.T_LLAMARADA / ritmo * 1000.0)
			_tm.gestos.gesto_bicho_en_mapa(e, &"quemandose", JabaliAire.T_LLAMARADA)
			JabaliAire.quema(arena, caja.get_center(), mira, sem)
			continue
		if _jabali_quema.has(cu):
			if _pantalla.reloj_ms < int(_jabali_quema[cu]):
				continue
			_jabali_quema.erase(cu)
		# LOS COLMILLOS: se parten al ACABAR la Cornada (no a mitad de la cornada).
		if rotos and not antes.ends_with("rotos") and en_cornada:
			continue
		var quiere: String = ("pelado" if pelado else "")
		if rotos:
			quiere = "pelado_rotos" if pelado else "rotos"
		if quiere == antes:
			continue
		if rotos and not antes.ends_with("rotos"):
			JabaliAire.estallido(arena, caja.get_center() + Vector2(mira.x * caja.size.x * 0.45, mira.y * caja.size.y * 0.3),
				mira, caja.end.y, sem)
		_jabali_var[cu] = quiere
		var t_v = cu.get("current_t")
		var sf: SpriteFrames = SpritesEnemigo.frames_variante(ed, e.mutacion, StringName(quiere)) if quiere != "" \
			else SpritesEnemigo.frames_de(ed, float(t_v) if t_v != null else 0.5, true, e.mutacion)
		_poner_frames(cu, sf)


# LA COSTRA DE AMBAR SE VE (02/11, el Tocon ambarino): mientras la tiene rota, su hoja SIN ambar (grumos vacios, el domo
# roto: Trent3DSprites, variante 'sin_costra'); al volver a brotar, la de siempre. Mira solo los numeros de la costra, que
# en el espejo llegan en la instantanea (campo 12): se ve igual en todas las maquinas.
var _costra_var: Dictionary = {}   # cuerpo -> true si lleva puesta la hoja sin costra
var _costra_desde: Dictionary = {}  # cuerpo -> cuando se vio que le ha salido la de sangre (espera a que se cuaje)
const ESPERA_CUAJA_MS := 400

func _tick_costra() -> void:
	_pantalla.efectos.tick_capas()
	for e in _pantalla._enemies:
		if e.costra_max <= 0.0 or not e.is_alive():
			continue
		var cu: Node2D = _tm.cuerpo_de(e)
		if cu == null:
			continue
		var ed = cu.get("data")
		if not (ed is EnemyData):
			continue
		var rota: bool = e.costra_vista() <= 0.0   # cuando toca el golpe, no al pulsar
		if rota == bool(_costra_var.get(cu, false)):
			_costra_var[cu] = rota
			_costra_desde.erase(cu)
			continue
		# LOS DOS SENTIDOS (18/11, el Coagulo y la Madre de las simas): el Tocon NACE con costra y su hoja de siempre la
		# lleva (la variante es 'sin_costra'); la chupasimas nace SIN ella, la forma bebiendo, y la variante es 'costra'.
		var nace_sin: bool = SpritesEnemigo.frames_variante(ed, e.mutacion, &"costra") != null
		# (18/11) LA DE SANGRE SE PONE CUANDO YA SE HA CUAJADO: la chupada lanza el cuajarse y apunta cuando acaba
		# ('cuaja_hasta', _chupasimas_pixel); hasta entonces sigue con la hoja sin costra. Si la chupada aun no ha llegado a
		# dibujarse (en el espejo la instantanea puede ir delante), se espera un poco a que la apunte.
		if nace_sin and not rota and _costra_var.has(cu):
			var ahora: int = _pantalla.reloj_ms
			if not _costra_desde.has(cu):
				_costra_desde[cu] = ahora
			if ahora < maxi(int(_costra_desde[cu]) + ESPERA_CUAJA_MS, int(cu.get_meta(&"cuaja_hasta", 0))):
				continue
		_costra_desde.erase(cu)
		# AL ROMPERSE (no al llegar a una pelea con la costra ya rota): el ESTALLIDO de los grumos (TrentAire, el del ambar);
		# la de sangre suelta sus POSTILLAS (18/11).
		if rota and _costra_var.has(cu) and _tm._arena() != null:
			if nace_sin:
				EfectoPixel.lanzar(_tm._arena(), "chupasimas", "postillas_" + _tm.pixel_bichos._costra_de(e), EfectoPixel.centro_sprite(cu, _tm.pies_de(e)),
					SpriteLienzo.dir8(_tm.gestos._mirada_de(cu)), cu, 0.0, -1.0,
					_pantalla._fx.escala_tiempo if _pantalla._fx != null else 1.0)
			else:
				TrentAire.estallido(_tm._arena(), _tm.bulto_visual(e), _tm.huellas_red._cod(e) + randi() % 97)
		var t_v = cu.get("current_t")
		var sf: SpriteFrames = null
		if nace_sin:
			sf = SpritesEnemigo.frames_de(ed, float(t_v) if t_v != null else 0.5, true, e.mutacion) if rota \
				else SpritesEnemigo.frames_variante(ed, e.mutacion, &"costra")
		else:
			sf = SpritesEnemigo.frames_variante(ed, e.mutacion, &"sin_costra") if rota \
				else SpritesEnemigo.frames_de(ed, float(t_v) if t_v != null else 0.5, true, e.mutacion)
		if sf == null:
			continue
		_costra_var[cu] = rota
		_poner_frames(cu, sf)


# LA GARRAPATA SE VE HINCHADA (02/11): su hoja de cada hinchazon (Garrapata3DSprites, variantes h1..h3). Mira solo el
# numero, que en el espejo llega en la instantanea (campo 12).
var _hincha_var: Dictionary = {}   # cuerpo -> la hinchazon que lleva puesta

func _tick_hinchazon() -> void:
	for e in _pantalla._enemies:
		if e.hincha_tope <= 0 or not e.is_alive():
			continue
		var cu: Node2D = _tm.cuerpo_de(e)
		if cu == null:
			continue
		var ed = cu.get("data")
		if not (ed is EnemyData) or int(_hincha_var.get(cu, 0)) == e.hinchazon:
			continue
		var t_v = cu.get("current_t")
		var sf: SpriteFrames = SpritesEnemigo.frames_variante(ed, &"", StringName("h%d" % e.hinchazon)) \
			if e.hinchazon > 0 else SpritesEnemigo.frames_de(ed, float(t_v) if t_v != null else 0.5)
		if sf == null:
			continue
		_hincha_var[cu] = e.hinchazon
		_poner_frames(cu, sf)


# LA ESTATUA SE VE (30/09, paso 2): posada (y no en el aire) su sprite se va a gris piedra sin brillo (el shader
# tinte_constructo, no el modulate); al dejar de estarlo recupera el color y le caen trocitos (ConstructoAire.DESPEREZA).
const T_A_PIEDRA := 0.35
var _estatuas: Dictionary = {}   # Combatant -> {piedra: bool, f: lo gris que esta ahora (0..1)}
var _t_posadas: int = 0

func delta_posadas() -> float:
	var ahora: int = _pantalla.reloj_ms
	var d: float = clampf(float(ahora - _t_posadas) / 1000.0, 0.0, 0.1) if _t_posadas > 0 else 0.0
	return d


func _tick_estatua(e: Combatant, delta: float) -> void:
	var cu: Node2D = _tm.cuerpo_de(e)
	var spr = cu.get("_sprite") if cu != null else null
	if not (spr is CanvasItem):
		return
	var piedra: bool = e.is_alive() and e.posada and not e.volando()
	var d: Dictionary = _estatuas.get(e, {"piedra": piedra, "f": 1.0 if piedra else 0.0})
	if bool(d["piedra"]) and not piedra and e.is_alive():
		var arena: ArenaCombate = _tm._arena()
		if arena != null:
			ConstructoAire.sobre_cuerpo(arena, ConstructoAire.Modo.DESPEREZA, Vector2.ZERO, _tm.bulto_de(e), _tm.pies_de(e),
				e.color_visual, _tm.huellas_red._cod(e) + randi() % 97, 0.0, 1.0)
	d["piedra"] = piedra
	d["f"] = move_toward(float(d["f"]), 1.0 if piedra else 0.0, delta / T_A_PIEDRA)
	_estatuas[e] = d
	var mat: ShaderMaterial = (spr as CanvasItem).material as ShaderMaterial
	if mat == null or mat.shader != _TINTE_CONSTRUCTO:
		if float(d["f"]) <= 0.0:
			return
		mat = ShaderMaterial.new()
		mat.shader = _TINTE_CONSTRUCTO
		(spr as CanvasItem).material = mat
	mat.set_shader_parameter("fuerza", float(d["f"]))
	mat.set_shader_parameter("tinte", Vector3.ONE)
	mat.set_shader_parameter("humedo", 0.0)
	mat.set_shader_parameter("piedra", 1.0)
const TERRACOTA := Vector3(1.18, 0.78, 0.6)
const BARRO_MOJADO := Vector3(0.62, 0.56, 0.54)
var _barro: Dictionary = {}   # Combatant -> {estado: "", "duro", "blando"; nodo: ConstructoAire}

func _estado_barro(e: Combatant) -> String:
	if not e.is_alive():
		return ""
	if e.ablandado > 0:
		return "blando"
	if e.cocido > 0 or _tm.estados_vistos.tiene(e, StatusEffects.Id.FORTALEZA):
		return "duro"
	return ""


func _tick_barro() -> void:
	var arena: ArenaCombate = _tm._arena()
	if arena == null:
		return
	for e in _pantalla._enemies:
		if e.ablanda_elem == 0 and e.cuece_elem == 0:
			continue
		var cu: Node2D = _tm.cuerpo_de(e)
		if cu == null:
			continue
		var d: Dictionary = _barro.get(e, {"estado": "", "nodo": null})
		var ahora: String = _estado_barro(e)
		if ahora != String(d["estado"]):
			var viejo = d["nodo"]
			if viejo != null and is_instance_valid(viejo):
				(viejo as ConstructoAire).secar()
			d["nodo"] = null
			# El cambio se ve: cocerse (a duro) o el vapor (de duro a blando).
			if ahora == "duro":
				ConstructoAire.sobre_cuerpo(arena, ConstructoAire.Modo.COCERSE, Vector2.ZERO, _tm.bulto_de(e), _tm.pies_de(e),
					e.color_visual, _tm.huellas_red._cod(e) + randi() % 97, 0.0, 1.0)
			elif ahora == "blando" and String(d["estado"]) == "duro":
				ConstructoAire.sobre_cuerpo(arena, ConstructoAire.Modo.VAPOR, Vector2.ZERO, _tm.bulto_de(e), _tm.pies_de(e),
					e.color_visual, _tm.huellas_red._cod(e) + randi() % 97, 0.0, 1.0)
			if ahora != "":
				d["nodo"] = ConstructoAire.estado(arena, ConstructoAire.Modo.DURO if ahora == "duro" else ConstructoAire.Modo.BLANDO,
					_tm.bulto_de(e), _tm.pies_de(e), e.color_visual, _tm.huellas_red._cod(e))
			d["estado"] = ahora
			_barro[e] = d
		var n = d["nodo"]
		if n != null and is_instance_valid(n):
			(n as ConstructoAire).seguir(_tm.bulto_de(e), _tm.pies_de(e))
		# El tono sobre su sprite.
		var spr = cu.get("_sprite")
		if spr is CanvasItem:
			var mat: ShaderMaterial = (spr as CanvasItem).material as ShaderMaterial
			if mat == null or mat.shader != _TINTE_CONSTRUCTO:
				if ahora == "":
					continue
				mat = ShaderMaterial.new()
				mat.shader = _TINTE_CONSTRUCTO
				(spr as CanvasItem).material = mat
			mat.set_shader_parameter("fuerza", 0.0 if ahora == "" else 1.0)
			mat.set_shader_parameter("tinte", TERRACOTA if ahora == "duro" else BARRO_MOJADO)
			mat.set_shader_parameter("humedo", 1.0 if ahora == "blando" else 0.0)

func _tick_ojos_camada() -> void:
	var reyes: Array = []
	for e in _pantalla._enemies:
		if e.camada_mult != 1.0 and not (e.familia in reyes):
			reyes.append(e.familia)
	if reyes.is_empty():
		return
	for e in _pantalla._enemies:
		if e.camada_mult != 1.0 or not (e.familia in reyes):
			continue
		var cu: Node2D = _tm.cuerpo_de(e)
		if cu == null:
			continue
		var spr = cu.get("_sprite")
		if not (spr is CanvasItem):
			continue
		var enc: float = 1.0 if e.is_alive() and _pantalla.pasivas_mult._mult_camada(e) != 1.0 else 0.0
		var mat: ShaderMaterial = (spr as CanvasItem).material as ShaderMaterial
		if mat == null or mat.shader != _OJOS_CAMADA:
			if enc <= 0.0:
				continue
			mat = ShaderMaterial.new()
			mat.shader = _OJOS_CAMADA
			(spr as CanvasItem).material = mat
		# (Sin fijar, el parametro llega null: el valor por defecto del shader no se lee desde aqui.)
		var ahora = mat.get_shader_parameter("encendido")
		if ahora == null or not is_equal_approx(float(ahora), enc):
			mat.set_shader_parameter("encendido", enc)


# LE PEGAN A LA GARGOLA POSADA (30/09): es piedra y recibe la mitad (Combatant.mult_pasiva_recibido): destello seco,
# chispas y lascas. Golpes y hechizos, que a los dos les quita la mitad. En todas las maquinas con la misma regla.
func _estatua_si_posada(ev: Dictionary) -> void:
	var vc: Combatant = _tm.dibujos._de_bloque(ev["bv"])
	if vc == null or vc.posada_mult == 1.0 or not vc.posada or vc.volando() or bool(ev.get("solo_dibujo", false)) \
			or float(ev.get("dmg", 0.0)) <= 0.0 or not _pantalla._enemies.has(vc):
		return
	var ac: Combatant = _tm.dibujos._de_bloque(ev["ba"])
	var arena: ArenaCombate = _tm._arena()
	if arena == null or _tm.cuerpo_de(vc) == null:
		return
	var desde: Vector2 = _tm.bulto_de(ac).get_center() if ac != null and _tm.cuerpo_de(ac) != null \
		else _tm.bulto_de(vc).get_center() - Vector2(30.0, 0.0)
	ConstructoAire.sobre_cuerpo(arena, ConstructoAire.Modo.ESTATUA, desde, _tm.bulto_de(vc), _tm.pies_de(vc), vc.color_visual,
		(int(ev.get("semilla", 1)) ^ (int(ev.get("pos_tanda", 0)) * 7919)) | 1, 0.0,
		_pantalla._fx.escala_tiempo if _pantalla._fx != null else 1.0)


# LAS CHISPAS DEL FRENTE BLINDADO (31/10, el Rey del desguace): el golpe de ARMA de los tuyos que le entra por delante
# (Pantalla._TPasivasMult._mult_pasivas le quita su parte): chispas de la tapa hacia quien pega. La misma regla que la placa.
func _chispas_si_para(ev: Dictionary) -> void:
	var arena: ArenaCombate = _tm._arena()
	if arena == null or not _frente_para(ev):
		return
	var vc: Combatant = _tm.dibujos._de_bloque(ev["bv"])
	var ac: Combatant = _tm.dibujos._de_bloque(ev["ba"])
	var caja: Rect2 = _tm.bulto_de(vc)
	ReyRataAire.golpe(arena, ReyRataAire.Modo.CHISPAS, caja.get_center(), _tm.pies_de(ac) - _tm.pies_de(vc),
		maxf(caja.size.x, caja.size.y) * 0.45, (int(ev.get("semilla", 1)) ^ (int(ev.get("pos_tanda", 0)) * 7919)) | 1)


# ¿Este golpe se lo ha comido el frente blindado? (golpe de ARMA de los tuyos, con daño, al rey por delante.)
func _frente_para(ev: Dictionary) -> bool:
	var vc: Combatant = _tm.dibujos._de_bloque(ev["bv"])
	var ac: Combatant = _tm.dibujos._de_bloque(ev["ba"])
	if vc == null or ac == null or vc.frente_blindado <= 0.0 or bool(ev.get("solo_dibujo", false)) \
			or bool(ev.get("evadido", false)) or float(ev.get("dmg", 0.0)) <= 0.0 or not _pantalla._enemies.has(vc) \
			or _pantalla._enemies.has(ac):
		return false
	var elem: int = int(ev.get("elem", Elementos.Elemento.NINGUNO))
	if elem != Elementos.Elemento.NINGUNO and elem != ac.imbue_elemento:
		return false
	return _tm.impactos.de_frente(vc, ac, vc.frente_angulo)


# El color del numero (CombatFX._TNumerosFx.color_numero): GRIS el que se come la chatarra del frente blindado (lo eligio el jefe con
# las chispas); transparente = el de siempre.
const GRIS_BLINDADO := Color(0.62, 0.64, 0.68)

func color_numero(ev: Dictionary) -> Color:
	if _frente_para(ev):
		return GRIS_BLINDADO
	return Color(0, 0, 0, 0)


func _placa_si_para(ev: Dictionary) -> void:
	var vc: Combatant = _tm.dibujos._de_bloque(ev["bv"])
	var ac: Combatant = _tm.dibujos._de_bloque(ev["ba"])
	if vc == null or ac == null or vc.caparazon_frente >= 1.0 or vc.aturdido() or bool(ev.get("solo_dibujo", false)) 			or float(ev.get("dmg", 0.0)) <= 0.0 or not _pantalla._enemies.has(vc) or _pantalla._enemies.has(ac):
		return
	var elem: int = int(ev.get("elem", Elementos.Elemento.NINGUNO))
	if elem != Elementos.Elemento.NINGUNO and elem != ac.imbue_elemento:
		return
	var arena: ArenaCombate = _tm._arena()
	if arena == null or _tm.cuerpo_de(vc) == null or _tm.cuerpo_de(ac) == null or not _tm.impactos.cubre_de_frente(vc, ac):
		return
	FieraAire.sobre_cuerpo(arena, FieraAire.Modo.PLACA, _tm.bulto_de(ac).get_center(), _tm.bulto_de(vc),
		(int(ev.get("semilla", 1)) ^ (int(ev.get("pos_tanda", 0)) * 7919)) | 1, 0.0,
		_pantalla._fx.escala_tiempo if _pantalla._fx != null else 1.0, -1.0, vc.color_visual)
