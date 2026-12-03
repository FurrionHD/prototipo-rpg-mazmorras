# ============================================================
# MAGIAS: fuego, shock, vapor, rayo, gotas, olas, explosion y el rombo arcano
# (tema de capa_hechizos.gd; llega a la capa por _c)
# ============================================================
extends RefCounted

const Mod = preload("res://scripts/fx/capa_hechizos.gd")

var _c   # la capa que pinta (un Node: no cuenta referencias, no hay circulo)


func _init(capa) -> void:
	_c = capa


# BOLA DE FUEGO que vuela acelerando (u*u: sale de la mano despacio y llega lanzada), con estela
# detras, y que revienta en un anillo al llegar.
func _pintar_fuego(e: Dictionary) -> void:
	var a: Vector2 = e["a"]
	var b: Vector2 = e["b"]
	var col: Color = e["col"]
	var r: float = e["r"]
	var t: float = e["t"]
	var u: float = clampf(t / float(e["dur"]), 0.0, 1.0)
	var dir: Vector2 = (b - a).normalized() if a.distance_to(b) > 1.0 else Vector2.DOWN

	if u < 1.0:
		var p: Vector2 = a.lerp(b, u * u)
		# ESTELA: tres bolas cada vez mas pequeñas y transparentes por detras.
		for k in 3:
			var uk: float = maxf(0.0, u - 0.06 * float(k + 1))
			var pk: Vector2 = a.lerp(b, uk * uk)
			_c.draw_circle(pk, r * (0.55 - 0.13 * float(k)), Color(col.r, col.g, col.b, 0.30 - 0.08 * float(k)))
		# LA BOLA: lengüetas que se estiran hacia atras (el aire se las peina), halo y nucleo claro.
		var pulso: float = 1.0 + 0.12 * sin(t * 14.0 + float(e["semilla"]))
		var rr: float = r * pulso
		var atras: Vector2 = -dir
		var puntas := PackedVector2Array()
		var n := 9
		for i in n:
			var ang: float = TAU * float(i) / float(n)
			var dirp := Vector2(cos(ang), sin(ang))
			var estira: float = 1.0 + 0.85 * maxf(0.0, dirp.dot(atras))
			var ondeo: float = 1.0 + 0.22 * sin(t * 18.0 + float(i) * 1.7 + float(e["semilla"]))
			puntas.append(p + dirp * rr * estira * ondeo)
		Poligono.relleno(_c, puntas, Color(col.r, col.g, col.b, 0.55))
		_c.draw_circle(p, rr * 0.62, col)
		_c.draw_circle(p, rr * 0.34, Color(1.0, 0.95, 0.75))
	else:
		# EL REVENTON: un anillo que se abre y se apaga.
		var v: float = clampf((t - float(e["dur"])) / 0.12, 0.0, 1.0)
		_c.draw_arc(b, r * (1.0 + 3.0 * v), 0.0, TAU, 20, Color(col.r, col.g, col.b, 1.0 - v), 3.0, true)


# SHOCK TERMICO. UNA bola con los dos elementos dentro, y un reventon en DOS TIEMPOS.
#
# Existe porque el reparto por elemento no valia aqui: el hechizo tiene dos golpes, uno de fuego y
# otro de agua, y cada uno cogia el aspecto generico de SU elemento -- una bola de fuego y, detras,
# la OLA del agua barriendo la fila. Dos ataques distintos y sin relacion, cuando lo que cuenta el
# hechizo es un solo impacto que primero quema y luego moja.
#
# Lo que se dibuja:
#   - VIAJANDO: una bola partida en dos lobulos, naranja y azul, que gira sobre si misma. La estela
#     alterna los dos colores. Se ve UNA cosa, no dos.
#   - AL LLEGAR: el golpe de FUEGO revienta en un anillo naranja; el de AGUA, que entra justo
#     detras, en uno azul con gotas. El fogonazo blanco del arranque es el crujido -- el vidrio
#     partiendose, que es de donde viene el nombre.
#
# El golpe (e["golpe"]) decide de que color va el reventon, asi que los dos impactos del hechizo se
# ven como las dos mitades de la misma cosa y no como dos conjuros seguidos.
func _pintar_shock(e: Dictionary) -> void:
	var a: Vector2 = e["a"]
	var b: Vector2 = e["b"]
	var r: float = e["r"]
	var t: float = e["t"]
	var u: float = clampf(t / float(e["dur"]), 0.0, 1.0)
	var fuego := Color(1.0, 0.5, 0.1)
	var agua := Color(0.4, 0.7, 1.0)   # la mitad azul de la bola
	# ESTE ESTILO ES SOLO LA BOLA. El golpe de agua NO pasa por aqui: usa SHOCK_VAPOR, que tiene su
	# propio vuelo (casi cero) y por eso nace cuando la bola ya ha caido.
	#
	# Antes el agua entraba por aqui con el vuelo de la BOLA, o sea que se daba de alta 0.42 s antes
	# de que le tocara y el vapor se abria mientras el proyectil aun cruzaba la pantalla. El estilo
	# no es solo el dibujo: es tambien CUANDO nace.
	if u < 1.0:
		# LENTA Y PESADA. El proyectil normal usa u*u, que ARRANCA despacio y llega disparado; este
		# va con suavizado en las dos puntas, asi que sale, cruza a paso constante y se planta. Es lo
		# que hace que se lea como algo que PESA y no como una bala.
		var av: float = u * u * (3.0 - 2.0 * u)
		var p: Vector2 = a.lerp(b, av)
		# GRANDE: mas del doble que una bola de fuego. Esto no es un proyectil mas, es el legendario,
		# y tiene que ocupar pantalla desde que sale de la mano.
		var rr: float = r * Mod.RADIO_SHOCK * (1.0 + 0.06 * sin(t * 9.0 + float(e["semilla"])))

		# ESTELA: dos fantasmas gordos y muy transparentes. Con una bola de este tamaño, tres motas
		# pequeñas no se veian; lo que hace falta es que arrastre.
		for k in 2:
			var uk: float = maxf(0.0, u - 0.09 * float(k + 1))
			var pk: Vector2 = a.lerp(b, uk * uk * (3.0 - 2.0 * uk))
			_c.draw_circle(pk, rr * (0.82 - 0.22 * float(k)), Color(0.85, 0.6, 0.55, 0.13 - 0.05 * float(k)))

		# EL NUCLEO DE FUEGO, con el borde DESGARRADO. La primera version era una bola geometrica
		# partida por una costura limpia, y quedaba de plastico: una figura regular no arde. Aqui el
		# radio cambia en cada punto y ademas se mueve, asi que el borde no se esta quieto nunca.
		var sem: float = float(e["semilla"])
		var nucleo := PackedVector2Array()
		var m := 22
		for i in m:
			var ang: float = TAU * float(i) / float(m)
			# Tres senos de frecuencias distintas: uno solo hace una flor, tres hacen un desgarron.
			var ruido: float = 0.16 * sin(ang * 3.0 + t * 6.0 + sem) 				+ 0.10 * sin(ang * 7.0 - t * 4.0 + sem * 2.0) 				+ 0.06 * sin(ang * 13.0 + t * 9.0)
			nucleo.append(p + Vector2(cos(ang), sin(ang)) * rr * (0.62 + ruido))
		Poligono.relleno(_c, nucleo, Color(fuego.r, fuego.g, fuego.b, 0.95))
		# El corazon, mas claro y mas quieto: es lo que dice que ahi dentro hay temperatura.
		_c.draw_circle(p, rr * 0.30, Color(1.0, 0.88, 0.55, 0.95))
		_c.draw_circle(p, rr * 0.16, Color(1.0, 0.98, 0.88))

		# EL AGUA QUE LO ENVUELVE: bandas que giran alrededor del nucleo, cada una un trozo de
		# anillo y con el grosor cambiando a lo largo -- como una pincelada, no como un aro. Es lo
		# que hace que se lea "algo envuelto en algo" en vez de "una pelota de dos colores".
		for k in 4:
			var base: float = TAU * float(k) / 4.0 + t * 4.2 + sem
			var rb: float = rr * (0.80 + 0.30 * float(k % 2))
			var banda := PackedVector2Array()
			var pasos := 16
			# El borde de FUERA, de un extremo al otro.
			for i in pasos + 1:
				var f: float = float(i) / float(pasos)
				var ang2: float = base + f * 2.5
				var gr: float = rr * 0.18 * sin(PI * f) * (0.6 + 0.5 * sin(f * 9.0 + sem))
				banda.append(p + Vector2(cos(ang2), sin(ang2)) * (rb + gr))
			# Y el de DENTRO, de vuelta: asi la banda es una cinta y no una linea.
			for i in pasos + 1:
				var f2: float = 1.0 - float(i) / float(pasos)
				var ang3: float = base + f2 * 2.5
				var gr2: float = rr * 0.18 * sin(PI * f2) * (0.6 + 0.5 * sin(f2 * 9.0 + sem))
				banda.append(p + Vector2(cos(ang3), sin(ang3)) * (rb - gr2))
			Poligono.relleno(_c, banda, Color(agua.r, agua.g, agua.b, 0.88))
			# El filo claro de la cresta, fino: es lo que le da el brillo de agua.
			_c.draw_polyline(banda.slice(0, pasos + 1), Color(0.85, 0.95, 1.0, 0.75),
				maxf(1.5, rr * 0.05), true)
		return

	# EL IMPACTO DEL FUEGO: revienta hacia FUERA y despues se COMPRIME hacia dentro, hasta un punto.
	# No es un reventon normal que se apaga: es el calor metiendose para adentro, y deja el hueco que
	# el agua viene a llenar. Esa implosion es lo que ata los dos tiempos del hechizo.
	var v: float = clampf((t - float(e["dur"])) / Mod.COLETA_SHOCK, 0.0, 1.0)
	var rg: float = r * Mod.RADIO_SHOCK
	# Fuera hasta v = 0.45, y de vuelta adentro.
	var fuera: float = v / 0.45 if v < 0.45 else 1.0 - (v - 0.45) / 0.55
	var rad: float = rg * (0.5 + 1.7 * fuera)
	_c.draw_arc(b, rad, 0.0, TAU, 26, Color(fuego.r, fuego.g, fuego.b, 0.35 + 0.65 * fuera),
		maxf(3.0, rg * 0.14 * fuera + 2.0), true)
	# Lenguas que salen y vuelven con el anillo, para que la compresion se VEA y no haya que
	# adivinarla por el radio.
	for i in 8:
		var ang: float = TAU * float(i) / 8.0 + float(e["semilla"])
		var dirp := Vector2(cos(ang), sin(ang))
		_c.draw_line(b + dirp * rad * 0.72, b + dirp * rad,
			Color(1.0, 0.75, 0.3, 0.75 * fuera), maxf(2.0, rg * 0.10), true)
	# Y al final, el punto blanco al que se ha comprimido todo: ahi es donde cae el agua.
	if v > 0.75:
		_c.draw_circle(b, rg * 0.30 * (1.0 - (v - 0.75) / 0.25), Color(1.0, 0.95, 0.85, 0.95))


# EL VAPOR: el segundo tiempo del Shock termico. El agua cae sobre lo que acaba de arder y no
# salpica, HIERVE.
#
# 'w' va de 0 a 1 sobre la vida entera del efecto, no despues de un vuelo: este golpe no viaja.
func _pintar_vapor(b: Vector2, rg: float, w: float, semilla: float, agua: Color) -> void:
	# El fogonazo del choque, corto.
	if w < 0.22:
		_c.draw_circle(b, rg * (0.6 + 1.4 * w), Color(1.0, 1.0, 1.0, (0.22 - w) * 3.2))
	# LA NUBE: bolas a distintas distancias y tamaños, abriendose. Deshilachada a proposito -- un
	# anillo limpio se lee como onda de choque, y esto tiene que ser algo que se expande y se queda.
	# Casi blanco y con bastante alfa: la primera version iba a 0.45 sobre un gris y, contra el
	# fondo oscuro del combate, la nube salia como un borron de manchas negras en vez de vapor.
	var nube := Color(0.94, 0.97, 1.0)
	for i in 11:
		var ang: float = TAU * float(i) / 11.0 + semilla
		var desfase: float = 0.7 + 0.5 * absf(sin(float(i) * 2.3 + semilla))
		var dist: float = rg * (0.3 + 2.4 * w) * desfase
		var rp: float = rg * (0.30 + 0.55 * w) * (0.6 + 0.5 * absf(cos(float(i) * 1.7)))
		_c.draw_circle(b + Vector2(cos(ang), sin(ang)) * dist, rp,
			Color(nube.r, nube.g, nube.b, 0.62 * (1.0 - w)))
	_c.draw_circle(b, rg * (0.5 + 1.2 * w), Color(nube.r, nube.g, nube.b, 0.45 * (1.0 - w)))
	# Gotas azules sueltas saliendo disparadas: es lo que dice que esto era AGUA y no humo.
	for i in 7:
		var ang2: float = TAU * float(i) / 7.0 + semilla * 1.7
		var d: Vector2 = Vector2(cos(ang2), sin(ang2)) * rg * (0.9 + 2.6 * w)
		_c.draw_circle(b + d, maxf(1.5, rg * 0.11 * (1.0 - w)), Color(agua.r, agua.g, agua.b, 1.0 - w))


# RAYO. NO viaja: EXISTE. La polilinea cubre el camino entero desde el primer frame y luego se
# apaga -- una bolita recorriendo la trayectoria no se lee como un rayo, se lee como una canica.
# Las tres pasadas (resplandor gordo translucido, color, nucleo blanco fino) son el estilo de la
# casa, copiado del proyectil de la mazmorra.
func _pintar_rayo(e: Dictionary) -> void:
	var zig: PackedVector2Array = e["zig"]
	if zig.size() < 2:
		return
	var col: Color = e["col"]
	var t: float = e["t"]
	var dur: float = e["dur"]
	# Brilla entero mientras "llega" y se apaga despues.
	var alfa: float = 1.0 if t < dur else clampf(1.0 - (t - dur) / 0.18, 0.0, 1.0)
	var g: float = maxf(2.0, float(e["r"]) * 0.75)
	if int(e["estilo"]) == CombatFX.Estilo.CAIDA_RAYO:
		# El FOGONAZO de la columna: una franja ancha y tenue por donde ha caido. Es lo que hace que
		# veinte rayos se lean como una tormenta y no como veinte garabatos sueltos.
		_c.draw_line(e["a"], e["b"], Color(1, 1, 1, 0.25 * alfa), 14.0)
	_c.draw_polyline(zig, Color(col.r, col.g, col.b, 0.30 * alfa), g, true)
	_c.draw_polyline(zig, Color(col.r, col.g, col.b, alfa), maxf(1.5, g * 0.45), true)
	_c.draw_polyline(zig, Color(1, 1, 1, 0.9 * alfa), maxf(1.0, g * 0.18), true)


# El camino del rayo, con el desvio lateral al azar. Los extremos van CLAVADOS (nacen en el
# lanzador y mueren en la victima); lo que baila es el medio.
func _nuevo_zigzag(e: Dictionary) -> PackedVector2Array:
	var a: Vector2 = e["a"]
	var b: Vector2 = e["b"]
	var pts := PackedVector2Array()
	var curva: bool = bool(e.get("curva", false))
	var n: int = 9 if curva else clampi(int(a.distance_to(b) / 34.0), 5, 14)
	var amp: float = 18.0 * clampf(float(e["r"]) / 12.0, 0.5, 1.5)
	for i in n:
		var u: float = float(i) / float(n - 1)
		var p: Vector2
		var tang: Vector2
		if curva:
			# Rebote que vuelve al MISMO objetivo: Bezier cuadratica que sale, sube y vuelve.
			var c: Vector2 = e["ctrl"]
			p = a.lerp(c, u).lerp(c.lerp(b, u), u)
			tang = (c - a).normalized() if u < 0.5 else (b - c).normalized()
		else:
			p = a.lerp(b, u)
			tang = (b - a).normalized() if a.distance_to(b) > 1.0 else Vector2.DOWN
		var lado := Vector2(-tang.y, tang.x)
		var desvio: float = 0.0 if i == 0 or i == n - 1 else randf_range(-0.5, 0.5) * amp
		pts.append(p + lado * desvio)
	return pts


# GOTAS que caen del cielo, cada una con su desfase, y salpican al llegar.
func _pintar_gotas(e: Dictionary) -> void:
	var b: Vector2 = e["b"]
	var col: Color = e["col"]
	var r: float = e["r"]
	var t: float = e["t"]
	var dur: float = e["dur"]
	var claro := Color(minf(1.0, col.r + 0.45), minf(1.0, col.g + 0.35), minf(1.0, col.b + 0.25), 0.95)
	for g in e["gotas"]:
		var dx: float = g[0]
		var retardo: float = float(g[1]) * dur
		var u: float = clampf((t - retardo) / maxf(dur - retardo, 0.01), 0.0, 1.0)
		if t < retardo:
			continue
		var destino: Vector2 = b + Vector2(dx, 0.0)
		if u < 1.0:
			# Cae acelerando, desde el techo.
			var p: Vector2 = Vector2(destino.x, lerpf(Mod.FUERA, destino.y, u * u))
			var largo: float = r * 0.9
			Poligono.relleno(_c, PackedVector2Array([
				p + Vector2(0.0, -largo),
				p + Vector2(r * 0.28, 0.0),
				p + Vector2(0.0, largo * 0.45),
				p + Vector2(-r * 0.28, 0.0),
			]), Color(col.r, col.g, col.b, 0.85))
			_c.draw_line(p + Vector2(0.0, -largo), p, claro, 2.0, true)
		else:
			# SALPICADURA: dos arcos cortos que se abren a los lados y se apagan.
			var v: float = clampf((t - retardo - (dur - retardo)) / 0.12, 0.0, 1.0)
			var rad: float = r * (0.4 + 1.6 * v)
			var c := Color(col.r, col.g, col.b, 1.0 - v)
			_c.draw_arc(destino, rad, PI * 1.15, PI * 1.45, 8, c, 2.0, true)
			_c.draw_arc(destino, rad, -PI * 0.45, -PI * 0.15, 8, c, 2.0, true)


# OLA: un FRENTE ancho, no una gota. Todas las magias de agua sin dispersion son de area (Rocío
# moja a todos, Torrente arrasa a todos), asi que lo que tiene que verse venir es una lamina.
#
# 'ancho' es el ancho DEL FRENTE ENTERO, no el de una tarjeta: CombatFX._marcar_olas deja UNA sola
# ola por tanda y le pasa la medida de todo lo que barre (ver alli el porque). Antes se pintaba una
# ola por victima y del ancho de su tarjeta, asi que un Rocío a cuatro salian cuatro olitas en fila
# -- que es justo lo contrario de un barrido.
#
# El +10 es un poco de rebose por los lados: una ola que muere exactamente en el borde de la ultima
# tarjeta parece recortada.
func _pintar_ola(e: Dictionary) -> void:
	var a: Vector2 = e["a"]
	var b: Vector2 = e["b"]
	var col: Color = e["col"]
	var t: float = e["t"]
	var u: float = clampf(t / float(e["dur"]), 0.0, 1.0)
	var dir: Vector2 = (b - a).normalized() if a.distance_to(b) > 1.0 else Vector2.DOWN
	var lado := Vector2(-dir.y, dir.x)
	var p: Vector2 = a.lerp(b, u)
	var ancho: float = maxf(40.0, float(e["ancho"]) * 0.5 + 10.0)
	var fondo: float = float(e["r"]) * 0.9
	var alfa: float = 1.0 if u < 1.0 else clampf(1.0 - (t - float(e["dur"])) / 0.12, 0.0, 1.0)

	var pts := PackedVector2Array()
	var n := 7
	for i in n:
		var k: float = float(i) / float(n - 1)
		var x: float = lerpf(-1.0, 1.0, k)
		var avance: float = (1.0 - x * x) * fondo * (1.0 + 0.18 * sin(t * 11.0 + k * 5.0 + float(e["semilla"])))
		pts.append(p + lado * x * ancho + dir * avance)
	for i in n:
		var k2: float = 1.0 - float(i) / float(n - 1)
		var x2: float = lerpf(-1.0, 1.0, k2)
		var cola: float = -fondo * (0.55 + 0.45 * (1.0 - absf(x2)))
		pts.append(p + lado * x2 * ancho * 0.82 + dir * cola)
	Poligono.relleno(_c, pts, Color(col.r, col.g, col.b, 0.85 * alfa))
	# La CRESTA, mas clara y fina: es lo que la lee como agua y no como una mancha azul.
	var cresta := PackedVector2Array()
	for i in n:
		cresta.append(pts[i])
	_c.draw_polyline(cresta, Color(minf(1.0, col.r + 0.45), minf(1.0, col.g + 0.35),
		minf(1.0, col.b + 0.25), 0.95 * alfa), maxf(2.0, float(e["r"]) * 0.18), true)


# LA MISMA OLA, PERO DE FUEGO (Mar de brasas). El frente, el avance y la cola son los de _pintar_ola
# — no se reinventa lo que ya barre bien una fila — y lo que cambia es lo que la lee como incendio y
# no como agua naranja:
#   - LA CRESTA no es una linea limpia, son LENGUAS: la ola de agua tiene un borde continuo, y un
#     frente de fuego tiene puntas que suben y se apagan. Es la diferencia que se ve de un vistazo.
#   - EL CUERPO va en DOS capas, la de fuera mas oscura y la de dentro mas clara y encogida, que es
#     como se lee una brasa: el rojo por fuera y el amarillo por dentro.
#   - RESCOLDOS sueltos por delante del frente: lo que ya ha prendido antes de que llegue la ola.
func _pintar_ola_ignea(e: Dictionary) -> void:
	var a: Vector2 = e["a"]
	var b: Vector2 = e["b"]
	var col: Color = e["col"]
	var t: float = e["t"]
	var u: float = clampf(t / float(e["dur"]), 0.0, 1.0)
	var dir: Vector2 = (b - a).normalized() if a.distance_to(b) > 1.0 else Vector2.DOWN
	var lado := Vector2(-dir.y, dir.x)
	var p: Vector2 = a.lerp(b, u)
	var ancho: float = maxf(40.0, float(e["ancho"]) * 0.5 + 10.0)
	var fondo: float = float(e["r"]) * 0.9
	var alfa: float = 1.0 if u < 1.0 else clampf(1.0 - (t - float(e["dur"])) / 0.12, 0.0, 1.0)
	var g: float = float(e["semilla"])

	# EL CUERPO, igual que la ola: frente abombado por delante y cola que se estrecha por detras.
	var n := 7
	var frente := PackedVector2Array()
	var pts := PackedVector2Array()
	for i in n:
		var k: float = float(i) / float(n - 1)
		var x: float = lerpf(-1.0, 1.0, k)
		# El temblor va MAS RAPIDO que en el agua (14 contra 11): una llama titila, no ondula.
		var avance: float = (1.0 - x * x) * fondo * (1.0 + 0.22 * sin(t * 14.0 + k * 5.0 + g))
		var q: Vector2 = p + lado * x * ancho + dir * avance
		frente.append(q)
		pts.append(q)
	for i in n:
		var k2: float = 1.0 - float(i) / float(n - 1)
		var x2: float = lerpf(-1.0, 1.0, k2)
		var cola: float = -fondo * (0.55 + 0.45 * (1.0 - absf(x2)))
		pts.append(p + lado * x2 * ancho * 0.82 + dir * cola)
	var oscuro := Color(col.r * 0.85, col.g * 0.45, col.b * 0.30, 0.85 * alfa)
	Poligono.relleno(_c, pts, oscuro)
	# LA CAPA DE DENTRO: la misma figura encogida hacia el centro, mas clara. Encoger hacia 'p' y no
	# escalar la figura entera la mantiene pegada al frente, que es donde tiene que estar lo caliente.
	var dentro := PackedVector2Array()
	for q in pts:
		dentro.append(p + (q - p) * 0.62)
	Poligono.relleno(_c, dentro, Color(minf(1.0, col.r + 0.15), minf(1.0, col.g + 0.35), 0.25, 0.8 * alfa))

	# LAS LENGUAS del frente. Son TRIANGULOS y no una polilinea: una linea, por gruesa que sea, sigue
	# leyendose como borde de ola. Tres cosas las separan de una sierra de dientes, y las tres hubo
	# que corregirlas MIRANDO la captura al lado de la de agua:
	#   - MAS QUE PUNTOS TIENE EL FRENTE (13 contra 7) e interpoladas entre ellos: con una por punto
	#     se contaban las siete y se leia como una corona, no como fuego.
	#   - MAS ALTAS QUE ANCHAS. Con el ancho de antes salian chatas, o sea dientes.
	#   - DESIGUALES DE VERDAD: el alto de cada una mezcla DOS ondas de periodos que no encajan, asi
	#     que no hay dos vecinas iguales ni se ve el patron repetirse.
	# El claro tira a AMBAR y no al amarillo limon de antes: con verde alto salia verdoso.
	var claro := Color(1.0, minf(1.0, col.g + 0.35), 0.22, 0.95 * alfa)
	var nl := 13
	for i in nl:
		var kl: float = float(i) / float(nl - 1)
		# Donde cae esta lengua sobre el frente ya dibujado, interpolando entre sus puntos.
		var fk: float = kl * float(n - 1)
		var i0: int = clampi(int(fk), 0, n - 2)
		var q: Vector2 = frente[i0].lerp(frente[i0 + 1], fk - float(i0))
		var v1: float = sin(t * 12.0 + float(i) * 2.3 + g)
		var v2: float = sin(t * 7.3 + float(i) * 5.1 + g * 1.7)
		var alto: float = fondo * (0.55 + 0.75 * absf(v1 * 0.6 + v2 * 0.4))
		var media: float = ancho / float(nl) * 0.75
		Poligono.relleno(_c, PackedVector2Array([
			q - lado * media, q + lado * media, q + dir * alto]), claro)

	# RESCOLDOS por delante: lo que ya ha prendido antes de que llegue el frente. Se apagan con la
	# distancia, asi que los de mas adelante son los mas tenues.
	for i in 5:
		var kk: float = float(i) / 4.0
		var d: float = fondo * (1.3 + 1.5 * kk)
		var lat: float = sin(g + float(i) * 2.7) * ancho * 0.85
		_c.draw_circle(p + dir * d + lado * lat, maxf(1.5, float(e["r"]) * 0.10 * (1.0 - kk * 0.6)),
			Color(claro.r, claro.g, claro.b, 0.55 * alfa * (1.0 - kk * 0.7)))


# EXPLOSION: no viaja, REVIENTA donde esta. Es lo que se lleva el SALPICON de las magias de fuego:
# la bola vuela hasta el objetivo principal y ahi estalla, y a los de al lado los alcanza la ONDA,
# no una segunda bola. Antes el salpicon se pintaba con el mismo estilo que el golpe principal, asi
# que Brasa y Andanada parecian tres bolas lanzadas a la vez en vez de una que revienta.
#
# Una onda que se abre y se apaga, un nucleo que se encoge y unas lenguas hacia fuera.
func _pintar_explosion(e: Dictionary) -> void:
	var b: Vector2 = e["b"]
	var col: Color = e["col"]
	# El tamaño sale de LO QUE ABARCA (ver _radio_grupo): una explosion que alcanza a tres es UNA
	# grande, no tres petardos. El 0.30 la deja algo mas chica que el vortice: una onda se lee bien
	# aunque no tape del todo, y asi no se come la pantalla en 1v1.
	var r: float = _c.bichos._radio_grupo(e, 0.30, 11.0)
	var t: float = e["t"]
	# La explosion vive MAS que su vuelo: el 'dur' es lo que tarda en llegar el impacto, y la onda
	# sigue abriendose despues. Se apaga sola con 'u'.
	var u: float = clampf(t / maxf(float(e["dur"]) + 0.22, 0.05), 0.0, 1.0)
	if u >= 1.0:
		return
	var claro := Color(minf(1.0, col.r + 0.45), minf(1.0, col.g + 0.3), minf(1.0, col.b + 0.15), 1.0)
	# ONDA: un anillo que se abre rapido al principio y se frena (1 - (1-u)^2), y que adelgaza.
	var rad: float = r * (0.5 + 2.6 * (1.0 - pow(1.0 - u, 2.0)))
	_c.draw_arc(b, rad, 0.0, TAU, 28, Color(claro.r, claro.g, claro.b, 0.9 * (1.0 - u)),
		maxf(1.5, r * 0.30 * (1.0 - u)), true)
	# NUCLEO: empieza gordo y se consume.
	var nr: float = r * 1.15 * (1.0 - u)
	if nr > 0.5:
		_c.draw_circle(b, nr, Color(col.r, col.g, col.b, 0.85 * (1.0 - u)))
		_c.draw_circle(b, nr * 0.55, Color(claro.r, claro.g, claro.b, 0.9 * (1.0 - u)))
	# LENGUAS: seis chorros cortos hacia fuera, con la semilla para que dos explosiones seguidas no
	# salgan calcadas.
	var g: float = float(e["semilla"])
	for i in 6:
		var ang: float = g + TAU * float(i) / 6.0
		var dir := Vector2(cos(ang), sin(ang))
		var d0: float = rad * 0.55
		var d1: float = rad * (0.95 + 0.25 * sin(g * 3.0 + float(i)))
		_c.draw_line(b + dir * d0, b + dir * d1,
			Color(claro.r, claro.g, claro.b, 0.75 * (1.0 - u)), maxf(1.5, r * 0.18), true)


# SIN ELEMENTO: un rombo girando dentro de un anillo. Se lee como "magia" sin tirar de ningun
# color elemental, que es justo lo que es un Pulso.
func _pintar_arcano(e: Dictionary) -> void:
	var a: Vector2 = e["a"]
	var b: Vector2 = e["b"]
	var col: Color = e["col"]
	var t: float = e["t"]
	var u: float = clampf(t / float(e["dur"]), 0.0, 1.0)
	var p: Vector2 = a.lerp(b, u * u)
	var alfa: float = 1.0 if u < 1.0 else clampf(1.0 - (t - float(e["dur"])) / 0.12, 0.0, 1.0)
	var g: float = t * 3.2 + float(e["semilla"])
	var r: float = float(e["r"]) * (1.0 + 0.08 * sin(t * 7.0)) * (1.0 + 1.5 * (1.0 - alfa))
	var eje := Vector2(cos(g), sin(g))
	var lado := Vector2(-eje.y, eje.x)
	Poligono.relleno(_c, PackedVector2Array([
		p + eje * r, p + lado * r * 0.55, p - eje * r, p - lado * r * 0.55,
	]), Color(col.r, col.g, col.b, alfa))
	_c.draw_arc(p, r * 1.25, 0.0, TAU, 24, Color(col.r, col.g, col.b, 0.5 * alfa), 2.0, true)
