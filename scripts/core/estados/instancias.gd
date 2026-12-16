# ============================================================
# INSTANCIAS: pasar un estado a diccionario y de vuelta, frases extra, los que salen y aplicarlos
# (tema de status_effects.gd: solo funciones estaticas; desde fuera, por su clase)
# ============================================================
extends RefCounted

const Mod = preload("res://scripts/core/status_effects.gd")


# ------------------------------------------------------------
#  SERIALIZAR una Instance: los estados VIVEN FUERA DEL COMBATE
# ------------------------------------------------------------
# Una Instance es RefCounted y guarda una REFERENCIA al dict del catalogo, asi que no se puede
# meter tal cual en la ficha de un personaje ni mandar por la red. Estos dos la pasan a un dict
# plano (id + lo propio de esta aplicacion) y la reconstruyen atandola otra vez al catalogo.
#
# Se guarda lo que es DE ESTA APLICACION y nada mas: el resto (que hace, cuanto apila, de que color
# es) sale del catalogo al rehidratar, asi que retocar el balance de un estado alcanza tambien a los
# que la gente lleva puestos y no hay dos versiones del mismo veneno.
static func dict_de_instancia(inst) -> Dictionary:
	var out: Dictionary = {"id": inst.id(), "turns": inst.turns, "stacks": inst.stacks,
		"magnitude": inst.magnitude, "mult": inst.mult_override, "escala": inst.escala,
		"usos": inst.usos}
	if not inst.extras.is_empty():
		out["extras"] = inst.extras.duplicate()
	if inst.id() == StatusEffects.Id.VENENO:   # (10/12) su tipo (Veneno, Hiel negra...): su fuerza ya va hecha en 'magnitude'
		out["vnivel"] = maxi(1, StatusEffects.VENENO_NOMBRES.find(String(inst.d.get("nombre", ""))) + 1)
	return out


# LO QUE AÑADEN LOS NODOS a un estado con nombre propio (Instance.extras), con su frase para la ficha. Los numeros, en
# fraccion (0,15 = 15 %); los bool, true. Una clave nueva = una linea aqui y quien la lea en el motor.
# {quien} = el nombre de quien lo puso (las PERSONALES salen una vez por autor, cada uno con lo suyo); {v} = el numero con
# signo ("+15 %"), {p} = sin signo ("50 %"). El Temblor no tiene frase: ya sale en la linea de critico del estado (crit_flat).
const EXTRAS := {
	"sello_runas": "Lleva {n} runas de la corona; con todas, el siguiente golpe la hace estallar.",   # (07/12) Sello arcano
	"ojo": "{quien} tiene {v} de probabilidad de crítico contra él.",
	"energia": "Los compañeros de {quien} recuperan un {p} de su energía máxima cada vez que le golpean.",
	"orden": "No puede esconderse: pierde el sigilo y no le valen sus esquivas de más.",
	"caza": "Si cae, {quien} vuelve a tener lista la habilidad.",
	"cura_duele": "Las curas no le curan: le hacen daño, un {p} de lo que le habrían curado.",
	"herida_duele": "Cada cura que recibe le hace además un {p} de daño.",   # (02/12) Cura que duele (Desgarro)
	"sed_cura": "Se cura un {p} del daño que hace.",   # (02/12) la Sed de sangre
	"sed_peor": "Su Ataque físico aumenta además hasta en un {p} según la vida que le falta.",
	"sig_esquiva": "Suma un {p} a su probabilidad de esquivar.",
	"sig_energia": "Al empezar cada turno, recupera un {p} de su energía máxima.",
	"sig_golpe": "Su primer ataque inflige un {p} más, y el velo se acaba.",
	"op_cadena": "Cada vez que ataca detrás con un crítico, gana una acumulación más. Hasta un máximo de {n} acumulaciones.",
	"op_oculto": "Cada vez que entra detrás, queda con Sigilo durante {n} turnos.",
	"op_energia": "Cada vez que entra detrás, recupera un {p} de su energía máxima.",
	"op_dual": "Con dos armas, el golpe de la segunda al entrar detrás inflige el daño entero.",
	"abre_paso": "Los compañeros de {quien} le hacen un {p} más de daño.",
	"firmes": "No puede quedar Aturdido.",
	"aguante": "Cada golpe que recibe le devuelve un {p} de su energía máxima.",
	"piel": "Los estados que le ponen duran 1 turno menos (nunca menos de 1).",
	"lider": "Tras cada golpe suyo, un {p} de ese daño entra además como daño verdadero (no lo para nada).",
	"voz_penetra": "Ignora un {p} de la Defensa física.",
	"buey_paciencia": "Por cada golpe que recibe, el daño de su forma del buey aumenta en un {p}. Hasta un máximo de 3 veces.",
	"buey_coste": "Su forma del buey cuesta un {p} menos de energía.",
	"buey_salpica": "Su forma del buey también inflige a los pegados a su objetivo un daño equivalente al {p} del que le inflige a él.",
	"detona": "Cada vez que lo atacan, venga de quien venga (una vez por turno de cada uno), recibe además un {p} del Ataque físico de {quien}, con su Defensa física.",
	"calambre": "El siguiente golpe que reciba, venga de quien venga, tiene una probabilidad base del {p} de sumarle 3 cargas a la barra de Aturdido; si la llena y queda Aturdido, se le quita el Nervio tocado.",
	"presa": "Contra él, todos tienen {v} de probabilidad de crítico por cada Desjarretado del mismo corte que siga en pie.",
	# (30/11) la Guardia de carne
	"carne_cierra": "Cada golpe que recibe le cura un {p} de su vida máxima. Se activa 1 vez por enemigo y turno.",
	"carne_queda": "Al acabarse, conserva un {p} de la vida de más.",
	"carne_capa": "Si defiende, una capa de bloqueo más (la de su escudo).",
	"carne_plantado": "No le pueden empujar ni retrasar en la barra.",
	"carne_devuelve": "Quien le golpea recibe un {p} del daño que le ha hecho.",
	"carne_sangre": "Por cada golpe que recibe, su Ataque físico aumenta en un {p}. Hasta un máximo de 5 veces.",
	"carne_furia": "Al acabarse, el daño de su siguiente ataque aumenta en un {p} por cada golpe que recibió. Hasta un máximo de un 40 %.",
	"carne_viva": "Cada turno suyo se cura un {p} de su vida máxima.",
	# (30/11) Al abrigo (Cobertura)
	"abrigo_cargas": "Le quedan {n} cargas: cada golpe que le llega gasta una y se encuentra una capa de bloqueo más.",
	"abrigo_anima": "Cada carga que gasta le devuelve un {p} de su energía máxima.",
	"abrigo_ultima": "Al gastar la última carga, se cura un {p} de su vida máxima.",
	# (01/12) la maza: el Grito de aliento (en la Fortaleza), el Muro de aliados (en el Baluarte) y el Culatazo (en la Marca)
	"grito_sin_miedo": "El Miedo no le puede entrar.",
	"grito_anima": "El primer Aturdido que cause {quien} alarga este estado 1 turno (una sola vez).",
	"grito_guerra": "Sus golpes tienen un {p} más de probabilidad base de aturdir.",
	"muro_castigo": "Quien le golpea recibe un golpe de {quien} del {p} de su Ataque físico (una vez por enemigo y turno).",
	"muro_castigo_mareo": "Cada Castigo mete {n} carga(s) de Mareo al que lo recibe.",
	"muro_ojo": "Cada Castigo le quita un {p} de su barra de turno al que lo recibe.",
	"muro_castigo_todos": "El Castigo también protege a {quien}.",
	"muro_capa": "Bloquea además un {p} de cada golpe.",
	"muro_no_cede": "No le pueden empujar ni retrasar en la barra.",
	"muro_brecha": "Si baja del {umbral} de su vida, recupera un {p} de su vida máxima (una vez).",
	"marca_crit": "Contra él, todos tienen un {p} más de probabilidad de crítico.",
	"abrigo_filas": "Al acabarse, queda en guardia hasta su siguiente turno.",
	# (30/11) Escolta
	"esc_pct": "Cada ataque detrás es un ataque básico que inflige un {p} de su daño.",
	"esc_recibe": "Recibe un {p} del daño que le infligen al aliado al que escolta.",
	"esc_guardia": "Si defiende, quien escolta para con una capa a la mitad de la suya.",
	"esc_anima": "Cada golpe que recibe por él le devuelve un {p} de su energía máxima.",
	"esc_tierra": "Si el aliado al que escolta baja del 30 % de su vida máxima, recibe entero el siguiente golpe que iba a recibir ese aliado. Se activa 1 vez.",
	"esc_remate": "Si el ataque al que sigue deja al enemigo con un estado malo, el daño de su ataque detrás aumenta en un {p}.",
	"esc_doble": "Detrás de las habilidades (no de los básicos) entra dos veces.",
	"esc_dos": "Los dos le hacen un {p} más al enemigo recién golpeado, hasta su turno.",
	"esc_jura": "Si cae quien escolta, se le queda la Promesa rota (+30 % de Ataque físico durante 3 turnos).",
	# (30/11) Coraza alzada (Muro)
	"muro_v": "Cada golpe que recibe gasta una acumulación y le inflige un {p} menos de daño.",
	"muro_pinchos": "Cada acumulación que gasta, el que le ha golpeado recibe un {p} de su Defensa física como daño.",
	"muro_rehace": "Cada turno suyo recupera una acumulación. Hasta un máximo de {n} acumulaciones.",
	# (30/11) Retado (Provocacion)
	"duelo_entre": "{quien} le hace un {p} más de daño.",
	# (03/12) el arco
	"presa_pct": "Cuando un aliado de {quien} le golpea en su turno, {quien} le suelta otra flecha si lo tiene a tiro: un ataque básico con un {p} de su daño.",
	"presa_barra": "Cada una de esas flechas le quita un {p} de su barra de turno.",
	"presa_salta": "Si cae, la marca pasa al enemigo más cercano con las flechas que le queden.",
	"vista_crit": "Los compañeros de {quien} tienen un {p} más de probabilidad de crítico contra él.",
	"senal": "Mientras {quien} prepara su disparo, sus compañeros le hacen un {p} más de daño.",
	"clav_facil": "No puede esquivar las flechas de {quien}, que tienen además un {p} más de probabilidad de crítico contra él.",
	# la ballesta
	"clav_tieso": "Los disparos de {quien} le hacen un {p} más de daño.",
	"clav_tiron": "Al acabarse, recibe de golpe todo el daño que le quedaba de su Sangrado.",
	"deto_dano": "Con el siguiente golpe que reciba, venga de quien venga, o al acabarse, estalla: un {p} del Ataque físico de {quien} a él y a los enemigos de alrededor, y aparta a todos los que tenga cerca, también a sus compañeros.",
	"deto_coraza": "La explosión abre la coraza a todos los que alcanza.",
	"deto_cadena": "Si la explosión derriba a alguien, ese también estalla, con un {p} de la fuerza (una vez).",
	"garfio": "Mientras sangre, si se mueve o lo mueven recibe un {p} del Ataque físico de {quien} (una vez por turno).",
	# la Recarga rapida (dentro de su Presteza)
	"nido_margen": "Si actúa sin salir del círculo pequeño de su zona de movimiento, cuenta como no haberse movido.",
	"nido_pies": "Si no se ha movido en su turno, recibe un {p} menos de daño.",
	"nido_raices": "Si no se ha movido en su turno, no le pueden empujar ni retrasar en la barra.",
	"nido_firme": "Por cada turno seguido sin moverse, el daño de sus disparos aumenta en un {p}. Hasta un máximo de 3 turnos.",
	"nido_tengo": "Al primer enemigo que se le acerque le suelta un virote (un ataque básico con un {p} de su daño) y lo aparta.",
}
# Las que son de CADA autor (las demas, de todos, una vez).
const EXTRAS_PERSONALES := ["ojo", "energia", "caza", "abre_paso", "detona", "presa_pct", "vista_crit", "senal", "clav_facil",
	"clav_tieso", "deto_dano", "garfio"]


static func _frase_extra(clave: String, v, quien: String) -> String:
	if v is bool:
		return String(EXTRAS[clave]).format({"quien": quien}) if v else ""
	if float(v) == 0.0:
		return ""
	return String(EXTRAS[clave]).format({"quien": quien, "v": "+%d %%" % roundi(float(v) * 100.0),
		"p": "%d %%" % roundi(float(v) * 100.0), "n": str(roundi(float(v))),
		"umbral": "%d %%" % roundi(AbilityData.MURO_BRECHA_UMBRAL * 100.0)})   # (01/12) Cerrar la brecha


static func texto_extras(extras: Dictionary) -> PackedStringArray:
	var out: PackedStringArray = []
	var por: Dictionary = extras.get("por_autor", {})
	if por.size() > 1:
		var nombres: Array = por.keys()
		out.append("Se lo han puesto %s y %s." % [", ".join(nombres.slice(0, nombres.size() - 1)), nombres[nombres.size() - 1]])
	for clave in EXTRAS:
		if clave in EXTRAS_PERSONALES:
			if por.is_empty():
				if extras.has(clave):
					var f0: String = _frase_extra(clave, extras[clave], "quien lo puso")
					if f0 != "":
						out.append(f0.left(1).to_upper() + f0.substr(1))
				continue
			for quien in por:
				var exq: Dictionary = por[quien]
				if exq.has(clave):
					var f1: String = _frase_extra(clave, exq[clave], str(quien))
					if f1 != "":
						out.append(f1)
		elif extras.has(clave):
			var f2: String = _frase_extra(clave, extras[clave], "")
			if f2 != "":
				out.append(f2)
	return out


# LOS ESTADOS QUE SALEN DE UNA PELEA, en dicts. Es la regla de QUE sobrevive a la pantalla de
# combate, y vive aqui porque la preguntan los dos bandos (Game por el grupo, combat.gd por los
# enemigos) y tienen que contestar lo mismo.
#
# Dos exclusiones, cada una por su motivo:
#   - Regeneración / Regen. mana: ya tienen su propio camino de vuelta al mapa (Game.consumo.arrastrar_regen
#     -> heal_left -> tick_heal). Sacarlas tambien por aqui seria curar dos veces la misma pocion.
#   - Los que escalan la VIDA MAXIMA (Guardia de carne): el escalado es del combatiente (toca max_hp
#     y current_hp de verdad) y no puede quedarse a medias fuera de una pelea.
static func estados_que_salen(statuses: Array) -> Array:
	var out: Array = []
	for e in statuses:
		if e.is_heal() or e.is_mana_heal():
			continue
		if float(e.d.get("hp_mult", 1.0)) != 1.0:
			continue
		# El Enroscado es de la pelea (lo sujeta el ciempies de ESA pelea): fuera no hay quien te suelte.
		if bool(e.d.get("enrosca", false)) or bool(e.d.get("pega", false)):
			continue
		# (12/11) Lo que es de ESTA pelea (la Concentracion) y las pasivas de un bicho, tampoco.
		if bool(e.d.get("de_la_pelea", false)) or bool(e.d.get("pasiva", false)):
			continue
		out.append(dict_de_instancia(e))
	return out


# LA VUELTA: le pone a un combatiente una lista de estados serializados. Va por apply_status y no
# metiendo instancias en el array, porque apply_status es quien vuelve a aplicar los efectos DE
# ENTRADA de cada estado (las limpiezas del Mojado) y quien respeta las inmunidades.
#
# 'c' sin tipar: este archivo es la capa de DATOS de los estados y Combatant es el motor, asi que
# tiparlo aqui haria un ciclo de dependencias.
static func aplicar_a(c, estados: Array) -> void:
	for d in estados:
		# (01/12) un control que YA llevaba vuelve tal cual: no pasa otra vez por su barra
		c._ctrl_lleno = Mod.es_control(int(d.get("id", -1)))
		c.apply_status(int(d.get("id", -1)), int(d.get("turns", 0)), float(d.get("magnitude", -1.0)),
			# stacks_add = los que traia. En los "merge" (veneno) eso reconstruye el nivel de una
			# sola aplicacion; en los "independent" (Sangrado, Pegajoso) cada dict es SU instancia y
			# entra con un stack, que es exactamente como se guardo.
			maxi(1, int(d.get("stacks", 1))), false, -1, float(d.get("mult", 0.0)),
			# Las CARGAS que le quedaban (la Escolta a medio gastar). Sin esto, el estado volvia de
			# cada pelea con las del catalogo: entrabas con cinco entradas por muchas que hubieras
			# usado. Un dict de antes de que existieran no la trae y se queda en -1 = las del
			# catalogo, que para el resto de estados es lo correcto.
			float(d.get("escala", 1.0)), int(d.get("usos", -1)),
			# (10/12, playtest: "el veneno me ha matado con 3k de vida en el piso 1") el VENENO vuelve con su fuerza TAL CUAL
			# (nivel en negativo = magnitud ya hecha). Sin esto se escalaba otra vez: la Hiel negra de 130/turno de fuera entraba
			# en la pelea a 130 x 130 / 3 = 5.633.
			-int(d.get("vnivel", StatusEffects.veneno_nivel(c))) if int(d.get("id", -1)) == StatusEffects.Id.VENENO else 0)
		if d.has("extras"):
			var inst = c.get_status(int(d.get("id", -1)))
			if inst != null:
				inst.extras = (d["extras"] as Dictionary).duplicate()


# null si el id ya no existe en el catalogo (un estado retirado entre versiones: mejor perderlo que
# arrastrar una instancia sin definicion, que reventaria en el primer tick).
static func instancia_de_dict(d: Dictionary):
	var def_: Dictionary = Mod.def(int(d.get("id", -1)))
	if def_.is_empty():
		return null
	var inst := Mod.Instance.new(def_, int(d.get("turns", 0)), maxi(1, int(d.get("stacks", 1))))
	inst.magnitude = float(d.get("magnitude", 0.0))
	inst.mult_override = float(d.get("mult", 0.0))
	# 'escala' con default 1.0: los dicts guardados ANTES de que existieran los platos no la traen
	# y tienen que rehidratar neutros, no a cero (que apagaria el estado entero).
	inst.escala = float(d.get("escala", 1.0))
	# Las CARGAS que le quedaban. Un dict guardado antes de que existieran no la trae, y entonces se
	# queda con las del catalogo (las que puso _init): estrenar cargas es mejor que quedarse a cero,
	# que dejaria el estado puesto pero inutil.
	if d.has("usos"):
		inst.usos = int(d["usos"])
	# 'fresh' NO viaja: existe para que un buff recien echado no se coma un turno antes de poder
	# usarlo DENTRO de la pelea. Fuera no hay accion que proteger, y al volver a entrar en combate
	# lo que queda es lo que queda.
	inst.fresh = false
	return inst
