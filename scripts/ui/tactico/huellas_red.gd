# ============================================================
# LAS HUELLAS QUE VEN LOS DEMAS por la red
# (tema de combat_tactico.gd: combat.turno_mapa.huellas_red; llega a el por _tm)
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


# ------------------------------------------------------------
#  QUE LOS DEMAS VEAN LAS HUELLAS
# ------------------------------------------------------------
# Quien lleva la pelea guarda TODAS las huellas vivas (la que se apunta, sea de aqui o de un espejo, y
# las de las cargas) y las reparte juntas unas veces por segundo. Cada maquina pinta las de los demas;
# la suya, mientras apunta, la pinta ella misma sin esperar a la red.
#
# UNA HUELLA = 15 floats: [cod, clase, tipo, cx, cy, ox, oy, dx, dy, radio, apertura, nucleo, tramos,
# ancho, ancho_fin]. cod = el codigo de siempre del combatiente (espejo.atb_red._cod_combatiente). clase 0 =
# apuntando, 1 = carga. En la LINEA el radio es su largo; ancho y ancho_fin solo los mira ella.
const FLOATS_HUELLA := 20   # (05/11, protocolo 69) + el abanico de la linea y su angulo; (17/12, 93) + los anillos del circulo
const CLASE_APUNTANDO := 0
const CLASE_CARGA := 1
const CLASE_ESCUDAZO := 2   # la linea del escudazo de la Guardia rota, que va con la de apuntar
const ENVIO_HUELLAS := 1.0 / 12.0
const REPETIR_HUELLAS := 0.5   # aunque no cambie nada: un paquete perdido no deja una huella fantasma
var _huellas_red: Dictionary = {}          # cod -> PackedFloat32Array (en quien lleva la pelea)
var _huellas_cambiadas: bool = false
var _t_huellas: float = 0.0
var _t_repetir: float = 0.0
var _mi_huella_enviada: PackedFloat32Array = PackedFloat32Array()
var _claves_red: Array = []                # las que pinte llegadas por red, para quitarlas luego


static func _empaquetar(cod: int, clase: int, f, nucleo: float) -> PackedFloat32Array:
	return PackedFloat32Array([float(cod), float(clase), float(f.tipo), f.centro.x, f.centro.y,
		f.origen.x, f.origen.y, f.dir.x, f.dir.y, f.radio, f.apertura, nucleo, float(f.tramos),
		f.ancho, f.ancho_fin, float(f.abanico), f.abanico_angulo, f.dentro, f.cortes.x, f.cortes.y])


static func _desempaquetar(d: PackedFloat32Array, i: int) -> Array:
	var f := CombatFormas.Forma.new()
	f.tipo = int(d[i + 2])
	f.centro = Vector2(d[i + 3], d[i + 4])
	f.origen = Vector2(d[i + 5], d[i + 6])
	f.dir = Vector2(d[i + 7], d[i + 8])
	f.radio = d[i + 9]
	f.apertura = d[i + 10]
	f.tramos = int(d[i + 12])
	f.ancho = d[i + 13]
	f.ancho_fin = d[i + 14]
	f.abanico = int(d[i + 15])
	f.abanico_angulo = d[i + 16]
	f.dentro = d[i + 17]
	f.cortes = Vector2(d[i + 18], d[i + 19])
	if f.tipo == CombatFormas.Tipo.LINEA:
		f.largo = f.radio
	return [int(d[i]), int(d[i + 1]), f, d[i + 11]]


func _cod(c: Combatant) -> int:
	return _pantalla.espejo.atb_red._cod_combatiente(c)


# Apunta (o borra, con f = null) una huella en la lista que se reparte. Solo en quien lleva la pelea.
func _anotar_huella_red(c: Combatant, clase: int, f, nucleo: float) -> void:
	if _pantalla._espejo:
		return
	var cod: int = _cod(c) * Mod._TCharcos.CLASES_HUELLA + clase   # las de apuntar, cargar y escudazo del mismo no se pisan
	if f == null:
		if _huellas_red.erase(cod):
			_huellas_cambiadas = true
		return
	_huellas_red[cod] = _empaquetar(_cod(c), clase, f, nucleo)
	_huellas_cambiadas = true


# EN EL ESPEJO que apunta: su huella, a quien lleva la pelea (solo si ha cambiado). Vacia = ya no apunto.
func _enviar_mi_huella(f, nucleo: float, f_escudo = null) -> void:
	if not _pantalla._espejo:
		return
	var d: PackedFloat32Array = PackedFloat32Array() if f == null \
		else _empaquetar(_cod(_tm._quien), CLASE_APUNTANDO, f, nucleo)
	# El escudazo, pegado detras (la de apuntar va siempre la primera).
	if f != null and f_escudo != null:
		d.append_array(_empaquetar(_cod(_tm._quien), CLASE_ESCUDAZO, f_escudo, 0.0))
	if d == _mi_huella_enviada:
		return
	_mi_huella_enviada = d
	if d.is_empty():
		d = PackedFloat32Array([float(_cod(_tm._quien)), -1.0])   # "la mia, fuera"
	Net.peleas.enviar_mi_huella(d)


# EN QUIEN LLEVA LA PELEA: llega la huella del espejo que apunta. Solo se acepta la de un personaje
# de ESE humano, y solo mientras le toca: una rezagada de un turno ya jugado no se pinta.
func huella_de_espejo(d: PackedFloat32Array, emisor: int) -> void:
	if _pantalla._espejo or d.size() < 2:
		return
	var c: Combatant = _pantalla.espejo.impactos_red._de_codigo(int(d[0]))
	if c == null or c != _pantalla._player or int(_pantalla.salidas._dueno_aliado.get(c, 0)) != emisor:
		return
	if int(d[1]) < 0 or d.size() < FLOATS_HUELLA:
		_anotar_huella_red(c, CLASE_APUNTANDO, null, 0.0)
		_anotar_huella_red(c, CLASE_ESCUDAZO, null, 0.0)
		return
	var x: Array = _desempaquetar(d, 0)
	_anotar_huella_red(c, CLASE_APUNTANDO, x[2], x[3])
	var esc = _desempaquetar(d, FLOATS_HUELLA)[2] if d.size() >= FLOATS_HUELLA * 2 else null
	_anotar_huella_red(c, CLASE_ESCUDAZO, esc, 0.0)


# Cada fotograma en quien lleva la pelea: reparte si algo cambio (o cada medio segundo, por si se
# perdio un paquete). La de un turno que ya se fue, fuera.
func _tick_huellas(delta: float) -> void:
	if _pantalla._espejo or not Net.activo:
		return
	# La de apuntar solo vive mientras es el turno de ese: si se fue sin avisar, se borra aqui.
	for cod in _huellas_red.keys():
		var d: PackedFloat32Array = _huellas_red[cod]
		# (06/10: solo la de APUNTAR (y su escudazo) es de un turno. Antes se miraba solo la savia, y los rastros, nubes y
		# burbujas -y el pisoton de una carga- se dejaban de mandar fuera del turno de un jugador hasta que cambiaban.)
		if (int(d[1]) == CLASE_APUNTANDO or int(d[1]) == CLASE_ESCUDAZO) and (_pantalla._state != _pantalla.State.WAITING_PLAYER
				or _pantalla.espejo.impactos_red._de_codigo(int(d[0])) != _pantalla._player):
			_huellas_red.erase(cod)
			_huellas_cambiadas = true
	_t_huellas += delta
	_t_repetir += delta
	if _t_huellas < ENVIO_HUELLAS or (not _huellas_cambiadas and _t_repetir < REPETIR_HUELLAS):
		return
	_t_huellas = 0.0
	_t_repetir = 0.0
	_huellas_cambiadas = false
	Net.peleas.difundir_huellas(estado_huellas(), _pantalla.pelea)


func estado_huellas() -> PackedFloat32Array:
	# (14/12, protocolo 89) DELANTE, LOS MUROS de la pelea: cuantos floats son y ellos (muros.gd); detras, las huellas.
	var m: PackedFloat32Array = _tm.muros.estado_red()
	var out := PackedFloat32Array([float(m.size())])
	out.append_array(m)
	for cod in _huellas_red:
		out.append_array(_huellas_red[cod])
	return out


# EN EL ESPEJO: llegan todas las huellas vivas. Se quitan las que pinte antes y se ponen estas, menos
# la MIA mientras apunto (esa la pinto yo, al momento).
func aplicar_huellas(d: PackedFloat32Array) -> void:
	if not _pantalla._espejo:
		return
	# (14/12) LOS MUROS primero: andar y pegar los necesitan aunque no haya arena que pintar.
	var n_muros: int = int(d[0]) if d.size() > 0 else 0
	_tm.muros.aplicar_red(d.slice(1, 1 + n_muros))
	var arena: ArenaCombate = _tm._arena()
	if arena == null:
		return
	for k in _claves_red:
		arena.quitar_huella(k)
	_claves_red.clear()
	var charcos_vivos: Array = []
	var i: int = 1 + n_muros
	while i + FLOATS_HUELLA <= d.size():
		var x: Array = _desempaquetar(d, i)
		i += FLOATS_HUELLA
		# LOS CHARCOS no son una huella de aviso: se pintan como charco (y se secan con lo que les queda).
		if Mod._TCharcos.es_clase_charco(int(x[1])):
			var clave_c: String = Mod._TCharcos.clave_charco(int(x[1]), int(x[0]))
			_tm.charcos_vista._charco_visible(clave_c, x[2], float(x[3]), _pantalla.espejo.impactos_red._de_codigo(int(x[0])))
			charcos_vivos.append(clave_c)
			continue
		var c: Combatant = _pantalla.espejo.impactos_red._de_codigo(int(x[0]))
		if int(x[1]) != CLASE_CARGA and _tm._apuntando != null and c == _tm._quien:
			continue
		var clave: String = "red_%d_%d" % [int(x[0]), int(x[1])]
		var col: Color = COLOR_CARGA if int(x[1]) == CLASE_CARGA \
			else (COLOR_ESCUDAZO if int(x[1]) == CLASE_ESCUDAZO else COLOR_APUNTE)
		var tipo: String = "mapa" if int(x[1]) == CLASE_CARGA \
			else ("escudazo" if int(x[1]) == CLASE_ESCUDAZO else "apunte")
		if _pantalla._enemies.has(c):
			col = COLOR_ENEMIGO
			tipo = "enemigos"
		if int(x[1]) == CLASE_CARGA:
			_tm.alma_vista.anotar_carga(c, x[2])   # (14/12) donde cae lo que carga el Rey inmortal
			if _pantalla._aliados.has(c):
				_TRegistroGolpe.veo(_tm, c, x[2])
		arena.poner_huella(clave, x[2], x[3], col, tipo)
		_claves_red.append(clave)
	for clave_v in _tm.charcos_vista._charco_vis.keys():
		if not clave_v in charcos_vivos:
			_tm.charcos_vista._secar_charco_vis(clave_v)


# ROJO = ENEMIGO (decidido con el usuario el 28/09): las nuestras van en frios, del color de nuestro
# circulo de movimiento, para que una huella roja en el suelo se lea siempre como "apartate".
const COLOR_APUNTE := Color(0.45, 0.85, 1.0)
const COLOR_CARGA := Color(0.35, 0.5, 1.0)
const COLOR_ESCUDAZO := Color(0.95, 0.95, 1.0)   # la linea del escudazo, dentro de la del tajo
const COLOR_ENEMIGO := Color(1.0, 0.3, 0.25)
