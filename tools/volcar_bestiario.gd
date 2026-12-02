extends Node
# VUELCA EL BESTIARIO (02/12, repaso de inmunidades y resistencias tras la maza): cada enemigo, invocado y mutante montado como
# en la pelea (EnemyData.crear_combatant, todos en el mismo piso para poder compararlos) y lo que resiste: multiplicador por
# elemento, estados a los que es inmune, ajustes finos por estado, aguante al control, resistencia y eficacia de estados, si
# vuela y si se le puede DERRIBAR. Una linea por variante, separada por ';'. Sin ventana:
#   godot --headless --path . res://tools/volcar_bestiario.tscn

const PISO := 6
const CARPETAS := ["res://scenes/actors/enemy/", "res://resources/enemigos_invocados/"]
const JEFES := ["rey_slime", "guardian_rango"]


func _ready() -> void:
	await get_tree().process_frame
	var negativos: Array = []
	for id in StatusEffects.all_ids():
		if bool(StatusEffects.def(int(id)).get("debuff", false)) or int(id) == StatusEffects.Id.MOJADO:   # (el Mojado no es "debuff" pero se repasa)
			negativos.append(int(id))
	negativos.sort()
	print("BESTIARIO;archivo;variante;nombre;elemento;fisico;fuego;agua;rayo;luz;oscuridad;viento;hielo;inmune;ajustes;aguante_control;resist_estados;eficacia;vuela;derribable")
	for carpeta in CARPETAS:
		var archivos: Array = Array(DirAccess.get_files_at(carpeta)).filter(func(f): return f.ends_with(".tres"))
		archivos.sort()
		for f in archivos:
			var ed = load(carpeta + f)
			if not (ed is EnemyData):
				continue
			var clave: String = f.get_basename()
			var jefe: bool = JEFES.has(clave)
			_linea(ed, clave, "jefe" if jefe else "normal", ed.crear_combatant(0.5, false, jefe, &"", PISO), negativos)
			for m in ed.mutaciones:
				if m != null:
					_linea(ed, clave, "mutante %d: %s" % [ed.grado_de(true, m.id), String(m.id)],
						ed.crear_combatant(0.5, true, jefe, m.id, PISO), negativos)
	get_tree().quit()


func _linea(_ed, clave: String, variante: String, c: Combatant, negativos: Array) -> void:
	var cols: Array = ["BESTIARIO", clave, variante, c.nombre, Elementos.nombre(c.elemento)]
	for e in range(8):
		cols.append("%.2f" % Elementos.mult_recibido(e, c))
	var inm: Array = []
	for id in negativos:
		if c.es_inmune(id):
			inm.append(String(StatusEffects.def(id).get("nombre", "?")))
	cols.append(", ".join(PackedStringArray(inm)))
	var aj: Array = []
	for id in c.resist_estado:
		aj.append("%s %+.1f" % [String(StatusEffects.def(int(id)).get("nombre", "?")), float(c.resist_estado[id])])
	cols.append(", ".join(PackedStringArray(aj)))
	cols.append("%.2f" % c.stun_resist)
	cols.append("%.2f" % c.status_resist)
	cols.append("%.2f" % c.eficacia)
	cols.append("si" if c.vuela else "")
	cols.append("NO" if c.es_inmune(StatusEffects.Id.DERRIBADO) else "si")
	print(";".join(PackedStringArray(cols.map(func(x): return str(x)))))
