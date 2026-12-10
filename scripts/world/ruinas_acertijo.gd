# ============================================================
# EL ACERTIJO DE LA NOTA DE LAS RUINAS (10/12, el jefe: "una nota con un acertijo criptico que te dice el orden, pero de
# forma que no sea super obvia"; eligio "criptico pero justo"). Cada cosa tiene sus PISTAS (nunca su nombre) y la frase
# del orden cambia de forma: a veces de primera a ultima, a veces empezando por el medio o por el final. Todo sale de la
# semilla que manda la sala con el orden (scripts/net/red/ruinas_puzle_sala.gd), asi todos leen la misma nota.
# Sin class_name: por preload.
# ============================================================
extends RefCounted

const PISTAS := {
	"antorcha": ["lo que arde sin consumirse", "la llama que nadie aviva", "lo que espanta a la oscuridad"],
	"espada": ["el acero que duerme en la piedra", "el filo que ya nadie empuña", "lo que hirió y ahora calla"],
	"libro": ["la palabra que nadie lee", "el saber cubierto de polvo", "lo que calla entre sus hermanos"],
	"palanquita": ["la mano de hierro del muro", "lo pequeño que mueve lo grande", "el brazo que solo sabe bajar"],
	"sol": ["el que nace con el alba", "el que calienta sin tocar", "el que se esconde cada tarde"],
	"luna": ["la que cambia de cara", "la que vela cuando todos duermen", "la que roba la luz al dia"],
	"ojo": ["el que todo lo mira", "el que nunca parpadea", "el que vigila esta sala"],
}

const FORMAS_3 := [
	"Despierta primero a %s. Después, a %s. Y deja para el final %s.",
	"Antes que nada, %s. Lo último, %s. Entre los dos, %s.",
	"%s va antes que %s, y los dos antes que %s.",
	"Quien empiece por %s y siga por %s sabrá que %s cierra el camino.",
	"Lo último es %s. Lo primero, %s. Lo que queda, en medio: %s.",
]
const FORMAS_2 := [
	"Primero %s; luego, %s.",
	"%s abre lo que %s termina.",
	"No toques %s sin haber tocado antes %s.",
]


# orden: las claves de PISTAS en el orden bueno. Devuelve el texto de la nota.
static func texto(orden: Array, semilla: int) -> String:
	var rng := RandomNumberGenerator.new()
	rng.seed = semilla
	var p: Array = []
	for clave in orden:
		var lista: Array = PISTAS.get(String(clave), ["algo que no se nombra"])
		p.append(lista[rng.randi_range(0, lista.size() - 1)])
	var cuerpo: String
	if p.size() >= 3:
		var f: int = rng.randi_range(0, FORMAS_3.size() - 1)
		match f:
			1:
				cuerpo = FORMAS_3[f] % [p[0], p[2], p[1]]
			2:
				cuerpo = FORMAS_3[f] % [p[0], p[1], p[2]]
			4:
				cuerpo = FORMAS_3[f] % [p[2], p[0], p[1]]
			_:
				cuerpo = FORMAS_3[f] % [p[0], p[1], p[2]]
	elif p.size() == 2:
		var f2: int = rng.randi_range(0, FORMAS_2.size() - 1)
		cuerpo = FORMAS_2[f2] % ([p[1], p[0]] if f2 == 2 else [p[0], p[1]])
	elif p.size() == 1:
		cuerpo = "Solo %s responde." % p[0]
	else:
		cuerpo = ""
	return _mayuscula(cuerpo.replace(" a el ", " al "))


# La nota del modo "a la vez" (las placas con varios encima): sin orden, solo la pista de que hace falta mas de uno.
static func texto_juntos(n: int) -> String:
	var cuantos: Array = ["", "uno", "dos", "tres", "cuatro"]
	return "Lo que un solo peso no mueve, %s lo sostienen a la vez." % (cuantos[n] if n < cuantos.size() else str(n))


# LOS LIBROS: varias estanterias por la ruina, una buena; la nota dice HACIA DONDE esta (la mas a ese lado de todas).
const RUMBOS := {
	"oeste": ["donde muere el sol", "hacia donde se acuesta el día"],
	"este": ["donde nace el sol", "hacia donde despierta el día"],
	"norte": ["bajo la estrella que nunca se mueve", "hacia el frío que no cesa"],
	"sur": ["donde la ruina se hunde más", "hacia el calor de la tierra"],
}
const FORMAS_LIBROS := [
	"Muchos saberes guarda esta casa y solo uno no muerde. Está %s, más allá que los demás.",
	"Los libros mienten todos menos uno. Búscalo %s, más lejos que ningún otro.",
	"Quien saque el saber equivocado sangrará. El verdadero descansa %s.",
]


static func texto_libros(rumbo: String, semilla: int) -> String:
	var rng := RandomNumberGenerator.new()
	rng.seed = semilla
	var pistas: Array = RUMBOS.get(rumbo, ["en algún lugar"])
	var pista: String = pistas[rng.randi_range(0, pistas.size() - 1)]
	return FORMAS_LIBROS[rng.randi_range(0, FORMAS_LIBROS.size() - 1)] % pista


# LAS PALANCAS: la combinacion final, contada desde la izquierda del muro ("donde muere el sol" = el oeste). abajo[j] = la
# j-esima tiene que quedar BAJADA ("duerme"); arriba, "vela".
const ORDINALES := ["la primera", "la segunda", "la tercera", "la cuarta"]


static func texto_palancas(abajo: Array, semilla: int) -> String:
	var rng := RandomNumberGenerator.new()
	rng.seed = semilla
	var partes: PackedStringArray = []
	for j in abajo.size():
		partes.append("%s %s" % [ORDINALES[j], "duerme" if bool(abajo[j]) else "vela"])
	var inicio: Array = ["Las que duermen miran a la tierra; las que velan, al cielo.",
		"Unas velan y otras duermen, y el muro solo escucha a las que están en su sitio."]
	return "%s Contando desde donde muere el sol: %s." % [inicio[rng.randi_range(0, inicio.size() - 1)], ", ".join(partes)]


static func _mayuscula(t: String) -> String:
	return t.substr(0, 1).to_upper() + t.substr(1) if not t.is_empty() else t
