# ============================================================
# EL ENCARGO DE CADA OBJETO: que dibujo le toca, herramientas, materiales, grietas, color y facetas de cristal
# (tema de sprites_objeto.gd: solo funciones estaticas; desde fuera, por su clase)
# ============================================================
extends RefCounted

const LibrosPixel = preload("res://scripts/ui/libros_pixel.gd")
const Mod = preload("res://scripts/ui/sprites_objeto.gd")


# QUE FORMA, DE QUE COLOR Y CON QUE ESTADO. {} = sin dibujo todavia.
static func _encargo(item: Resource) -> Dictionary:
	if item is MaterialItem:
		var mi := item as MaterialItem
		var e: Dictionary = _encargo_material(mi.data)
		if e.is_empty():
			return e
		if not bool(e.get("color_fijo", false)):
			e["color"] = mi.color()
		e["grietas"] = _grietas_de(int(mi.calidad), MaterialItem.Calidad)
		e["puro"] = mi.calidad == MaterialItem.Calidad.PURO
		return e
	if item is MaterialData:
		return _encargo_material(item as MaterialData)
	if item is Cristal:
		var cr := item as Cristal
		var i: int = (maxi(cr.categoria, 1) - 1) % 10
		var e2: Dictionary = {"forma": "cristal_%d_%d" % [i, int(cr.calidad)],
			"color": color_cristal(cr.categoria, int(cr.calidad)),
			"grietas": _grietas_de(int(cr.calidad), Cristal.Calidad)}
		e2["puro"] = false
		return e2
	if item is ConsumableData and (item as ConsumableData).es_vuelta_pueblo():
		# LA PIEDRA DE RETORNO: un monolito con la runa encendida, y la runa lleva el simbolo del JEFE
		# del tramo de pisos que cubre (lo pidio el jefe): la de 1-6 la corona del Rey Slime, la de
		# 1-12 los cuernos del Minotauro. Se decide por su ALCANCE, no por su nombre.
		var hasta: int = int((item as ConsumableData).piso_max_vuelta)
		return {"forma": "piedra_" + RUNA_DE_TRAMO.get(hasta, "corona"),
			"color": Color(0.56, 0.58, 0.63)}
	if item is ConsumableData and (item as ConsumableData).es_plato():
		# LOS PLATOS COCINADOS: cada uno con su dibujo (las referencias del jefe), por el nombre de su
		# fichero. El color es el de lo que lleva dentro, no el naranja comun de todos los guisos.
		var pid: String = String((item as ConsumableData).resource_path).get_file().get_basename()
		if PLATO_COLOR.has(pid):
			return {"forma": pid, "color": PLATO_COLOR[pid]}
		return {}
	if item is ConsumableData and (item as ConsumableData).es_cebo():
		# LOS CEBOS, literalmente lo que son: un gusano y una sanguijuela.
		var sang: bool = String((item as ConsumableData).resource_path).contains("sanguijuela")
		return {"forma": "cebo_sanguijuela" if sang else "cebo_gusano",
			"color": Color(0.42, 0.22, 0.28) if sang else Color(0.86, 0.56, 0.56)}
	if item is ConsumableData and (item as ConsumableData).es_untura():
		# LA UNTURA: un tarro con su pincel (ver _untura), del color de lo que lleva dentro; la forma, por tier.
		var cu := item as ConsumableData
		return {"forma": "untura_%d" % clampi(cu.tier - 1, 0, 1), "color": cu.color_suelo()}
	if item is ConsumableData and _se_bebe(item as ConsumableData):
		# LA POCION: la FORMA del frasco la dice el TIER (una por tier, como la cuadricula de
		# referencia del jefe) y el +N la hace un poco mas GRANDE dentro del mismo tier. El color, lo
		# que lleva dentro.
		var cp := item as ConsumableData
		var n: int = clampi(cp.plus(), 0, 3)
		# Y EL +N TAMBIEN SE VE EN EL COLOR (lo pidio el jefe): la base es PALIDA -- mas lavada y mas
		# clara -- y la del tope INTENSA. La de vida va de un rosa desvaido a un rojo vivo. El tope es
		# el de SU escala: el antidoto solo llega a +1 (ver IconoItem.techo_pocion), y ahi ya es intenso.
		var base: Color = cp.color_suelo()
		var f: float = clampf(float(n) / (1.0 if cp.es_brebaje_de_estado() else 3.0), 0.0, 1.0)
		var col: Color = Color.from_hsv(base.h, base.s * lerpf(0.45, 1.0, f),
			lerpf(minf(1.0, base.v + 0.22), base.v, f))
		return {"forma": "pocion_%d_%d" % [(maxi(cp.tier, 1) - 1) % 9, n], "color": col}
	if item is ConsumableData and (item as ConsumableData).en_biblioteca():
		var cd := item as ConsumableData
		if LibrosPixel.tiene(cd.tomo_id):
			return {"libro": cd.tomo_id, "forma": "libro_px", "color": cd.color_suelo()}
		var marca: String = "rombo" if cd.es_grimorio() else ("chispa" if cd.es_tomo_sabio() else "nada")
		return {"forma": "libro_" + marca, "color": cd.color_suelo()}
	if item is ToolData:
		var td := item as ToolData
		var meta: Dictionary = Game.desgaste.meta_de(item)
		var tier: int = maxi(int(meta.get("tier", 1)), 1)
		if td.es_lampara():
			# EL FAROLILLO CAMBIA DE ASPECTO CON EL TIER (las tres referencias del jefe): farol cuadrado,
			# candil con asa y farol labrado de luz azul. Pasado el T3 se queda con el ultimo.
			var ft: int = clampi(tier, 1, 3)
			# (06/11) En pixel si tiene su PNG (tools/equipo_faroles.py --hornear): ya viene en color, no se tiñe.
			if ResourceLoader.exists(ruta_herramienta("farol_%d" % ft)):
				return {"herramienta": "farol_%d" % ft, "fijo": true, "forma": "herr_px_farol_%d" % ft,
					"color": FAROL_COLOR[ft - 1]}
			return {"forma": "farol_%d" % ft, "color": FAROL_COLOR[ft - 1]}
		var forma_h: String = ["pico", "hoz", "hacha", "cana", "farol_1", "cuchillo"][int(td.tipo)]
		# La cabeza, del METAL de su tier y su mejora -- el mismo que una espada (PaletaEquipo).
		var mej_h: int = Game.mejora.mejoras_actuales(item)
		var col_h: Color = PaletaEquipo.base(PaletaEquipo.METAL, tier, mej_h)
		# (06/11) EN PIXEL ART DE VERDAD si tiene su PNG (tools/equipo_herramientas.py --hornear): grises de indice
		# tenidos aqui con la paleta del arma. Otra forma ("herr_px_") para no cargar el icono horneado viejo.
		if ResourceLoader.exists(ruta_herramienta(forma_h)):
			return {"herramienta": forma_h, "tier": tier, "mej": mej_h, "forma": "herr_px_" + forma_h, "color": col_h}
		return {"forma": forma_h, "color": col_h}
	if item is BackpackData:
		# EL CUERO DE SU TIER Y SU MEJORA, el mismo que lleva una armadura de cuero (PaletaEquipo): antes
		# todas las mochilas salian del mismo marron y una T3 no se distinguia de la basica.
		var m: Dictionary = Game.desgaste.meta_de(item)
		var mej: int = Game.mejora.mejoras_actuales(item)
		# (06/11) En pixel si tiene su PNG: grises de indice tenidos con el CUERO de la armadura (FIBRA).
		if ResourceLoader.exists(ruta_herramienta("mochila")):
			return {"herramienta": "mochila", "tier": maxi(int(m.get("tier", 1)), 1), "mej": mej,
				"familia": PaletaEquipo.FIBRA, "forma": "herr_px_mochila",
				"color": PaletaEquipo.base(PaletaEquipo.FIBRA, maxi(int(m.get("tier", 1)), 1), mej)}
		return {"forma": "mochila",
			"color": PaletaEquipo.base(PaletaEquipo.FIBRA, maxi(int(m.get("tier", 1)), 1), mej)}
	return {}


# (06/11) LAS HERRAMIENTAS EN PIXEL (y el farolillo y la mochila): un PNG en grises de indice por forma (tono t = gris t/15), tenido con la paleta
# del icono de arma (PaletaEquipo.colores_de con ArmaSprites.ROLES_ICONO, del METAL de su tier y mejora): la cabeza
# de metal con su brillo y su hondo, el mango de la madera de su tier. La misma cuenta que la lamina que aprobo.
const CARPETA_HERRAMIENTAS := "res://assets/sprites/equipo/herramienta/"
static var _img_herr: Dictionary = {}   # forma|tier|mej -> Image ya tenida

static func ruta_herramienta(forma: String) -> String:
	return CARPETA_HERRAMIENTAS + forma + ".png"


static func _imagen_herramienta(e: Dictionary) -> Image:
	var forma: String = String(e["herramienta"])
	var tier: int = int(e.get("tier", 1))
	var mej: int = int(e.get("mej", 0))
	var clave: String = "%s|%d|%d" % [forma, tier, mej]
	if _img_herr.has(clave):
		return _img_herr[clave]
	var tex: Texture2D = load(ruta_herramienta(forma)) as Texture2D
	var img: Image = tex.get_image() if tex != null else null
	if img == null:
		img = Image.create(1, 1, false, Image.FORMAT_RGBA8)
	else:
		img = img.duplicate()
		if img.is_compressed():
			img.decompress()
		img.convert(Image.FORMAT_RGBA8)
	# El FAROL ya viene en color; la MOCHILA va con los papeles de la armadura y su cuero; el resto, con los del arma.
	if img != null and img.get_width() > 1 and not bool(e.get("fijo", false)):
		var cols: Array = PaletaEquipo.colores_de(ArmaduraSprites.ROLES_ICONO, String(e["familia"]), tier, mej) \
			if e.has("familia") else PaletaEquipo.colores_de(ArmaSprites.ROLES_ICONO, PaletaEquipo.METAL, tier, mej)
		for y in img.get_height():
			for x in img.get_width():
				var g: Color = img.get_pixel(x, y)
				if g.a <= 0.0:
					continue
				var t: int = clampi(roundi(g.r * 15.0), 1, cols.size() - 1)
				var c: Color = cols[t]
				c.a = 1.0
				img.set_pixel(x, y, c)
	_img_herr[clave] = img
	return img


# Lo que se BEBE (pociones y antidotos). El mismo criterio que IconoItem.es_pocion.
static func _se_bebe(cd: ConsumableData) -> bool:
	return not cd.en_biblioteca() and not cd.es_plato() and not cd.es_cebo() \
		and not cd.es_vuelta_pueblo() and not cd.es_untura()


static func _encargo_material(d: MaterialData) -> Dictionary:
	if d == null:
		return {}
	var id: String = String(d.id)
	var forma: String = ""
	# LAS PLANTAS QUE SE RECOGEN salen con SU dibujo del suelo (el del nodo del mapa, lo pidio el jefe):
	# la misma hierba que arrancas es la que ves en la bolsa. El indice es el de resource_node.
	if d.tipo == MaterialData.Tipo.PLANTA and PLANTAS_DEL_SUELO.has(id):
		return {"planta": (clampi(d.tier, 1, 3) - 1) * 3 + d.forma_recolectable(), "color": d.color}
	# (09/12) EL BOTIN DE LAS RUINAS: el saco sellado, en pixel y sin teñir (tools/arte_botin_ruinas.py --hornear).
	if d.tipo == MaterialData.Tipo.BOTIN and ResourceLoader.exists(ruta_herramienta("botin_ruinas")):
		return {"herramienta": "botin_ruinas", "fijo": true, "forma": "herr_px_botin_ruinas", "color": d.color, "color_fijo": true}
	if SUELTOS.has(id):
		return {"forma": SUELTOS[id], "color": d.color}
	# EL PESCADO, con su sprite del minijuego de pesca (lo pidio el jefe: reutilizarlo).
	if d.tipo == MaterialData.Tipo.PESCADO:
		return {"pez": d, "color": d.color}
	if d.tipo == MaterialData.Tipo.CARNE:
		# La de insecto tira a VERDE en el dibujo (lo pidio el jefe); su .tres no se toca, que ese
		# color lo usan tambien los destellos del suelo y los menus.
		if id == "carne_insecto":
			return {"forma": id, "color": Color(0.56, 0.70, 0.34), "color_fijo": true}
		return {"forma": id, "color": d.color}
	if d.tipo == MaterialData.Tipo.DESPENSA and DESPENSA.has(id):
		return {"forma": id, "color": d.color}
	match d.tipo:
		MaterialData.Tipo.BABA:
			# Las babas de SLIME, como gelatina (la referencia del jefe); la de fuego, de lava. El icor y
			# el veneno de insecto no son de slime: esperan su dibujo.
			if id == "baba_fuego":
				forma = "baba_lava"
			elif id.begins_with("baba_"):
				forma = "baba"
		MaterialData.Tipo.COMBUSTIBLE:
			var de_madera: bool = false
			for m in ["vegetal", "anillado", "calcinada", "latente", "petrificado"]:
				if id.contains(m):
					de_madera = true
			forma = "carbon_vegetal" if de_madera else "carbon"
		MaterialData.Tipo.MINERAL:
			forma = ["mineral", "mineral_veteado", "mineral_profundo"][clampi(d.forma_recolectable(), 0, 2)]
		MaterialData.Tipo.LINGOTE:
			if id.begins_with("chapa_"):
				forma = "chapa"
			elif id.begins_with("hebillas_"):
				forma = "hebillas"
			else:
				forma = "lingote"
		MaterialData.Tipo.MADERA:
			forma = "tronco"
		MaterialData.Tipo.TABLON:
			forma = "tablon"
		MaterialData.Tipo.MUNICION:
			forma = "virote" if id.begins_with("virote_") else "flecha"
		MaterialData.Tipo.NUCLEO:
			forma = "nucleo_" + id.trim_prefix("nucleo_")
		MaterialData.Tipo.RUNA:
			forma = "runa"
		MaterialData.Tipo.CUERO:
			if id.begins_with("curtido_") or id == "cuero_curtido":
				forma = "cuero"
			elif id.begins_with("tela_"):
				forma = "cuero"   # PROVISIONAL (08/10/2026): la tela usa el dibujo del cuero en su color   # cuero_curtido se llama "Cuero simple": ya esta trabajado, no es pellejo
			elif id.begins_with("correa_"):
				forma = "correa"
			elif id.begins_with("cuerda_"):
				forma = "cuerda"
			elif PIEL_DE.has(id):
				forma = PIEL_DE[id]
	if forma == "":
		return {}
	# La VETA es otro color, no el mismo mas claro (la leccion de las vetas del mapa): se tuerce el tono
	# hacia el oro y se aclara mucho, y asi una veta de cobre sale dorada y una de hierro plateada.
	var veta: Color = Color.from_hsv(fposmod(d.color.h + 0.05, 1.0), d.color.s * 0.55,
		minf(1.0, d.color.v + 0.42))
	return {"forma": forma, "color": d.color, "veta": veta}


# El cuerpo de cada farolillo: bronce, laton y hierro oscuro (el azul lo pone su cristal).
const FAROL_COLOR := [Color(0.70, 0.44, 0.22), Color(0.78, 0.56, 0.26), Color(0.30, 0.31, 0.38)]

# LOS SUELTOS que no son de ninguna familia (lo acordado con el jefe): el polvo en un saquito, las
# esporas como una nube de bolitas y los liquidos en un frasquito, cada uno de su color.
const SUELTOS := {"polvo_de_alas": "saquito", "esporas_densas": "esporas", "icor": "frasquito",
	"veneno_insecto": "frasquito", "humor_ciego": "frasquito"}

# EL SIMBOLO DE LA RUNA de cada piedra de retorno, por el ULTIMO piso que cubre = el jefe que cierra
# ese tramo. Un tramo nuevo (13-18...) se añade aqui con el simbolo de SU jefe, y su dibujo en _piedra.
const RUNA_DE_TRAMO := {6: "corona", 12: "cuernos"}

# EL COLOR DE LO QUE LLEVA DENTRO cada plato (la carne del kebab, el caldo de la sopa...).
const PLATO_COLOR := {
	"plato_kebab_rata": Color(0.74, 0.36, 0.32), "plato_kebab_bestia": Color(0.46, 0.22, 0.18),
	"plato_parrillada_jabali": Color(0.56, 0.30, 0.22), "plato_parrillada_insecto": Color(0.52, 0.68, 0.30),
	"plato_anguila_ajillo": Color(0.36, 0.32, 0.26), "plato_bagre_guisado": Color(0.64, 0.46, 0.28),
	"plato_lubina_horno": Color(0.96, 0.56, 0.34), "plato_gobio_sal": Color(0.62, 0.62, 0.54),
	"plato_espejo_sal": Color(0.62, 0.68, 0.74), "plato_caldo_puerro": Color(0.72, 0.80, 0.44),
	"plato_sopa_setas": Color(0.56, 0.40, 0.26), "plato_crema_hongo": Color(0.92, 0.80, 0.46),
	"plato_revuelto_setas": Color(0.98, 0.84, 0.36), "plato_pure_tuberculo": Color(0.92, 0.88, 0.72),
	"plato_encurtidos_hongo": Color(0.74, 0.62, 0.30), "plato_encurtidos_sal": Color(0.80, 0.82, 0.62),
	# Los de fruta: la macedonia, del morado de la uva (lo que mas se ve en el cuenco); la compota, de
	# naranja; la tarta, del crema del queso.
	"plato_macedonia": Color(0.56, 0.30, 0.66), "plato_compota": Color(0.96, 0.58, 0.16),
	"plato_tarta_manzana": Color(0.97, 0.88, 0.64),
}

# LA DESPENSA que tiene dibujo propio (el resto de la tanda de comida va aparte, uno a uno).
const DESPENSA := ["tomate", "pimiento", "zanahoria", "patata", "cebolla", "ajo", "lechuga",
	"puerro_gruta", "tuberculo_palido", "seta_simas", "hongo_azufre", "pan", "queso", "aceite",
	"piedra_sal", "manzana", "naranja", "limon", "uvas"]

const PLANTAS_DEL_SUELO := ["hierba_palida", "raiz_amarga", "sanguinaria", "moho_simas",
	"raiz_umbria", "liquen_abisal", "musgo_ciego", "zarza_retorcida", "flor_de_sima"]


# DE QUE BICHO ES CADA PIEL, sacado de los drops de scenes/actors/enemy/. Cada una lleva el pellejo
# de SU bicho (lo pidio el jefe: la rata con su cola, el jabali con sus cerdas...). Si una piel nueva
# no esta aqui, sale el cubo: mejor eso que el pellejo de otro.
const PIEL_DE := {
	"cuero_simple": "piel_rata", "cuero_curado": "piel_rey_rata", "cuero_brunido": "piel_jabali",
	"cuero_placado": "piel_acechador", "cuero_endurecido": "piel_chupasimas",
	"cuero_reforzado": "piel_arana", "cuero_acorazado": "piel_bestia", "cuero_t3": "piel_minotauro",
	"quitina": "quitina", "quitina_segada": "quitina_segada",
}


# Cuantas grietas lleva cada estado. Mismo criterio para todo lo que tiene calidad (lo pidio el jefe:
# el desgaste se ve en TODOS los objetos, no solo en el mineral).
static func _grietas_de(cal: int, enum_cal: Dictionary) -> int:
	if cal == int(enum_cal["INTACTO"]):
		return 0
	if cal == int(enum_cal["NORMAL"]):
		return 1
	if cal == int(enum_cal["DANADO"]):
		return 3
	if cal == int(enum_cal["ROTO"]):
		return 4
	return 0


# ============================================================
#  EL COLOR DE UN CRISTAL
# ============================================================
# De un cristalito PALIDO en el T1 a uno INTENSO en el T10. Del T11 en adelante, las mismas formas con
# otro color: cada tanda de diez tiers tiene su tono (morado, rojo, azul...). El estado lo retoca: el
# intacto un punto mas vivo, el dañado apagado.
const CRISTAL_TONOS := [0.78, 0.99, 0.60, 0.33, 0.13]   # morado, rojo, azul, verde, oro

static func color_cristal(categoria: int, calidad: int) -> Color:
	var t: int = maxi(categoria, 1) - 1
	var f: float = float(t % 10) / 9.0
	var tono: float = CRISTAL_TONOS[(t / 10) % CRISTAL_TONOS.size()]
	var sat: float = lerpf(0.20, 0.88, f)
	var val: float = lerpf(0.96, 0.80, f)
	match calidad:
		Cristal.Calidad.INTACTO:
			sat = minf(1.0, sat + 0.06)
			val = minf(1.0, val + 0.06)
		Cristal.Calidad.DANADO, Cristal.Calidad.ROTO:
			sat *= 0.6
			val *= 0.72
	return Color.from_hsv(tono, sat, val)


# ============================================================
#  LAS FACETAS DE CADA FORMA
# ============================================================
# Una forma es una lista de pasos: {"p": poligono, "t": tono} rellena; {"l": polilinea, "t": tono}
# traza una linea de un pixel SOLO SOBRE lo ya pintado. Coordenadas 0..1, con la y hacia abajo.
static func _facetas(forma: String) -> Array:
	if forma.begins_with("cristal_"):
		var partes: PackedStringArray = forma.split("_")
		return Mod._TNucleoCristal._cristal(int(partes[1]), int(partes[2]))
	if forma.begins_with("libro_"):
		return Mod._TPielesUtensilios._libro(forma.trim_prefix("libro_"))
	if forma.begins_with("piel_"):
		return Mod._TPielesUtensilios._piel(forma.trim_prefix("piel_"))
	if forma.begins_with("nucleo_"):
		return Mod._TNucleoCristal._nucleo(forma.trim_prefix("nucleo_"))
	if DESPENSA.has(forma):
		return Mod._TDespensaDibujo._despensa(forma)
	if forma.begins_with("plato_"):
		return Mod._TComidaDibujo._plato(forma.trim_prefix("plato_"))
	if forma.begins_with("pocion_"):
		var pp: PackedStringArray = forma.split("_")
		return Mod._TFarolesPociones._pocion(int(pp[1]), int(pp[2]))
	if forma.begins_with("untura_"):
		return Mod._TFarolesPociones._untura(int(forma.trim_prefix("untura_")))
	match forma:
		"tronco": return Mod._TPielesUtensilios._tronco()
		"piedra_corona": return Mod._TFarolesPociones._piedra("corona")
		"piedra_cuernos": return Mod._TFarolesPociones._piedra("cuernos")
		"cebo_gusano": return Mod._TFarolesPociones._gusano()
		"cebo_sanguijuela": return Mod._TFarolesPociones._sanguijuela()
		"carne_rata": return Mod._TComidaDibujo._muslo()
		"carne_jabali": return Mod._TComidaDibujo._jamon()
		"carne_bestia": return Mod._TComidaDibujo._chuleton()
		"carne_insecto": return Mod._TComidaDibujo._pata_insecto()
		"pico": return Mod._TPielesUtensilios._pico()
		"hacha": return Mod._TPielesUtensilios._hacha()
		"hoz": return Mod._TPielesUtensilios._hoz()
		"cana": return Mod._TPielesUtensilios._cana()
		"cuchillo": return Mod._TPielesUtensilios._cuchillo()
		"farol_1": return Mod._TFarolesPociones._farol_1()
		"farol_2": return Mod._TFarolesPociones._farol_2()
		"farol_3": return Mod._TFarolesPociones._farol_3()
		"saquito": return Mod._TFarolesPociones._saquito()
		"esporas": return Mod._TFarolesPociones._esporas()
		"frasquito": return Mod._TFarolesPociones._frasquito()
		"baba": return Mod._TDespensaDibujo._baba(false)
		"baba_lava": return Mod._TDespensaDibujo._baba(true)
		"carbon": return Mod._TDespensaDibujo._carbon()
		"carbon_vegetal": return Mod._TDespensaDibujo._carbon_vegetal()
		"quitina": return Mod._TImagenesSueltas._quitina(false)
		"quitina_segada": return Mod._TImagenesSueltas._quitina(true)
		"mineral": return Mod._TFormasBasicas._mineral(0)
		"mineral_veteado": return Mod._TFormasBasicas._mineral(1)
		"mineral_profundo": return Mod._TFormasBasicas._mineral(2)
		"lingote": return Mod._TFormasBasicas._lingote()
		"chapa": return Mod._TFormasBasicas._chapa()
		"hebillas": return Mod._TFormasBasicas._hebillas()
		"tablon": return Mod._TFormasBasicas._tablon()
		"cuero": return Mod._TFormasBasicas._cuero()
		"correa": return Mod._TFormasBasicas._correa()
		"cuerda": return Mod._TFormasBasicas._cuerda()
		"flecha": return Mod._TFormasBasicas._flecha()
		"virote": return Mod._TFormasBasicas._virote()
		"mochila": return Mod._TPielesUtensilios._mochila()
		"runa": return Mod._TFormasBasicas._runa()
	return []
