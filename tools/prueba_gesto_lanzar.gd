# ============================================================
#  PRUEBA: EL GESTO DE LANZAR SALE DE LA FORMA DEL HECHIZO (27/12, personajes nuevos: gestos_sdf.gd)
#  Con los personajes nuevos, cada hechizo pide el gesto de su forma: rayos y lineas APUNTAR, circulos lejanos ALZAR,
#  zonas a su alrededor CLAVAR, mantos SOBRE SI, curas CURAR y los Filos IMBUIR. Comprueba que:
#   1) cada hechizo da la forma que le toca;
#   2) la hoja del baston, de la varita y de la espada corta traducen "lanzar_<forma>" a SU gesto, y existe;
#   3) LAS VARIANTES POR NODO: con mas golpes, el gesto de su configuracion que trae justo esos (gestos_sdf.variante);
#   4) EL SUELO ROTO CON EL ELEMENTO DEL ARMA (efectos_sdf.gd): el elemento va y vuelve dentro del tipo del suelo.
#    godot --headless --path . res://tools/prueba_gesto_lanzar.tscn
# ============================================================
extends Node

const GestosSdf = preload("res://scripts/fx/gestos_sdf.gd")
const CapasSdf = preload("res://scripts/fx/capas_sdf.gd")

var _mal: int = 0


func _ver(ok: bool, que: String) -> void:
	print("  %s: %s" % ["BIEN" if ok else "MAL", que])
	if not ok:
		_mal += 1


func _ready() -> void:
	call_deferred("_correr")


func _correr() -> void:
	var toca := {"rayo": "apuntar", "chorro_agua": "apuntar", "brasa": "apuntar", "bola_fuego": "alzar",
		"tormenta": "alzar", "fortaleza": "clavar", "manto_brasas": "propio", "manto_prismatico": "propio",
		"vendaje_de_luz": "curar", "luz_restauradora": "curar", "filo_ardiente": "filo"}
	for k in toca:
		var sp = load("res://resources/spells/%s.tres" % k)
		var f: String = GestosSdf.FORMAS_LANZAR[GestosSdf.forma_lanzar(sp)]
		_ver(f == toca[k], "%s: lanza con '%s' (toca '%s')" % [k, f, toca[k]])
	if not CapasSdf.hay():
		_ver(false, "faltan las capas nuevas (assets/sprites/player_sdf)")
	else:
		for cfg in ["baston", "una_varita", "una"]:
			var sf: SpriteFrames = CapasSdf._frames(cfg, "cuerpo")
			for forma in ["apuntar", "alzar", "clavar", "propio", "curar", "filo"]:
				var a: String = CapasSdf.que_anim(sf, "lanzar_%s_3" % forma)
				var quiere: String = GestosSdf.lanzar_de(cfg, GestosSdf.FORMAS_LANZAR.find(forma)) + "_3"
				_ver(a == quiere, "%s: 'lanzar_%s' hace '%s' (toca '%s')" % [cfg, forma, a, quiere])
			_ver(CapasSdf.que_anim(sf, "lanzar_3") == GestosSdf.lanzar_de(cfg, 1) + "_3", "%s: 'lanzar' a secas apunta" % cfg)
	var casos := [["doble_tajo", "una", 2, 0, "doble"], ["doble_tajo", "una", 3, 0, "doble_3"], ["doble_tajo", "una", 4, 0, "doble_4"],
		["doble_tajo", "dual", 2, 3, "doble_3"], ["culatazo", "maza", 2, 0, "culatazo_2"], ["culatazo", "mazas", 1, 2, "culatazo"],
		["corte_en_cruz", "larga", 4, 0, "cruz_4"], ["temblor", "martillo", 1, 0, "temblor"]]
	for c in casos:
		var ab: AbilityData = (load("res://resources/abilities/%s.tres" % c[0]) as AbilityData).duplicate()
		ab.golpes_max = c[2]
		ab.golpes_dual_max = c[3]
		var v: StringName = GestosSdf.variante(GestosSdf.DE_HABILIDAD[c[0]], ab, c[1])
		_ver(String(v) == c[4], "%s en %s con %d golpes: '%s' (toca '%s')" % [c[0], c[1], c[3] if c[3] > 0 else c[2], v, c[4]])
	const EfectosSdf = preload("res://scripts/fx/efectos_sdf.gd")
	var c := Combatant.new("Prueba", 1, Abilities.new(), 100.0, 10.0, 10.0, 10.0)
	_ver(EfectosSdf.disfrazar_suelo(SueloRoto.Tipo.HENDEDURA, c) == SueloRoto.Tipo.HENDEDURA, "sin imbuir, el suelo de siempre")
	for e in [Elementos.Elemento.FUEGO, Elementos.Elemento.VACIO]:
		c.imbue_elemento = e
		c.imbue_usos = 3
		var l: Dictionary = EfectosSdf.leer_suelo(EfectosSdf.disfrazar_suelo(SueloRoto.Tipo.HENDEDURA, c))
		_ver(int(l["tipo"]) == SueloRoto.Tipo.HENDEDURA and int(l["elem"]) == e, "imbuido de %d: vuelve %s" % [e, l])
	c.imbue_elemento = Elementos.Elemento.NINGUNO
	c.imbue_estado = StatusEffects.Id.VENENO
	_ver(int(EfectosSdf.leer_suelo(EfectosSdf.disfrazar_suelo(SueloRoto.Tipo.HENDEDURA, c))["elem"]) == EfectosSdf.VENENO, "y la untura de veneno")
	_ver(EfectosSdf.color_zona().a > 0.0, "el color del suelo de la zona: %s" % EfectosSdf.color_zona())
	print("FIN: %s (%d MAL)" % ["TODO BIEN" if _mal == 0 else "HAY FALLOS", _mal])
	get_tree().quit(0 if _mal == 0 else 1)
