extends Node2D
# ============================================================
#  prueba_capas_a_la_par.gd -- (27/12) CON LOS PERSONAJES NUEVOS, TODAS LAS CAPAS VAN A LA PAR
#  El jefe vio la cabeza por un lado y el pelo por otro: si una capa (el pelo, la ropa) se queda en otra animacion
#  o en otro fotograma que el cuerpo, el muñeco se descompone. Para cada arma, pone al muñeco en TODOS los gestos del
#  cuerpo (y en los nombres viejos que el juego pide) y mira, fotograma a fotograma, que cada capa suena igual.
#  Uso: godot --headless --path . tools/prueba_capas_a_la_par.tscn
# ============================================================
const CapasSdf = preload("res://scripts/fx/capas_sdf.gd")
const ARMAS := [["espada_corta", ""], ["baston", ""], ["espada_corta", "espada_corta"], ["mandobles", ""], ["daga", "daga"],
	["arco", ""], ["ballesta", ""], ["maza_peq", "escudo_normal"], ["estoque", ""], ["hacha_grande", ""], ["espada_larga", ""], ["martillo_grande", ""]]
const VIEJOS := ["tajo_2m", "lanzar", "lanzar_alzar", "lanzar_apuntar", "lanzar_clavar", "lanzar_curar", "floritura",
	"cargar", "untar", "golpe", "defender", "idle", "guardia_and", "recoger", "subir_nivel"]


func _ready() -> void:
	CapasSdf.activo = true
	var mal := 0
	var visto := 0
	for a in ARMAS:
		var pj := PersonajeData.new()
		pj.poner_pieza("pelo", "alborotado", Color(0.45, 0.28, 0.15))
		pj.poner_pieza("torso", "camisa", Color(0.25, 0.45, 0.70))
		pj.poner_pieza("piernas", "pantalon", Color(0.35, 0.30, 0.25))
		pj.equipped_main = load("res://resources/weapons/%s.tres" % a[0])
		if String(a[1]).begins_with("escudo"):
			pj.equipped_off = load("res://resources/shields/%s.tres" % a[1])
		elif a[1] != "":
			pj.equipped_off = load("res://resources/weapons/%s.tres" % a[1])
		var m := MunecoJugador.new()
		add_child(m)
		m.montar(pj)
		var cfg: String = CapasSdf.config_del_muneco(m)
		var cu: AnimatedSprite2D = m._capas[0]["nodo"]
		var nombres: Array = []
		var js = JSON.parse_string(FileAccess.get_file_as_string(CapasSdf.CARPETA + cfg + "/cuerpo_1.00.json"))
		for an in js["anims"]:
			nombres.append(String(an["n"]).rsplit("_", true, 1)[0])
		for v in VIEJOS:
			nombres.append(v)
		var hechos := {}
		for base in nombres:
			if hechos.has(base):
				continue
			hechos[base] = true
			for d in [1, 2, 7]:
				m.animar("%s_%d" % [base, d])
				for paso in 40:
					m._process(0.05)
					visto += 1
					for c in m._capas:
						var s = c["nodo"]
						if not (s is AnimatedSprite2D) or not (s as AnimatedSprite2D).visible:
							continue
						var aa := s as AnimatedSprite2D
						if aa.animation != cu.animation or aa.frame != cu.frame:
							mal += 1
							if mal <= 12:
								print("MAL %s %s_%d: cuerpo %s/%d, %s %s/%d" % [cfg, base, d, cu.animation, cu.frame,
									String(c["clave"]).get_file(), aa.animation, aa.frame])
		m.queue_free()
		print("%s (%s) gestos %d" % [a[0], cfg, hechos.size()])
	print("fotogramas mirados %d, capas descompuestas %d" % [visto, mal])
	print("TODO BIEN" if mal == 0 else "MAL")
	get_tree().quit()
