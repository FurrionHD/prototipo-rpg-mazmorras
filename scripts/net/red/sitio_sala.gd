# ============================================================
# DONDE SE GUARDA A CADA JUGADOR, LO PONE LA SALA (pasada del 07/12; memoria posicion-competitiva-plan).
# Al guardar, su juego cuenta su "sitio" (net_partida._mi_estado: en la mazmorra, piso, posicion). Pero el piso lo sabe la
# sala (net_pisos._piso_de) y la posicion tambien (la sombra, Net.mover.pos_de): si se creyera lo que trae, bastaria con
# decir "piso 12" para aparecer alli al volver (llegada_sala acepta jd.pos). De lo que trae solo vale lo suyo de verdad
# (la velocidad de la pelea, que es un gusto). Sin class_name: se usa por preload.
# ============================================================
extends RefCounted


# Lo que trae 'sitio', con lo que sabe la sala encima. Si la sala no sabe donde esta, se quita (se queda el que tenia).
static func corregir(quien: int, sitio: Dictionary) -> Dictionary:
	if not Net.soy_sala or quien == 1:
		return sitio   # (un anfitrion de LAN que juega: su juego es la sala)
	var s: Dictionary = sitio.duplicate()
	var lugar: String = str((Net._peers.get(quien, {}) as Dictionary).get("lugar", ""))
	if lugar == "pueblo":
		s["en_mazmorra"] = false
		s["pos"] = Vector2.ZERO
		return s
	var piso: int = Net.pisos._piso_de(quien)
	if piso < 1 or Net._viajando.has(quien):
		s.erase("en_mazmorra"); s.erase("current_floor"); s.erase("pos")
		return s
	s["en_mazmorra"] = true
	s["current_floor"] = piso
	var donde: Vector2 = Net.mover.pos_de(quien, lugar)
	if donde == Vector2.INF:
		s["pos"] = Vector2.ZERO   # (en pelea: la boca o el fondo al volver; nunca una vieja de otro piso)
	else:
		s["pos"] = donde
	return s
