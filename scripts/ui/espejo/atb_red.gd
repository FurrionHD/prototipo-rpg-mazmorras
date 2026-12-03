# ============================================================
# EL ATB POR RED: difundir, empaquetar, desempaquetar y el codigo de cada uno
# (tema de combat_espejo.gd: combat.espejo.atb_red; llega a el por _esp)
# ============================================================
extends RefCounted

const Pantalla = preload("res://scripts/ui/combat.gd")

var _pantalla: Pantalla
var _esp:
	get: return _pantalla.espejo


func _init(pantalla: Pantalla) -> void:
	_pantalla = pantalla


# Cada cuanto se les manda a los espejos como van las barras de accion (20 Hz, ver _difundir_atb).
const ATB_TICK := 0.05
var _atb_acum := 0.0
# ESPEJO: la barra llega a 20 Hz, pero se pinta a 60. Si _gauge se escribiera de golpe con cada
# paquete (como se hacia antes), la barra iba a ESCALONES —el que entra despues la veia a saltos—.
# Ahora el paquete solo fija el OBJETIVO y _process acerca _gauge a el cada frame, igual que
# remote_player interpola su posicion (mismo lerp exponencial y una SUAVIZADO analoga).
var _gauge_objetivo: Dictionary = {}
const SUAVIZADO_ATB := 14.0


# Manda la foto a los espejos. Se llama tras cada cambio que se VE (un golpe, un turno nuevo, el
# final). Es barata -solo numeros- pero no se manda cada frame: solo cuando algo cambia.
func _difundir() -> void:
	if _pantalla._espejo or not Net.activo:
		return
	Net.peleas.difundir_instantanea(_esp.instantanea_red.instantanea(), _pantalla.pelea)


# LA BARRA DE ACCION en los espejos. El ATB corre SOLO aqui, asi que alli los marcadores se
# quedaban clavados donde nacieron: el que entraba segundo veia una barra muerta. No puede ir en la
# instantanea (esa sale solo cuando cambia algo, y la barra iria a saltos), asi que va como las
# POSICIONES de los enemigos: un tick propio a ~20 Hz, sin garantia de entrega —si se pierde uno,
# el siguiente llega en 50 ms y nadie lo nota—.
func _difundir_atb(delta: float) -> void:
	if not Net.activo:
		return
	_atb_acum += delta
	if _atb_acum < ATB_TICK:
		return
	_atb_acum = 0.0
	var r: PackedFloat32Array = PackedFloat32Array()
	for c in _pantalla._aliados:
		r.append(float(_pantalla._gauge.get(c, 0.0)) / _pantalla.UMBRAL)
	for e in _pantalla._enemies:
		r.append(float(_pantalla._gauge.get(e, 0.0)) / _pantalla.UMBRAL)
	# EN EL MAPA, detras de las barras: el circulo de quien tiene el turno (4 floats, ver turno_mapa.estado_red).
	var paq: PackedByteArray = empaquetar_atb(r,
		_pantalla.turno_mapa.estado_red())
	# SOLO SI CAMBIA (29/10): mientras alguien elige, las barras estan quietas. Un latido por si se pierde el ultimo.
	var ahora: int = _pantalla.reloj_ms
	if paq == _ult_atb and ahora - _ult_atb_ms < LATIDO_ATB_MS:
		return
	_ult_atb = paq
	_ult_atb_ms = ahora
	Net.peleas.difundir_atb(paq, _pantalla.pelea)


# EL ATB EMPAQUETADO (29/10): [cuantas barras u8][cada barra u16 = su fraccion x ATB_ESCALA][la cola en float32]. Las
# barras son fracciones de la barra entera (cabe hasta ~2,18); la cola es el circulo del tactico (coordenadas).
const ATB_ESCALA := 30000.0
const LATIDO_ATB_MS := 1000
var _ult_atb := PackedByteArray()
var _ult_atb_ms: int = 0

static func empaquetar_atb(barras: PackedFloat32Array, cola: PackedFloat32Array) -> PackedByteArray:
	var n: int = mini(barras.size(), 255)
	var b := PackedByteArray()
	b.resize(1 + n * 2 + cola.size() * 4)
	b[0] = n
	for i in n:
		b.encode_u16(1 + i * 2, clampi(roundi(barras[i] * ATB_ESCALA), 0, 65535))
	for k in cola.size():
		b.encode_float(1 + n * 2 + k * 4, cola[k])
	return b


# [barras, cola], o [] si el paquete no tiene la forma de uno.
static func desempaquetar_atb(b: PackedByteArray) -> Array:
	if b.is_empty() or b.size() < 1 + b[0] * 2 or (b.size() - 1 - b[0] * 2) % 4 != 0:
		return []
	var n: int = b[0]
	var barras := PackedFloat32Array()
	for i in n:
		barras.append(float(b.decode_u16(1 + i * 2)) / ATB_ESCALA)
	var cola := PackedFloat32Array()
	for k in (b.size() - 1 - n * 2) / 4:
		cola.append(b.decode_float(1 + n * 2 + k * 4))
	return [barras, cola]


# El codigo de un combatiente dentro del roster: los tuyos tal cual y los de enfrente a partir de
# 100. Mismo orden que usa _difundir_atb (aliados primero), que es el que conoce el espejo.
func _cod_combatiente(c: Combatant) -> int:
	if c == null:
		return -1
	var i: int = _pantalla._aliados.find(c)
	if i >= 0:
		return i
	i = _pantalla._enemies.find(c)
	return 100 + i if i >= 0 else -1


# Corre en el ESPEJO: los avances que me manda el anfitrion, en el orden del roster (los mios
# primero y detras los de enfrente). _update_timeline ya los pinta desde _gauge en cada frame.
func aplicar_atb(paq: PackedByteArray) -> void:
	if not _pantalla._espejo:
		return
	var d: Array = desempaquetar_atb(paq)
	if d.is_empty():
		return
	var ratios: PackedFloat32Array = d[0]
	var n: int = _pantalla._aliados.size()
	for i in mini(n, ratios.size()):
		_fijar_objetivo_atb(_pantalla._aliados[i], float(ratios[i]) * _pantalla.UMBRAL)
	# Las barras y el circulo van SEPARADOS en el paquete: si mi roster va un alta por detras del de quien lleva la
	# pelea, no se puede leer una barra como circulo ni al reves.
	for i in mini(_pantalla._enemies.size(), ratios.size() - n):
		_fijar_objetivo_atb(_pantalla._enemies[i], float(ratios[n + i]) * _pantalla.UMBRAL)
	if (d[1] as PackedFloat32Array).size() >= 4:
		_pantalla.turno_mapa.aplicar_red(d[1])


# Guarda el destino de la barra de un combatiente. El primer valor se pone TAL CUAL (que la barra
# aparezca ya donde va, sin subir desde 0 al entrar); a partir de ahi _interpolar_atb_espejo la
# acerca suave. Mismo espiritu que remote_player.ir_a con su primer paquete.
func _fijar_objetivo_atb(c, valor: float) -> void:
	_gauge_objetivo[c] = valor
	if not _pantalla._gauge.has(c):
		_pantalla._gauge[c] = valor


# ESPEJO: acerca cada barra a su objetivo, un lerp exponencial por frame (tapa el hueco entre los
# paquetes de 20 Hz). Corre en _process ANTES de pintar la linea de tiempo.
func _interpolar_atb_espejo(delta: float) -> void:
	if delta <= 0.0:
		return
	var t: float = 1.0 - exp(-SUAVIZADO_ATB * delta)
	for c in _gauge_objetivo:
		_pantalla._gauge[c] = lerpf(float(_pantalla._gauge.get(c, 0.0)), float(_gauge_objetivo[c]), t)
