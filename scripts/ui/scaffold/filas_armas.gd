# ============================================================
# FILAS DE ARMAS Y HERRAMIENTAS: filtros, icono, filas de arma, critico magico, herramientas y farolillo
# (tema de menu_scaffold.gd: solo funciones estaticas; desde fuera, por su clase)
# ============================================================
extends RefCounted

const Mod = preload("res://scripts/ui/menu_scaffold.gd")


# ¿Encaja esta pieza en el filtro de armas elegido? La seccion mezcla tres clases distintas (armas de
# mano, varitas y escudos), asi que la prueba mira primero DE QUE clase es.
static func pasa_filtro_arma(item: Resource, f: Dictionary) -> bool:
	var clase: String = String(f["clase"])
	if clase == "escudo":
		return item is ShieldData and int((item as ShieldData).tamano) == int(f["tipo"])
	if clase == "varita":
		return item is WandData
	if int(f["tipo"]) < 0:
		return true   # "Todas"
	return item is WeaponData and int((item as WeaponData).tipo) == int(f["tipo"])


# Lo mismo para una pieza de armadura: el slot, o "Todo".
static func pasa_filtro_armadura(item: Resource, f: Dictionary) -> bool:
	if not (item is ArmorData):
		return false
	var slot: int = int(f["slot"])
	return slot < 0 or int((item as ArmorData).slot) == slot


# EL ICONO que le toca a un arma, un escudo o una varita: el mismo dibujo con el que se filtran en
# el inventario. Se pregunta por el ITEM y no por su nombre para que una plantilla nueva no tenga
# que darse de alta en dos sitios. Los puños (o cualquier cosa rara) caen en el generico.
static func icono_de_arma(item: Resource) -> String:
	if item is ShieldData:
		match int((item as ShieldData).tamano):
			0: return "escudo_peq"
			1: return "escudo_med"
			_: return "escudo_gra"
	if item is WandData:
		return "varita"
	if item is WeaponData:
		match int((item as WeaponData).tipo):
			1: return "daga"
			2: return "espada_corta"
			3: return "espada_larga"
			4: return "mandoble"
			5: return "estoque"
			6: return "hacha"
			7: return "maza"
			8: return "martillo"
			9: return "baston"
	return "espada"


# ============================================================
#  FICHA DE ARMA compartida
#  Una SOLA fuente de verdad para las stats de un arma. La tienda, el pack, el inventario y el
#  menu de personaje la pintaban cada uno por su cuenta, y al añadir una stat (la evasion) habia
#  que acordarse de tocar los cuatro sitios -> siempre se olvidaba uno. Ahora sale de aqui:
#  devuelve pares [etiqueta, valor] y cada menu los pinta con su propio _row. Todo se deriva de
#  Upgrades.weapon_mods, la misma math que usa el combate, asi que lo que ves es lo que tienes.
# ============================================================
const WEAPON_TIPO_LABELS := ["Puños", "Daga", "Espada corta", "Espada larga", "Mandoble",
	"Estoque", "Hacha grande", "Maza pequeña", "Martillo grande", "Bastón", "Arco", "Ballesta"]

# 'pj' opcional. CON DUEÑO el "Ataque" es el DAÑO APLICADO por golpe: el raw del arma ya
# multiplicado por su Fuerza y por el motion value. Es lo que de verdad pega, y por eso el motion
# value deja de tener fila propia — ya esta dentro. El raw pelado no le decia nada a nadie: un
# baston con "25.4" pegaba en realidad 22.6, y con Fuerza alta muchisimo mas.
# SIN DUEÑO (tienda, baul) no hay Fuerza que aplicar, asi que se queda el raw y su motion value.
static func filas_arma(w: WeaponData, tier: int, rareza: int, mejoras: Dictionary,
		pj: PersonajeData = null, durabilidad: float = 1.0) -> Array:
	var m: Dictionary = Upgrades.weapon_mods(w, Game.desgaste.tier_mult(tier), rareza, mejoras)
	var filas: Array = [
		["Tipo", WEAPON_TIPO_LABELS[clampi(int(w.tipo), 0, WEAPON_TIPO_LABELS.size() - 1)]
			+ ("  ·  magia" if w.es_magica else "")],
		["Manejo", "Dos manos" if w.dos_manos else "Una mano"],
	]
	if pj != null:
		filas.append(["Ataque físico", "%.1f" % Mod._TFilasDefensa.dano_arma(w, float(m["raw"]), pj, durabilidad)])
	else:
		# El desgaste cuenta igual sin dueño: es de ESTA pieza, no de quien la lleve. Lo que no se
		# puede aplicar aqui es la Fuerza, asi que se queda el raw y su motion value aparte.
		filas.append(["Ataque físico", "%.1f" % (float(m["raw"])
			* Game.desgaste.durabilidad_mult(clampf(durabilidad, 0.0, 1.0)))])
		filas.append(["Multiplicador de daño", "×%.2f" % w.motion_value])
	filas.append(["Velocidad", "×%.2f" % (w.velocidad_mult * float(m["vel_mult"]))])
	if float(m["crit"]) != 0.0:
		filas.append(["Probabilidad de crítico", "%+.0f%%" % (float(m["crit"]) * 100.0)])
	# Daño critico: el multiplicador REAL de esta arma (base + su crit_dmg, que ya lleva rareza y
	# Precision dentro). Se enseña siempre: toda arma critica por algo, y es lo que sube Precision.
	filas.append(["Daño crítico", "×%.2f" % (StatsMath.CRIT_MULT + float(m["crit_dmg"]))])
	if float(m["precision"]) > 0.0:
		filas.append(["Acierto", "+%.0f%%" % (float(m["precision"]) * 100.0)])
	if float(m["evasion"]) > 0.0:
		filas.append(["Esquiva", "+%.0f%%" % (float(m["evasion"]) * 100.0)])
	if float(m["aturdir"]) > 0.0:
		filas.append(["Probabilidad de aturdir", "%.0f%%" % (float(m["aturdir"]) * 100.0)])
	if Upgrades.penetracion_arma(w) > 0.0:
		filas.append(["Ignora Defensa física", "%.0f%%" % (Upgrades.penetracion_arma(w) * 100.0)])
	if float(m["bloqueo"]) > 0.0:
		filas.append(["Bloqueo", "+%.2f" % float(m["bloqueo"])])
	if w.es_magica:
		# Lo MAGICO tambien pasa por su math (Upgrades.magic_mods): antes se pintaba el magic_amp
		# CRUDO del .tres (1.70) y se callaban regen/coste/casteo, asi que el inventario enseñaba
		# un baston T3 legendario como uno de madera. Ahora sale lo REAL, igual que el menu C.
		var mg: Dictionary = Upgrades.magic_mods(w.magic_amp, Game.desgaste.tier_mult(tier), rareza, mejoras)
		# Con dueño, el ATAQUE MAGICO que sale de juntar esta pieza con el; sin el, la amplificacion
		# pelada, que es lo unico que se puede decir de un arma sin saber quien la lleva.
		if pj != null:
			filas.append(["Ataque mágico", "%.1f" % Mod._TFilasDefensa.dano_magico(pj, float(mg["magic_amp"]))])
		else:
			filas.append(["Amplificación mágica", "×%.2f" % float(mg["magic_amp"])])
		filas.append(["Regeneración de maná", "%.2f/turno" % (w.mp_regen_turno * float(mg["regen_mult"]))])
		filas.append(["Velocidad de recitado", "×%.2f" % (w.cast_vel_mult + float(mg["cast_vel_add"]))])
		if float(mg["mana_reduccion"]) > 0.0:
			filas.append(["Coste de maná", "-%.0f%%" % (float(mg["mana_reduccion"]) * 100.0)])
		filas += filas_critico_magico(mg, w.crit_bonus)
	return filas


# CRITICO MAGICO de un arma magica (baston o varita): lo que aporta ELLA, aparte del contest de tu
# Destreza. Va en su propia funcion porque lo pintan cuatro sitios (ficha de arma, inventario,
# tienda y menu de personaje) y la varita no pasa por filas_arma. `crit_base` = el crit_bonus propio
# del .tres, que hoy es 0 en todas.
static func filas_critico_magico(mg: Dictionary, crit_base: float = 0.0) -> Array:
	var filas: Array = []
	var crit: float = crit_base + float(mg["crit_magico"])
	if crit != 0.0:
		filas.append(["Crítico mágico", "%+.0f%%" % (crit * 100.0)])
	filas.append(["Daño crítico mágico", "×%.2f" % (StatsMath.CRIT_MULT + float(mg["crit_dmg_magico"]))])
	return filas


# La ficha de una HERRAMIENTA. Sale de Game.utiles.tool_mods, o sea de la MISMA math que arma el minijuego:
# lo que lees aqui es exactamente lo que vas a jugar. Los numeros nunca en la descripcion del .tres.
#
# Se enseñan las DOS cosas que la herramienta hace: la AFINIDAD (lo que te abre la ventana del
# minijuego) y el AHORRO de golpes. Las dos suben con la rareza y la veta; la afinidad ademas con el
# tier. Decirlo importa: mientras la afinidad fue plana por tier, un comun de metal en bruto rendia
# igual que un pristino de profundo y no habia motivo para gastar material bueno.
static func filas_herramienta(t: ToolData) -> Array:
	if t == null:
		return []
	var m: Dictionary = Game.utiles.tool_mods(t)
	var meta: Dictionary = Game.desgaste.meta_si_hay(t)
	var filas: Array = [["Tipo", t.tipo_texto()], ["Sirve para", TOOL_PARA[int(t.tipo)]]]
	# EL FAROLILLO se sale del molde de las otras cuatro: no tiene minijuego, asi que ni afinidad
	# ni golpes ahorrados. Lo que da es RANGO DE VISION, y lo gasta en CARBON.
	if t.es_lampara():
		return filas + _filas_farolillo(t, meta)
	if not Game.utiles.es_herramienta_forjada(t):
		filas.append(["Ayuda", "ninguna: es la de serie"])
		return filas
	filas.append(["Metal", "T%d  ·  %s" % [int(meta.get("tier", 1)),
		TOOL_VETA[Upgrades.banda_columna(int(meta.get("banda", 0)))]]])
	filas.append(["Afinidad", "+%.0f  (tier, rareza y veta)" % float(m["afinidad"])])
	# EL CUCHILLO gasta la afinidad SOLO en la zona, no quita pulsaciones y a cambio perdona fallos y
	# mejora el botin del cuerpo. El botin depende del cristal, asi que se enseña en dos tiers para
	# que se vea como se apaga al subir (ver Upgrades.cuchillo_drop_mult).
	if t.es_cuchillo():
		var p: int = int(m["perdona"])
		filas.append(["Zona", "más ancha (el marcador va igual)"])
		filas.append(["Perdona", "ningún fallo" if p <= 0
			else "%d %s  (rareza)" % [p, "fallo" if p == 1 else "fallos"]])
		filas.append(["Botín del cuerpo", texto_botin_cuchillo(float(m["afinidad"]))])
		return filas
	var n: int = int(m["golpes_menos"])
	# La CAÑA gasta ese mismo numero en OTRA moneda: no quita tirones, alarga la ventana en la que
	# puedes clavar el tiron. Se enseña en segundos porque es lo que se juega.
	if t.es_cana():
		filas.append(["Ventana del tirón", "sin margen extra" if n <= 0
			else "+%.2f s  (rareza y veta)" % (float(n) * VENTANA_TIRON_POR_PUNTO)])
	else:
		filas.append(["Ahorro", "sin ahorro" if n <= 0 else "-%d %s  (rareza y veta)" % [
			n, t.unidad_golpes(n)]])
	return filas

# LA FICHA DEL FAROLILLO. Enseña el radio EN EL PISO EN QUE ESTAS y en el siguiente tramo, porque
# la gracia del sistema es justo esa: el mismo farolillo alumbra menos cuanto mas bajas, y hay que
# poder verlo venir antes de plantarte abajo a ciegas.
#
# Los numeros son los que se juegan, derivados de Lampara: aqui no se reescribe ni una cuenta (ver
# la regla de no hardcodear numeros en los textos).
static func _filas_farolillo(t: ToolData, meta: Dictionary) -> Array:
	if not Game.utiles.es_herramienta_forjada(t):
		return [["Luz", "ninguna: no está forjado"]]
	var mejoras: int = int((meta.get("mejoras", {}) as Dictionary).get(Upgrades.LUMINOSIDAD, 0))
	var pot: float = Lampara.potencia(int(meta.get("tier", 1)),
		int(meta.get("rareza", Upgrades.Rareza.COMUN)), int(meta.get("banda", 0)), mejoras)
	var piso: int = maxi(1, Game.current_floor)
	var filas: Array = [
		["Metal", "T%d  ·  %s" % [int(meta.get("tier", 1)),
			TOOL_VETA[Upgrades.banda_columna(int(meta.get("banda", 0)))]]],
		["Potencia", "%.0f  (tier, rareza, veta y mejoras)" % pot],
		["Alcance aquí", "%.1f casillas  (piso %d)" % [Lampara.radio(pot, piso), piso]],
		["Alcance 5 pisos más abajo", "%.1f casillas" % Lampara.radio(pot, piso + 5)],
	]
	# El suelo duro merece decirse: es la promesa de que la oscuridad no te deja ciego del todo.
	filas.append(["Sin carbón", "%.1f casillas (el mínimo, siempre)" % Vision.RADIO_MINIMO])
	if Game.equipped_lampara == t:
		filas.append(["Llama", "%d:%02d restantes" % [int(Game.lampara_llama) / 60,
			int(Game.lampara_llama) % 60]])
		filas.append(["Carbón", "%d trozos" % Game.utiles.carbon_restante()])
	return filas


# Lo que alarga la ventana del tiron cada punto de 'golpes_menos' de la caña. Copia del mismo numero
# en fishing_spot.gd (que es quien lo aplica) para que la ficha no mienta.
const VENTANA_TIRON_POR_PUNTO := 0.15

const TOOL_PARA := ["Vetas de mineral  ·  Fuerza", "Plantas  ·  Destreza", "Madera  ·  Agilidad",
	"Estanques  ·  Resistencia", "Ver en la oscuridad  ·  quema carbón",
	"Cristales de los cuerpos  ·  Destreza"]


# Lo que aporta una herramienta en UNA linea, para las tablas de la forja y la ficha de deshacer. El
# cuchillo no ahorra pulsaciones: lo suyo es perdonar fallos, y eso es lo que tiene que decir.
static func texto_efecto_herramienta(t: ToolData, m: Dictionary) -> String:
	var txt: String = "afinidad +%.0f" % float(m["afinidad"])
	if t != null and t.es_cuchillo():
		var p: int = int(m.get("perdona", 0))
		if p > 0:
			txt += ",  perdona %d %s" % [p, "fallo" if p == 1 else "fallos"]
		return txt
	var n: int = int(m["golpes_menos"])
	if n > 0:
		txt += ",  -%d %s" % [n, t.unidad_golpes(n) if t != null else "golpes"]
	return txt


# El botin del cuerpo con este cuchillo, en un tier bajo y en uno alto: el bono se apaga segun sube el
# cristal, y enseñar un solo numero haria creer que es plano.
static func texto_botin_cuchillo(afinidad: float) -> String:
	var bajo: float = Upgrades.cuchillo_drop_mult(afinidad, Game.recolectar.exigencia_extraccion(1))
	var alto: float = Upgrades.cuchillo_drop_mult(afinidad, Game.recolectar.exigencia_extraccion(4))
	return "+%.0f%% en cristales T1  ·  +%.0f%% en T4" % [(bajo - 1.0) * 100.0, (alto - 1.0) * 100.0]
const TOOL_VETA := ["en bruto", "veteado", "profundo"]
