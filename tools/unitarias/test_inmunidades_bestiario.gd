extends "res://tools/unitarias/caso.gd"
# LAS INMUNIDADES POR CUERPO (02/12, repaso del bestiario con el jefe; volcado entero: tools/volcar_bestiario.tscn).
#   A. SIN PIERNAS -> ni Derribado ni Cojera (slimes, chupasimas, polillas, chillones, mosquito, aberracion, capullo).
#   B. SIN SANGRE -> no sangran (slimes, miconidos, trent, capullo).
#   C. SIN MENTE -> sin Miedo (slimes, golem, gargola, coloso, capullo).
#   D. CORAZA DE METAL -> aguantan el Sangrado (+0,5) y les entra la Corrosion (-0,5): escarabajo, bestia acorazada, rata acorazada.
#   E. LOS QUE VUELAN -> sin Enraizado (polillas, chillones y su cria, mosquito, Ojo de la tormenta).
#   F. LOS DE RAYO SIN SER DE RAYO -> sin Electrizado (Masa galvanica, Ojo de la tormenta).
# NO (el jefe): el Slime de mil ojos sigue sin poder cegarse (tiene tantos que no se puede) y los de sangre (Coagulo) sangran.
# Y lo heredan sus mutantes (el Rey tirano, la Masa galvanica, el Slime de obsidiana...).

const S := StatusEffects.Id
const E := "res://scenes/actors/enemy/%s.tres"
const I := "res://resources/enemigos_invocados/%s.tres"


func _c(ruta: String, mut: StringName = &"", jefe: bool = false) -> Combatant:
	var ed: EnemyData = load(ruta)
	return ed.crear_combatant(0.5, mut != &"", jefe, mut, 6)


func _inmune(c: Combatant, ids: Array) -> bool:
	return ids.all(func(i): return c.es_inmune(int(i)))


func test_sin_piernas() -> void:
	for c in [_c(E % "slime"), _c(E % "rey_slime", &"tirano", true), _c(E % "aberracion", &"galvanica"), _c(E % "polilla_luto"),
			_c(I % "capullo_ceniza"), _c(E % "chupasimas", &"coagulo")]:
		cierto(_inmune(c, [S.DERRIBADO, S.COJERA]), "%s: ni Derribado ni Cojera" % c.nombre)
	for c in [_c(E % "rata"), _c(E % "jabali"), _c(E % "trent"), _c(E % "guardian_rango", &"", true)]:
		cierto(not c.es_inmune(S.DERRIBADO) and not c.es_inmune(S.COJERA), "%s: con piernas, si" % c.nombre)


func test_sin_sangre_y_sin_mente() -> void:
	for c in [_c(E % "slime_fuego", &"obsidiana"), _c(E % "miconido"), _c(E % "trent", &"ambarino"), _c(I % "capullo_ceniza")]:
		cierto(c.es_inmune(S.SANGRADO), "%s: no sangra" % c.nombre)
	for c in [_c(E % "slime"), _c(E % "golem_arcilla"), _c(E % "gargola"), _c(E % "coloso")]:
		cierto(c.es_inmune(S.MIEDO), "%s: sin Miedo" % c.nombre)
	for c in [_c(E % "rata"), _c(E % "segadora"), _c(E % "jabali")]:
		cierto(not c.es_inmune(S.SANGRADO) and not c.es_inmune(S.MIEDO), "%s: carne normal, sin inmunidades" % c.nombre)


func test_coraza_de_metal() -> void:
	for c in [_c(E % "escarabajo"), _c(E % "escarabajo", &"iman"), _c(E % "bestia_acorazada"), _c(I % "rata_chatarra")]:
		cierto(not c.es_inmune(S.SANGRADO), "%s: el Sangrado le entra (aguantandolo)" % c.nombre)
		cerca(float(c.resist_estado.get(S.SANGRADO, 0.0)), 0.5, 0.001, "%s: Sangrado +0,5" % c.nombre)
		cerca(float(c.resist_estado.get(S.CORROSION, 0.0)), -0.5, 0.001, "%s: Corrosion -0,5" % c.nombre)


func test_vuelan_y_rayo() -> void:
	for c in [_c(E % "polilla"), _c(E % "chillon", &"apagaluces"), _c(I % "chillon_cria"), _c(I % "bicho_mosquito"),
			_c(E % "aberracion", &"tormenta")]:
		cierto(c.es_inmune(S.ENRAIZADO), "%s: vuela, no se enraiza" % c.nombre)
	cierto(not _c(E % "rata").es_inmune(S.ENRAIZADO), "la rata si se enraiza")
	for c in [_c(E % "aberracion", &"galvanica"), _c(E % "aberracion", &"tormenta")]:
		cierto(c.es_inmune(S.RAYO), "%s: no se electriza" % c.nombre)
	cierto(_c(E % "slime_profundo", &"arrecife").es_inmune(S.MOJADO), "el de agua no se moja (por su elemento)")
	cierto(not _c(E % "chupasimas", &"coagulo").es_inmune(S.SANGRADO), "el Coagulo sangra (el jefe: es casi todo sangre)")
