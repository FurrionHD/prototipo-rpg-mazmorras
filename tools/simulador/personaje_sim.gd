# ============================================================
# EL PERSONAJE: leer los argumentos, montar el personaje, arbol del basico, facultades, magias, bolsa y mejoras
# (tema de simulador_peleas.gd; llega a la capa por _sim)
# ============================================================
extends RefCounted

const BasicoArbol = preload("res://scripts/core/basico_arbol.gd")
const Mejoras = preload("res://scripts/core/mejoras.gd")
const Mod = preload("res://tools/simulador_peleas.gd")

var _sim   # la capa que pinta (un Node: no cuenta referencias, no hay circulo)


func _init(capa) -> void:
	_sim = capa


# 'equipo=fijo' (19/11, para COMPARAR armas o sets: que la suerte no meta ruido): la rareza MAS PROBABLE del piso, la mejora
# del MEDIO de su rango y, en el piso 1, siempre las mismas dos piezas. 'suerte' (de serie): la tirada.
var _equipo := "suerte"
const SLOTS := ["casco", "pecho", "manos", "pantalones", "botas"]
const NOMBRES := {"guerrero": "Guerrero", "tanque": "Tanque", "arquero": "Arquero", "mago": "Mago"}
const MAGIAS_MAGO := ["pulso_menor", "brasa", "chorro_agua", "tormenta", "voragine_sombra", "vendaje_de_luz"]
const MAGIAS_MAGO_GRUPO := ["pulso_menor", "fortaleza", "chorro_agua", "tormenta", "voragine_sombra", "vendaje_de_luz"]
const FILOS := ["filo_ardiente", "filo_fulgurante", "filo_torrente", "filo_radiante", "filo_umbrio"]
# Los 14 hechizos de DAÑO del juego (20/11): antes el mago llevaba siempre los mismos 5 y los otros 9 no se probaban nunca.
const MAGIAS_DANO := ["pulso_menor", "pulso_arcano", "brasa", "bola_fuego", "mar_de_brasas", "chorro_agua", "rayo", "descarga",
	"tormenta", "venablo_de_tormenta", "shock_termico", "estallido_solar", "eclipse", "voragine_sombra"]
const MAGIAS_GUERRERO := ["manto_brasas", "vendaje_de_luz"]
const HABS_TANQUE := ["provocacion", "muro_guardian", "golpe_escudo_grande", "tajo_quebrantador"]
# TODAS LAS ARMAS (19/11, lo pidio: "pruebalas todas"): 'armas=daga,estoque,...' o 'armas=todas'. Cada una va en el hueco
# del GUERRERO (las de distancia, con el perfil del arquero: sus stats, cuero y guardar la distancia); los demas roles no
# cambian. Es una dimension mas de los casos.
const ARMAS_TODAS := ["daga", "espada_corta", "espada_larga", "estoque", "hacha_grande", "mandobles", "martillo_grande",
	"maza_peq", "punos", "arco", "ballesta",
	# DOBLE ARMA Y ESCUDOS (19/11): 'principal+mano_secundaria' (un arma de resources/weapons o un escudo de resources/shields)
	"daga+daga", "espada_corta+espada_corta", "maza_peq+maza_peq", "espada_corta+escudo_pequeno",
	"espada_larga+escudo_normal", "maza_peq+escudo_normal"]
# EL PERFIL DE CADA ARMA (19/11, lo pidio: "perfil de stats por arma"): como la llevaria quien la elige. Todos con el MISMO
# presupuesto (tres stats al 100 % y dos a la mitad; la AGILIDAD aparte desde el 20/11, ver REPARTO). Las cuerpo a cuerpo
# escalan su daño con la Fuerza (escala_destreza 0); lo que distingue a las ligeras es el critico (Destreza) y la esquiva
# (Agilidad). Y su armadura: pesada y media -> hierro, agil y distancia -> cuero. (20/11, el jefe: "guerrero es mas probable
# que tenga hierro o hierro ligero mas que placas, para actuar mas"; las placas, para el tanque.)
# (24/11, el jefe) LA RESISTENCIA DEL MAGO Y LOS DE DISTANCIA: 550 de 750 (antes la mitad, 375). La vida se compone nivel a
# nivel (base x (1 + R/333) y se guarda), asi que con la mitad acababan con 1/8 de la del tanque en el nivel 5 (3k contra
# 25k); "algo de resistencia siempre consiguen", y con 550 quedan en ~1/3.
const RES_FRAGIL := 550.0 / 750.0
const PERFILES := {
	"pesado": [{"fuerza": 1.0, "resistencia": 1.0, "destreza": 1.0, "agilidad": 0.85, "voluntad": 0.5}, "hierro"],
	"medio": [{"fuerza": 1.0, "resistencia": 1.0, "agilidad": 1.0, "destreza": 0.5, "voluntad": 0.5}, "hierro"],
	"agil": [{"fuerza": 1.0, "agilidad": 1.0, "destreza": 1.0, "resistencia": 0.5, "voluntad": 0.5}, "cuero"],
	"distancia": [{"destreza": 1.0, "agilidad": 1.0, "fuerza": 1.0, "resistencia": RES_FRAGIL, "voluntad": 0.5}, "cuero"],
}
const PERFIL_DE_ARMA := {"hacha_grande": "pesado", "mandobles": "pesado", "martillo_grande": "pesado",
	"espada_corta": "medio", "espada_larga": "medio", "maza_peq": "medio", "punos": "medio",
	"daga": "agil", "estoque": "agil", "arco": "distancia", "ballesta": "distancia"}
const ARMAS_DISTANCIA := ["arco", "ballesta"]
# TODAS LAS ARMADURAS (19/11, lo pidio: "todas las armas con todos los tipos de armadura, una daga y un broquel, hacha con
# cuero"): 'armaduras=todas' o una lista; el hueco del guerrero lleva esa en vez de la de su perfil. Cada equipo se apunta
# como 'arma@armadura'.
const ARMADURAS_TODAS := ["tela", "cuero", "hierro", "placas"]


func _leer_args() -> void:
	_sim.casos_sim._pisos = range(1, 13)   # del 1 al 12 (los de despues, pidiendolos: pisos=13,18,25...)
	for a in OS.get_cmdline_user_args():
		var kv: PackedStringArray = String(a).split("=", true, 1)
		if kv.size() != 2:
			continue
		match kv[0]:
			"pisos": _sim.casos_sim._pisos = Array(kv[1].split(",")).map(func(x): return int(x))
			"clases": _sim.casos_sim._grupos = Array(kv[1].split(",")).map(func(x): return "solo_" + x)   # lo de antes
			"grupos": _sim.casos_sim._grupos = Array(kv[1].split(","))
			"escenarios": _sim.casos_sim._escenarios = Array(kv[1].split(","))
			"veces": _sim.correr_sim._veces = maxi(1, int(kv[1]))
			"solo": _sim.casos_sim._solo = kv[1]
			"arma": _sim.casos_sim._arma = kv[1]
			"escala_des":
				# PROBAR SIN TOCAR EL JUEGO (19/11, su idea: "que las dagas escalen con destreza, y el estoque tambien o
				# hibrido"): 'escala_des=daga:1,estoque:0.5' cambia la escala_destreza de esas armas SOLO en esta simulacion.
				for par in kv[1].split(","):
					var ab: PackedStringArray = par.split(":")
					var w: WeaponData = load("res://resources/weapons/%s.tres" % ab[0])
					if w != null and ab.size() == 2:
						w.escala_destreza = float(ab[1])
						print("[sim] %s: escala_destreza %.2f (solo en esta simulacion)" % [ab[0], w.escala_destreza])
			"armas": _sim.casos_sim._armas = _sim.equipo_sim.equipos_todos() if kv[1] == "todas" else (ARMAS_TODAS.duplicate() if kv[1] == "basicas" else Array(kv[1].split(",")))
			"sets": _sim.casos_sim._sets_todos = kv[1] == "todos"
			# LOS HECHIZOS DEL MAGO (20/11, el jefe: "hemos hablado mucho de las armas pero no he visto nada de los magos"):
			# 'magias=todas' = cada hechizo de DAÑO solo (MAGIAS_DANO); o juegos a mano 'magias=tormenta;rayo,brasa'. Va en los
			# grupos con mago y SIN guerrero (solo_mago): cada juego es un caso mas, y sale en la columna 'arma' como '~juego'.
			"magias": _sim.casos_sim._magias = MAGIAS_DANO.duplicate() if kv[1] == "todas" else Array(kv[1].split(","))
			"armaduras": _sim.casos_sim._armaduras = ARMADURAS_TODAS.duplicate() if kv[1] == "todas" else Array(kv[1].split(","))
			"tanda": _sim.pelea_sim._tanda = kv[1]
			"reglas":
				_sim.pelea_sim._reglas = kv[1]
				# LAS REGLAS NUEVAS (StatsMath.reglas_nuevas): formula multiplicativa para los enemigos, defensa con K por piso
				# y tope del 75 %, y ENEMIGOS CON NIVEL en los pisos 13-36 (ver _piso_local).
				StatsMath.reglas_nuevas = _sim.pelea_sim._reglas == "nuevas"
			"escala": _sim.pelea_sim._escala_tiempo = maxf(1.0, float(kv[1]))
			"sin_mutantes": _sim.casos_sim._sin_mutantes = kv[1] == "1"
			"sin_jefes": _sim.casos_sim._sin_jefes = kv[1] == "1"
			# (21/11, memoria magias-valoracion-21-11) LO QUE SE GUARDA AL SUBIR DE NIVEL Y EL JUGADOR QUE NO VA AL ESTANDAR:
			#   magia_suma=0|1  el mago guarda como el guerrero (StatsMath.magia_suma; DE SERIE 1 desde el 22/11)
			#   bakeo_suave=600 lo guardado cuenta a medias por encima de 600 (StatsMath.bakeo_suave)
			#   stats_nivel=600|900  el personaje llega a ESO al final de cada nivel (y es lo que guarda) en vez de a 750
			"magia_suma": StatsMath.magia_suma = kv[1] == "1"
			"baston_tier": Upgrades.baston_tier_arma = kv[1] == "1"
			"magia_mult": StatsMath.magia_dano_mult = float(kv[1])
			"bakeo_suave": StatsMath.bakeo_suave = float(kv[1])
			# (23/11) EL AGUANTE POR NIVEL de los enemigos (StatsMath.aguante_*_nivel): x por cada nivel que suben (tier 2 = x1,
			# tier 3 = x2...). Solo con reglas=nuevas (sin ellas los enemigos no tienen nivel).
			"aguante_vida": StatsMath.aguante_vida_nivel = float(kv[1])
			"aguante_def": StatsMath.aguante_def_nivel = float(kv[1])
			# (23/11 noche) el aguante y el daño POR ESCALON DE 6 PISOS: una lista, un multiplicador por escalon (1-6, 7-12...)
			"aguante_tabla": StatsMath.aguante_escalon = Array(kv[1].split(";")).map(func(x): return float(x))
			"dano_tabla": StatsMath.dano_escalon = Array(kv[1].split(";")).map(func(x): return float(x))
			"aguante_jefes": StatsMath.aguante_jefes = Array(kv[1].split(";")).map(func(x): return float(x))
			"dano_jefes": StatsMath.dano_jefes = Array(kv[1].split(";")).map(func(x): return float(x))
			"aguante_mut": StatsMath.aguante_mut = Array(kv[1].split(";")).map(func(x): return float(x))
			"dano_mut": StatsMath.dano_mut = Array(kv[1].split(";")).map(func(x): return float(x))
			"mejoras": _sim.pelea_sim._mejoras = kv[1] == "1"
			"receta": _receta = kv[1]
			"receta_escudo": _receta_escudo = kv[1]
			"refuerzo": _refuerzo = int(kv[1])
			"piloto_escudo": _sim.planes_sim._piloto_escudo = kv[1] == "1"
			"pociones_tier": _pociones_tier = kv[1] != "0"
			"basico_energia": _basico_energia = kv[1]
			"mejora_energia": _mejora_energia = -1.0 if kv[1] == "basico" else float(kv[1])
			"solo_basico": _sim.planes_sim._solo_basico = kv[1] == "1"
			"agi_pesado": _agi_pesado = float(kv[1])
			"muneco_tick": _sim.pelea_sim._muneco_tick = int(kv[1])
			"stats_nivel": _tope = float(kv[1])
			"ver": _sim.piloto_sim._ver = kv[1] == "1"
			"vel_enemigos": _sim.correr_sim._vel_enemigos = kv[1]
			"iniciativa": _sim.pelea_sim._iniciativa = kv[1]
			"repetir":
				var r: PackedStringArray = kv[1].split(",")
				if r.size() >= 8:
					_sim.casos_sim._pisos = [int(r[0])]
					_sim.casos_sim._grupos = [r[1]]
					_sim.casos_sim._escenarios = [r[2]]
					_sim.casos_sim._armas = [r[3]] if r[3] != "-" else []
					_sim.casos_sim._solo = r[4] if r[4] != "-" else ""
					_sim.casos_sim._solo_mut = r[5] if r[5] != "-" else ""
					_sim.pelea_sim._semilla_fija = int(r[6])
					_sim.pelea_sim._escala_tiempo = float(r[7])
					_sim.correr_sim._veces = 1
					_sim.piloto_sim._ver = true
			# EL MANA DE VERDAD (21/11, el jefe: "pociones de mana infinitas, pero que tenga que esperar a que se le regenere
			# para tirarla de nuevo; si juegas con un mago iras preparado"): 'mana=real' = contra los muñecos NO se rellena el
			# mana cada turno, y el mago lleva pociones de mana SIN FIN, pero no bebe otra mientras la anterior suelta mana.
			"mana": _sim.planes_sim._mana_real = kv[1] == "real"
			"pociones":
				var pz: PackedStringArray = kv[1].split(",")
				_pociones_vida = int(pz[0])
				_pociones_mana = int(pz[1]) if pz.size() > 1 else 0
			"caer_en":
				_sim.correr_sim._caer_en = int(kv[1])
			"equipo":
				_equipo = kv[1]
			"desde":
				_sim.correr_sim._desde = int(kv[1])
			"tope_mb":
				_sim.correr_sim._tope_mb = float(kv[1])
			"apagar":
				_sim.pelea_sim._apagar = kv[1].split(",")
			"auditar":
				_sim.pelea_sim._auditar = kv[1] == "1"
			"trozo":
				var t: PackedStringArray = kv[1].split("/")
				_sim.pelea_sim._trozo = int(t[0])
				_sim.correr_sim._trozos = maxi(1, int(t[1]))


# ------------------------------------------------------------
#  LOS PERSONAJES DE REFERENCIA
# ------------------------------------------------------------
# Cuanto de la habilidad del nivel va a cada stat, por rol (1 = toda, 0.5 = la mitad...).
# LA AGILIDAD (20/11, el jefe: "un mago tendra siempre o casi siempre la agilidad y la magia a la par, para castear rapido;
# un dps aun llevando un arma pesada sube la agi para actuar mas rapido; y los trabajos de recoleccion le dan parte de sus
# recompensas a los demas personajes: el mas lento, el tanque, a lo mejor 550 de agi y el mas rapido, uno con dagas, 850,
# no 350"): con la habilidad del nivel a 750, el tanque x0,73 (~550), el pesado x0,85 (~640) y el resto x1,0 (750). El
# agil (dagas, estoque) tambien a 750 y no a 850: con su arma (daga x1,35, estoque x1,2) ya iba a 31-35 contra 13 del
# minotauro del piso 12 ("si no bajalo a 750"). Antes medio mundo iba a la mitad (375) y los enemigos actuaban el doble.
# La DESTREZA del mago a la mitad, como las secundarias de los demas ("destreza claro que tiene que tener"); la MAGIA, 0 en
# todos menos el mago ("no la usan").
const REPARTO := {
	"guerrero": {"fuerza": 1.0, "resistencia": 1.0, "agilidad": 1.0, "destreza": 0.5, "voluntad": 0.5},
	"tanque": {"fuerza": 1.0, "resistencia": 1.0, "agilidad": 0.73, "destreza": 0.5, "voluntad": 0.5},
	"arquero": {"fuerza": 1.0, "resistencia": RES_FRAGIL, "agilidad": 1.0, "destreza": 1.0, "voluntad": 0.5},
	"mago": {"magia": 1.0, "resistencia": RES_FRAGIL, "agilidad": 1.0, "voluntad": 0.5, "fuerza": 0.25, "destreza": 0.5},
}

func _personaje(piso: int, rol: String, en_grupo: bool, arma_g: String = "") -> PersonajeData:
	var magias_forzadas: Array = []
	if arma_g.begins_with("~"):
		magias_forzadas = Array(arma_g.substr(1).split(";"))
		arma_g = ""
	var arma_guerrero: String = arma_g if arma_g != "" else _sim.casos_sim._arma
	var set_forzado: Array = []
	if arma_guerrero.contains("#"):
		set_forzado = Array(arma_guerrero.get_slice("#", 1).split(";"))
		arma_guerrero = arma_guerrero.get_slice("#", 0)
	var armadura_forzada: String = ""
	if arma_guerrero.contains("@"):
		armadura_forzada = arma_guerrero.get_slice("@", 1)
		arma_guerrero = arma_guerrero.get_slice("@", 0)
	var partes_arma: PackedStringArray = arma_guerrero.split("+")
	var principal: String = partes_arma[0]
	var secundaria: String = partes_arma[1] if partes_arma.size() > 1 else ""
	# El hueco del guerrero con un arma de distancia juega de arquero (stats, cuero, distancia), con ESA arma.
	if rol == "guerrero" and principal in ARMAS_DISTANCIA:
		rol = "arquero"
	var pr: Array = _sim.equipo_sim._prog(piso)
	var rep: Dictionary = REPARTO[rol]
	var perfil: String = ""
	# (20/11) SOLO quien lleva ESA arma: el arquero de los grupos cogia el perfil del arma del GUERRERO (el mandoble ->
	# "pesado", con placas, Agilidad a la mitad y Resistencia entera) en vez del suyo; ahora va con su reparto y su cuero.
	if (rol == "guerrero" or (rol == "arquero" and principal in ARMAS_DISTANCIA)) and PERFIL_DE_ARMA.has(principal):
		perfil = PERFIL_DE_ARMA[principal]
		rep = PERFILES[perfil][0]
		if perfil == "pesado" and _agi_pesado > 0.0:
			rep = rep.duplicate()
			rep["agilidad"] = _agi_pesado
	var p := PersonajeData.new()
	p.nombre = NOMBRES[rol]
	p.set_meta("rol", rol)
	# LOS NIVELES DE ANTES, CON LA SUBIDA DEL JUEGO (23/11): PersonajeData.bakear_subida e inflar_total_al_subir, las
	# mismas que Game.excelia.subir_nivel. Antes aqui habia una copia a mano que se dejaba el mana maximo, el ataque por Destreza,
	# el critico, la eficacia y la resistencia por Voluntad, y sin el total oculto la ENERGIA MAXIMA salia siempre 100.
	var spike: float = 1.0 + Game.excelia.NIVEL_SPIKE
	p.asegurar_stats()
	for s in pr[2]:
		var a := Abilities.new()
		for k in rep:
			a.set(k, int(StatsMath.stat_para_bakeo(float(s) * float(rep[k]))))
			p.ability_internal[k] = float(p.ability_internal[k]) + float(s) * float(rep[k])
		p.bakear_subida(a, spike)
		p.inflar_total_al_subir(spike)
	var h: int = int(pr[1])
	for k in rep:
		p.set(k, int(float(h) * float(rep[k])))
		# lo de este nivel, ya consolidado (descansado en el altar): de ahi sale la energia maxima
		p.ability_internal[k] = float(p.ability_internal[k]) + float(h) * float(rep[k])
		p.ability_consolidado[k] = p.ability_internal[k]
	var armas := {"guerrero": principal, "tanque": "espada_corta", "arquero": principal if principal in ARMAS_DISTANCIA else "arco",
		"mago": "baston"}
	var armadura := {"guerrero": "hierro", "tanque": "placas", "arquero": "cuero", "mago": "tela"}
	p.equipped_main = load("res://resources/weapons/%s.tres" % armas[rol])
	var mejora = Upgrades.POTENCIA if rol == "mago" else Upgrades.AGUDEZA
	p.equip_meta["main"] = {"tier": int(pr[3]), "rareza": 0, "mejoras": {mejora: int(pr[4])}, "durabilidad": 1.0, "banda": 0}
	if rol == "tanque":
		p.equipped_off = load("res://resources/shields/escudo_grande.tres")
		p.equip_meta["off"] = {"tier": int(pr[3]), "rareza": 0, "mejoras": {Upgrades.DUREZA: int(pr[4]), Upgrades.REFUERZO: _refuerzo},
			"durabilidad": 1.0, "banda": 0}
	elif rol == "guerrero" and secundaria != "":
		var ruta_off: String = "res://resources/shields/%s.tres" % secundaria
		if not ResourceLoader.exists(ruta_off):
			ruta_off = "res://resources/weapons/%s.tres" % secundaria
		p.equipped_off = load(ruta_off)
		# (19/11) el escudo tambien se mejora (Dureza: +10 % de su defensa por mejora, como la armadura)
		var meta_off: Dictionary = {Upgrades.DUREZA: int(pr[4]), Upgrades.REFUERZO: _refuerzo} if p.equipped_off is ShieldData \
			else {Upgrades.AGUDEZA: int(pr[4])}
		p.equip_meta["off"] = {"tier": int(pr[3]), "rareza": 0, "mejoras": meta_off, "durabilidad": 1.0, "banda": 0}
	if perfil != "":
		armadura[rol] = PERFILES[perfil][1]
	if armadura_forzada != "" and rol in ["guerrero", "arquero"]:
		armadura[rol] = armadura_forzada
	# TODA la armadura montada y guardada: en el piso 1 cada pelea se queda con 1-3 piezas al azar (ver _tirar_equipo).
	var juego: Dictionary = {}
	for s in SLOTS:
		juego[s] = load("res://resources/armor/%s_%s.tres" % [armadura[rol], s])
		p.set("equipped_" + s, juego[s])
		p.equip_meta[s] = {"tier": int(pr[3]), "rareza": 0, "mejoras": {Upgrades.DUREZA: int(pr[4])}, "durabilidad": 1.0, "banda": 0}
	p.set_meta("armadura_entera", juego)
	# Las habilidades del arma: todas sabidas; las cuatro primeras puestas (el tanque, las suyas).
	p.habilidades_aprendidas = Game.saber.pool_habilidades(p).duplicate()
	if rol == "tanque":
		var set_t: Array = []
		for n in HABS_TANQUE:
			set_t.append(load("res://resources/abilities/%s.tres" % n))
		p.loadout_habilidades[Game.saber.clave_loadout(p)] = set_t
	elif not set_forzado.is_empty() and rol in ["guerrero", "arquero"]:
		var set_g: Array = []
		for n in set_forzado:
			# (24/11) CON SU CAMINO DE NODOS: 'rafaga:mas_tajos.brazo_largo' = la Rafaga con esos nodos de su arbol (de verdad,
			# por Mejoras: el personaje los lleva como si los hubiera cogido). Sin ':' va sin mejoras de arbol.
			var nom: String = String(n).get_slice(":", 0)
			var ab_f: AbilityData = load("res://resources/abilities/%s.tres" % nom)
			set_g.append(ab_f)
			if String(n).contains(":"):
				p.nodos_elegidos[String(ab_f.resource_path)] = Array(String(n).get_slice(":", 1).split(".", false))
		while set_g.size() < Game.saber.MAX_HABILIDADES:
			set_g.append(null)
		p.loadout_habilidades[Game.saber.clave_loadout(p)] = set_g
	var magias: Array = []
	match rol:
		"mago": magias = magias_forzadas if not magias_forzadas.is_empty() else (MAGIAS_MAGO_GRUPO if en_grupo else MAGIAS_MAGO)
		"guerrero": magias = MAGIAS_GUERRERO + FILOS
	var hz: Array = []
	for m in magias:
		hz.append(load("res://resources/spells/%s.tres" % m))
	p.hechizos_aprendidos = hz.duplicate()
	p.equipped_spells = hz.slice(0, Game.saber.MAX_HECHIZOS) if rol == "mago" else []
	if _sim.pelea_sim._mejoras:
		_poner_arbol_basico(p, piso)
	return p


# EL ARBOL DEL BASICO DE VERDAD (23/11, basico_arbol.gd; con 'mejoras=1'): los pasos de la linea que tocan en ese piso
# (pisos 4, 8 y 12 de cada nivel; el del 12 llega al subir) y los puntos de facultad (uno por nivel subido) repartidos
# segun la RECETA ('receta=', la de la tanda; su idea del 23/11):
#   a_s1  la exclusiva A y todo lo demas a la comun 1      a_s2  A y todo a la comun 2
#   a_mix A, comun 1, comun 2, comun 1...
#   y lo mismo con la otra exclusiva: b_s1, b_s2, b_mix. En el nivel 5, siempre la principal otra vez (el arbol).
# Tambien la linea de la varita y la del escudo, un paso por nivel subido.
var _receta := "a_mix"
# (30/11, la tanda del ESCUDO) el arbol del boton Defender: su receta (la misma forma que 'receta'; vacia = la del basico),
# los puntos de REFUERZO de mas del escudo ('refuerzo=N', encima de su Dureza) y el PILOTO DEL ESCUDO ('piloto_escudo=1':
# con escudo, por debajo de VIDA_DEFENDER y con alguien que le llega, Defiende en vez de atacar; nunca dos turnos seguidos).
var _receta_escudo := ""
var _refuerzo := 0
# (03/12) 'agi_pesado=1': la Agilidad del perfil pesado (de serie 0,85, que nivel a nivel se compone: en el piso 49 son
# un 36 % menos de turnos aparte de la velocidad del arma)
var _agi_pesado := 0.0

func _poner_arbol_basico(p: PersonajeData, piso: int) -> void:
	var nivel: int = 1 + (piso - 1) / Mod._TCasosSim.PISOS_NIVEL
	var loc: int = piso - Mod._TCasosSim.PISOS_NIVEL * (nivel - 1)
	var pasos: int = 3 * (nivel - 1) + (1 if loc >= 4 else 0) + (1 if loc >= 8 else 0)
	p.piso_hondo = piso
	p.basico_arbol = {}
	for w in [p.equipped_main, p.equipped_off]:
		if not (w is WeaponData) or int(w.tipo) == WeaponData.Tipo.PUNOS:
			continue
		var tipo: int = int(w.tipo)
		var fr: Array = _facultades_receta(tipo, BasicoArbol.puntos(pasos))
		var fd: Dictionary = {}
		for id in fr:
			fd[id] = mini(int(fd.get(id, 0)) + 1, BasicoArbol.RANGO_MAX)
		p.basico_arbol[str(tipo)] = {"pasos": pasos, "fac": fd, "elec": fr}
	p.basico_lineas = {}
	if p.equipped_off is WandData:
		p.basico_lineas["varita"] = nivel - 1
	if p.equipped_off is ShieldData:
		p.basico_lineas["escudo_%d" % int((p.equipped_off as ShieldData).tamano)] = nivel - 1
		# (30/11) EL ARBOL DEL BOTON DEFENDER: un nodo por nivel subido, repartido con su receta
		var tipo_e: int = BasicoArbol.tipo_escudo(int((p.equipped_off as ShieldData).tamano))
		var antes_r: String = _receta
		if _receta_escudo != "":
			_receta = _receta_escudo
		var fe: Array = _facultades_receta(tipo_e, nivel - 1)
		_receta = antes_r
		var fde: Dictionary = {}
		for id in fe:
			fde[id] = mini(int(fde.get(id, 0)) + 1, BasicoArbol.RANGO_MAX)
		p.basico_arbol[str(tipo_e)] = {"pasos": fe.size() * 3, "fac": fde, "elec": fe}


# Lo elegido en cada nivel (una por columna del arbol), segun la receta.
func _facultades_receta(tipo: int, puntos: int) -> Array:
	var excl: Array = []
	var comunes: Array = []
	for f in BasicoArbol.facultades(tipo):
		(excl if bool(f.get("excl", false)) else comunes).append(String(f["id"]))
	if excl.size() < 2 or comunes.size() < 2 or puntos <= 0:
		return []
	var principal: String = excl[0] if _receta.begins_with("a") else excl[1]
	var resto: String = _receta.get_slice("_", 1)
	var elec: Array = []
	for i in mini(puntos, BasicoArbol.COLUMNAS):
		var id: String = principal
		if i > 0:
			match resto:
				"s1": id = comunes[0]
				"s2": id = comunes[1]
				"mix": id = comunes[(i - 1) % 2]
				_: id = comunes[(i - 1) % 2]
		if i == BasicoArbol.COLUMNAS - 1:
			id = principal   # el nivel 5: la principal otra vez (rango 2), como en el arbol
		elec.append(id)
	return elec


# El guerrero lleva UN filo: el del elemento que mejor le entre al enemigo principal (y el manto y la cura).
func _poner_magias_guerrero(p: PersonajeData, ed: EnemyData, mutacion: StringName) -> void:
	var mejor: SpellData = null
	var mejor_m: float = -INF
	var e: Combatant = ed.crear_combatant(0.5, mutacion != &"", false, mutacion)
	for f in FILOS:
		var s: SpellData = load("res://resources/spells/%s.tres" % f)
		var m: float = Elementos.mult_recibido(s.elemento, e)
		if m > mejor_m:
			mejor_m = m
			mejor = s
	var hz: Array = [mejor]
	for m in MAGIAS_GUERRERO:
		hz.append(load("res://resources/spells/%s.tres" % m))
	p.equipped_spells = hz


# A punto para otra pelea: vida, mana y aguante llenos, sin estados ni recargas.
func _reponer(p: PersonajeData) -> void:
	p.current_hp = -1.0
	p.current_mp = -1.0
	var maxi_: float = Game.excelia.max_aguante_de(p)
	p.set_meta("aguante", [maxi_, maxi_])
	p.remove_meta("sin_fuelle")
	p.estados = []
	# (03/12) EL EQUIPO, REPARADO: el personaje es el mismo en todas las repeticiones del caso y se le iba gastando; con
	# muchas peleas contra corros el arma se ROMPIA (pega el 25 %) y bajaba la media de quien mas golpea. En una bajada
	# (_seguida) solo se repara al empezar: ahi el desgaste es de verdad.
	for s in p.equip_meta:
		if p.equip_meta[s] is Dictionary and p.equip_meta[s].has("durabilidad"):
			p.equip_meta[s]["durabilidad"] = 1.0


# LA BOLSA DE CADA PELEA (lo pidio: "limitadas"): una pocion de vida por cabeza y una de mana si va mago, del tamaño del
# piso (menor hasta el 6, media despues). 'pociones=v,m' cambia cuantas (0,0 = sin pociones).
var _pociones_vida := -1
var _pociones_mana := -1
var _tope := 750.0
const POCIONES_SIN_FIN := 999
var _pociones_tier := true   # (24/11) de serie: las pociones de su tier del piso 13 en adelante (pociones_tier=0 = las de hoy, hasta T2)
const POCION_TIER_PCT := 0.75

func _llenar_bolsa(piso: int, jefe: bool) -> void:
	Game.consumables.clear()
	var tam: String = "menor" if piso <= 6 else "media"
	var magos: int = Game.party.filter(func(p): return String(p.get_meta("rol", "")) == "mago").size()
	# CONTRA UN JEFE se baja mejor servido (lo pidio: "2 de mana y 2 de vida"): dos de vida por cabeza y dos de mana por mago.
	var por: int = 2 if jefe else 1
	# (24/11, el jefe: "un par mas de pociones, equivalente a la duracion de la pelea") con pociones_tier: las peleas se
	# alargan con el escalon (los golpes suben), asi que +1 por cabeza cada 3 escalones (1-3: +0 ... 10: +3).
	if _pociones_tier:
		por += ((maxi(1, piso) - 1) / 6) / 3
	var v: int = _pociones_vida if _pociones_vida >= 0 else Game.party.size() * por
	var m: int = _pociones_mana if _pociones_mana >= 0 else magos * por
	# con 'mana=real', sin fin; y la mejor que hay para el piso (del 13 en adelante no hay mas que la media +3)
	var tam_m: String = tam
	if _sim.planes_sim._mana_real and magos > 0:
		m = POCIONES_SIN_FIN
		if piso > 12:
			tam_m = "media_3"
	if v > 0:
		var pv: Resource = load("res://resources/consumables/pocion_%s.tres" % tam)
		# (24/11, el jefe: "las pociones siguen siendo solo hasta T2, se quedan cortas de curacion") 'pociones_tier=1': del
		# piso 13 en adelante, LA POCION DE SU TIER (aun no existe): cura lo mismo en proporcion que la media en el piso 12
		# (~75 % de la vida de uno de los tuyos), con sus turnos de siempre.
		if _pociones_tier and piso > 12:
			pv = pv.duplicate()
			pv.cura_total = 0.0
			pv.cura_pct = POCION_TIER_PCT
		Game.consumo.add_consumable(pv, v)
	if m > 0:
		Game.consumo.add_consumable(load("res://resources/consumables/pocion_mana_%s.tres" % tam_m), m)
const MEJORA_DANO_NIVEL := 1.4
var _basico_energia := ""   # (23/11 noche, idea del jefe) "mejoras" = lo que REPONE el basico sube como el coste de las mejoras
var _mejora_energia := 1.4   # (23/11 noche) x al coste de energia por nivel; argumento mejora_energia para probar otros
# ("basico" = -1: el coste sube LO MISMO que la regeneracion que da el arbol del basico, +15 % por nivel sumado; idea del jefe)
const MEJORA_MANA_NIVEL := 2.5

func _poner_mejoras(c: Combatant, piso: int) -> void:
	var nivel: int = 1 + (piso - 1) / Mod._TCasosSim.PISOS_NIVEL
	var n: float = float(nivel - 1)
	var dano: float = pow(MEJORA_DANO_NIVEL, n)
	# EL BASICO va ya por su arbol de verdad (_poner_arbol_basico, en el personaje): aqui solo las habilidades y magias.
	if nivel <= 1:
		return
	var en: float = pow(_mejora_energia, n) if _mejora_energia > 0.0 else 1.0 + (BasicoArbol.ENERGIA_PISO_8 + BasicoArbol.ENERGIA_PISO_12) * n
	# EL BASICO REPONE AL RITMO DEL COSTE (basico_energia=mejoras): su +15 % por nivel se cambia por lo que sube el coste.
	if _basico_energia == "mejoras":
		for h in c.hands:
			if (h as Dictionary).has("arbol"):
				var arb: Dictionary = (h["arbol"] as Dictionary).duplicate()
				arb["energia"] = float(arb.get("energia", 1.0)) * en / (1.0 + (BasicoArbol.ENERGIA_PISO_8 + BasicoArbol.ENERGIA_PISO_12) * n)
				h["arbol"] = arb
	var mp: float = pow(MEJORA_MANA_NIVEL, n)
	c.abilities_combate = c.abilities_combate.map(func(ab):
		if not (ab is AbilityData):
			return ab
		# (24/11) LA QUE LLEVA NODOS DE VERDAD (arma=daga#rafaga:nodos) ya trae su nivel: no se le finge encima.
		if Mejoras.es_montada(ab):
			return ab
		var x: AbilityData = ab.duplicate(false)
		# (02/12) la copia no tiene ruta: se apunta su archivo para que el piloto la encuentre (_habilidad_por_nombre; sin esto
		# el Grito, el Muro y las de escudo SIN nodos no se usaban nunca con mejoras=1)
		x.set_meta("archivo", ab.resource_path.get_file().get_basename())
		x.dano_mult = ab.dano_mult * dano
		x.coste_energia = ab.coste_energia * en
		x.coste_energia_dual = ab.coste_energia_dual * en
		return x)
	c.spells = c.spells.map(func(sp):
		if not (sp is SpellData):
			return sp
		var y: SpellData = sp.duplicate(false)
		y.dano_base = sp.dano_base * dano
		y.coste_mana = maxi(1, int(round(float(sp.coste_mana) * mp)))
		return y)
