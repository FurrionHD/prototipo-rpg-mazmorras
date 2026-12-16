# ============================================================
#  LA TABLA DE LOS ESTADOS (03/12, sacada de status_effects.gd): el catalogo con lo que es cada estado.
#  StatusEffects la sigue teniendo en _defs (static var _defs = Tabla.DEFS). Lo del modulo, por StatusEffects.X.
# ============================================================
extends RefCounted

static var DEFS: Dictionary = {
	StatusEffects.Id.VENENO: {
		"id": StatusEffects.Id.VENENO, "nombre": "Veneno", "icono": "☠", "color": Color(0.45, 0.85, 0.2),
		"dot": true, "turns": StatusEffects.VENENO_TURNS, "dot_default": StatusEffects.VENENO_BASE_DMG,
		"stack_mode": "merge", "max_stacks": StatusEffects.VENENO_MAX_DOSIS_FILO, "dot_stack_mult": 2.0,
		"debuff": true,
		"descripcion": "Corre por dentro y no se cansa. Cada dosis nueva no se suma a la anterior: la multiplica.",
	},
	StatusEffects.Id.SANGRADO: {
		"id": StatusEffects.Id.SANGRADO, "nombre": "Sangrado", "icono": "🩸", "color": Color(0.85, 0.15, 0.15),
		"dot": true, "turns": StatusEffects.SANGRADO_TURNS,   # magnitud/stack = escala con el aplicador
		"stack_mode": "independent", "max_stacks": StatusEffects.SANGRADO_MAX_STACKS,
		"debuff": true,
		"descripcion": "Una herida abierta que no espera. Cuanto más hondo entra el corte, más sangra; y cada corte sangra por su cuenta.",
	},
	StatusEffects.Id.QUEMADURA: {
		"id": StatusEffects.Id.QUEMADURA, "nombre": "Quemadura", "icono": "🔥", "color": Color(1.0, 0.5, 0.1),
		"dot": true, "turns": 2, "dot_default": 6.0,   # (solo si nadie da magnitud: ver QUEMADURA_FRACCION)
		"stack_mode": "brasas", "max_stacks": StatusEffects.BRASAS_MAX,
		"debuff": true,
		"descripcion": "Sigue ardiendo cuando la llama ya no está. El agua la apaga.",
	},
	StatusEffects.Id.LENTO: {   # Ralentizacion FIJA (hechizo/habilidad): NO apila, un -25% plano.
		"id": StatusEffects.Id.LENTO, "nombre": "Lento", "icono": "🐌", "color": Color(0.3, 0.6, 0.9),
		"turns": 3, "spd_mult": 0.75,
		"debuff": true,
		"descripcion": "Los miembros pesan y el turno tarda en llegar.",
	},
	StatusEffects.Id.PEGAJOSO: {   # Slimes: hasta 4 stacks INDEPENDIENTES, -5% vel/stack (cada uno su duracion)
		"id": StatusEffects.Id.PEGAJOSO, "nombre": "Pegajoso", "icono": "🕸", "color": Color(0.4, 0.8, 0.4),
		"stack_mode": "independent", "max_stacks": 4, "turns": 3,
		"spd_mult": 0.95,   # cada stack (instancia) multiplica x0.95 -> 4 stacks ~ -18.5%
		"debuff": true,
		"descripcion": "Baba que se agarra a todo. Una capa se nota poco; cuatro te dejan luchando dentro de un tarro.",
	},
	StatusEffects.Id.DEBIL: {   # debuff de ataque
		"id": StatusEffects.Id.DEBIL, "nombre": "Débil", "icono": "🦴", "color": Color(0.7, 0.4, 0.9),
		"turns": 3, "atk_mult": 0.80,
		"debuff": true,
		"descripcion": "El golpe sale, pero sale sin nadie detrás.",
	},
	StatusEffects.Id.VULNERABLE: {   # debuff de defensa (recibe mas daño)
		"id": StatusEffects.Id.VULNERABLE, "nombre": "Vulnerable", "icono": "🔻", "color": Color(0.9, 0.3, 0.5),
		"turns": 3, "def_mult": 0.80, "mdef_mult": 0.80,   # (13/12, el jefe) baja las DOS defensas
		"debuff": true,
		"descripcion": "La guardia se ha abierto y todo entra más hondo.",
	},
	StatusEffects.Id.FORTALEZA: {   # buff de ataque
		"id": StatusEffects.Id.FORTALEZA, "nombre": "Fortaleza", "icono": "💪", "color": Color(0.95, 0.8, 0.2),
		"turns": 3, "atk_mult": 1.25, "con_extras": true,   # (01/12) con_extras: el Grito de aliento lleva su arbol dentro
		"descripcion": "Los golpes salen con todo el cuerpo detrás.",
	},
	StatusEffects.Id.ATURDIDO: {   # pierde el turno; lo aplica el aturdir CRITICO de contundentes (Fase 2)
		"id": StatusEffects.Id.ATURDIDO, "nombre": "Aturdido", "icono": "💫", "color": Color(1.0, 0.9, 0.3),
		"turns": 1, "is_stun": true,
		"debuff": true,
		"descripcion": "El mundo se va un momento. Cuando vuelve, ya te han pegado.",
	},
	StatusEffects.Id.RAYO: {   # debuff estilo MH: x1.5 a la prob. de aturdir que recibe.
		# Se LLAMA "Electrizado" aunque el Id sea RAYO: el ELEMENTO ya se llama Rayo y tener
		# los dos con el mismo nombre hacia ilegible la ficha ("daño de Rayo · Rayo 32%").
		"id": StatusEffects.Id.RAYO, "nombre": "Electrizado", "icono": "⚡", "color": Color(0.6, 0.8, 1.0),
		"turns": 3, "stun_prob_mult": 1.5,
		"debuff": true,
		"descripcion": "Los músculos responden tarde y mal: un buen mazazo ahora te tumba mucho más fácil.",
	},
	StatusEffects.Id.REGENERACION: {   # CURA por turno (espejo del DoT): pociones (KAN-57). magnitud = cura/turno.
		"id": StatusEffects.Id.REGENERACION, "nombre": "Regeneración", "icono": "✚", "color": Color(0.4, 0.9, 0.55),
		"heal": true, "turns": 3, "heal_default": 8.0,
		"descripcion": "La poción hace su trabajo poco a poco: te cura mientras aguantas, no antes.",
	},
	StatusEffects.Id.REGEN_MANA: {   # MANÁ por turno (pociones de maná, KAN-56/57). magnitud = maná/turno.
		"id": StatusEffects.Id.REGEN_MANA, "nombre": "Regeneración de maná", "icono": "🔷", "color": Color(0.4, 0.6, 1.0),
		"mana_heal": true, "turns": 3, "mana_default": 4.0,
		"descripcion": "El pozo se va llenando solo, gota a gota.",
	},
	# 'baja_fuera': ver StatusEffects.corre_fuera(). Mojado NO es un debuff (no se lo lleva
	# limpiar_debuffs, y encima te hace inmune al fuego), pero es un ESTORBO —te amplifica el daño de
	# Rayo que recibes— asi que por el mapa te secas solo, como un veneno se pasa. Sin esta clave se
	# quedaria puesto para siempre, que es la regla de los buffs y aqui no pega.
	StatusEffects.Id.MOJADO: {
		"baja_fuera": true,   # Lo aplican los golpes imbuidos de AGUA. Empapado no ardes... pero conduces.
		# El "+50% de daño de RAYO recibido" NO vive aqui sino en Elementos.AMPLIFICA_POR_ESTADO:
		# elements.gd ya depende de este archivo, y referenciar Elementos desde aqui haria un
		# CICLO de dependencias (no compilaria).
		"id": StatusEffects.Id.MOJADO, "nombre": "Mojado", "icono": "💧", "color": Color(0.4, 0.7, 1.0),
		"turns": 3,
		"inmune": [StatusEffects.Id.QUEMADURA, StatusEffects.Id.RESCOLDO, StatusEffects.Id.ENCENDIDO, StatusEffects.Id.AVIVADO],   # empapado NO puedes arder
		# y te APAGA la quemadura (y el rescoldo) que llevaras encima; al slime de fuego, lo que se habia avivado
		"limpia": [StatusEffects.Id.QUEMADURA, StatusEffects.Id.RESCOLDO, StatusEffects.Id.ENCENDIDO, StatusEffects.Id.AVIVADO],
		"descripcion": "Empapado no ardes. Pero el agua conduce, y un rayo encuentra el camino.",
	},
	StatusEffects.Id.PRESTEZA: {   # buff de VELOCIDAD: no habia ninguno (los unicos spd_mult eran < 1)
		"id": StatusEffects.Id.PRESTEZA, "nombre": "Presteza", "icono": "🌀", "color": Color(0.5, 0.9, 0.95),
		"turns": 3, "spd_mult": 1.25, "con_extras": true,   # (03/12) con_extras: la Recarga rápida lleva su nido dentro
		"descripcion": "Los pies llegan antes que la idea.",
	},
	StatusEffects.Id.BALUARTE: {   # buff de DEFENSA: tampoco habia ninguno, y dos habilidades ya lo prometian
		"id": StatusEffects.Id.BALUARTE, "nombre": "Baluarte", "icono": "🛡", "color": Color(0.6, 0.75, 0.95),
		"turns": 3, "def_mult": 1.25, "con_extras": true,   # (01/12) con_extras: el Muro de aliados lleva su arbol dentro
		"descripcion": "Plantado y entero. Lo que viene, rebota.",
	},
	StatusEffects.Id.MARCA: {   # el marcado encaja mas daño DE TODOS: es el efecto que hace valer al grupo
		"id": StatusEffects.Id.MARCA, "nombre": "Marca", "icono": "🎯", "color": Color(0.95, 0.45, 0.3),
		"turns": 3, "dmg_taken_mult": 1.25, "debuff": true, "con_extras": true,   # (01/12) con_extras: el Culatazo
		"descripcion": "Le has enseñado a todos por dónde entra.",
	},
	StatusEffects.Id.HERIDA_PROFUNDA: {   # le llega la MITAD de cada cura
		"id": StatusEffects.Id.HERIDA_PROFUNDA, "nombre": "Herida profunda", "icono": "🩹", "color": Color(0.8, 0.25, 0.35),
		"turns": 3, "heal_recv_mult": 0.5, "debuff": true, "con_extras": true,   # (02/12) con_extras: Cura que duele (Desgarro)
		"descripcion": "Una herida que no cierra por mucho que la traten.",
	},
	StatusEffects.Id.CORROSION: {   # (16/12, el jefe) baja la DEFENSA FISICA entera. Antes solo la de la armadura, y los enemigos no llevan: no les hacia nada
		"id": StatusEffects.Id.CORROSION, "nombre": "Corrosión", "icono": "⚗", "color": Color(0.55, 0.7, 0.35),
		"turns": 3, "def_mult": 0.75, "debuff": true,
		"descripcion": "La coraza cede. Ya no protege lo que protegía.",
	},
	StatusEffects.Id.SILENCIO: {   # ni hechizos ni habilidades: solo golpe basico, Defender, objeto o huir
		"id": StatusEffects.Id.SILENCIO, "nombre": "Silencio", "icono": "🤐", "color": Color(0.65, 0.5, 0.8),
		"turns": 2, "silencia": true, "debuff": true,
		"descripcion": "Las palabras no salen y las manos no encuentran la maña.",
	},
	# EL ESPEJO DEL SILENCIO. Aquel te deja pegar y te corta la magia; este te clava al suelo y te
	# corta lo de pegar, pero los hechizos SALEN IGUAL: para conjurar no hace falta moverse.
	# Por eso NO lleva is_stun -- no pierdes el turno, pierdes media baraja.
	StatusEffects.Id.ENRAIZADO: {
		"id": StatusEffects.Id.ENRAIZADO, "nombre": "Enraizado", "icono": "🌱", "color": Color(0.45, 0.62, 0.3),
		"turns": 2, "enraiza": true, "debuff": true, "con_extras": true,   # (03/12) con_extras: las flechas y virotes que clavan
		"descripcion": "Las raíces te agarran hasta los codos. No hay forma de golpear, pero la voz sigue libre para recitar.",
	},
	# EL ANTIDOTO, y es un BUFF, no una curacion. Un antidoto que solo te quitara el veneno no
	# valdria de nada donde hace falta: en los pisos donde TODO lo que hay te envenena, te lo
	# volverian a poner en el mismo turno en que te lo has bebido.
	#
	# Por eso hace las dos cosas a la vez, y las dos salen del mismo sitio que ya usa el Mojado con
	# la quemadura: 'limpia' te quita el que llevas puesto y 'inmune' impide que te pongan otro
	# mientras dura. No hay codigo nuevo detras de esto -- es la misma pareja de claves.
	StatusEffects.Id.RESGUARDO: {
		"id": StatusEffects.Id.RESGUARDO, "nombre": "Resguardo", "icono": "🧪", "color": Color(0.55, 0.85, 0.45),
		"turns": 3,
		"limpia": [StatusEffects.Id.VENENO],
		"inmune": [StatusEffects.Id.VENENO],
		"descripcion": "El veneno que llevabas se corta, y durante un rato el que te echen encima no prende.",
	},
	# CEGUERA: no ves, asi que FALLAS. Va por 'precision_flat' en NEGATIVO y no por un "evade_flat"
	# al reves, y la diferencia importa: la precision es del que PEGA y la esquiva es del que
	# ENCAJA. Cegado no esquivas peor -- pegas peor, y le pegas peor a todo el mundo. Ponerlo por
	# el otro lado habria hecho que un ciego fuera mas facil de acertar, que es justo lo contrario.
	#
	# 0.12 sobre una esquiva base de ~0.15 la sube a ~0.27 y el techo normal es 0.35: se nota mucho
	# sin llegar a que falles la mitad de los golpes.
	StatusEffects.Id.CEGUERA: {
		"id": StatusEffects.Id.CEGUERA, "nombre": "Ceguera", "icono": "🌫", "color": Color(0.72, 0.68, 0.5),
		"turns": 3, "debuff": true,
		"precision_flat": -0.12,
		"descripcion": "Con los ojos llenos de polvo apuntas a bulto. Fallas más, y da igual contra quién.",
	},
	StatusEffects.Id.MIEDO: {   # pierde el turno SIEMPRE; al llegarle el turno tira a ver si se DISIPA
		"id": StatusEffects.Id.MIEDO, "nombre": "Miedo", "icono": "😱", "color": Color(0.55, 0.35, 0.7),
		"turns": 2, "is_stun": true, "disipa_prob": 0.40, "debuff": true,
		"descripcion": "El cuerpo se planta y no responde. Se pasa... cuando se pasa.",
	},
	StatusEffects.Id.SIGILO: {   # espejo de la Provocacion: INCLINA la balanza, no te hace intocable
		"id": StatusEffects.Id.SIGILO, "nombre": "Sigilo", "icono": "👤", "color": Color(0.45, 0.5, 0.6),
		"turns": 3, "aggro_mult": 0.35, "oculta": true,
		"descripcion": "Te pierden de vista entre el ruido. Buscan a otro.",
	},
	StatusEffects.Id.GUARDIA_CARNE: {   # el doble de vida a cambio del doble de daño: la jugada del tanque.
		# NO se marca como debuff: te lo has puesto tu a sabiendas, y limpiarlo a media pelea te
		# bajaria la vida de golpe (ver Combatant._escalar_vida_guardia).
		"id": StatusEffects.Id.GUARDIA_CARNE, "nombre": "Guardia de carne", "icono": "🫀", "color": Color(0.85, 0.35, 0.4),
		"turns": 3, "hp_mult": 2.0, "dmg_taken_mult": 2.0, "con_extras": true,
		"descripcion": "Aguantas el doble y te duele el doble. Quien pega, se acuerda de ti.",
	},
	# VA POR CARGAS, NO POR TURNOS: son CINCO entradas y se acaba, tarden lo que tarden en salir.
	# Con turnos, la habilidad valia lo que valiera el ritmo de la pelea -- tres turnos de un grupo
	# de cuatro daban el triple de golpes que tres turnos peleando solo --, y encima se te iba sin
	# usarla si nadie atacaba. Los turnos siguen puestos como tope de arriba, largos, para que no se
	# quede colgada la pelea entera si no llega a gastarse.
	StatusEffects.Id.ESCOLTA: {   # ATAQUE DE SEGUIMIENTO: pegas detras de cada ataque de un aliado
		"id": StatusEffects.Id.ESCOLTA, "nombre": "Escolta", "icono": "🫂", "color": Color(0.9, 0.8, 0.55),
		# El 0.75: con el medio golpe de antes, entrar detras no se notaba en la barra de nadie. Con
		# dos armas ademas entra por las dos (la segunda a DUAL_SEGUIMIENTO_MULT), asi que una entrada
		# con dual sale por algo mas de un ataque entero.
		"turns": 30, "usos": 5, "seguimiento_pct": 0.75, "con_extras": true,
		"descripcion": "Dejas de ir por tu cuenta: entras justo detrás del que abre el hueco.",
	},
	# EL OPORTUNISTA DE LA DAGA (24/09): la Escolta del picaro. Tambien por cargas, pero en el MAPA solo
	# entra si el enemigo golpeado esta a 'alcance_mapa' px de ti, y entonces APARECE A SU ESPALDA (del
	# otro lado del compañero que le ha pegado) y le mete una puñalada con 'crit_extra' de critico. Fuera
	# de alcance no entra y NO gasta carga. En la fila entra siempre, como la Escolta.
	StatusEffects.Id.OPORTUNISTA: {
		# (26/11) OJO DE OPORTUNISTA: el de siempre con nombre propio; lo de su arbol, ademas de en su copia de la ficha (que es
		# lo que lee el motor, CombatHabilidades._arbol_tras_usar), va en sus extras para su chip y para la red.
		"id": StatusEffects.Id.OPORTUNISTA, "nombre": "Ojo de oportunista", "icono": "🎲", "color": Color(0.62, 0.55, 0.85),
		"turns": 30, "usos": 5, "seguimiento_pct": 0.75, "crit_extra": 0.3, "alcance_mapa": 150.0, "con_extras": true,
		"descripcion": "Cada hueco que abre uno de los tuyos es tuyo: apareces detrás y entras.",
	},
	# EL ENROSQUE DEL CIEMPIES (29/09, solo en el mapa). Lo llevan LOS DOS, la presa y el que la aprieta: los dos
	# clavados en el sitio, y la presa sin poder hacer nada mas que pasar. NO se va por turnos (por eso tantos):
	# lo quita CombatTactico cuando se sueltan (ver empezar_enrosque). Sin is_stun: el turno lo tienes, para pasar.
	StatusEffects.Id.ENROSCADO: {
		"id": StatusEffects.Id.ENROSCADO, "nombre": "Enroscado", "icono": "🐛", "color": Color(0.62, 0.45, 0.3),
		"turns": 999, "enrosca": true, "debuff": true,
		"descripcion": "Te tiene rodeado y aprieta. Mientras no te suelte, ni te mueves ni levantas el brazo.",
	},
	# LA SANGUIJUELA PEGADA (30/09, el Adherirse del chupasimas, solo en el mapa). Lo llevan LOS DOS: la sanguijuela,
	# que va encima de su presa a donde vaya y no anda por su cuenta, y la presa, que SI se mueve y ataca (es lo que lo
	# separa del Enroscado): solo la lleva encima chupando. NO se va por turnos: la quita CombatTactico (ver
	# empezar_pegada).
	StatusEffects.Id.PEGADO: {
		"id": StatusEffects.Id.PEGADO, "nombre": "Sanguijuela", "icono": "🪱", "color": Color(0.55, 0.2, 0.28),
		"turns": 999, "pega": true, "debuff": true,
		"descripcion": "Llevas una sanguijuela pegada que te chupa cada turno suyo. Quítasela a golpes o aturdiéndola.",
	},
	# EL RESCOLDO (06/10, ver RESCOLDO_FRACCION): arde como la Quemadura (no se suman: la mas fuerte) pero flojo y mas
	# largo, y con la ceniza en los ojos fallas mas. El agua lo apaga (Mojado).
	# LOS REFUERZOS DE LOS SLIMES DE FUEGO (06/10, su regla: "lo que hacen es avivarse y el agua los apaga"): la Ignicion
	# del de fuego (ENCENDIDO, +25 % de ataque, como la Fortaleza) y el Avivar brasas de la ceniza (AVIVADO: sus golpes
	# queman). El MOJADO los apaga. Y el Afilarse de la obsidiana (AFILADO: sus golpes meten un Sangrado de mas).
	# 'golpe_estado'/'golpe_prob': lo que añade cada golpe suyo que acierta (Combatant.estados_de_refuerzo).
	StatusEffects.Id.ENCENDIDO: {
		"id": StatusEffects.Id.ENCENDIDO, "nombre": "Encendido", "icono": "🌋", "color": Color(1.0, 0.55, 0.15),
		"turns": 3, "atk_mult": 1.25,
		"descripcion": "Al rojo vivo: pega mucho más fuerte. El agua lo apaga.",
	},
	StatusEffects.Id.AVIVADO: {
		"id": StatusEffects.Id.AVIVADO, "nombre": "Brasas avivadas", "icono": "♨", "color": Color(1.0, 0.45, 0.2),
		"turns": 3, "golpe_estado": StatusEffects.Id.QUEMADURA, "golpe_prob": 0.5,
		"descripcion": "Ha soplado sus brasas: sus golpes pueden causar Quemadura. El agua lo apaga.",
	},
	StatusEffects.Id.AFILADO: {
		"id": StatusEffects.Id.AFILADO, "nombre": "Afilado", "icono": "🔪", "color": Color(0.55, 0.5, 0.7),
		"turns": 3, "golpe_estado": StatusEffects.Id.SANGRADO, "golpe_prob": 1.0,
		"descripcion": "Se ha afilado las aristas: cada golpe suyo abre un corte más.",
	},
	# LA CONGELACION (07/10, idea suya para el slime de escarcha, mutante del profundo): "te reduce la cantidad de
	# movimiento que puedes hacer un 50 %". Solo en el mapa (CombatTactico.radio_de); en la fila no hay pasos que quitar.
	# EL DECRETO (07/10, el Rey tirano): marcado por el rey. No hace nada por si solo: sus subditos solo van a por el y le
	# pegan mas (Combatant.decreto_mult). Lo pone el Decreto directamente, sin tirada (es una orden, no un veneno).
	StatusEffects.Id.DECRETO: {
		"id": StatusEffects.Id.DECRETO, "nombre": "Decreto", "icono": "📯", "color": Color(0.55, 0.9, 1.0),
		"turns": 2,
		"debuff": true,
		"descripcion": "Señalado por el rey: todos sus súbditos van a por quien lo lleva, y con ganas.",
	},
	# EL SIGILO DE VERDAD DE LOS ENEMIGOS (30/10, la rata sombria; diseño del jefe). No es el Sigilo de los tuyos (que solo
	# INCLINA a quien van): este te lo QUITA DE LA VISTA. Sin cuerpo, sin barra y sin huellas, solo una ondulacion del
	# aire de vez en cuando; no se le puede elegir de objetivo (solo le dan las AREAS). NO se va por turnos: lo quita
	# el primer golpe que le entra (Combatant.take_damage). Entra con MutacionData.sigilo_prob al empezar su turno.
	StatusEffects.Id.EN_SOMBRAS: {
		"id": StatusEffects.Id.EN_SOMBRAS, "nombre": "En las sombras", "icono": "🌑", "color": Color(0.3, 0.3, 0.42),
		"turns": 999, "en_sombras": true,
		"descripcion": "No está. Bueno, sí está. En algún sitio. Mirándote.",
	},
	# LA FURIA DE REY (31/10, los mutantes del rey rata): cada rata suya que muere le sube el daño (una carga, hasta
	# MutacionData.furia_max, de furia_por_muerte cada una: mult_override) y le renueva los turnos (furia_turnos). Se ve
	# en el mapa: ojos rojos y vaho por el hocico (ReyRataAire.furia, mas cuantas mas cargas).
	StatusEffects.Id.FURIA_REY: {
		"id": StatusEffects.Id.FURIA_REY, "nombre": "Furia de rey", "icono": "😤", "color": Color(0.9, 0.22, 0.15),
		"turns": 3, "stack_mode": "merge", "max_stacks": 3, "atk_mult": 1.1,
		"descripcion": "Le estás matando a la familia. Se lo está tomando fatal.",
	},
	# LOS COLMILLOS ROTOS (31/10, los mutantes del jabali): tras la Cornada de cristal se le parten; mientras le duren,
	# su Cornada es la de los muñones (AbilityData.rota) y se le ven partidos. Le vuelven a crecer al acabarse.
	StatusEffects.Id.COLMILLOS_ROTOS: {
		"id": StatusEffects.Id.COLMILLOS_ROTOS, "nombre": "Colmillos rotos", "icono": "🦷", "color": Color(0.45, 0.88, 1.0),
		"turns": 2, "debuff": true,
		"descripcion": "Se los ha dejado clavados en alguien. Le están volviendo a salir. Despacio.",
	},
	# EL MUSGO QUEMADO (31/10, el Jabali ancestral): le han quemado el musgo de la chepa con fuego; ya no le aguanta las
	# areas (MutacionData.chepa_areas) el resto de la pelea, y se le ve pelado.
	StatusEffects.Id.MUSGO_QUEMADO: {
		"id": StatusEffects.Id.MUSGO_QUEMADO, "nombre": "Musgo quemado", "icono": "🔥", "color": Color(0.6, 0.35, 0.2),
		"turns": 999, "debuff": true,
		"descripcion": "Olía a bosque. Ahora huele a jabalí a la brasa.",
	},
	# LOS MUTANTES DEL TRENT (02/11, trent-mutante). El RESINADO (la Resina del Tocon ambarino): te deja PEGADO al suelo
	# como el Enraizado (no te mueves; los brazos libres), con su pegote de ambar en los pies. Y la SAVIA NEGRA (la del
	# Espantajo): te come la armadura POR CARGAS, cada golpe suyo la renueva (no confundir con la Corrosion de siempre).
	StatusEffects.Id.RESINADO: {
		"id": StatusEffects.Id.RESINADO, "nombre": "Resinado", "icono": "🍯", "color": Color(0.95, 0.6, 0.15),
		"turns": 1, "enraiza": true, "debuff": true,
		"descripcion": "Tienes los pies dentro de un pegote de ámbar. Dentro de mil años alguien te encontrará así.",
	},
	StatusEffects.Id.SAVIA_NEGRA: {
		"id": StatusEffects.Id.SAVIA_NEGRA, "nombre": "Savia negra", "icono": "🖤", "color": Color(0.55, 0.4, 0.8),
		"turns": 3, "stack_mode": "merge", "max_stacks": 5, "def_mult": 0.92, "debuff": true,
		"descripcion": "Una savia negra que se come la armadura. Huele a árbol muerto y a herrero llorando.",
	},
	# LOS BICHOS DEL AMBAR (02/11, trent-mutante: los suelta la costra del Tocon ambarino). El PICOR (la Picadura del
	# mosquito): al empezar cada turno tuyo pierdes una parte de tu energia ('picor': fraccion de la que te QUEDA, ver
	# Combatant.tick_statuses). Y el PRINGADO (la Bola de caca del pelotero): no puedes usar objetos mientras te dure.
	# LA PARALISIS (03/11, el Mordisco de la Araña tormentosa): dura sus turnos fijos, y en cada uno tiras: si sale, lo
	# pierdes. Distinta de los otros controles a proposito: no sabes si vas a poder jugar. Volver a morderte la renueva.
	# ENCAPULLADO (03/11, el Capullo de la Tejedora): clavado 2 turnos dentro de su capullo; si lo rompen, se le quita antes.
	StatusEffects.Id.ENCAPULLADO: {
		"id": StatusEffects.Id.ENCAPULLADO, "nombre": "Encapullado", "icono": "🐚", "color": Color(1.0, 0.42, 0.08),
		"turns": 2, "enraiza": true, "debuff": true,
		"descripcion": "Seda ardiendo hasta el cuello. No vas a ir a ninguna parte hasta que alguien la rompa.",
	},
	StatusEffects.Id.PARALISIS: {
		"id": StatusEffects.Id.PARALISIS, "nombre": "Parálisis", "icono": "🫨", "color": Color(0.36, 0.8, 0.92),
		"turns": 3, "paralisis": 0.40, "debuff": true,
		"descripcion": "Los músculos van por libre. A veces te hacen caso. A veces no.",
	},
	StatusEffects.Id.PICOR: {
		"id": StatusEffects.Id.PICOR, "nombre": "Picor", "icono": "🦟", "color": Color(0.85, 0.5, 0.35),
		"turns": 3, "picor": StatusEffects.PICOR_ENERGIA, "debuff": true,
		"descripcion": "Te ha picado algo prehistórico. Rascarte cansa más que pelear.",
	},
	StatusEffects.Id.PRINGADO: {
		"id": StatusEffects.Id.PRINGADO, "nombre": "Pringado", "icono": "💩", "color": Color(0.5, 0.36, 0.2),
		"turns": 2, "sin_objetos": true, "debuff": true,
		"descripcion": "Llevas las manos llenas de algo que no es barro. No vas a meterlas en la mochila.",
	},
	# LOS MUTANTES DEL ESCARABAJO (04/11; numeros provisionales).
	StatusEffects.Id.IMANTADO: {   # lo deja el Pulso: pegado a el, sin poder andar (dos porque se le tira en el turno del bicho: es tu turno entero)
		"id": StatusEffects.Id.IMANTADO, "nombre": "Imantado", "icono": "🧲", "color": Color(0.8, 0.19, 0.13),
		"turns": 2, "enraiza": true, "debuff": true,
		"descripcion": "Te has quedado pegado a la herradura. No hay forma de golpear, pero la voz sigue libre para recitar.",
	},
	StatusEffects.Id.ADHERIDO: {   # Adherencia: tu turno empieza a su lado: mueves la mitad, como el hielo
		"id": StatusEffects.Id.ADHERIDO, "nombre": "Adherido", "icono": "📎", "color": Color(0.6, 0.62, 0.68),
		"turns": 1, "mov_mult": StatusEffects.CONGELACION_MOV, "debuff": true,
		"descripcion": "Tan cerca del imán, cada paso cuesta el doble.",
	},
	StatusEffects.Id.LIMADURAS: {   # cada golpe que encaja se le pegan; la Embestida imantada las gasta
		"id": StatusEffects.Id.LIMADURAS, "nombre": "Limaduras", "icono": "⚙", "color": Color(0.58, 0.61, 0.67),
		"turns": 999, "stack_mode": "merge", "max_stacks": 5, "def_mult": 1.03,
		"descripcion": "Cada golpe le deja más hierro encima. Las suelta todas de golpe en su Embestida.",
	},
	StatusEffects.Id.EN_VUELO: {   # subido para el Picado: no se le puede elegir; un area lo baja
		"id": StatusEffects.Id.EN_VUELO, "nombre": "En el aire", "icono": "🪽", "color": Color(0.3, 0.66, 0.52),
		"turns": 999,
		"descripcion": "Demasiado alto para alcanzarlo. Solo un golpe de área lo baja de ahí.",
	},
	# LOS MUTANTES DEL CIEMPIES (05/11; numeros provisionales).
	StatusEffects.Id.UNA_CABEZA: {   # Dos mentes: un aturdimiento solo duerme una cabeza; la otra sigue (Combatant._dormir_cabezas)
		"id": StatusEffects.Id.UNA_CABEZA, "nombre": "Una cabeza aturdida", "icono": "💤", "color": Color(1.0, 0.9, 0.3),
		"turns": 1,
		"descripcion": "Una de sus cabezas no se entera de nada. La otra, sí. Hace falta aturdir las dos.",
	},
	StatusEffects.Id.INFECTADO: {   # (09/11) las Esporas de infeccion del Aventurero florecido (memoria miconido-mutante)
		"id": StatusEffects.Id.INFECTADO, "nombre": "Infectado", "icono": "🦠", "color": Color(0.9, 0.5, 0.15),
		"turns": 3,
		"descripcion": "Lleva esporas dentro. No duele, de momento. Si cae con ellas encima, algo le sale por la espalda y se levanta en el bando del hongo.",
	},
	StatusEffects.Id.FLORECIDO: {   # (09/11) cayo Infectado y se ha levantado con hongos (CombatPantalla._florecer). Para siempre.
		"id": StatusEffects.Id.FLORECIDO, "nombre": "Florecido", "icono": "🌿", "color": Color(0.9, 0.5, 0.15),
		"turns": 999,
		"descripcion": "Ya cayó una vez. Lo que lo mueve ahora no es suyo: le brotan setas por los hombros y no deja botín. Si vuelve a caer, se queda en el suelo.",
	},
	StatusEffects.Id.ORBITA: {   # el Iman errante, con alguien Imantado
		"id": StatusEffects.Id.ORBITA, "nombre": "Órbita", "icono": "🪐", "color": Color(0.8, 0.19, 0.13),
		"turns": 999, "spd_mult": 1.25,
		"descripcion": "Tiene a alguien pegado al imán y no piensa dejarlo: va más rápido y sus golpes a ese no se esquivan.",
	},
	StatusEffects.Id.CORAZA_IMAN: {   # la Coraza imantada: no le mueven
		"id": StatusEffects.Id.CORAZA_IMAN, "nombre": "Coraza imantada", "icono": "🔩", "color": Color(0.34, 0.37, 0.43),
		"turns": 3,
		"descripcion": "Clavado al suelo por su propio imán: no hay empujón que lo mueva.",
	},
	StatusEffects.Id.ELITROS: {   # los Elitros cerrados del Saeta
		"id": StatusEffects.Id.ELITROS, "nombre": "Élitros cerrados", "icono": "🪶", "color": Color(0.3, 0.66, 0.52),
		"turns": 3, "evade_flat": 0.25,
		"descripcion": "Cerrado como una bala: acertarle es cosa de suerte.",
	},
	# EL FRIO (12/11): es la Congelacion de antes con su nombre nuevo (el Id se queda: viaja por red y esta en los .tres).
	# Lo que deja el hielo; con Mojado encima, el hielo no te enfria, te CONGELA (CONGELADO, CombatEfectos._reacciones).
	StatusEffects.Id.CONGELACION: {
		"id": StatusEffects.Id.CONGELACION, "nombre": "Frío", "icono": "❄", "color": Color(0.6, 0.85, 1.0),
		"turns": 1, "mov_mult": StatusEffects.CONGELACION_MOV,
		"debuff": true,
		"descripcion": "Escarcha en las piernas: este turno solo te da para la mitad del camino. El fuego la derrite.",
	},
	# CONGELADO (12/11, la tabla de reacciones del 10/11): Mojado + un golpe de Hielo. Pierdes el turno entero; un golpe
	# fisico lo rompe (+50 % y te suelta), el rayo lo revienta en esquirlas a los de al lado y el fuego lo derrite (te deja
	# Mojado). (05/12) Va por su barra de control, como los demas: 3 cargas por golpe de hielo sobre mojado.
	StatusEffects.Id.CONGELADO: {
		"id": StatusEffects.Id.CONGELADO, "nombre": "Congelado", "icono": "🧊", "color": Color(0.55, 0.8, 1.0),
		"turns": 1, "is_stun": true,
		"debuff": true,
		"descripcion": "Metido en un bloque de hielo: pierde el turno entero. Un golpe físico lo rompe y le pega más; el rayo lo revienta en esquirlas contra los de al lado y el fuego lo derrite.",
	},

	# LAS PASIVAS QUE SE VEN (12/11, el jefe: "en la ficha del enemigo al inspeccionarlo... como buff permanente e
	# indisipable, para que se vea visualmente"). Las pone su mutacion al nacer (MutacionData.pasivas_visibles): no se
	# gastan con los turnos ("pasiva": true, ver Combatant.tick_statuses), salen con "∞" y NO SE PUEDEN DISIPAR (ver
	# se_puede_disipar: lo que algun dia quite buffs tiene que preguntarlo). Lo que hacen lo hace su campo del Combatant
	# (aqui resiste_magia); el estado es el cartel. Al golpearlo, su nombre sale encima (CombatReacciones.PASIVA).
	StatusEffects.Id.OJOS_INSOMNES: {
		"id": StatusEffects.Id.OJOS_INSOMNES, "nombre": "Ojos en vela", "icono": "👁", "color": Color(0.92, 0.24, 0.2),
		"pasiva": true, "turns": 999, "menos_magia": true,
		"descripcion": "Tiene más ojos que alas y ninguno se cierra.",
	},
	# (18/11, los mutantes de la CHUPASIMAS) sus dos pasivas, a la vista como la de la Insomne. "texto_portador": su texto
	# sale de los numeros de QUIEN la lleva (Combatant.costra_* / la sed de mana), que se los dio su mutacion: el estado
	# solo guarda una magnitud y estas tienen varias (ver Instance.resumen).
	StatusEffects.Id.COSTRA_SANGRE: {
		"id": StatusEffects.Id.COSTRA_SANGRE, "nombre": "Costra de sangre", "icono": "🧫", "color": Color(0.62, 0.18, 0.16),
		"pasiva": true, "turns": 999, "texto_portador": true,
		"descripcion": "Lo que se bebe no le alimenta: se le cuaja encima.",
	},
	StatusEffects.Id.SED_MANA: {
		"id": StatusEffects.Id.SED_MANA, "nombre": "Sed de maná", "icono": "🫦", "color": Color(0.33, 0.6, 1.0),
		"pasiva": true, "turns": 999, "texto_portador": true,
		"descripcion": "Huele el maná. Al que más lleva, antes le encuentra.",
	},
	# (18/11, los mutantes del CHILLON) A OSCURAS: el Chillido de oscuridad te deja el farolillo AL MINIMO
	# (Vision.RADIO_MINIMO; ver Game.estados_mapa.a_oscuras). Fuera del combate sigue 'seg_fuera' s por cada turno que le quedaba, y al
	# acabar la pelea pasa a TODO el grupo con lo del que mas le quedaba (Game.estados_mapa.a_oscuras_seg, el reloj del grupo).
	StatusEffects.Id.A_OSCURAS: {
		"id": StatusEffects.Id.A_OSCURAS, "nombre": "A oscuras", "icono": "🏮", "color": Color(0.32, 0.34, 0.52),
		"turns": 2, "debuff": true, "apaga_luz": true, "seg_fuera": 30.0,
		"descripcion": "Lo que alumbraba sigue encendido, pero ya no llega a ningún sitio.",
	},
	# Sus pasivas, a la vista como las de la chupasimas (con los numeros de quien la tiene).
	StatusEffects.Id.BEBE_LUZ: {
		"id": StatusEffects.Id.BEBE_LUZ, "nombre": "Bebe la luz", "icono": "🌘", "color": Color(0.85, 0.75, 0.35),
		"pasiva": true, "turns": 999, "texto_portador": true,
		"descripcion": "Cuanto más oscuro está todo, más deprisa va.",
	},
	StatusEffects.Id.RACIMO: {
		"id": StatusEffects.Id.RACIMO, "nombre": "Racimo", "icono": "🍇", "color": Color(0.35, 0.33, 0.4),
		"pasiva": true, "turns": 999, "texto_portador": true,
		"descripcion": "Para llegar a la del centro hay que apartar a todas las demás.",
	},
	# (20/11, los mutantes del ACECHADOR) PACIENCIA DEL CAZADOR, a la vista como las de antes (los numeros, de quien la
	# tiene: Combatant.paciencia_*). Lo que hace lo hacen CombatEnemigos (fin_de_turno y el golpe) y Combatant.
	StatusEffects.Id.PACIENCIA: {
		"id": StatusEffects.Id.PACIENCIA, "nombre": "Paciencia del cazador", "icono": "🐺", "color": Color(0.85, 0.55, 0.2),
		"pasiva": true, "turns": 999, "texto_portador": true,
		"descripcion": "No tiene prisa. Tú tampoco deberías, pero la tienes.",
	},
	# (20/11, el Cazador lunar) LA MARCA DE LA LUNA (su habilidad, 3 turnos, recarga 4): cada ataque suyo que acierta al
	# marcado le da +1 a la Paciencia (CombatEnemigos.fin_de_turno; antes no la vaciaba y estaba rota, decision del jefe). Y sus otras dos pasivas a la vista: FASES DE
	# LA LUNA (la magnitud = la fase de este turno, 0 nueva .. 3 menguante) y LUZ DE LUNA.
	StatusEffects.Id.MARCA_LUNA: {
		"id": StatusEffects.Id.MARCA_LUNA, "nombre": "Marca de la luna", "icono": "🌙", "color": Color(0.75, 0.8, 1.0),
		"turns": 3, "debuff": true,
		"descripcion": "Una lunita encima. Bonita. Significa que algo te ha elegido.",
	},
	StatusEffects.Id.FASES_LUNA: {
		"id": StatusEffects.Id.FASES_LUNA, "nombre": "Fases de la luna", "icono": "🌗", "color": Color(0.6, 0.65, 0.9),
		"pasiva": true, "turns": 999, "texto_portador": true,
		"descripcion": "Cada noche es una luna distinta. Cada luna, un cazador distinto.",
	},
	StatusEffects.Id.LUZ_LUNA: {
		"id": StatusEffects.Id.LUZ_LUNA, "nombre": "Luz de luna", "icono": "🌕", "color": Color(0.85, 0.9, 1.0),
		"pasiva": true, "turns": 999, "texto_portador": true,
		"descripcion": "La luz que a otros les quema, a este le sienta de maravilla.",
	},
	# (20/11) EL SET NOCHE DE LUNA (runas del acechador): la fase de ESTE turno del portador va en su magnitud (0 nueva .. 3
	# menguante; CombatEnemigos.fase_de_luna_runa) y su chip enseña la lunita de esa fase (clave_icono_de). Dura la pelea.
	StatusEffects.Id.NOCHE_LUNA: {
		"id": StatusEffects.Id.NOCHE_LUNA, "nombre": "Noche de luna", "icono": "🌌", "color": Color(0.62, 0.66, 0.95),
		"turns": 999, "de_la_pelea": true, "texto_portador": true,
		"descripcion": "Lleva puesta la noche. Cada vez que le toca, la luna es otra.",
	},
	# (25/11, Fintas del estoque: LEER LA GUARDIA) cada golpe que acierta le quita un poco de esquiva; se acumula hasta 3.
	# El icono en pixel va con la lamina de iconos del estoque.
	StatusEffects.Id.GUARDIA_LEIDA: {
		"id": StatusEffects.Id.GUARDIA_LEIDA, "nombre": "Guardia leída", "icono": "📖", "color": Color(0.85, 0.75, 0.45),
		"turns": 2, "stack_mode": "merge", "max_stacks": 3, "evade_flat": -0.05, "debuff": true,
		"descripcion": "Ya le has visto cómo se mueve. Lo siguiente entra.",
	},
	# (25/11, el jefe) LAS CAPAS DE ESQUIVA: si el golpe pasa tu esquiva normal, se vuelve a tirar con cada capa que lleves
	# (la de la guardia, la de este estado...). Su capa vale la ESCALA con la que se pone (0,2 = 20 %): Esquiva en el paso,
	# Bailar esquivando. El icono en pixel va con la lamina del estoque.
	StatusEffects.Id.ESQUIVO: {
		"id": StatusEffects.Id.ESQUIVO, "nombre": "Esquivo", "icono": "🤸", "color": Color(0.7, 0.92, 0.85),
		"turns": 1, "capa_esquiva": 1.0,
		"descripcion": "Aunque te alcancen, todavía te da tiempo a apartarte.",
	},
	# (25/11, En guardia: PACIENCIA) cada golpe que esquivas en guardia, +10 % a tu ataque (hasta 3); se gasta cuando una accion
	# tuya golpea a alguien (CombatPantalla._tras_accion_jugador_varios). Icono en pixel con la lamina del estoque.
	StatusEffects.Id.AL_ACECHO: {
		"id": StatusEffects.Id.AL_ACECHO, "nombre": "Al acecho", "icono": "🐾", "color": Color(0.95, 0.6, 0.35),
		"turns": 3, "stack_mode": "merge", "max_stacks": 3, "atk_mult": 1.1,
		"descripcion": "Cada golpe que no te ha tocado te ha enseñado dónde devolverlo.",
	},
	# (26/11, espada corta: Doble tajo) FURIA DE FILO: por cada enemigo de mas que pilla el Doble tajo, una carga; cada una +5 %
	# de ataque, hasta 4, 2 turnos.
	StatusEffects.Id.FURIA_FILO: {
		"id": StatusEffects.Id.FURIA_FILO, "nombre": "Furia de filo", "icono": "🌪", "color": Color(0.85, 0.85, 0.95),
		"turns": 2, "stack_mode": "merge", "max_stacks": 4, "atk_mult": 1.05,
		"descripcion": "Cuantos más tiene delante, más rápido va el filo.",
	},
	# (26/11, el jefe: ESTADOS CON NOMBRE PROPIO, como el "Bait" de HSR) HUECO SEÑALADO, el de Señalar el hueco (espada corta):
	# sustituye a la Marca generica + las notas sueltas que le colgaban los nodos. Lo de los nodos va DENTRO de la instancia
	# (Instance.extras, con_extras) y sale en su ficha (texto_extras). Cuenta como SI MISMO, no como Marca.
	StatusEffects.Id.HUECO_SENALADO: {
		"id": StatusEffects.Id.HUECO_SENALADO, "nombre": "Hueco señalado", "icono": "🔍", "color": Color(0.95, 0.5, 0.3),
		"turns": 3, "dmg_taken_mult": 1.25, "debuff": true, "con_extras": true,
		"descripcion": "Le has enseñado a todos por dónde entra.",
	},
	# (26/11) DESJARRETADO, el de Corte de tendones: el Lento y la Herida profunda que ponia, en UNO (y lo de sus nodos dentro).
	StatusEffects.Id.DESJARRETADO: {
		"id": StatusEffects.Id.DESJARRETADO, "nombre": "Desjarretado", "icono": "🦵", "color": Color(0.8, 0.3, 0.35),
		"turns": 3, "spd_mult": 0.75, "heal_recv_mult": 0.5, "debuff": true, "con_extras": true,
		"descripcion": "Le han cortado lo que lo sostiene y lo que lo repara.",
	},
	# (26/11) NERVIO TOCADO, el de Punzada al nervio: el Debil y el Lento que ponia, en UNO. Cada nodo le cambia la fuerza de
	# UNO de sus dos stats (extras "m_atk_mult" / "m_spd_mult", ver Instance._stat_mult).
	StatusEffects.Id.NERVIO_TOCADO: {
		"id": StatusEffects.Id.NERVIO_TOCADO, "nombre": "Nervio tocado", "icono": "🧠", "color": Color(0.95, 0.85, 0.4),
		"turns": 3, "atk_mult": 0.80, "spd_mult": 0.75, "debuff": true, "con_extras": true,
		"descripcion": "Ni pega igual ni llega a tiempo.",
	},
	# (26/11) VELO DE HUMO, el de Desaparecer: el Sigilo que ponia ("oculta": cuenta como estar oculto, Combatant.en_sigilo) y,
	# dentro, lo de sus nodos (Pies en la niebla, Recarga en las sombras, Salir de las sombras: Combatant.sigilo).
	StatusEffects.Id.VELO_HUMO: {
		"id": StatusEffects.Id.VELO_HUMO, "nombre": "Velo de humo", "icono": "🌁", "color": Color(0.45, 0.5, 0.6),
		"turns": 3, "aggro_mult": 0.35, "oculta": true, "con_extras": true,
		"descripcion": "Entre el humo, nadie sabe dónde mirar.",
	},
	# (26/11) LAS PRISAS CON NOMBRE PROPIO: la Presteza que ponian Paso ligero, Danza de acero y Cambio de ritmo, cada una con
	# su nombre (la misma velocidad; Presteza mayor la sube con efectos_mult_de). La capa de esquiva de sus nodos sigue siendo
	# el Esquivo aparte (dura 1 turno, ellas 2-3).
	StatusEffects.Id.PIES_LIGEROS: {
		"id": StatusEffects.Id.PIES_LIGEROS, "nombre": "Pies ligeros", "icono": "👟", "color": Color(0.5, 0.9, 0.95),
		"turns": 3, "spd_mult": 1.25, "con_extras": true,
		"descripcion": "Los pies llegan antes que la idea.",
	},
	StatusEffects.Id.COMPAS: {
		"id": StatusEffects.Id.COMPAS, "nombre": "Compás", "icono": "🎼", "color": Color(0.75, 0.85, 1.0),
		"turns": 2, "spd_mult": 1.25, "con_extras": true,
		"descripcion": "El cuerpo sigue bailando aunque la música haya parado.",
	},
	StatusEffects.Id.A_CONTRATIEMPO: {
		"id": StatusEffects.Id.A_CONTRATIEMPO, "nombre": "A contratiempo", "icono": "🥁", "color": Color(0.95, 0.75, 0.45),
		"turns": 2, "spd_mult": 1.25, "con_extras": true,
		"descripcion": "Rompes el compás y el siguiente paso llega antes de tiempo.",
	},
	# (27/11, el jefe) GUARDIA DEL BUEY, la postura de la espada larga A DOS MANOS: la hoja arriba y todo el peso detras. Su
	# siguiente habilidad (o el basico) sale en su FORMA DEL BUEY (AbilityData.forma_buey) y se gasta (un uso). Mientras la
	# tiene, recibe mas daño. Lo de sus nodos va dentro (con_extras).
	StatusEffects.Id.GUARDIA_BUEY: {
		"id": StatusEffects.Id.GUARDIA_BUEY, "nombre": "Guardia del buey", "icono": "🐂", "color": Color(0.9, 0.7, 0.45),
		"turns": 3, "usos": 1, "dmg_taken_mult": 1.2, "con_extras": true,
		"descripcion": "La hoja arriba y todo el peso detrás: lo siguiente que hagas sale de otra manera.",
	},
	# (27/11, espada larga) LOS ESTADOS CON NOMBRE DE SUS ARBOLES. JURAMENTO (Voto de guardia, el jefe le puso el nombre): la
	# defensa del Baluarte y, dentro, lo de sus nodos (Firmes, Aguante, Piel de hierro... ver Combatant).
	StatusEffects.Id.JURAMENTO: {
		"id": StatusEffects.Id.JURAMENTO, "nombre": "Juramento", "icono": "🧾", "color": Color(0.6, 0.75, 0.95),
		"turns": 3, "def_mult": 1.25, "con_extras": true,
		"descripcion": "Por aquí no pasa nadie.",
	},
	# VOZ DE MANDO (el jefe: "un buff llamado Voz de mando que lo hace todo"): la velocidad de la Presteza y lo de sus nodos.
	StatusEffects.Id.VOZ_MANDO: {
		"id": StatusEffects.Id.VOZ_MANDO, "nombre": "Voz de mando", "icono": "📣", "color": Color(0.95, 0.8, 0.4),
		"turns": 3, "spd_mult": 1.25, "con_extras": true,
		"descripcion": "Una orden corta y clara: los pies se mueven antes que la idea.",
	},
	# GRITO DE VICTORIA (Tajo pesado, escudo): al derribar, todo el grupo; mas ataque y mas daño magico.
	StatusEffects.Id.GRITO_VICTORIA: {
		"id": StatusEffects.Id.GRITO_VICTORIA, "nombre": "Grito de victoria", "icono": "🙌", "color": Color(1.0, 0.7, 0.35),
		"turns": 2, "atk_mult": 1.10, "spell_dmg_mult": 1.10,
		"descripcion": "Uno menos, y todos lo celebran con la hoja.",
	},
	# DESARMADO (Tajo desarmante, nodo del nivel 5): no puede usar sus habilidades de arma (las magicas, si).
	StatusEffects.Id.DESARMADO: {
		"id": StatusEffects.Id.DESARMADO, "nombre": "Desarmado", "icono": "🫳", "color": Color(0.75, 0.75, 0.8),
		"turns": 2, "desarmado": true, "debuff": true,
		"descripcion": "El arma, en el suelo. Las manos, vacías.",
	},
	# GUARDIA VENCIDA (Tajo desarmante; el nombre lo eligio el jefe el 30/11): el Debil que ponia, con nombre, y lo de sus nodos.
	StatusEffects.Id.GUARDIA_VENCIDA: {
		"id": StatusEffects.Id.GUARDIA_VENCIDA, "nombre": "Guardia vencida", "icono": "🥀", "color": Color(0.75, 0.6, 0.5),
		"turns": 3, "atk_mult": 0.80, "debuff": true, "con_extras": true,
		"descripcion": "El golpe sale, pero sale sin nadie detrás.",
	},
	# (27/11) SEGUNDO ALIENTO (Todo el peso, Tajo pesado a dos manos): tras echar todo el peso, recupera mas energia.
	StatusEffects.Id.SEGUNDO_ALIENTO: {
		"id": StatusEffects.Id.SEGUNDO_ALIENTO, "nombre": "Segundo aliento", "icono": "🌬", "color": Color(0.7, 0.9, 0.85),
		"turns": 2, "energia_regen_mult": 1.2,
		"descripcion": "Lo has dado todo; el aire vuelve más deprisa.",
	},
	# (30/11, escudo pequeño: ATAR LA HOJA, facultad del boton Defender) el que te pega y le paras se queda con la hoja
	# trabada en tu escudo: -20 % de ataque 1 turno. Estado con nombre propio (regla del jefe, como el Hueco señalado).
	# (30/11, escudo normal: COBERTURA) AL ABRIGO: el de la Cobertura, con nombre propio (regla del jefe): la defensa del
	# Baluarte y lo de su arbol dentro (cargas que paran, cura, energia...). Ver AbilityData.extras_de_estado.
	# (30/11, escudo normal: Escolta, nodo Juramento de escolta) si cae a quien escoltabas: +30 % de ataque 3 turnos.
	# (30/11, escudo grande: MURO, nodo Coraza de muro) por CARGAS: cada golpe que encaja quien cubre gasta una y le entra un %
	# menos (extras: el %, los pinchos, rehacer). Los turnos, los del Muro.
	# (30/11, escudo grande: PROVOCACION, rama del DUELO) el retado: solo puede ir a por quien le reto (eso ya lo hace la
	# provocacion). Dentro, lo de sus nodos: Entre tu y yo (quien le reto le pega mas), Mirada de reto (pega menos).
	# (01/12, la maza) DERRIBADO: en el suelo, boca abajo y con las patas que no le sostienen. NO quita el turno: se levanta
	# al llegarle (dura hasta su turno), pero al caer pierde la mitad de su barra y la habilidad que preparaba, y mientras
	# esta en el suelo todo le entra POR LA ESPALDA. Va por su barra de control (3/4/5/6). Los sin piernas, inmunes.
	StatusEffects.Id.DERRIBADO: {
		"id": StatusEffects.Id.DERRIBADO, "nombre": "Derribado", "icono": "🛐", "color": Color(0.9, 0.55, 0.25),
		"turns": 1, "debuff": true, "derriba": true,
		"descripcion": "Las piernas dicen basta y el suelo sube a recibirle. Se levantará, pero no ahora.",
	},
	# (01/12, la maza) COJERA: lo que rompe el Rompepiernas, roto se queda. Cada carga -5 % de velocidad, hasta 3, y no se va en
	# toda la pelea (ni se cura).
	StatusEffects.Id.COJERA: {
		"id": StatusEffects.Id.COJERA, "nombre": "Cojera", "icono": "🦯", "color": Color(0.75, 0.5, 0.35),
		"turns": 999, "debuff": true, "stack_mode": "merge", "max_stacks": 3, "spd_mult": 0.95, "no_se_limpia": true,
		"de_la_pelea": true,
		"descripcion": "Esa pierna ya no va a volver a ser la misma. Por lo menos hoy.",
	},
	# (03/12, ARCO y BALLESTA; memorias arboles-arco y arboles-ballesta; las reglas, en scripts/ui/combat_tiro.gd)
	# FLECHAS CLAVADAS: cada flecha de arco que entra se queda en el enemigo (hasta 5, las de todos los arqueros, toda la pelea).
	# Solas no hacen nada: las aprovechan nodos del arco.
	StatusEffects.Id.FLECHAS_CLAVADAS: {
		"id": StatusEffects.Id.FLECHAS_CLAVADAS, "nombre": "Flechas clavadas", "icono": "📌", "color": Color(0.85, 0.75, 0.55),
		"turns": 999, "stack_mode": "merge", "max_stacks": 5, "no_se_limpia": true, "de_la_pelea": true,
		"descripcion": "Las plumas asoman. No parece que le hagan mucho, de momento.",
	},
	# CORAZA ABIERTA (virotes de ballesta): cada carga, menos defensa contra todos.
	StatusEffects.Id.CORAZA_ABIERTA: {
		"id": StatusEffects.Id.CORAZA_ABIERTA, "nombre": "Coraza abierta", "icono": "🕳", "color": Color(0.9, 0.5, 0.35),
		"turns": 3, "stack_mode": "merge", "max_stacks": 3, "def_mult": 0.90, "debuff": true,
		"descripcion": "Por ahí entraba un virote. Ahora entra lo que sea.",
	},
	# DETONADOR (Virote de clavo): estalla con el siguiente golpe que reciba, de quien sea, o al acabarse.
	StatusEffects.Id.DETONADOR: {
		"id": StatusEffects.Id.DETONADOR, "nombre": "Detonador", "icono": "🧨", "color": Color(1.0, 0.6, 0.25),
		"turns": 3, "debuff": true, "con_extras": true,
		"descripcion": "Lleva un virote clavado que no para de sisear. Mejor no estar cerca.",
	},
	# PRESA (Flecha clavadora): cuando un compañero de quien la marcó le golpea, quien la marcó le suelta otra flecha.
	StatusEffects.Id.PRESA: {
		"id": StatusEffects.Id.PRESA, "nombre": "Presa", "icono": "🦌", "color": Color(0.8, 0.85, 0.45),
		"turns": 3, "usos": 4, "debuff": true, "con_extras": true,
		"descripcion": "Alguien lo tiene en el punto de mira y no piensa soltarlo.",
	},
	# A LA VISTA (Lluvia de flechas: Os ven el bulto)
	StatusEffects.Id.A_LA_VISTA: {
		"id": StatusEffects.Id.A_LA_VISTA, "nombre": "A la vista", "icono": "🔦", "color": Color(0.95, 0.85, 0.5),
		"turns": 2, "debuff": true, "con_extras": true,
		"descripcion": "Agachado bajo las flechas se le ve todo lo que no tapa.",
	},
	# SEÑALADO (Disparo cargado: Todos lo ven): mientras quien le apunta carga.
	StatusEffects.Id.SENALADO: {
		"id": StatusEffects.Id.SENALADO, "nombre": "Señalado", "icono": "👉", "color": Color(0.95, 0.6, 0.35),
		"turns": 2, "debuff": true, "con_extras": true,
		"descripcion": "La flecha aún no ha salido y ya sabe todo el mundo adónde va.",
	},
	# GARFIOS (Virote de clavo: Moverse va a doler): mientras sangre, moverse (o que le muevan) le cuesta un golpe.
	# (07/12) EL SELLO ARCANO del Pulso menor (Nv5): la corona de runas. Cada golpe de quien sea le pone una (una por turno);
	# con las 5, el siguiente estalla a todos los de alrededor (scripts/ui/magia/sello_pulso.gd; dibujo, corona_runas.gd).
	StatusEffects.Id.SELLO_ARCANO: {
		"id": StatusEffects.Id.SELLO_ARCANO, "nombre": "Sello arcano", "icono": "🔯", "color": Color(0.66, 0.46, 1.0),
		"turns": 999, "debuff": true, "con_extras": true, "de_la_pelea": true,
		"descripcion": "Una corona de runas que se va llenando con cada golpe. Cuando está entera, el siguiente la revienta.",
	},
	# (10/12) FUERZA ROBADA (Debilidad: Lo que pierde, lo ganas): el que pega a un maldito se queda con algo de su fuerza.
	# Su icono (el brazo con la fuerza violeta que le llega), aprobado por el jefe (tools/iconos_magias_buffs.py).
	StatusEffects.Id.FUERZA_ROBADA: {
		"id": StatusEffects.Id.FUERZA_ROBADA, "nombre": "Fuerza robada", "icono": "😤", "color": Color(0.75, 0.55, 0.9),
		"turns": 2, "stack_mode": "merge", "max_stacks": 3, "atk_mult": 1.05,
		"descripcion": "Lo que el maldito pierde, se lo queda el que le pega.",
	},
	# (11/12, Manto de brasas: La hoguera no arde) HOGUERA: a quien lleva el manto e intentan quemar, el fuego le da fuerza.
	StatusEffects.Id.HOGUERA: {
		"id": StatusEffects.Id.HOGUERA, "nombre": "Hoguera", "icono": "🔥", "color": Color(1.0, 0.55, 0.15),
		"turns": 2, "stack_mode": "merge", "max_stacks": 1, "atk_mult": 1.10,
		"descripcion": "Soy la hoguera, y la hoguera no arde: el fuego que le echan le aviva.",
	},
	# (12/12, Manto umbrio: Pacto) PACTO: ha caido, pero la sombra le sostiene unos turnos (nodos_umbrio). Lo pone y lo quita
	# nodos_umbrio: es para que SE VEA (viaja con los estados) y para la ficha.
	# (13/12, Shock termico: Cristal) el que sufre el shock queda cristalizado: el siguiente golpe que recibe, de quien sea, le
	# hace el doble y rompe el cristal (scripts/core/combatant/cristal.gd, desde Combatant.take_damage).
	StatusEffects.Id.CRISTAL: {
		"id": StatusEffects.Id.CRISTAL, "nombre": "Cristal", "icono": "💎", "color": Color(0.7, 0.9, 1.0),
		"turns": 1, "cristal": true, "debuff": true,   # se gasta al empezar su turno (tick_statuses)
		"descripcion": "Lo caliente y lo frío lo han dejado como el vidrio: el próximo golpe lo parte.",
	},
	StatusEffects.Id.PACTO: {
		"id": StatusEffects.Id.PACTO, "nombre": "Pacto", "icono": "🌑", "color": Color(0.55, 0.35, 0.8),
		"turns": 999, "stack_mode": "merge", "max_stacks": 1, "de_la_pelea": true,
		"descripcion": "Ha caído, pero la sombra todavía no le suelta. Si nadie le cura a tiempo, se lo lleva.",
	},
	StatusEffects.Id.GARFIOS: {
		"id": StatusEffects.Id.GARFIOS, "nombre": "Garfios", "icono": "🪝", "color": Color(0.85, 0.3, 0.3),
		"turns": 999, "debuff": true, "con_extras": true, "de_la_pelea": true,
		"descripcion": "La punta tiene garfios y los garfios tienen opinión: quieto.",
	},
	StatusEffects.Id.RETADO: {
		"id": StatusEffects.Id.RETADO, "nombre": "Retado", "icono": "🥊", "color": Color(0.9, 0.55, 0.3),
		"turns": 2, "debuff": true, "con_extras": true,
		"descripcion": "Le han señalado con el escudo. Ya no ve a nadie más.",
	},
	StatusEffects.Id.CORAZA_ALZADA: {
		"id": StatusEffects.Id.CORAZA_ALZADA, "nombre": "Coraza alzada", "icono": "🧱", "color": Color(0.75, 0.75, 0.8),
		"turns": 3, "usos": 3, "con_extras": true,
		"descripcion": "Placa sobre placa, delante de los tuyos. Cada golpe arranca una.",
	},
	StatusEffects.Id.PROMESA_ROTA: {
		"id": StatusEffects.Id.PROMESA_ROTA, "nombre": "Promesa rota", "icono": "💔", "color": Color(0.9, 0.4, 0.45),
		"turns": 3, "atk_mult": 1.30,
		"descripcion": "Juraste que no le pasaría nada. Alguien va a pagarlo.",
	},
	StatusEffects.Id.AL_ABRIGO: {
		"id": StatusEffects.Id.AL_ABRIGO, "nombre": "Al abrigo", "icono": "⛺", "color": Color(0.6, 0.78, 0.95),
		"turns": 3, "def_mult": 1.25, "con_extras": true,
		"descripcion": "Detrás del escudo de otro cabe uno más. No para los golpes, pero los parte.",
	},
	StatusEffects.Id.HOJA_TRABADA: {
		"id": StatusEffects.Id.HOJA_TRABADA, "nombre": "Hoja trabada", "icono": "🔗", "color": Color(0.75, 0.55, 0.85),
		"turns": 1, "atk_mult": 0.80, "debuff": true,
		"descripcion": "El arma se le ha quedado enganchada en el borde del escudo. Pega sin fuerza.",
	},

	# EL SET CONCENTRACION (12/11, el de la Polilla insomne): cada frase bien recitada le pone una carga (hasta el tope del
	# set) y fallar una se las quita todas (CombatMagia). Cada carga, + el daño magico que diga el set (mult_override). Dura
	# la pelea: no se gasta por turnos y no sale de ella ("de_la_pelea").
	StatusEffects.Id.CONCENTRACION: {
		"id": StatusEffects.Id.CONCENTRACION, "nombre": "Concentración", "icono": "🕯", "color": Color(0.95, 0.42, 0.36),
		"turns": 999, "stack_mode": "merge", "max_stacks": 99, "spell_dmg_mult": 1.04, "de_la_pelea": true,
		"descripcion": "Cada frase bien dicha le afina la voz. Una mal dicha, y vuelta a empezar.",
	},
	StatusEffects.Id.RESCOLDO: {
		"id": StatusEffects.Id.RESCOLDO, "nombre": "Rescoldo", "icono": "🪵", "color": Color(0.85, 0.45, 0.25),
		"dot": true, "turns": 3, "dot_default": 3.0,
		"stack_mode": "brasas", "max_stacks": StatusEffects.BRASAS_MAX,
		"precision_flat": -0.08,
		"debuff": true,
		"descripcion": "Brasas y ceniza en la cara: quema poco pero no se va, y con los ojos llenos de ceniza fallas más.",
	},

	# --- PLATOS DE COCINA (KAN-119) ---------------------------------------------------
	# Buffs LARGOS (PLATO_TURNOS = 20 min de mapa) que se comen en el pueblo o abajo. Tres cosas
	# los separan del resto del catalogo:
	#   - "familia": "plato"  -> EXCLUSION MUTUA: comer uno se lleva por delante al anterior.
	#     Solo un plato activo por persona (lo resuelve Combatant.apply_status).
	#   - "tiempo_real": true -> la UI pinta mm:ss en vez de "240t". Es solo de DISPLAY: los
	#     turnos son los mismos, lo unico que cambia es como se leen.
	#   - "hab_mult"          -> suben la HABILIDAD BASE (Fuerza/Resistencia/Agilidad/Magia), no
	#     la stat derivada. Es a proposito: un +10% de Fuerza mueve ataque Y aturdir Y capacidad,
	#     como si hubieras entrenado, en vez de ser un +10% pegado al daño final.
	# Lo que NO puede llevar un plato: 'hp_mult' ni claves de cura por turno ('heal'/'mana_heal'),
	# porque StatusEffects._TInstancias.estados_que_salen los deja fuera de la pelea y el plato tiene que salir.
	StatusEffects.Id.PLATO_GUARDIA: {
		"id": StatusEffects.Id.PLATO_GUARDIA, "nombre": "Aguante", "icono": "🍲", "color": Color(0.55, 0.7, 0.95),
		"turns": StatusEffects.PLATO_TURNOS, "familia": "plato", "tiempo_real": true,
		"hab_mult": {"resistencia": 1.10}, "dmg_taken_mult": 0.95,
		"descripcion": "Comida de verdad, de la que se queda en el cuerpo. Aguantas lo que te echen.",
	},
	StatusEffects.Id.PLATO_BRIO: {
		"id": StatusEffects.Id.PLATO_BRIO, "nombre": "Reflejos", "icono": "🥗", "color": Color(0.5, 0.9, 0.8),
		"turns": StatusEffects.PLATO_TURNOS, "familia": "plato", "tiempo_real": true,
		"hab_mult": {"agilidad": 1.10}, "crit_flat": 0.05, "evade_flat": 0.05,
		"descripcion": "Ligero de estómago y suelto de piernas. Te ves venir los golpes.",
	},
	StatusEffects.Id.PLATO_FURIA: {
		"id": StatusEffects.Id.PLATO_FURIA, "nombre": "Fuerza", "icono": "🍖", "color": Color(0.95, 0.5, 0.3),
		"turns": StatusEffects.PLATO_TURNOS, "familia": "plato", "tiempo_real": true,
		"hab_mult": {"fuerza": 1.10}, "dmg_dealt_mult": 1.05, "mochila_extra": 10.0,
		"descripcion": "Carne y fuego. Pegas con ganas y cargas con más de lo que deberías.",
	},
	StatusEffects.Id.PLATO_ARCANO: {
		"id": StatusEffects.Id.PLATO_ARCANO, "nombre": "Magia", "icono": "🍮", "color": Color(0.7, 0.55, 0.95),
		"turns": StatusEffects.PLATO_TURNOS, "familia": "plato", "tiempo_real": true,
		"hab_mult": {"magia": 1.10}, "mana_coste_mult": 0.95,
		"descripcion": "Sabe raro y se te queda la cabeza clara. Las palabras salen solas.",
	},
	StatusEffects.Id.PLATO_NUCLEO: {
		"id": StatusEffects.Id.PLATO_NUCLEO, "nombre": "Maná", "icono": "🍵", "color": Color(0.45, 0.6, 0.95),
		"turns": StatusEffects.PLATO_TURNOS, "familia": "plato", "tiempo_real": true,
		"mp_kill_mult": 1.25, "mp_regen_mult": 1.20,
		"descripcion": "Caldo largo, de los que reposan. Lo que sueltan los bichos te cunde más.",
	},
	StatusEffects.Id.PLATO_REMEDIO: {
		"id": StatusEffects.Id.PLATO_REMEDIO, "nombre": "Remedios", "icono": "💚", "color": Color(0.5, 0.9, 0.5),
		"turns": StatusEffects.PLATO_TURNOS, "familia": "plato", "tiempo_real": true,
		"heal_recv_mult": 1.15,
		"descripcion": "Pescado y verdura, comida de convaleciente. Las curas te entran mejor.",
	},
	StatusEffects.Id.PLATO_ESTOMAGO: {
		"id": StatusEffects.Id.PLATO_ESTOMAGO, "nombre": "Estómago", "icono": "🧄", "color": Color(0.85, 0.8, 0.5),
		"turns": StatusEffects.PLATO_TURNOS, "familia": "plato", "tiempo_real": true,
		"status_resist_flat": 0.10, "dot_taken_mult": 0.85,
		"descripcion": "Salazón y encurtido. Después de esto, un veneno es casi una merienda.",
	},
	# EL PLATO DE LA SUERTE. El unico que no toca ni tus stats ni la pelea: toca lo que SUELTAN los
	# bichos. Dos efectos distintos a proposito, porque hacen cosas distintas:
	#   - drop_mult   -> tiras mas veces (mas bichos sueltan algo).
	#   - drop_doble_flat -> cuando sale, a veces sale DOBLE (el golpe de suerte que se nota).
	# Uno solo de los dos seria un numero aburrido; los dos juntos hacen que una bajada con este plato
	# se recuerde. Lo lee Game.recolectar._tirar_drop por la cache PersonajeData.estados_drop_*.
	StatusEffects.Id.PLATO_FORTUNA: {
		"id": StatusEffects.Id.PLATO_FORTUNA, "nombre": "Fortuna", "icono": "🍀", "color": Color(0.45, 0.85, 0.5),
		"turns": StatusEffects.PLATO_TURNOS, "familia": "plato", "tiempo_real": true,
		"drop_mult": 1.25, "drop_doble_flat": 0.10,
		"descripcion": "Dicen que la mazmorra se porta mejor con quien baja comido. Nadie lo ha demostrado y todo el mundo lo cumple.",
	},
}
