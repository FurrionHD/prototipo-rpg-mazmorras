# ============================================================
# LUZ Y SOMBRA: luz, sombra, luz negra, curacion y eclipse
# (tema de capa_hechizos.gd; llega a la capa por _c)
# ============================================================
extends RefCounted

const Mod = preload("res://scripts/fx/capa_hechizos.gd")

var _c   # la capa que pinta (un Node: no cuenta referencias, no hay circulo)


func _init(capa) -> void:
	_c = capa


# ============================================================
#  LUZ Y OSCURIDAD
#  Los tres son de la MISMA familia visual y por eso van juntos: la luz SALE (puas rectas hacia
#  fuera), la oscuridad ENTRA (tiras curvas que giran hacia el centro), y el Eclipse hace las dos
#  cosas seguidas. Dibujados a partir de las referencias que paso el autor.
# ============================================================

# ESTALLIDO DE LUZ. Puas rectas y muy afiladas saliendo de un nucleo blanco, de largos MUY
# desiguales. Lo que lo hace luz y no una explosion es que las puas son RECTAS y finas como agujas:
# en cuanto se curvan o engordan, se lee como fuego.
func _pintar_luz(e: Dictionary) -> void:
	var b: Vector2 = e["b"]
	var t: float = float(e["t"])
	var rg: float = float(e["r"]) * 3.0
	var sem: float = float(e["semilla"])
	var w: float = clampf(t / (float(e["dur"]) + Mod.COLETA_LUZ), 0.0, 1.0)
	# Sale de golpe y AGUANTA, y solo al final se va de golpe. Con un desvanecido lineal el destello
	# se pasaba media vida a medio gas y se leia como un adorno gris en vez de como luz.
	var vida: float = 1.0 - w * w * w
	var abre: float = minf(1.0, w / 0.22)
	var blanco := Color(1.0, 0.99, 0.94)

	# EL NUCLEO, que es lo que de verdad se lee como "luz".
	_c.draw_circle(b, rg * (0.30 + 0.25 * abre) * vida, Color(blanco.r, blanco.g, blanco.b, vida))
	_c.draw_circle(b, rg * (0.55 + 0.45 * abre) * vida, Color(1.0, 0.94, 0.72, 0.45 * vida))

	# LAS PUAS. Doce, con largos de 0.5 a 1.0 y cada una con su fase, para que no parezca una
	# estrella de plantilla. Se dibujan como triangulos finos y no como lineas: una linea de grosor
	# constante no tiene punta, y la punta es todo.
	var n := 12
	for i in n:
		var ang: float = TAU * float(i) / float(n) + sem * 0.3
		var d := Vector2(cos(ang), sin(ang))
		var lat := Vector2(-d.y, d.x)
		var largo: float = rg * (0.9 + 2.3 * (0.45 + 0.55 * absf(sin(sem + float(i) * 2.1)))) * abre
		# GRUESA EN LA BASE. La primera version iba a 0.13 y salian alambres: en la referencia las
		# puas son anchas donde nacen y acaban en punta, y eso es lo que las hace luz y no rayas.
		var ancho: float = rg * 0.30 * vida
		# Dos capas: la pua ancha en un blanco calido, y un nucleo mas fino y mas claro encima, que
		# es lo que le da temperatura (mismo truco que las lenguas del proyectil de fuego).
		Poligono.relleno(_c, PackedVector2Array([
			b + lat * ancho, b + d * largo, b - lat * ancho,
		]), Color(1.0, 0.93, 0.70, 0.85 * vida))
		Poligono.relleno(_c, PackedVector2Array([
			b + lat * ancho * 0.42, b + d * largo * 0.92, b - lat * ancho * 0.42,
		]), Color(blanco.r, blanco.g, blanco.b, vida))


# VORAGINE DE SOMBRA. Tiras curvas que giran hacia el centro y se lo tragan todo. Al reves que la
# luz: aqui nada sale, todo ENTRA.
#
# El color NO es negro: sobre el fondo del combate, que ya es casi negro, un efecto negro no existe.
# Se pinta en morado oscuro y se le ponen filos claros a las tiras, que es lo que las hace legibles
# -- igual que en la referencia, donde lo que se ve del remolino son los brillos de los bordes.
func _pintar_sombra(e: Dictionary) -> void:
	var b: Vector2 = e["b"]
	var t: float = float(e["t"])
	var rg: float = float(e["r"]) * 4.6
	var sem: float = float(e["semilla"])
	var w: float = clampf(t / (float(e["dur"]) + Mod.COLETA_SOMBRA), 0.0, 1.0)
	var vida: float = 1.0 - w * w
	# LA PALETA VA INVERTIDA, y es la unica forma de que esto funcione: el fondo del combate ya es
	# casi negro, asi que pintar oscuridad EN OSCURO es pintar nada. En la referencia el agujero se
	# ve porque lo rodea materia BRILLANTE, no porque el agujero sea mas negro.
	#
	# Asi que los brazos van claros —lila casi blanco— y el pozo va negro PURO. El contraste entre
	# los dos es lo que hace la oscuridad; el negro solo, no.
	var sombra := Color(0.78, 0.66, 0.95)
	var filo := Color(1.0, 0.98, 1.0)

	# LAS TIRAS: espirales que se enroscan hacia dentro. El angulo crece con el radio, que es lo que
	# hace la curva; y el giro entero avanza con el tiempo, que es lo que la hace girar.
	var n := 9
	for i in n:
		var base: float = TAU * float(i) / float(n) + t * 3.4 + sem
		var puntos := PackedVector2Array()
		var m := 14
		for k in m:
			var f: float = float(k) / float(m - 1)
			# De fuera (1.0) hacia dentro (0.1), enroscandose.
			var rad: float = rg * lerpf(1.15, 0.12, f) * (0.25 + 0.75 * minf(1.0, w / 0.25))
			var ang: float = base + f * 2.3
			puntos.append(b + Vector2(cos(ang), sin(ang)) * rad)
		_c.draw_polyline(puntos, Color(sombra.r, sombra.g, sombra.b, 0.95 * vida),
			maxf(3.0, rg * 0.22), true)
		# El FILO claro, mas fino y desplazado: es lo unico que se ve de una tira negra.
		_c.draw_polyline(puntos, Color(filo.r, filo.g, filo.b, 0.85 * vida),
			maxf(1.5, rg * 0.07), true)

	# EL POZO, EL ULTIMO DE TODO. Iba el primero y los brazos se lo pintaban ENCIMA: el agujero se
	# quedaba en un puntito y toda la oscuridad del hechizo desaparecia debajo de su propia espiral.
	# Dibujado al final, recorta por encima y es lo que se lee -- el vacio que se lo esta tragando: es un agujero, no una sombra. Crece al principio (se abre) y
	# luego se cierra. La primera version era un puntito y no se leia como "se lo esta tragando".
	var boca: float = rg * (0.12 + 0.78 * minf(1.0, w / 0.30)) * (1.0 - 0.20 * w)
	# El BORDE de luz primero y el pozo negro encima: asi el negro se recorta contra el aro y se lee
	# como un agujero. Sin el aro, el pozo es un circulo negro invisible sobre fondo negro.
	_c.draw_circle(b, boca * 1.22, Color(0.86, 0.78, 1.0, 0.75 * vida))
	_c.draw_circle(b, boca, Color(0.0, 0.0, 0.0, vida))



# LUZ NEGRA: la estrella de cuatro puntas del Eclipse, hecha de PARTICULAS.
#
# De la referencia del autor: puntas verticales largas, horizontales cortas, los lados CONCAVOS
# (no un aspa: una estrella de destello), y el borde deshaciendose en motas sueltas.
#
# La forma es una ASTROIDE -- cos^3 / sin^3 -- que da esos lados hundidos sin tener que dibujarlos
# a mano. Con un radio vertical mayor que el horizontal salen las dos puntas largas.
#
# EL COLOR VA AL REVES QUE EN LA REFERENCIA, y a proposito: alli es negro sobre blanco, pero el
# fondo del combate ya es casi negro y una luz literalmente negra no se veria. Se queda el NUCLEO en
# vacio oscuro y son las PARTICULAS las que brillan -- lo que hace legible una cosa oscura es su
# filo, no su relleno (misma leccion que la voragine).
#
# El azar es DETERMINISTA (un hash de seno sobre el indice) y no randf(): _draw puede llamarse cero
# o varias veces en el mismo frame, y con azar de verdad las motas bailarian solas.
func _pintar_luz_negra(b: Vector2, rg: float, w: float, sem: float) -> void:
	var abre: float = minf(1.0, w / 0.30)
	var vida: float = 1.0 - w * w
	if vida <= 0.01:
		return
	var rh: float = rg * 1.15 * abre          # radio horizontal (puntas cortas)
	var rv: float = rg * 2.60 * abre          # vertical (las largas)
	var violeta := Color(0.72, 0.55, 1.0)
	var claro := Color(0.97, 0.93, 1.0)

	# EL VACIO del centro: la astroide pequeña, en oscuro. Es "la luz negra" propiamente dicha.
	var hueco := PackedVector2Array()
	var m := 40
	for i in m:
		var th: float = TAU * float(i) / float(m)
		var c3: float = pow(absf(cos(th)), 3.0) * signf(cos(th))
		var s3: float = pow(absf(sin(th)), 3.0) * signf(sin(th))
		hueco.append(b + Vector2(c3 * rh * 0.55, s3 * rv * 0.55))
	Poligono.relleno(_c, hueco, Color(0.0, 0.0, 0.0, vida))

	# LAS MOTAS. Mas densas cerca del centro y cada vez mas sueltas hacia las puntas, que es lo que
	# hace que el borde se DESHAGA en vez de terminar en una linea.
	var n := 260
	for i in n:
		var f: float = float(i)
		# Hash de seno: estable entre frames, distinto para cada mota.
		var h1: float = fposmod(sin(f * 12.9898 + sem) * 43758.5453, 1.0)
		var h2: float = fposmod(sin(f * 78.233 + sem * 1.7) * 12345.6789, 1.0)
		var h3: float = fposmod(sin(f * 39.425 + sem * 2.3) * 24634.6345, 1.0)
		var th2: float = h1 * TAU
		# u^1.7: amontona las motas hacia dentro. Con u lineal quedaba una nube uniforme.
		var u: float = pow(h2, 1.7)
		var c3b: float = pow(absf(cos(th2)), 3.0) * signf(cos(th2))
		var s3b: float = pow(absf(sin(th2)), 3.0) * signf(sin(th2))
		var pos: Vector2 = b + Vector2(c3b * rh, s3b * rv) * u
		# Las de fuera son mas pequeñas y mas apagadas: asi la estrella se disuelve.
		var rad: float = maxf(0.8, rg * 0.075 * (1.0 - u * 0.75))
		var col: Color = claro.lerp(violeta, u)
		_c.draw_circle(pos, rad, Color(col.r, col.g, col.b, (0.95 - 0.55 * u) * vida * (0.5 + 0.5 * h3)))

	# EL DESTELLO del centro. Tres circulos concentricos de menos a mas opaco: es un halo barato y
	# es lo que hace que BRILLE en vez de solo ser blanco. Un circulo pelado no deslumbra.
	for k in 3:
		var f3: float = float(3 - k) / 3.0
		_c.draw_circle(b, rg * (0.14 + 0.52 * f3) * abre,
			Color(1.0, 0.99, 0.95, (0.16 + 0.30 * (1.0 - f3)) * vida))
	_c.draw_circle(b, rg * 0.13 * abre, Color(1.0, 1.0, 1.0, vida))

# CURACION: la espiral verde que sube por el que se cura (EspiralCura, el mismo dibujo que en el mapa).
# Sustituye al halo de luz de antes, que el usuario veia como una explosion encima del personaje: una
# cura no revienta, sube. Dura lo que tarda la barra en llenarse (CombatFX._TBarrasFx.T_SUBIDA_CURA), que es lo
# que hace que se lea como "se esta curando" y no como un fogonazo.
#
# La MENOR y la MAYOR son el mismo dibujo: la espiral se mide por la FIGURA que envuelve, no por lo
# gorda que sea la cura. 'escala' solo la hace un poco mas ancha en la de grupo.
func _pintar_curacion(e: Dictionary, escala: float) -> void:
	var b: Vector2 = e["b"]
	var t: float = float(e["t"])
	var rg: float = 32.0 * (1.0 + 0.08 * (escala - 1.0))
	var w: float = clampf(t / (float(e["dur"]) + Mod.COLETA_CURA), 0.0, 1.0)
	# 'b' es el centro de la figura: los pies quedan un poco mas abajo y la espiral sube hasta la cabeza.
	EspiralCura.pintar(_c, b + Vector2(0.0, rg * 1.3), rg * 2.9, rg * 0.85, w, float(e["semilla"]))


# ECLIPSE. La voragine entera y, al final, el destello de luz reventando DESDE DENTRO.
#
# Los dos tiempos van en el mismo efecto y no en dos: lo que cuenta el hechizo es que la luz sale
# del sitio que se lo habia tragado todo, y con dos efectos sueltos esa relacion se pierde.
func _pintar_eclipse(e: Dictionary) -> void:
	var t: float = float(e["t"])
	var total: float = float(e["dur"]) + Mod.COLETA_ECLIPSE
	var w: float = clampf(t / total, 0.0, 1.0)
	# EL REPARTO: dos tercios de voragine, y el ultimo tercio es el destello.
	const CORTE := 0.62
	if w < CORTE:
		# Se le pasa un reloj REESCALADO para que la voragine haga su ciclo entero en su trozo.
		var falso := e.duplicate()
		falso["t"] = (w / CORTE) * (float(e["dur"]) + Mod.COLETA_SOMBRA)
		_pintar_sombra(falso)
		return
	# EL SEGUNDO TIEMPO ES LA LUZ NEGRA, no el estallido solar. Reusar aquel dejaba al mitico con el
	# mismo remate que un epico, y ademas el hechizo no es "luz": es luz Y oscuridad a la vez, que es
	# justo lo que dice esa estrella de puntas que se deshace.
	_pintar_luz_negra(e["b"], float(e["r"]) * 3.0,
		(w - CORTE) / (1.0 - CORTE), float(e["semilla"]))
