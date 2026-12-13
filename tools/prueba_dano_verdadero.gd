# PRUEBA (13/12): EL NUMERO DEL DAÑO VERDADERO en una pelea de verdad (scripts/ui/pantalla/dano_verdadero.gd). Cada fuente (runas
# de Daño final, Bestia entera, Golpe en la oscuridad, Liderazgo) lo apunta a su golpe; los dos numeros suman lo que pierde el
# enemigo; salen por separado y debajo, y LLEGA al otro jugador en el paquete. Y el numero del Vacio con su dibujo.
#   godot --headless --path . res://tools/prueba_dano_verdadero.tscn
extends "res://tools/arbol_magia_comun.gd"

const FAUCES := "res://resources/spells/eclipse.tres"
const _TEstilo = preload("res://scripts/fx/fx_combate/estilo_numeros.gd")


func _evento(o: Combatant) -> Dictionary:
	var bv = combat._bloque_de(o)
	for ev in combat._fx._cola:
		if is_same(ev["bv"], bv) and not bool(ev.get("solo_dibujo", false)):
			return ev
	return {}


# Lanza el hechizo y devuelve [evento del primero, vida que ha perdido].
func _tira(sp: SpellData, punto: Vector2, o: Combatant) -> Array:
	_limpiar()
	for e in enes:
		(e as Combatant).current_hp = (e as Combatant).max_hp
	var hp: float = o.current_hp
	await _soltar(sp, punto, [o])
	return [_evento(o), hp - o.current_hp]


static func _cuadra(r: Array) -> bool:
	var ev: Dictionary = r[0]
	return not ev.is_empty() and absf(float(ev["dmg"]) + float(ev.get("verdadero_aparte", 0.0)) - float(r[1])) < 0.5


func _correr() -> void:
	if not await _abrir("prueba_dano_verdadero", 1):
		_fin()
		return
	var desde: Vector2 = centro + Vector2(-140, 0)
	var punto: Vector2 = desde + Vector2(120, 0)
	_colocar(quien, desde)
	_colocar(enes[0], punto)
	await _esperar(3)
	var o: Combatant = enes[0]
	o.inmune_estados = []
	quien.runa_final_fis = 0.0
	quien.runa_final_mag = 0.0

	# --- SIN NADA ---
	var r: Array = await _tira(_montar(FAUCES, []), punto, o)
	_ver(_cuadra(r) and not r[0].has("verdadero_dentro") and not r[0].has("verdadero_aparte"), "Sin nada verdadero: un solo numero")

	# --- RUNAS ---
	quien.runa_final_mag = 0.25
	r = await _tira(_montar(FAUCES, []), punto, o)
	_ver(_cuadra(r) and absf(float(r[0].get("verdadero_dentro", 0.0)) / float(r[0]["dmg"]) - 0.2) < 0.001, "Runas (magico +25 %): un 20 % del golpe es suyo")
	quien.runa_final_mag = 0.0

	# --- BESTIA ENTERA ---
	var bes: SpellData = _montar(FAUCES, ["devorar", "arrastrar_al_agujero", "bestia_entera"])
	r = await _tira(bes, punto, o)
	var parte: float = float(r[0].get("verdadero_dentro", 0.0)) / maxf(float(r[0]["dmg"]), 0.001)
	_ver(_cuadra(r) and parte >= 0.199 and parte < 0.6, "Bestia entera: su parte verdadera, aparte (%.0f %%)" % (parte * 100.0))

	# --- LIDERAZGO ---
	quien.apply_status(StatusEffects.Id.VOZ_MANDO)
	var voz = quien.get_status(StatusEffects.Id.VOZ_MANDO)
	voz.extras["lider"] = 0.10
	r = await _tira(_montar(FAUCES, []), punto, o)
	_ver(_cuadra(r) and absf(float(r[0].get("verdadero_aparte", 0.0)) / float(r[0]["dmg"]) - 0.1) < 0.001, "Liderazgo: un 10 % de mas, en su numero")
	quien.statuses.clear()

	# --- GOLPE EN LA OSCURIDAD ---
	combat._fx.cancelar()
	o.apply_status(StatusEffects.Id.CEGUERA)
	var filo := SpellData.new()
	filo.filo_verdadero = 0.10
	combat.efectos._fx_golpe(quien, o, 100.0, false, false)
	load("res://scripts/ui/magia/nodos_filos_epicos.gd").tras_golpe(combat, filo, quien, o, 100.0, 0.0, {})
	_ver(absf(float(_evento(o).get("verdadero_aparte", 0.0)) - 10.0) < 0.01, "Golpe en la oscuridad: su 10 %, en su numero")

	# --- DE ARMA (con sus runas) ---
	combat._fx.cancelar()
	_limpiar()
	quien.runa_final_fis = 0.25
	combat._player = quien
	for _i in 30:   # (puede esquivarlo)
		combat._fx.cancelar()
		combat.acciones._escudazo_basico(o)
		if float(_evento(o).get("dmg", 0.0)) > 0.0:
			break
	_ver(absf(float(_evento(o).get("verdadero_dentro", 0.0)) / maxf(float(_evento(o).get("dmg", 0.0)), 0.001) - 0.2) < 0.001, "Runas (fisico +25 %): un 20 % del golpe de arma")
	quien.runa_final_fis = 0.0

	# --- EL QUE SE APUNTA ANTES DE SU GOLPE ---
	combat._fx.cancelar()
	combat.efectos.verdadero.aparte(o, 7.0)
	combat.efectos._fx_golpe(quien, o, 50.0, false, false)
	_ver(is_equal_approx(float(_evento(o).get("verdadero_aparte", 0.0)), 7.0), "Si llega antes que su golpe, le espera")

	# --- LOS NUMEROS ---
	combat._fx.cancelar()
	var red: bool = Net.activo
	Net.activo = true
	var imp = combat.espejo.impactos_red
	imp._impactos_red = PackedInt32Array()
	combat.efectos._fx_golpe(quien, o, 100.0, false, false, Elementos.Elemento.VACIO)
	combat.efectos.verdadero.dentro(o, 20.0)
	combat.efectos.verdadero.aparte(o, 5.0)
	var datos: PackedInt32Array = imp._impactos_red
	imp._impactos_red = PackedInt32Array()
	Net.activo = red
	var nums = combat._fx.numeros_fx
	combat._fx._numeros.clear()
	nums._soltar_numero_de(_evento(o))
	var ls: Array = combat._fx._numeros.map(func(n): return n["lbl"])
	_ver(ls.size() == 2 and ls[0].text == Preferencias.fijo(80.0, 2) and ls[1].text == Preferencias.fijo(25.0, 2), "Dos numeros: 80 y, aparte, 25 (%s)" % str(ls.map(func(l): return l.text)))
	if ls.size() == 2:
		_ver(ls[1].position.y > ls[0].position.y and is_equal_approx(ls[1].position.x, ls[0].position.x), "El verdadero, debajo")
		_ver(ls[0].material != null and ls[0].material.shader == _TEstilo.SH_VACIO, "El del Vacío, con su dibujo")
		_ver(ls[1].material != null and ls[1].material.shader == _TEstilo.SH_VERDADERO, "El verdadero, con el suyo")
		for n in combat._fx._numeros.duplicate():
			nums._soltar_numero(n)
		combat._fx._numeros.clear()
		var otro: Label = nums._coger_numero()
		_ver(otro.material == null, "Al reciclarlo, el siguiente numero sale normal")

	# --- LOS TRES MODOS (Opciones) ---
	combat._fx.cancelar()
	var prefe: int = Preferencias.numeros_dano
	combat.efectos._fx_golpe(quien, o, 100.0, false, false, Elementos.Elemento.FUEGO)
	quien.runa_final_fis = 0.25
	combat.efectos.verdadero.de_golpe(quien, o, 100.0, false, 0.0, 0.5)
	quien.runa_final_fis = 0.0
	combat.efectos.verdadero.aparte(o, 10.0)
	for caso in [[Preferencias.Numeros.JUNTO, [110.0]], [Preferencias.Numeros.VERDADERO, [80.0, 30.0]], [Preferencias.Numeros.SEPARADO, [40.0, 40.0, 30.0]]]:
		Preferencias.numeros_dano = caso[0]   # (sin guardar: es el ajuste de esta maquina)
		nums._soltar_numero_de(_evento(o))
		var tx: Array = combat._fx._numeros.map(func(n): return n["lbl"].text)
		_ver(tx == (caso[1] as Array).map(func(x): return Preferencias.fijo(x, 2)), "Modo %d: %s" % [caso[0], str(tx)])
		if tx.size() == 3:
			var l3: Array = combat._fx._numeros.map(func(n): return n["lbl"])
			_ver(l3[0].get_theme_color("font_color").is_equal_approx(CombatFX.ACERO) and l3[1].get_theme_color("font_color").is_equal_approx(Elementos.color(Elementos.Elemento.FUEGO)) and l3[2].position.y > l3[1].position.y, "Separados: acero, el de su elemento y el verdadero, uno debajo de otro")
		for n in combat._fx._numeros.duplicate():
			nums._soltar_numero(n)
		combat._fx._numeros.clear()
	Preferencias.numeros_dano = prefe
	# la parte del elemento, de un golpe de verdad con el arma imbuida
	quien.aplicar_imbue(Elementos.Elemento.FUEGO, 0.5, 10, false)
	var rs: Dictionary = {}
	for _i in 40:
		rs = StatsMath.resolve_attack(quien, o)
		if not rs.evaded:
			break
	_ver(float(rs.get("parte_imbue", 0.0)) > 0.02 and float(rs["parte_imbue"]) < 0.9, "Un golpe imbuido sabe que parte es del elemento (%.2f)" % float(rs.get("parte_imbue", 0.0)))

	# --- EL OTRO JUGADOR ---
	combat._fx.cancelar()
	var era: bool = combat._espejo
	combat._espejo = true
	imp._aplicar_impactos_ya(datos)
	var ev2: Dictionary = _evento(o).duplicate()
	combat._espejo = era
	_ver(int(ev2.get("elem", -1)) == Elementos.Elemento.VACIO and is_equal_approx(float(ev2.get("verdadero_dentro", 0.0)), 20.0)
		and is_equal_approx(float(ev2.get("verdadero_aparte", 0.0)), 5.0), "LLEGA al otro jugador, con su elemento y su daño verdadero")
	_fin()
