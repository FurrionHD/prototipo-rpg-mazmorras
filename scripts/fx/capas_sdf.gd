# ============================================================
#  capas_sdf.gd -- LOS PERSONAJES NUEVOS (SDF) EN EL JUEGO (27/12, paso 3 del plan).
#  El horno por capas (tools/sprites_sdf/personaje_horno_todo.py) deja, por CONFIGURACION de arma (una, dual, daga_normal...),
#  un atlas por capa con el cuerpo YA entero (cara incluida) y cada pieza recortada por el cuerpo. Aqui se eligen las capas que
#  lleva un PersonajeData y se le dan a MunecoJugador en el MISMO formato que JugadorSprites.capas_de, con dos diferencias:
#    - todas van al mismo sitio (el lienzo es de 128 y el pie cae en ORIGEN) -> "offset" propio;
#    - el orden es FIJO (el del horno: cuerpo, piernas, torso, pelo, armadura, funda, escudo, arma, objetos) -> "z" fija.
#  Los nombres de animacion del juego viejo se traducen a los nuevos en traducir() (de momento los basicos: paso 4 el resto).
#  El interruptor: CapasSdf.activo (y si no estan los atlas, el juego sigue con los viejos). Sin class_name: por preload.
# ============================================================
extends RefCounted

const CARPETA := "res://assets/sprites/player_sdf/"
const ORIGEN := Vector2(64.0, 86.0)       # donde caen los pies en el lienzo de 128 (personaje_prueba_sdf.MODELO.OX/OY)
const _TGestos = preload("res://scripts/fx/gestos_sdf.gd")
const META := &"capa_sdf"                 # la llevan los SpriteFrames nuevos: MunecoJugador traduce sus animaciones
const MUJER := "mujer_"                   # (30/12) delante de las capas propias del cuerpo de mujer (personaje_horno_nuevos.py)

# EL INTERRUPTOR mientras se prueba: false = los personajes de siempre.
static var activo: bool = true

# La rampa "sdf" del horno (personaje_horno_todo.ROLES): el indice ES el tono (gris = i / 15).
const CLAVE_ROLES := "sdf"
const ROLES := [
	PaletaEquipo.Rol.BORDE, PaletaEquipo.Rol.SOMBRA, PaletaEquipo.Rol.BORDE,
	PaletaEquipo.Rol.CUERO_S, PaletaEquipo.Rol.CUERO,
	PaletaEquipo.Rol.MATERIAL_S, PaletaEquipo.Rol.MATERIAL, PaletaEquipo.Rol.MATERIAL_L,
	PaletaEquipo.Rol.MADERA_S, PaletaEquipo.Rol.MADERA, PaletaEquipo.Rol.MADERA_L,
	PaletaEquipo.Rol.CUERDA, PaletaEquipo.Rol.PLUMA, PaletaEquipo.Rol.PLUMA_S,
	PaletaEquipo.Rol.ACENTO, PaletaEquipo.Rol.OSCURO,
]

const _CON_ESCUDO := ["una", "daga", "estoque", "maza", "punos", "larga"]
const _CONFIG_DE_TIPO := {"punos": "punos", "daga": "daga", "espada_corta": "una", "espada_larga": "larga",
	"mandoble": "dos", "estoque": "estoque", "hacha_grande": "hacha", "maza_peq": "maza",
	"martillo_grande": "martillo", "baston": "baston", "arco": "arco", "ballesta": "ballesta"}
const _ORDEN_ARMADURA := ["pantalones", "botas", "pecho", "manos", "casco"]

static var _hay_cache: int = -1
static var _frames_cache: Dictionary = {}


static func hay() -> bool:
	if not activo:
		return false
	if _hay_cache < 0:
		_hay_cache = 1 if FileAccess.file_exists(CARPETA + "punos/cuerpo_1.00.json") else 0
	return _hay_cache == 1


static func offset() -> Vector2:
	return Vector2(-ORIGEN.x, -ORIGEN.y + PoseJugador.PIES_BAJO_NODO / SpriteLienzo.UNIDADES_POR_CELDA)


# La configuracion del horno que toca con lo que lleva en las manos.
static func config_de(pj: PersonajeData) -> String:
	var main = pj.equipped_main if pj != null else null
	var off = pj.equipped_off if pj != null else null
	var tn: String = "punos"
	if main is WeaponData:
		tn = ArmaSprites.nombre_de_tipo(int(main.tipo))
	var cfg: String = String(_CONFIG_DE_TIPO.get(tn, "punos"))
	if off is ShieldData and _CON_ESCUDO.has(cfg):
		return "%s_%s" % [cfg, EscudoSprites.TAMANO_NOMBRE[clampi(int(off.tamano), 0, 2)]]
	if off is WandData and cfg == "una":
		return "una_varita"
	if off is WeaponData and int(off.tipo) == int(main.tipo if main is WeaponData else -1):
		return {"una": "dual", "daga": "dagas", "maza": "mazas"}.get(cfg, cfg)
	return cfg


static func _frames(cfg: String, clave: String) -> SpriteFrames:
	var k: String = cfg + "/" + clave
	if not _frames_cache.has(k):
		var sf: SpriteFrames = SpriteLienzo.cargar_horneado(clave + "_1.00", CARPETA + cfg + "/", true)
		if sf != null:
			sf.set_meta(META, cfg)   # su configuracion (que_anim: el gesto de lanzar depende del arma)
		_frames_cache[k] = sf
	return _frames_cache[k]


static func capas_de(pj: PersonajeData) -> Array:
	var cfg: String = config_de(pj)
	var out: Array = []
	var cu: String = MUJER if pj != null and pj.get("cuerpo") is String and pj.get("cuerpo") == "mujer" else ""   # (30/12) el cuerpo de mujer
	_pon(out, cfg, cu + "cuerpo", JugadorSprites.Ranura.CUERPO, {"tinte": false})
	if pj != null:
		for par in [["piernas", JugadorSprites.Ranura.PANTALONES], ["torso", JugadorSprites.Ranura.PECHO],
				["pelo", JugadorSprites.Ranura.PELO]]:
			var p: Dictionary = pj.pieza(par[0])
			var modelo: String = String(p.get("modelo", ""))
			if modelo == "" or JugadorSprites._tapada_por_armadura(pj, par[0]):
				continue
			if par[0] == "pelo" and pj.equipped_casco != null:
				continue
			var pre: String = cu if par[0] != "pelo" else ""
			_pon(out, cfg, pre + "%s_%s" % [par[0], modelo], par[1], {"tinte": true, "color": p["color"], "metal": p["metal"]})
			_pon(out, cfg, pre + "detalle_%s_%s" % [par[0], modelo], par[1], {"tinte": false})   # (30/12) el cuero de la prenda, si lo lleva
		for slot in _ORDEN_ARMADURA:
			var pieza = pj.get("equipped_" + slot)
			if pieza == null or not (pieza is ArmorData):
				continue
			var tipo: String = ArmaduraSprites.nombre_tipo(int(pieza.tipo))
			var pin: Dictionary = _pintura(pj, slot, ArmaduraSprites.familia_de(tipo))
			if slot == "manos":
				for lado in ["der", "izq"]:
					_pon(out, cfg, cu + "armadura_%s_manos_%s" % [tipo, lado], JugadorSprites.Ranura.MANOS, pin)
			else:
				_pon(out, cfg, cu + "armadura_%s_%s" % [tipo, slot], JugadorSprites.Ranura.CASCO if slot == "casco" else JugadorSprites.Ranura.PECHO, pin)
	var main = pj.equipped_main if pj != null else null
	var pin_arma: Dictionary = {}
	if main is WeaponData:
		pin_arma = _pintura(pj, "main", ArmaSprites.familia_de(ArmaSprites.nombre_de_tipo(int(main.tipo))))
	if not pin_arma.is_empty():
		_pon(out, cfg, "funda", JugadorSprites.Ranura.ARMA_CADERA, pin_arma)
	if pj != null and pj.equipped_off is ShieldData:
		_pon(out, cfg, "escudo", JugadorSprites.Ranura.MANO_IZQ, _pintura(pj, "off", PaletaEquipo.METAL))
	if not pin_arma.is_empty():
		var tier: int = clampi(JugadorSprites._tier_de(pj, "main"), 1, 3)
		_pon(out, cfg, "arma_t%d" % tier, JugadorSprites.Ranura.MANO_DER, pin_arma)
	_pon(out, cfg, "objetos", JugadorSprites.Ranura.MANO_DER, {"tinte": false})
	return out


static func _pintura(pj: PersonajeData, slot: String, familia: String) -> Dictionary:
	var tier: int = JugadorSprites._tier_de(pj, slot)
	var mej: int = JugadorSprites._mejoras_de(pj, slot)
	return {"tinte": false, "paleta": PaletaEquipo.lut(CLAVE_ROLES, ROLES, familia, tier, mej),
		"metal": PaletaEquipo.metal_de(familia, mej), "luz_ref": PaletaEquipo.luz_ref(familia, tier, mej)}


static func _pon(out: Array, cfg: String, clave: String, ranura: int, extra: Dictionary) -> void:
	var sf: SpriteFrames = _frames(cfg, clave)
	if sf == null and clave.begins_with(MUJER):   # (30/12) lo que la mujer no tiene propio, el del hombre
		sf = _frames(cfg, clave.substr(MUJER.length()))
	if sf == null:
		return
	out.append({"clave": "sdf/%s/%s" % [cfg, clave], "ranura": ranura,
		"ancla": PoseJugador._TMontajeEsqueleto.P_CADERA, "z": out.size() + 1,
		"offset": offset(), "frames": sf}.merged(extra))


# EL NOMBRE DE ANIMACION del juego viejo ("guardia_espada_and_3") -> el del horno ("andar_3").
# (paso 3: los basicos; cada habilidad con su gesto llega en el paso 4)
static func traducir(nombre: String) -> String:
	var partes: PackedStringArray = nombre.rsplit("_", true, 1)
	if partes.size() < 2 or not partes[1].is_valid_int():
		return nombre
	return "%s_%s" % [base_nueva(partes[0]), partes[1]]


static func base_nueva(base: String) -> String:
	var b: String = base.trim_suffix("_esc").trim_suffix("_izq")
	match b:
		"idle":
			return "quieto"
		"walk":
			return "pasear"
		"correr", "sigilo", "muerte":
			return b
		"cadaver":
			return "muerte"
	if b.begins_with("guardia"):
		if b.ends_with("_and"):
			return "andar"
		if b.ends_with("_cor"):
			return "correr_arma"
		return "guardia"
	if b.begins_with("desenvainar"):
		return "desenvainar"
	if b.begins_with("defensa"):
		return "defender"
	if b in PoseJugador.FAENAS:
		return "recoger"
	return "atacar"


# ============================================================
#  EL ESQUELETO NUEVO (paso 2: personaje_horno_esqueleto.py -> <config>/esqueleto.json)
#  Donde caen cabeza, coronilla, cuello, hombros y manos en ESTE fotograma, en pixeles del muñeco (como PoseJugador:
#  (lienzo + offset) * escala), para lo que se engancha al cuerpo (mantos, halo, corona, caña).
# ============================================================
static var _esq: Dictionary = {}


# La configuracion de un muñeco montado con capas nuevas ("" si lleva las viejas).
static func config_del_muneco(m: MunecoJugador) -> String:
	if m == null or m._capas.is_empty():
		return ""
	var clave: String = String(m._capas[0]["clave"])
	if not clave.begins_with("sdf/"):
		return ""
	return clave.split("/")[1]


static func _esqueleto(cfg: String) -> Dictionary:
	if not _esq.has(cfg):
		var ruta: String = CARPETA + cfg + "/esqueleto.json"
		var d = JSON.parse_string(FileAccess.get_file_as_string(ruta)) if FileAccess.file_exists(ruta) else null
		_esq[cfg] = d if typeof(d) == TYPE_DICTIONARY else {}
	return _esq[cfg]


# {nombre: Vector3(x, y, prof)} en pixeles del muñeco (prof en pixeles; mas = mas lejos de la camara), o {} si no hay.
static func puntos(cfg: String, anim_vieja: String, marco: int) -> Dictionary:
	var e: Dictionary = _esqueleto(cfg)
	if e.is_empty():
		return {}
	var ids = e["anims"].get(traducir(anim_vieja), null)
	if ids == null:
		ids = e["anims"].get("guardia_%s" % anim_vieja.rsplit("_", true, 1)[-1], null)
	if ids == null or (ids as Array).is_empty():
		return {}
	var u: Array = e["u"][int(ids[clampi(marco, 0, ids.size() - 1)])]
	var esc: float = PoseJugador.escala_sprite()
	var off: Vector2 = offset()
	var out := {}
	var nombres: Array = e["puntos"]
	for k in nombres.size():
		out[nombres[k]] = Vector3((float(u[3 * k]) + off.x) * esc, (float(u[3 * k + 1]) + off.y) * esc, float(u[3 * k + 2]) * esc)
	var r: Array = e["radio_cabeza"]
	out["radio_cabeza"] = Vector2(float(r[0]), float(r[1])) * esc
	return out


# (27/12, el jefe: "los ojos a veces hacen cosas extravagantes") LA FOTO DE CARA (MunecoJugador.poner_cara) con el
# personaje nuevo: se colocaba con el esqueleto y la escala del muñeco VIEJO, y en los gestos nuevos caia en cualquier
# parte de la cabeza. Aqui sale de la cabeza de ESTE fotograma de la capa del cuerpo (la animacion que suena de verdad).
# {"pos", "radio"} en pixeles del muñeco, o {} si lleva capas viejas. 'lado' = cuanto se adelanta la cara (CARA_DIRS).
static func cara(m: MunecoJugador, d: int, lado: float) -> Dictionary:
	var cfg: String = config_del_muneco(m)
	if cfg == "":
		return {}
	var s = m._capas[0].get("nodo")
	if not (s is AnimatedSprite2D):
		return {}
	var e: Dictionary = _esqueleto(cfg)
	var ids = e.get("anims", {}).get(String((s as AnimatedSprite2D).animation), null)
	if ids == null or (ids as Array).is_empty():
		return {}
	var u: Array = e["u"][int(ids[clampi((s as AnimatedSprite2D).frame, 0, ids.size() - 1)])]
	var esc: float = PoseJugador.escala_sprite()
	var off: Vector2 = offset()
	var r: Vector2 = Vector2(float(e["radio_cabeza"][0]), float(e["radio_cabeza"][1])) * esc
	var c: Vector2 = (Vector2(float(u[0]), float(u[1])) + off) * esc
	# de 3/4 y de perfil la cara se va hacia donde mira (d: 0 sur, 2 este, 6 oeste)
	c.x += sin(float(d) * PI / 4.0) * r.x * (0.35 + lado)
	return {"pos": c, "radio": r}


# La animacion que pone una capa nueva para un nombre del juego (MunecoJugador._que_anim); si no la tiene, su guardia.
static func que_anim(sf: SpriteFrames, nombre: String) -> String:
	if SpriteLienzo.asegurar_anim(sf, nombre):   # ya es suyo ("encaje_3", "recoger_5", un gesto nuevo)
		return nombre
	var nuevo: String = traducir(nombre)
	var pl: PackedStringArray = nombre.rsplit("_", true, 1)
	if pl.size() == 2 and (pl[0].begins_with("lanzar") or pl[0].begins_with("floritura")):   # un conjuro (gestos_sdf)
		var forma: int = _TGestos.forma_de_nombre(pl[0]) if pl[0].begins_with("lanzar") else 1
		nuevo = "%s_%s" % [_TGestos.lanzar_de(String(sf.get_meta(META, "")), forma), pl[1]]
	if SpriteLienzo.asegurar_anim(sf, nuevo):
		return nuevo
	var guardia: String = "guardia_%s" % nombre.rsplit("_", true, 1)[-1]
	return guardia if SpriteLienzo.asegurar_anim(sf, guardia) else ""


# La mano en ESTE fotograma, en pixeles del padre del muñeco (MunecoJugador.punto_mano); INF si lleva capas viejas.
static func punto_mano(m: MunecoJugador, izquierda: bool) -> Vector2:
	var cfg: String = config_del_muneco(m)
	if cfg == "":
		return Vector2.INF
	var e: Dictionary = puntos(cfg, m.anim_actual(), m._marco_actual())
	if e.is_empty():
		return Vector2.INF
	var p: Vector3 = e["mano_izq" if izquierda else "mano_der"]
	return Vector2(p.x, p.y) * m.scale


# Si 'nombre' ("guardia_rota_3") ya es un gesto de las capas nuevas del muñeco: entonces no se le cambia (MunecoJugador
# ._con_su_guardia le pondria el sufijo de su arma, "guardia_larga_rota_3", y se perderia).
static func es_gesto_nuevo(m: MunecoJugador, nombre: String) -> bool:
	if config_del_muneco(m) == "":
		return false
	var sf: SpriteFrames = m._capas[0]["nodo"].sprite_frames
	return sf != null and SpriteLienzo.asegurar_anim(sf, nombre)
