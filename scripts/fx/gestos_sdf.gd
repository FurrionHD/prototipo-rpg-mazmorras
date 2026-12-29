# ============================================================
#  gestos_sdf.gd -- QUE GESTO NUEVO HACE CADA HABILIDAD Y CUANDO GOLPEA (27/12, paso 4 del plan de meter los personajes SDF).
#  Con los personajes nuevos (capas_sdf.gd) el gesto de una habilidad de arma NO sale de su estilo (varias habilidades comparten
#  estilo: el Corte en cruz es un TAJO_PESADO, la Media espada una ESTOCADA_MARCIAL), sino de la HABILIDAD, que ya viaja con el
#  golpe (por su id, tambien en multijugador): combat_efectos._dibujar_golpe pide de_habilidad() y el cuerpo hace ese gesto.
#  El momento del golpe de cada gesto, de <horno>/gestos.json (personaje_horno_gestos.py): impacto() para la pelea.
#  Sin class_name: por preload.
# ============================================================
extends RefCounted

const CapasSdf = preload("res://scripts/fx/capas_sdf.gd")

# La habilidad (el nombre de su .tres) -> el gesto del horno (el mismo nombre en todas las configuraciones que la llevan).
const DE_HABILIDAD := {
	# espada corta (una, dos espadas, con escudo)
	"tajo_quebrantador": "quebrantador", "doble_tajo": "doble", "cambio_de_ritmo": "cambio",
	"senalar_el_hueco": "senalar", "corte_de_tendones": "tendones",
	# daga
	"punalada": "punalada", "rafaga": "rafaga", "filo_emponzonado": "filo", "desaparecer": "desaparecer",
	"oportunista": "oportunista",
	# estoque
	"fintas": "fintas", "estocada_penetrante": "estocada", "punzada_al_nervio": "punzada", "danza_de_acero": "danza",
	"paso_ligero": "paso", "en_guardia": "guardia_entra", "avance_cubierto": "avance",
	# espada larga (a dos manos y con escudo)
	"tajo_pesado": "tajo_pesado", "tajo_desarmante": "desarmante", "estocada_marcial": "estocada",
	"corte_en_cruz": "cruz", "guardia_del_buey": "buey_alzar", "media_espada": "media_espada",
	"guardia_rota": "guardia_rota", "voto_de_guardia": "voto", "voz_de_mando": "voz",
	# maza
	"golpe_demoledor": "demoledor", "rompepiernas": "rompepiernas", "culatazo": "culatazo",
	"aplastamiento": "aplastamiento", "grito_de_aliento": "grito", "muro_de_aliados": "muro",
	# gran espada
	"segar": "segar", "molinete": "molinete", "tajo_del_verdugo": "verdugo", "tajo_devastador": "devastador",
	"grito_de_guerra": "grito",
	# hacha
	"hachazo_brutal": "hachazo", "carniceria": "carniceria", "desgarro": "desgarro", "hendedura": "hendedura",
	"sed_de_sangre": "sed",
	# martillo
	"golpe_sismico": "sismico", "onda_expansiva": "onda", "rompecorazas": "rompecorazas",
	"martillo_de_guerra": "guerra_caida", "temblor": "temblor",
	# baston y varita
	"bastonazo": "bastonazo", "canalizar": "foco", "sello_arcano": "sello", "velo_umbrio": "velo",
	"viento_limpio": "viento", "canalizar_varita": "v_foco", "chispa_vinculada": "chispa", "egida_menor": "egida",
	"purificar": "purificar",
	# arco y ballesta
	"disparo_cargado": "cargado", "disparo_perforante": "perforante", "flecha_clavadora": "clavadora",
	"lluvia_flechas": "lluvia", "salto_atras": "salto",
	"virote_pesado": "pesado", "perno_impacto": "perno", "virote_clavo": "clavo", "andanada": "andanada",
	"recarga_rapida": "recarga",
	# escudos (con cualquier arma de una mano: el horno los tiene con la espada corta)
	"golpe_escudo_pequeno": "e_golpe", "golpe_escudo_normal": "e_golpe", "golpe_escudo_grande": "e_golpe",
	"embestida": "e_embestida", "guardia_de_carne": "e_carne", "postura_rodela": "e_rodela",
	"cobertura": "e_cobertura", "escolta": "e_escolta", "muro_guardian": "e_muro", "provocacion": "e_provoca",
}

static var _gestos: Dictionary = {}
static var _cargado: bool = false


# El gesto nuevo de una habilidad ("" = el de siempre: no es de arma, o estan puestos los personajes viejos).
static func de_habilidad(ab) -> StringName:
	if ab == null or not CapasSdf.hay() or not (ab is Resource):
		return &""
	return StringName(DE_HABILIDAD.get(_ficha_de(ab as Resource), ""))


# De que ficha (.tres) sale una habilidad: por su ruta ("doble_tajo.tres#nodo+nodo" al montarla con sus nodos) o, si es una
# copia sin ruta (duplicate, montar_sin_nombre), por su nombre.
static var _por_nombre: Dictionary = {}

static func _ficha_de(ab: Resource) -> String:
	var ruta: String = ab.resource_path
	if ruta != "":
		return ruta.get_file().get_slice("#", 0).get_basename()
	if _por_nombre.is_empty():
		for k in DE_HABILIDAD:
			var r = load("res://resources/abilities/%s.tres" % k)
			if r != null and "nombre" in r:
				_por_nombre[String(r.nombre)] = k
	return String(_por_nombre.get(String(ab.get("nombre")), ""))


static var _por_cfg: Dictionary = {}   # el gestos.json tal cual: por configuracion

static func _tabla() -> Dictionary:
	if not _cargado:
		_cargado = true
		var ruta: String = CapasSdf.CARPETA + "gestos.json"
		var d = JSON.parse_string(FileAccess.get_file_as_string(ruta)) if FileAccess.file_exists(ruta) else null
		if typeof(d) == TYPE_DICTIONARY:
			_por_cfg = d
			# por gesto, el de la primera configuracion que lo tiene (los de una misma habilidad tardan casi igual en todas)
			for cfg in d:
				for g in d[cfg]:
					if not _gestos.has(g):
						_gestos[g] = d[cfg][g]
	return _gestos


# Cuando toca el arma, en segundos desde que arranca el gesto (-1 = no es un gesto nuevo).
static func impacto(anim: String) -> float:
	if not CapasSdf.hay():
		return -1.0
	var g = _tabla().get(anim, null)
	if g == null:
		return -1.0
	var golpes: Array = g.get("golpes", [])
	return float(golpes[0]) if not golpes.is_empty() else float(g.get("dur", 0.0)) * 0.5


# Lo que dura el gesto entero, en segundos (-1 = no es un gesto nuevo).
static func duracion(anim: String) -> float:
	if not CapasSdf.hay():
		return -1.0
	var g = _tabla().get(anim, null)
	return float(g.get("dur", 0.0)) if g != null else -1.0


# El gesto que pide un golpe de habilidad de un JUGADOR (combat_efectos._dibujar_golpe); "" = lo de siempre. Los bichos que
# usan habilidades de jugador (los goblins con arma) siguen con lo suyo: no tienen personaje.
static func para_golpe(atacante, anim_de) -> StringName:
	if not (anim_de is AbilityData) or atacante == null or not CapasSdf.hay():
		return &""
	var pj = Game.estados_mapa.pj_de_combatant(atacante)
	if pj == null:
		return &""
	return variante(de_habilidad(anim_de), anim_de, CapasSdf.config_de(pj))


# LAS VARIANTES POR NODO (27/12): si sus nodos le dan otro numero de golpes, el gesto de SU configuracion que trae justo esos
# ("doble_3", "doble_4", "cruz_3", "danza_4", "culatazo_2", "aplastamiento_3"...). Con dos armas cuentan los de dos.
static func variante(g: StringName, ab, cfg: String) -> StringName:
	if g == &"" or not (ab is AbilityData):
		return g
	_tabla()
	var suyos: Dictionary = _por_cfg.get(cfg, {})
	var n: int = int(ab.golpes_max)
	if cfg in ["dual", "dagas", "mazas"] and int(ab.golpes_dual_max) > 0:
		n = int(ab.golpes_dual_max)
	if (suyos.get(String(g), {}) as Dictionary).get("golpes", []).size() == n:
		return g
	for k in range(2, 6):
		var con: String = "%s_%d" % [g, k]
		if suyos.has(con) and (suyos[con] as Dictionary).get("golpes", []).size() == n:
			return StringName(con)
	return g


# EL MOMENTO DEL GOLPE para la pelea (CombatFX / gestos_fx / tactico.gestos): con los personajes nuevos, el de SU gesto -- el
# nuevo por su nombre, o el de un nombre viejo DEL JUGADOR traducido ("golpe" -> "atacar"); si no, 'def' (lo de siempre: los
# bichos no cambian). (De momento el de la primera configuracion que tiene el gesto: el "atacar" de la gran espada tarda mas.)
static var _del_jugador: Dictionary = {}

static func impacto_o(anim: String, def):
	if anim.begins_with("lanzar") and CapasSdf.hay():   # el conjuro: el momento del gesto de su forma (el del baston)
		var tl: float = impacto(lanzar_de("baston", forma_de_nombre(anim)))
		return tl if tl >= 0.0 else def
	var t: float = impacto(anim)
	if t < 0.0 and CapasSdf.hay():
		if _del_jugador.is_empty():
			for a in PoseJugador.ANIMS:
				_del_jugador[String(a["n"])] = true
		if _del_jugador.has(anim):
			t = impacto(CapasSdf.base_nueva(anim))
	return t if t >= 0.0 else def


# Cuando toca el ULTIMO golpe del gesto (segundos; -1 = no es un gesto nuevo).
static func impacto_ultimo(anim: String) -> float:
	var g = _tabla().get(anim, null) if CapasSdf.hay() else null
	if g == null:
		return -1.0
	var golpes: Array = g.get("golpes", [])
	return float(golpes[-1]) if not golpes.is_empty() else float(g.get("dur", 0.0)) * 0.5


# ============================================================
#  LANZAR UN HECHIZO (27/12): el gesto sale de LA FORMA del hechizo (los 5 de lanzar del baston y de la varita,
#  personaje_baston_hab.py): rayos/lineas/conos APUNTAR, circulos lejanos ALZAR, zonas propias CLAVAR, mantos SOBRE SI,
#  curas CURAR y los Filos (imbuir el arma) IMBUIR. Viaja en la marca de lanzar (impactos_red.MARCA_LANZA) como numero.
# ============================================================
const FORMAS_LANZAR := ["", "apuntar", "alzar", "clavar", "propio", "curar", "filo"]

static func forma_lanzar(spell) -> int:
	if spell == null:
		return 0
	if int(spell.tipo) == 3:            # SpellData.TipoEfecto.CURACION
		return 5
	if int(spell.imbue_tipo) == 1:      # imbuye el ARMA: los Filos
		return 6
	if int(spell.imbue_tipo) == 2:      # el CUERPO: los Mantos
		return 4
	if int(spell.forma_apunte) == 2:    # CombatFormas.Apunte.ALREDEDOR: a su alrededor (Fortaleza)
		return 3
	if int(spell.forma) == 1 and int(spell.forma_apunte) == 3:   # un CIRCULO que cae LIBRE, lejos
		return 2
	return 1

# "lanzar_alzar" -> 2 ("lanzar" a secas o desconocido -> 1, apuntar)
static func forma_de_nombre(anim: String) -> int:
	var i: int = FORMAS_LANZAR.find(anim.trim_prefix("lanzar").trim_prefix("_").get_slice("_", 0))
	return i if i > 0 else 1

# El gesto nuevo de lanzar de esa configuracion: el baston y la varita tienen los suyos; con las demas armas, la mano
# sobre el arma para los Filos (imbuir) y el gesto del manto para todo lo demas.
static func lanzar_de(cfg: String, forma: int) -> String:
	var n: String = FORMAS_LANZAR[clampi(forma, 1, FORMAS_LANZAR.size() - 1)]
	if cfg == "baston":
		return "h_" + ("propio" if n == "filo" else n)
	if cfg == "una_varita":
		return "v_" + {"clavar": "alzar", "filo": "propio"}.get(n, n)
	return "imbuir" if n == "filo" else "manto"


# La habilidad que se manda con su golpe (combat_efectos._fx_golpe 'anim_de'): con los personajes nuevos, para que el cuerpo
# haga SU gesto (y viaja por la red por su id, con sus nodos); con los viejos, null como siempre.
static func pasar(ab):
	return ab if ab is AbilityData and CapasSdf.hay() else null
