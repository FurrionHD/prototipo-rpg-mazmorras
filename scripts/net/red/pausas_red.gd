# ============================================================
# LA PAUSA EN RED: por la nube, la de red, modales, la pausa en solitario y abrir a la LAN
# (tema de net.gd; llega a la capa por _red)
# ============================================================
extends RefCounted

const Mod = preload("res://scripts/net/net.gd")

var _red   # la capa que pinta (un Node: no cuenta referencias, no hay circulo)


func _init(capa) -> void:
	_red = capa


func _pausa_por_nube(hay_red: bool) -> void:
	if not (_red.activo and _red.es_host and _red.mundo_compartido):
		return
	_red._pausa_red(not hay_red)
	_red._pausa_red.rpc(not hay_red)


# EN LA SALA: recalcula el nivel y lo reparte si ha cambiado. Se mira al llegar un aviso y al entrar o irse alguien.
func _revisar_pausa_solo() -> void:
	if not (_red.es_host and _red.soy_sala):
		return
	var n := 0
	var humanos: Array = []
	for pid in _red._peers:   # los registrados: el que se esta yendo ya no esta
		humanos.append(pid)
	if humanos.size() == 1:
		var m: Array = _red._modales_de.get(humanos[0], [false, false])
		if m[0]:
			n = Mod.PAUSA_SOLO_TODO
		elif m[1]:
			n = Mod.PAUSA_SOLO_MAPA
	if n == _red.pausa_solo:
		return
	print("[sala] pausa de solo: %d -> %d" % [_red.pausa_solo, n])
	_red.pausa_solo = n
	_red._pausa_solo.rpc(n)
	# Los pisos los lleva la sala (etapa 2): se paran aqui mismo.
	if _red.servidor != null:
		_red.servidor.pausar(n != 0)
