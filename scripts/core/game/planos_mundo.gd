# ============================================================
#  planos_mundo.gd  (sin class_name: partidas.gd lo usa por preload)
#  EN UN MUNDO COMPARTIDO, LO TUYO SE GUARDA UNA SOLA VEZ: en tu JugadorData (d.jugadores[id]).
#
#  Antes, ademas, iba copiado entero en los campos PLANOS del save (lider, grupo, bolsa, dinero,
#  herramientas, oficios, hechizos, gacha...): dos copias de lo mismo en el mismo fichero. La carga
#  de un mundo ya no los usaba (importar_partida monta con ellos un lider de paso y
#  _adoptar_mundo_compartido lo cambia por tu JugadorData), y donde SI se usaban era un fallo: entrar
#  a un mundo donde aun no tienes personaje te dejaba con el lider del ULTIMO que guardo, uid incluido.
#
#  Por eso, al guardar un mundo, estos campos se dejan con su valor de serie. Lo que se QUEDA:
#  - la cabecera (nombre, color, cab_*) que pinta la lista de mundos;
#  - lo del MUNDO, que es de todos: baul (owned_weapons/owned_armor, meta_items, equip_meta), almacen,
#    bote, cofres, encargos, mapa, mazmorra, bosses, biblioteca, materiales vistos;
#  - donde estabas (en_mazmorra, current_floor, pos_jugador): barato, y lo lee la carga del mundo.
#  Los mundos guardados antes siguen cargando igual: traen las dos copias y se lee la de JugadorData.
# ============================================================
extends RefCounted

# Todo lo que JugadorData REEMPLAZA al adoptarte (ver partidas._adoptar_jugador): los campos del lider
# (delegan en su PersonajeData, que viaja en jd.personajes) y los de tu bolsa y tus oficios.
const CAMPOS_PERSONALES: Array[String] = [
	"player_aspecto", "player_uid", "player_es_original", "player_level",
	"player_base_hp", "player_base_attack", "player_base_defense", "player_base_magic",
	"player_base_speed", "player_base_mp", "player_base_magia_factor", "player_base_crit",
	"player_base_eficacia", "player_base_resist_voluntad",
	"player_estados", "player_estados_reloj", "player_current_hp", "player_current_mp",
	"player_gacha_pity", "player_gacha_n50", "player_gacha_n200", "player_gacha_total",
	"ability_internal", "ability_consolidado", "ability_base_nivel",
	"desarrollos_rango", "pasivas_rng", "pasivas_pendientes", "lider_municion_cargada",
	"plantilla", "equipo", "lider_pos", "stamina", "money",
	"mezcla_exp", "metalurgia_exp", "peleteria_exp", "herreria_exp", "carpinteria_exp", "cocina_exp",
	"esquivas_exp", "hechizos_exp", "recitado_exp",
	"dano_recibido_exp", "dano_infligido_exp", "dano_bloqueado_exp",
	"pack_inicial", "velocidad_combate", "gacha_historial",
	"crystals", "materiales", "carbon", "lampara_llama", "lampara_llama_total",
	"consumibles", "cebo", "owned_mochilas", "equipped_mochila",
	"equipped_main", "equipped_off", "equipped_casco", "equipped_pecho", "equipped_manos",
	"equipped_pantalones", "equipped_botas",
	"equipped_spells", "hechizos_aprendidos", "habilidades_aprendidas", "loadout_habilidades",
	"nodos_elegidos", "dominio", "sin_mejoras", "basico_arbol", "basico_lineas", "piso_hondo",
	"tool_hit_reduction", "tool_destreza_bonus", "pico", "hoz", "hacha",
	"owned_tools", "tool_pico", "tool_hoz", "tool_hacha", "tool_cana", "tool_lampara", "tool_cuchillo",
	"registro_pesca",
]


# Deja los campos personales de `d` con su valor de serie (el de un SaveData recien creado).
static func vaciar_personales(d: SaveData) -> void:
	var serie := SaveData.new()
	for campo in CAMPOS_PERSONALES:
		if not campo in d:
			push_error("planos_mundo: SaveData ya no tiene el campo '%s'" % campo)
			continue
		var v: Variant = serie.get(campo)
		d.set(campo, v.duplicate(true) if (v is Array or v is Dictionary) else v)
