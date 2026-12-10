extends "res://tools/unitarias/caso.gd"
# QUIEN PUEDE MANDAR CADA MENSAJE (04/12). Lo que un jugador le pide a la sala es una lista CERRADA; todo lo demas va con
# @rpc("authority") y el motor tira lo que no venga de ella. Si añades un "any_peer": mira que la sala no se crea nada de lo que trae
# (que sea tuyo, que puedas, que ella lo sepa por su cuenta: ver scripts/net/vale_sala.gd) y entonces apuntalo aqui.

const DE_JUGADOR: Array[String] = [
	"_abre_mi_pelea", "_accion_elegida", "_alta_jugador", "_alta_personaje", "_apuntar_tomo", "_apuntar_visto",
	"_corcho_pesca", "_declaro", "_delta_al_host", "_desgaste_de_ausente", "_dime_tu_pelea", "_en_arena",
	"_esta_es_mi_pelea", "_estado_modales", "_fin_pesca", "_listo", "_marca_combate", "_marca_control", "_marca_fotos",
	"_marca_hogar", "_marca_mundo", "_marca_partida", "_mi_estado", "_mi_hogar", "_mi_huella",
	"_pasos",   # (07/12) net_mover: las teclas para la SOMBRA de la sala; solo mide, y lo que frena lo saca ella
	"_pedir",
	"_pedir_abrir_lan", "_pedir_agotar", "_pedir_alboroto", "_pedir_arena", "_pedir_comer", "_pedir_consumir",
	"_pedir_dev_terminar_encargo", "_pedir_encargo", "_pedir_enemigos", "_pedir_entrar", "_pedir_extraccion",
	"_pedir_forzar_jefe", "_pedir_fusion_mapa", "_pedir_guardar", "_pedir_log_pelea", "_pedir_muerte", "_pedir_op",
	"_pedir_abrir_botin", "_pedir_ruina_ya", "_pedir_respawn_piso", "_pedir_reloj_piso", "_pedir_brote_piso", "_pedir_cofre", "_pedir_orden", "_pedir_mecanismo", "_pedir_pelea", "_pedir_permiso", "_pedir_piso_arena", "_pedir_reasignacion", "_pedir_recoger",
	"_pedir_recoger_encargo", "_pedir_repaso_encargos", "_pedir_resultado", "_pedir_roster_pelea", "_pedir_salir",
	"_pedir_sellar_boss", "_pedir_soltar_cuerpo", "_pedir_suelo", "_pedir_traer_encargo", "_pedir_unirme",
	"_pedir_velocidad", "_pedir_veta", "_pedir_viaje", "_pedir_volver", "_quiero_baul", "_refuerzos_para_mi_pelea",
	"_registrar_invitacion", "_rel_aspecto", "_rel_barras", "_rel_brote", "_rel_canto", "_rel_circulo",
	"_rel_conjuro", "_rel_estado", "_rel_fx_cura", "_rel_grupo", "_rel_imbue", "_rel_impacto", "_rel_lugar", "_rel_luz",
	"_rel_peleando", "_rel_retorno", "_rel_zona", "_respuesta", "_respuesta_permiso", "_salgo_de_la_pelea", "_saludar",
	"_subir", "pedir_reserva",
]


func test_solo_pide_lo_de_la_lista() -> void:
	var re := RegEx.create_from_string("@rpc\\(\"any_peer\"[^\\n]*\\)\\s*\\nfunc (\\w+)\\(")
	var hay: Array = []
	_mirar("res://scripts", re, hay)
	cierto(hay.size() > 40, "los encuentra (%d)" % hay.size())
	for n in hay:
		cierto(DE_JUGADOR.has(n), "%s: lo puede mandar cualquiera y no esta en la lista" % n)


func _mirar(dir: String, re: RegEx, hay: Array) -> void:
	for d in DirAccess.get_directories_at(dir):
		_mirar(dir + "/" + d, re, hay)
	for f in DirAccess.get_files_at(dir):
		if f.ends_with(".gd"):
			for m in re.search_all(FileAccess.get_file_as_string(dir + "/" + f).replace(char(13), "")):
				hay.append(m.get_string(1))


# EL PERSONAJE NUEVO de un mundo empieza de cero, traiga lo que traiga.
func test_el_recien_creado_empieza_de_cero() -> void:
	var pj := PersonajeData.new()
	pj.nombre = "Tramposo"
	pj.color = Color(0.2, 0.9, 0.1)
	pj.uid = "abc"
	pj.level = 99
	pj.piso_hondo = 40
	pj.dominio = {"x": 9999}
	pj.hechizos_exp = 500.0
	pj.equipped_main = load("res://resources/weapons/espada_larga.tres")
	var b: PersonajeData = preload("res://scripts/net/vale_sala.gd").recien_creado(pj)
	var n := PersonajeData.new()
	igual([b.nombre, b.color, b.uid], ["Tramposo", Color(0.2, 0.9, 0.1), "abc"], "su nombre y su cara, si")
	igual([b.level, b.piso_hondo, b.dominio, b.hechizos_exp, b.equipped_main], [n.level, n.piso_hondo, n.dominio, n.hechizos_exp, n.equipped_main], "lo demas, no")
