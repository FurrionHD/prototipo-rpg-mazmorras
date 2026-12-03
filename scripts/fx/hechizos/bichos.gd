# ============================================================
# ATAQUES DE BICHOS: guadaña, ensarte, ventosa, drenar, esporas, aleteo, micelio, babas y vortices
# (tema de capa_hechizos.gd; llega a la capa por _c)
# ============================================================
extends RefCounted

const Mod = preload("res://scripts/fx/capa_hechizos.gd")

var _c   # la capa que pinta (un Node: no cuenta referencias, no hay circulo)


func _init(capa) -> void:
	_c = capa


# LA GUADAÑA: UN tajo, largo y curvo, cayendo de arriba y de un lado.
#
# Se apoya en '_tajo', que es el trazo de hoja que ya usan las armas del jugador: asi el corte de la
# segadora esta hecho del mismo material que los demas cortes del juego en vez de ser un dibujo
# aparte. Lo que le da personalidad es que va MUY largo y MUY combado -- es una hoja curva, no una
# espada -- y que cae casi vertical.
#
# EL LADO SALE DEL NUMERO DE GOLPE, y eso es lo que hace que la Doble guadaña funcione sin un estilo
# propio: la habilidad tira DOS golpes, asi que el primero cae de un lado y el segundo del otro.
# "Los dos brazos caen a la vez y desde arriba, uno por cada lado. No hay hueco entre los dos."
func _pintar_guadana(e: Dictionary) -> void:
	var r0: Array = _c.bestias._golpe_cuerpo(e, Mod.COLETA_GUADANA, 0.06)
	var v: float = r0[0]
	if v < 0.0 or float(r0[1]) <= 0.0:
		return
	var alfa: float = r0[1]
	var b: Vector2 = r0[2]
	var g: float = float(e["semilla"])
	var col: Color = e["col"]
	var caja: float = clampf(float(e["ancho"]) * 0.72, 38.0, 118.0)
	# EL GOLPE PAR CAE DEL OTRO LADO. Sin esto, la Doble guadaña serian dos tajos iguales encima uno
	# del otro y se leeria como un solo corte parpadeando.
	var lado: float = -1.0 if int(e.get("golpe", 0)) % 2 == 1 else 1.0
	# CASI VERTICAL: cae de arriba. El zarpazo va en diagonal y el barrido de Segar en horizontal;
	# este baja. Un poco ladeado por la semilla, para que dos guadañas seguidas no salgan calcadas.
	var ang: float = lado * (1.30 + sin(g * 2.1) * 0.16)
	var largo: float = caja * 1.55
	# 'k' es cuanto lleva recorrido el trazo: se traza DE UNA PUNTA A LA OTRA en vez de aparecer
	# entero, que es lo que se lee como que la hoja PASA.
	var k: float = 1.0 - pow(1.0 - v, 2.2)
	# COMBA GENEROSA: es una hoja CURVA. Con la comba de una espada (0,03) salia una raya recta y se
	# perdia lo que tiene de guadaña.
	# EL TAJO NO VA DEL COLOR DEL BICHO, VA DE HUESO. Los demas golpes de enemigo se pintan con su
	# tono y aqui no vale: el ocre apagado de la segadora sobre el fondo oscuro del combate dejaba el
	# corte casi invisible -- y este bicho ES el corte. Sus guadañas son quitina palida (asi se pintan
	# tambien en el sprite, ver SegadoraSprites.Tono.HOJA), asi que el trazo hereda ese material.
	var hoja := Color(col.r * 0.32 + 0.62, col.g * 0.32 + 0.62, col.b * 0.28 + 0.54)
	var punta: Array = _c.piezas_arma._tajo(b, ang, largo, 0.20 * lado, k, hoja, alfa, caja * 0.14,
		int(e.get("elem", 0)), g)
	# LA SANGRE salta de la PUNTA de la hoja mientras corre, no del centro de la tarjeta: es lo que
	# ata el corte al trazo en vez de dejar dos dibujos sueltos.
	if v < 0.55:
		var cab: Vector2 = punta[0]
		var kk: float = 1.0 - v / 0.55
		for i in 5:
			var a2: float = TAU * float(i) / 5.0 + g * 1.7
			_c.draw_circle(cab + Vector2(cos(a2), sin(a2)) * caja * 0.16 * (1.0 - kk),
				maxf(1.5, caja * 0.040 * kk), Color(0.66, 0.06, 0.08, 0.85 * kk * alfa))


# EL ENSARTE: NO es un tajo, es una ESTOCADA. "Se queda quieta, muy quieta, y de pronto ya esta
# dentro. Sale por el mismo sitio por el que entro y el agujero no se cierra solo."
#
# Por eso no reusa '_tajo': una hoja que entra recta y sale por el mismo sitio no deja un trazo, deja
# un AGUJERO. Se dibuja la hoja entrando y saliendo, y lo que queda cuando se va es la herida --
# que dura mas que la propia estocada, porque eso es lo que dice la habilidad.
func _pintar_ensarte(e: Dictionary) -> void:
	var r0: Array = _c.bestias._golpe_cuerpo(e, Mod.COLETA_ENSARTE, 0.05)
	var v: float = r0[0]
	if v < 0.0 or float(r0[1]) <= 0.0:
		return
	var alfa: float = r0[1]
	var b: Vector2 = r0[2]
	var g: float = float(e["semilla"])
	var col: Color = e["col"]
	var caja: float = clampf(float(e["ancho"]) * 0.72, 38.0, 118.0)
	# Entra en diagonal desde arriba, ladeada por la semilla.
	var ang: float = -PI * 0.5 + sin(g * 1.9) * 0.55
	var dirp := Vector2(cos(ang), sin(ang))
	var lat := Vector2(-dirp.y, dirp.x)

	# LA HOJA: entra en el primer tercio y sale en el segundo. Es un triangulo largo y estrecho -- una
	# punta, no un filo -- dibujado como poligono para que tenga forma de pincho.
	var dentro: float = clampf(v / 0.30, 0.0, 1.0) if v < 0.30 \
		else 1.0 - clampf((v - 0.30) / 0.34, 0.0, 1.0)
	if dentro > 0.01:
		var largo: float = caja * 1.25
		var base: Vector2 = b + dirp * largo * (1.0 - dentro * 0.92)
		var pta: Vector2 = base - dirp * largo * 0.92
		var ancho: float = caja * 0.085
		var hoja := PackedVector2Array([base + lat * ancho, base - lat * ancho, pta])
		var acero := Color(col.r * 0.35 + 0.62, col.g * 0.35 + 0.62, col.b * 0.30 + 0.52)
		Poligono.relleno(_c, hoja, Color(acero.r, acero.g, acero.b, 0.95 * alfa))

	# EL AGUJERO, que se queda. Aparece cuando la punta llega y NO se va con ella: al final del efecto
	# la hoja ya no esta y la herida si. Ese desfase es toda la habilidad.
	if v > 0.22:
		var w: float = clampf((v - 0.22) / 0.20, 0.0, 1.0)
		_c.draw_circle(b, caja * 0.115 * w, Color(0.10, 0.02, 0.03, 0.92 * alfa))
		_c.draw_circle(b, caja * 0.115 * w * 0.55, Color(0.62, 0.05, 0.07, 0.95 * alfa))
		# Y el reguero cayendo de la herida: poco y espeso, que es lo que hace una punzada honda.
		for i in 3:
			var s: float = clampf((v - 0.30 - float(i) * 0.07) / 0.45, 0.0, 1.0)
			if s <= 0.0:
				continue
			var px: float = b.x + sin(g * 2.7 + float(i) * 2.1) * caja * 0.07
			_c.draw_line(Vector2(px, b.y), Vector2(px, b.y + caja * 0.42 * s),
				Color(0.58, 0.05, 0.07, 0.8 * (1.0 - s * 0.4) * alfa), maxf(1.5, caja * 0.035), true)

# Cuantos dientes lleva el anillo. Impares a proposito: con un numero par quedan enfrentados dos a
# dos y el ojo los empareja como si fueran mandibulas, que es lo contrario de lo que se busca.
const _VENTOSA_DIENTES := 15


# Pinta el anillo de dientes de una ventosa: la carne de alrededor, la garganta negra del centro y
# los dientes clavandose hacia DENTRO. 'cierra' va de 0 (abierta de par en par) a 1 (clavada).
#
# Devuelve el radio exterior, que lo usan los dos estilos para saber donde poner lo suyo.
func _anillo_dientes(c: Vector2, rad: float, cierra: float, alfa: float, col: Color,
		sem: float = 0.0) -> float:
	# LA CARNE del labio, un aro grueso. Va del color del bicho pero MUY oscurecido y hacia el rojo:
	# es carne, no quitina, y tiene que leerse como algo humedo.
	var carne := Color(col.r * 0.55 + 0.28, col.g * 0.25 + 0.05, col.b * 0.25 + 0.09)
	_c.draw_arc(c, rad * 0.94, 0.0, TAU, 30, Color(carne.r, carne.g, carne.b, 0.92 * alfa),
		maxf(3.0, rad * 0.30), true)
	# LA GARGANTA: el agujero. Casi negro y con un punto de rojo, y se CIERRA al clavarse -- es lo que
	# se traga lo que agarra. Un circulo negro plano se leeria como un agujero pintado; con el borde
	# mas claro por dentro se lee como un tubo.
	var hueco: float = rad * (0.62 - 0.16 * cierra)
	_c.draw_circle(c, hueco, Color(0.10, 0.02, 0.04, 0.95 * alfa))
	_c.draw_arc(c, hueco * 0.98, 0.0, TAU, 24, Color(0.32, 0.06, 0.09, 0.75 * alfa),
		maxf(1.5, rad * 0.06), true)
	# LOS DIENTES: triangulos apuntando al centro, clavados en el borde. Se dibujan como poligonos y
	# no como lineas porque un diente es una CUÑA -- ancho en la base y en punta al final --, y una
	# linea de grosor constante se lee como una pestaña.
	#
	# Y SE METEN HACIA DENTRO AL CERRARSE, que es todo el gesto: la punta viaja del borde del hueco
	# hasta pasarlo. Girados en vez de desplazados parecerian un iris de camara.
	var largo: float = rad * (0.30 + 0.16 * cierra)
	var base: float = rad * 0.115
	var desde: float = rad * (0.86 - 0.10 * cierra)
	for i in _VENTOSA_DIENTES:
		var a: float = TAU * float(i) / float(_VENTOSA_DIENTES)
		var dirp := Vector2(cos(a), sin(a))
		var lat := Vector2(-dirp.y, dirp.x)
		# DESIGUALES. Con los quince dientes exactamente iguales y a la misma distancia el anillo salia
		# como un ICONO -- una rueda dentada dibujada con compas --, y esto es una boca. Basta con un
		# 25% de variacion en el largo y un pelin de ladeo para que se lea organico; mas, y se pierde
		# el anillo. La variacion va por la SEMILLA del golpe, asi que dos mordiscos seguidos no salen
		# calcados (es la misma razon por la que _dentellada ladea cada mordida).
		var var_i: float = 1.0 + 0.25 * sin(float(i) * 2.7 + sem * 3.1)
		var ladeo: float = sin(float(i) * 1.9 + sem * 2.3) * 0.10
		var raiz: Vector2 = c + dirp.rotated(ladeo) * desde
		var pta: Vector2 = raiz - dirp.rotated(ladeo) * largo * var_i
		var p := PackedVector2Array([raiz + lat * base, raiz - lat * base, pta])
		Poligono.relleno(_c, p, Color(0.96, 0.94, 0.88, 0.95 * alfa))
	return rad


# LA VENTOSA: el mordisco del chupasimas y su Adherirse. Llega ABIERTA, se posa y SE CLAVA de golpe
# -- el anillo se encoge y los quince dientes entran a la vez.
#
# El gesto entero esta en el primer cuarto de vida; lo demas es que SE QUEDA ahi, que es lo que dice
# su ficha ("se pega y no la despegas"). Por eso la coleta es larga y el desvanecido, tardio.
func _pintar_ventosa(e: Dictionary) -> void:
	var r0: Array = _c.bestias._golpe_cuerpo(e, Mod.COLETA_VENTOSA, 0.12)
	var v: float = r0[0]
	if v < 0.0 or float(r0[1]) <= 0.0:
		return
	var alfa: float = r0[1]
	var b: Vector2 = r0[2]
	var caja: float = clampf(float(e["ancho"]) * 0.72, 38.0, 118.0)
	# SE CLAVA EN EL PRIMER CUARTO. Repartido por toda la vida se leia como una boca cerrandose a
	# camara lenta; de golpe se lee como un zarpazo redondo.
	var cierra: float = clampf(v / 0.25, 0.0, 1.0)
	# Y EL ANILLO SE ENCOGE AL CLAVARSE: llega ancho y aprieta. Ese apreton es lo que lo separa de un
	# simple circulo dibujado encima.
	var rad: float = caja * (0.50 - 0.13 * cierra)
	_anillo_dientes(b, rad, cierra, alfa, e["col"], float(e["semilla"]))
	# LA SANGRE del momento en que entra: unas gotas saltando hacia fuera, y solo entonces.
	if v < 0.45:
		var g: float = float(e["semilla"])
		var k: float = 1.0 - v / 0.45
		for i in 7:
			var a: float = TAU * float(i) / 7.0 + g * 1.7
			var d: float = rad * (1.0 + 0.9 * (1.0 - k))
			_c.draw_circle(b + Vector2(cos(a), sin(a)) * d, maxf(1.5, caja * 0.045 * k),
				Color(0.62, 0.05, 0.07, 0.9 * k * alfa))


# EL DRENAJE: ya esta clavada y lo que se ve es que BOMBEA. "Se le ve el cuerpo llenarse a tirones
# mientras a ti se te va."
#
# Es la misma ventosa pero SIN el gesto de clavarse -- llega puesta -- y con dos cosas que la otra no
# tiene: el anillo LATE (tres tirones a lo largo de la vida) y la sangre va HACIA DENTRO en vez de
# saltar hacia fuera. Ese sentido es todo lo que distingue chupar de morder.
func _pintar_drenar(e: Dictionary) -> void:
	var r0: Array = _c.bestias._golpe_cuerpo(e, Mod.COLETA_DRENAR, 0.10)
	var v: float = r0[0]
	if v < 0.0 or float(r0[1]) <= 0.0:
		return
	var alfa: float = r0[1]
	var b: Vector2 = r0[2]
	var g: float = float(e["semilla"])
	var caja: float = clampf(float(e["ancho"]) * 0.72, 38.0, 118.0)
	# TRES TIRONES, y en dientes de sierra: cada uno aprieta de golpe y afloja despacio. Con un seno
	# limpio el bicho parecia respirar; asi se lee como una bomba.
	var ciclo: float = fmod(v * 3.0, 1.0)
	var tiron: float = 1.0 - pow(ciclo, 0.45)
	var rad: float = caja * (0.37 - 0.05 * tiron)
	_anillo_dientes(b, rad, 0.75 + 0.25 * tiron, alfa, e["col"], g)
	# LA SANGRE ENTRANDO: chorros cortos que vienen de fuera y se meten en la garganta. Se acortan
	# segun avanzan, que es lo que se lee como que los absorbe.
	# CORTOS Y PEGADOS AL ANILLO. Largos y saliendo lejos se leian como PINCHOS -- el bicho parecia un
	# sol, no una boca chupando --, y ademas se comian la silueta redonda, que es lo que hay que
	# reconocer. Lo que dice que la sangre ENTRA no es que los chorros sean largos, es que se acortan
	# hacia el centro segun avanza el tiron.
	for i in 9:
		var a: float = TAU * float(i) / 9.0 + g + v * 1.2
		var dirp := Vector2(cos(a), sin(a))
		# Cada chorro va por su cuenta dentro del tiron, para que no entren los nueve a la vez.
		var s: float = fmod(ciclo + float(i) * 0.11, 1.0)
		var fuera: float = rad * (1.32 - 0.42 * s)
		var dentro: float = maxf(rad * 0.55, fuera - rad * (0.42 - 0.26 * s))
		_c.draw_line(b + dirp * fuera, b + dirp * dentro,
			Color(0.66, 0.06, 0.08, 0.85 * (1.0 - s) * alfa), maxf(2.0, caja * 0.055), true)
	# Y EL LATIDO de la garganta al tragar: un destello rojo oscuro en el centro con cada tiron.
	if tiron > 0.45:
		_c.draw_circle(b, rad * 0.50 * tiron, Color(0.55, 0.04, 0.06, 0.55 * (tiron - 0.45) * alfa))


# LA NUBE DE ESPORAS. Se abre de golpe desde el centro y luego se queda, deshilachandose y bajando.
#
# ESTA HECHA PARA DOS BICHOS, no para uno: la suelta el miconido (esporas pardas) y la polilla
# (polvo de alas blanco). Por eso el polvo se pinta CASI BLANCO y el color del bicho entra solo como
# un tinte del 22%: asi la del miconido tira a parda y la de la polilla sale blanca, con un solo
# estilo y sin un 'if' por bicho.
#
# Y EL TAMAÑO SALE DE _radio_grupo, no de 'r' a secas. Es lo que la separa del vapor del Shock
# termico -- que es la otra nube del juego y NO crece con a cuantos coge -- y es justo lo que estas
# dos habilidades necesitan: las dos son de area, y la de la polilla llega a la fila entera
# ("no hay donde apartarse"). Ademas esta en _ESTILOS_DE_GRUPO, o sea que se pinta UNA para todos.
func _pintar_esporas(e: Dictionary) -> void:
	var b: Vector2 = e["b"]
	var t: float = float(e["t"])
	var dur: float = float(e["dur"])
	var g: float = float(e["semilla"])
	var col: Color = e["col"]
	# El polvo: blanco sucio con un punto del tono del bicho.
	var polvo: Color = Color(0.94, 0.93, 0.88).lerp(col, 0.22)
	# EL TAMAÑO, MEDIDO Y NO A OJO. Con 0,62 la nube salia con 122 px de radio sobre una tarjeta de 96
	# de ancho: no cubria al objetivo, cubria la pantalla, y a ese tamaño las bolas del polvo se leian
	# una a una -- un racimo de globos grises. Una nube tiene que ser algo MAS ancha que a quien tapa,
	# no cuatro veces.
	var rg: float = _radio_grupo(e, 0.30, 24.0)

	# EL VIAJE: las esporas SALEN DEL BICHO y cruzan hasta el objetivo antes de abrirse ahi.
	#
	# Al principio esto no viajaba -- la nube brotaba directamente encima de la victima -- y para el
	# miconido colaba, porque su bocanada sale del sombrero y el sombrero ya esta pegado a quien
	# muerde. Para la POLILLA no: ella suelta el polvo DE LAS ALAS y desde donde esta, asi que sin
	# recorrido no se entendia de donde salia la nube. Con el viaje sirve para los dos: una bocanada
	# tambien se ve salir.
	#
	# Y no es un proyectil, es un CHORRO: no viaja una bola, viaja un reguero de motas que se abre en
	# abanico segun avanza (por eso el desvio lateral crece con 's').
	if t < dur:
		var vuela: float = clampf(t / maxf(0.01, dur), 0.0, 1.0)
		var a: Vector2 = e["a"]
		for i in 12:
			var s: float = clampf(vuela * 1.35 - float(i) * 0.06, 0.0, 1.0)
			if s <= 0.0:
				continue
			var p: Vector2 = a.lerp(b, s)
			# Se abre en abanico: perpendicular al camino y creciendo con el recorrido.
			var eje: Vector2 = (b - a).normalized()
			var lat := Vector2(-eje.y, eje.x)
			p += lat * sin(float(i) * 2.3 + g) * rg * 0.55 * s
			p.y += rg * 0.20 * s * s      # el polvo pesa: cae un poco por el camino
			_c.draw_circle(p, maxf(1.5, rg * (0.10 + 0.16 * s)),
				Color(polvo.r, polvo.g, polvo.b, 0.70 * (1.0 - 0.35 * s)))
		return

	# 'w' recorre lo que queda DESPUES del impacto: la nube se abre donde cae, no por el camino.
	var w: float = clampf((t - dur) / Mod.COLETA_ESPORAS, 0.0, 1.0)
	# LA APERTURA es rapida y luego se frena: el polvo sale de golpe y despues solo flota. Con una
	# rampa lineal la nube se leia como un anillo creciendo, o sea como una onda de choque.
	var abre: float = sqrt(w)
	# Y SE DESVANECE TARDE. Hasta el 0,55 esta a plena opacidad -- lo que dice que se QUEDA -- y solo
	# entonces empieza a irse. Bajando desde el principio pasa por delante y no cubre nada.
	var alfa: float = 1.0 if w < 0.55 else 1.0 - (w - 0.55) / 0.45

	# EL SOPLIDO inicial, corto: el fogonazo palido del momento en que revienta.
	if w < 0.18:
		_c.draw_circle(b, rg * (0.30 + 1.1 * w), Color(polvo.r, polvo.g, polvo.b, (0.18 - w) * 3.0))

	# LA NUBE: catorce bolas a distancias y tamaños desiguales, abriendose. Deshilachada a proposito,
	# como el vapor: un disco limpio se lee como una explosion, y esto tiene que leerse como algo que
	# se expande y SE QUEDA. Y BAJA un poco segun se abre -- el polvo pesa, y es lo que dice que se
	# esta posando en vez de subiendo como humo.
	# MUCHAS Y PEQUEÑAS, Y CON POCO ALFA CADA UNA. Es POLVO: la densidad tiene que salir de que se
	# SOLAPEN, no de que cada bola sea opaca. Con catorce bolas gordas a 0,42 se veian las catorce
	# bolas, no la nube.
	for i in 22:
		var ang: float = TAU * float(i) / 22.0 + g
		# EL DESFASE ARRANCA CASI EN CERO Y NO A MEDIO RADIO. Con todas a partir del 0,55 del radio la
		# nube salia HUECA -- un donut de polvo con un agujero negro justo encima del objetivo, que es
		# el unico sitio que de verdad tiene que tapar. Repartidas desde el centro hasta el borde, el
		# medio se llena solo por acumulacion.
		var desfase: float = 0.12 + 1.00 * absf(sin(float(i) * 2.7 + g))
		var dist: float = rg * (0.20 + 1.05 * abre) * desfase
		var rp: float = rg * (0.16 + 0.20 * abre) * (0.6 + 0.6 * absf(cos(float(i) * 1.9 + g)))
		var p: Vector2 = b + Vector2(cos(ang), sin(ang)) * dist + Vector2(0.0, rg * 0.26 * w * w)
		_c.draw_circle(p, rp, Color(polvo.r, polvo.g, polvo.b, 0.30 * alfa))
	# Y el cuerpo central, que es lo que de verdad tapa.
	_c.draw_circle(b + Vector2(0.0, rg * 0.20 * w * w), rg * (0.30 + 0.62 * abre),
		Color(polvo.r, polvo.g, polvo.b, 0.26 * alfa))

	# LAS MOTAS QUE SE POSAN: puntos sueltos y opacos cayendo, que duran mas que la nube. Son lo que
	# dice que esto no se ha disipado -- que sigue ahi, en el aire y encima de ti. Sin ellas la nube
	# se desvanece del todo y la habilidad se lee como un humo decorativo.
	for i in 9:
		var a2: float = TAU * float(i) / 9.0 + g * 1.7
		var cae: float = w * w
		var pm: Vector2 = b + Vector2(cos(a2), sin(a2)) * rg * (0.5 + 1.5 * abre) \
			+ Vector2(sin(g + float(i)) * rg * 0.12, rg * (0.10 + 1.05 * cae))
		_c.draw_circle(pm, maxf(1.5, rg * 0.075 * (1.0 - 0.4 * w)),
			Color(polvo.r, polvo.g, polvo.b, 0.90 * (1.0 - w * 0.75)))


# EL ALETEO CEGADOR de la polilla. "Se te viene a la cara y bate. No pega: te llena los ojos de
# polvo y para cuando ves algo, ya no esta donde la buscabas."
#
# NO ES LA NUBE, y por eso son dos estilos y no uno. La nube es polvo que se QUEDA flotando y cubre a
# quien pille; esto es una RAFAGA -- un golpe de aire con polvo dentro que llega, ciega y pasa. Lo
# cuentan tres cosas: los dos ARCOS de ala barriendo (la nube no tiene alas), que el polvo va en
# vetas ALARGADAS en la direccion del golpe en vez de en bolas, y que se va rapido (coleta corta).
#
# Hasta hoy pedia ESCUPITAJO, o sea una bola de saliva con parabola: una polilla escupiendo.
func _pintar_aleteo(e: Dictionary) -> void:
	var b: Vector2 = e["b"]
	var a: Vector2 = e["a"]
	var t: float = float(e["t"])
	var dur: float = float(e["dur"])
	var g: float = float(e["semilla"])
	var col: Color = e["col"]
	var polvo: Color = Color(0.94, 0.93, 0.88).lerp(col, 0.20)
	var caja: float = clampf(float(e["ancho"]) * 0.72, 38.0, 118.0)
	var w: float = clampf(t / maxf(0.01, dur + Mod.COLETA_ALETEO), 0.0, 1.0)
	var alfa: float = 1.0 if w < 0.55 else 1.0 - (w - 0.55) / 0.45
	if alfa <= 0.0:
		return
	var eje: Vector2 = (b - a).normalized()
	if eje == Vector2.ZERO:
		eje = Vector2.DOWN
	var lat := Vector2(-eje.y, eje.x)

	# LOS DOS ARCOS DE ALA, uno a cada lado, barriendo hacia delante. Son lo que dice que esto lo hace
	# un bicho CON ALAS y no un soplido cualquiera. Se abren y se cierran con el golpe.
	var barre: float = clampf(w / 0.45, 0.0, 1.0)
	for k in 2:
		var lado: float = 1.0 if k == 0 else -1.0
		var centro: Vector2 = a.lerp(b, 0.30 + 0.30 * barre)
		var r: float = caja * (0.30 + 0.55 * barre)
		var a0: float = eje.angle() + lado * (0.25 + 1.05 * barre)
		var a1: float = eje.angle() + lado * (0.25 + 0.25 * barre)
		_c.draw_arc(centro, r, minf(a0, a1), maxf(a0, a1), 14,
			Color(polvo.r, polvo.g, polvo.b, 0.55 * alfa * (1.0 - barre * 0.4)),
			maxf(2.0, caja * 0.07), true)

	# LAS VETAS DE POLVO: rayas ALARGADAS en la direccion del golpe, no bolas. Es lo que separa una
	# rafaga de una nube -- el polvo aqui no flota, lo empujan.
	for i in 11:
		var s: float = clampf(w * 1.5 - float(i) * 0.05, 0.0, 1.0)
		if s <= 0.0:
			continue
		var off: float = sin(float(i) * 2.7 + g) * caja * 0.55 * (0.35 + 0.65 * s)
		var p: Vector2 = a.lerp(b, s) + lat * off
		var largo: float = caja * (0.18 + 0.22 * s)
		_c.draw_line(p - eje * largo * 0.5, p + eje * largo * 0.5,
			Color(polvo.r, polvo.g, polvo.b, 0.75 * alfa * (1.0 - s * 0.45)),
			maxf(1.5, caja * 0.05), true)

	# Y EL DESTELLO EN LA CARA al llegar: el momento en que te ciega. Corto y solo al final del vuelo.
	if w > 0.42 and w < 0.72:
		var k2: float = 1.0 - absf((w - 0.57) / 0.15)
		_c.draw_circle(b, caja * 0.34 * k2, Color(polvo.r, polvo.g, polvo.b, 0.45 * k2 * alfa))


# EL MICELIO: el cordon del miconido. No es un latigazo (que es lo que reproducia hasta hoy, o sea
# el ataque basico de la Aberracion, verdugones de tentaculo sobre la carne): es "un cordon blanco,
# fino como un hilo y duro como un alambre, que te cruza la pierna y se queda enganchado".
#
# Asi que SUBE DEL SUELO, no llega por el aire, y no deja marca: se ENROSCA. Se dibuja a la altura de
# las PIERNAS del golpeado, con un par de vueltas -- es el par visual del Enraizado que aplica.
func _pintar_micelio(e: Dictionary) -> void:
	var b: Vector2 = e["b"]
	var t: float = float(e["t"])
	var dur: float = float(e["dur"])
	var g: float = float(e["semilla"])
	var caja: float = clampf(float(e["ancho"]) * 0.72, 38.0, 118.0)
	# A LA ALTURA DE LAS PIERNAS, no del pecho: la habilidad dice "te cruza la pierna". Ahi ademas no
	# se pisa con el numero de daño, que sale por arriba.
	var pie: Vector2 = b + Vector2(0.0, caja * 0.42)
	var hilo := Color(0.93, 0.92, 0.86)
	# UN SOLO RELOJ PARA LAS TRES PARTES, y no uno por cada una. El primer intento tenia un 'v' que
	# arrancaba en el impacto y un 'sale' que corria durante el vuelo, y con dos relojes distintos las
	# vueltas ya estaban dibujadas en el fotograma CERO -- o sea que el cordon llegaba a un nudo que ya
	# estaba hecho. Con uno solo, el orden se lee en la propia cuenta: primero llega, luego aprieta.
	var w: float = clampf(t / maxf(0.01, dur + Mod.COLETA_MICELIO), 0.0, 1.0)
	var alfa: float = 1.0 if w < 0.62 else 1.0 - (w - 0.62) / 0.38
	if alfa <= 0.0:
		return
	var sale: float = clampf(w / 0.30, 0.0, 1.0)              # el cordon llega en el primer tercio
	var aprieta: float = clampf((w - 0.26) / 0.44, 0.0, 1.0)  # y luego se enrosca

	# EL CORDON SUBIENDO DEL SUELO. Dos hilos que nacen JUSTO DEBAJO del golpeado y suben hasta la
	# pierna. Van combados hacia fuera: un hilo recto se lee como una cuerda tirada, y este TIRA.
	#
	# NACEN CERCA, y esto hubo que corregirlo mirando: a caja·1,5 de distancia (105 px) arrancaban
	# fuera de la pantalla y lo que se veia era una raya casi horizontal cruzando el ancho entero --
	# no un cordon que sube del suelo, una cuerda tendida. Lo que dice "del suelo" es que venga de
	# ABAJO, no de lejos.
	for k in 2:
		var lado: float = 1.0 if k == 0 else -1.0
		# Y NO MUY ABAJO: a caja·0,80 el arranque se salia por debajo de la tarjeta y el cordon aparecia
		# cortado, naciendo de la nada en el borde de la pantalla.
		var desde: Vector2 = pie + Vector2(lado * caja * (0.50 + 0.16 * absf(sin(g + float(k)))),
			caja * (0.46 + 0.12 * absf(cos(g + float(k)))))
		var pts := PackedVector2Array()
		for i in 10:
			var s: float = float(i) / 9.0
			var p: Vector2 = desde.lerp(pie, s * sale)
			p.x += lado * sin(s * PI) * caja * 0.08      # se arquea hacia fuera
			pts.append(p)
		_c.draw_polyline(pts, Color(hilo.r, hilo.g, hilo.b, 0.85 * alfa), maxf(2.0, caja * 0.05), true)

	# LAS VUELTAS: dos anillos apretandose sobre la pierna. Es lo que separa esto de un latigazo --
	# aquel pasa y deja marca, este se queda dando vueltas. El segundo entra mas tarde, para que se
	# lean como dos vueltas seguidas y no como un dibujo que aparece de golpe.
	for k in 2:
		var q: float = clampf(aprieta * 1.35 - float(k) * 0.30, 0.0, 1.0)
		if q <= 0.0:
			continue
		var cy: float = pie.y - caja * (0.04 + 0.17 * float(k))
		# APRIETA: el anillo empieza ancho y se cierra sobre la pierna.
		var rx: float = caja * (0.38 - 0.17 * q)
		_c.piezas_arma._anillo(Vector2(pie.x, cy), rx, rx * 0.34,
			Color(hilo.r, hilo.g, hilo.b, 0.95 * alfa), maxf(2.0, caja * 0.045))

	# Y LOS HILILLOS que se ramifican del nudo hacia abajo, buscando el suelo. Cortos y finos: es
	# micelio, no raices -- las raices del trent son otra cosa y tienen su propio estilo.
	for i in 5:
		var ang: float = PI * 0.5 + (float(i) - 2.0) * 0.42 + sin(g * 2.1) * 0.25
		var largo: float = caja * (0.16 + 0.12 * absf(sin(g + float(i) * 1.7))) * aprieta
		if largo <= 0.0:
			continue
		var dirh := Vector2(cos(ang), sin(ang))
		_c.draw_line(pie, pie + dirh * largo, Color(hilo.r, hilo.g, hilo.b, 0.60 * alfa),
			maxf(1.5, caja * 0.028), true)


# ============================================================
#  LOS DE LOS ENEMIGOS (ver CombatFX.Estilo, del 9 en adelante)
# ============================================================

# SPLAT: EL BICHO SALTA ENCIMA. UN SOLO cuerpo, gordo y redondo, que sale DE SU TARJETA, describe un
# salto y aterriza aplastando a todos los que pille debajo. Es el Reventon del slime y el
# Aplastamiento del Rey.
#
# DOS COSAS QUE SON EL 90% DE QUE FUNCIONE:
#  1. Es UNO, no uno por victima. De eso se encarga CombatFX._TGestosFx._marcar_efectos_de_grupo, que deja una
#     sola portadora por tanda. Antes caian tres bolas sueltas sobre tres tarjetas, que es
#     justamente lo que no pasa cuando un bicho enorme te salta encima.
#  2. SALE DEL BICHO, no del cielo. Un salto tiene origen; una piedra que cae del techo, no. Por eso
#     'a' se queda siendo la tarjeta del atacante (no se toca en alta()) y aqui se dibuja el arco.
#
# El tamaño sale de 'ancho' (lo que abarca el grupo alcanzado), no del peso: si aplasta a cuatro
# tiene que TAPARLOS a los cuatro, o el dibujo estaria mintiendo sobre a quien pega.
func _pintar_splat(e: Dictionary) -> void:
	var a: Vector2 = e["a"]
	var b: Vector2 = e["b"]
	var col: Color = e["col"]
	var t: float = e["t"]
	var dur: float = float(e["dur"])
	# Radio del cuerpo: la mitad de lo que abarca, con un suelo para que en 1v1 siga siendo gordo.
	var r: float = maxf(26.0, float(e["ancho"]) * 0.5)
	var claro := Color(minf(1.0, col.r + 0.3), minf(1.0, col.g + 0.3), minf(1.0, col.b + 0.3), 1.0)
	if t < dur:
		# EL SALTO: va de su tarjeta a donde aterriza, subiendo por el camino. La altura sale de la
		# distancia, y el ARRANQUE es lento y la caida rapida (u*u), que es como cae un cuerpo.
		var u: float = clampf(t / maxf(dur, 0.01), 0.0, 1.0)
		var p: Vector2 = a.lerp(b, u)
		p.y -= sin(u * PI) * minf(150.0, a.distance_to(b) * 0.45 + 60.0)
		# Se encoge al despegar y se estira al caer: da el peso. Redondo por las dos mitades (aun
		# no toca nada), y se dibuja apoyado en su parte baja para que el aterrizaje no de un salto.
		var estira: float = 0.85 + 0.5 * u
		_masa(p + Vector2(0.0, r * estira), r / estira, r * estira, r * estira, col, claro, 0.95)
		return
	# APLASTADO. La clave: NO se encoge entero, SE CHAFA CONTRA EL SUELO. Primero se aplana la parte
	# de ABAJO (que es la que toca) mientras arriba sigue siendo una cupula redonda, y la masa se
	# escurre hacia los LADOS. Solo despues empieza a bajar el techo.
	var v: float = clampf((t - dur) / 0.34, 0.0, 1.0)
	# Abajo se chafa deprisa: a un tercio del golpe ya esta plano contra el suelo.
	var abajo: float = r * maxf(0.0, 1.0 - v * 3.0)
	# Arriba aguanta redondo bastante mas: es lo que lo mantiene con forma de slime y no de tortita.
	var arriba: float = r * (1.0 - 0.55 * v)
	# Y lo que no cabe a lo alto sale a lo ancho.
	var ancho: float = r * (1.0 + 0.6 * v)
	var alfa: float = 1.0 - v
	if arriba > 0.5:
		_masa(b, ancho, arriba, abajo, col, claro, 0.92 * alfa)
	# ONDA de impacto: un anillo bajo y ancho que se abre por el suelo. Es lo que dice "esto ha
	# pegado a TODO lo de aqui debajo" mejor que la propia mancha.
	var ro: float = r * (1.0 + 1.1 * v)
	_c.draw_arc(b, ro, 0.0, TAU, 30, Color(claro.r, claro.g, claro.b, 0.55 * alfa),
		maxf(2.0, r * 0.10 * (1.0 - v)), true)
	# Y las GOTAS que saltan al reventar, para que no sea una tortita limpia.
	for i in 7:
		var ang: float = float(e["semilla"]) + TAU * float(i) / 7.0
		var dir := Vector2(cos(ang), -absf(sin(ang)) * 0.7)
		_c.draw_circle(b + dir * ancho * (0.8 + 0.55 * v), maxf(1.5, r * 0.11 * (1.0 - v)),
			Color(col.r, col.g, col.b, 0.8 * alfa))


# EL RADIO DE UN EFECTO QUE CUBRE A VARIOS. 'ancho' es lo que abarca el grupo alcanzado (lo pone
# CombatFX._TGestosFx._marcar_efectos_de_grupo en la portadora); 'k' es cuanto de eso ocupa este dibujo y
# 'suelo' el minimo para que en 1v1 siga viendose gordo.
#
# Se saca del ANCHO y no del peso del golpe a proposito: el dibujo tiene que tapar justo a quien
# pega. Si el tamaño saliera del daño, un area floja se veria pequeña aunque alcanzara a cuatro, y
# la animacion estaria mintiendo sobre a quien toca.
func _radio_grupo(e: Dictionary, k: float, suelo: float) -> float:
	return maxf(maxf(suelo, float(e["r"])), float(e["ancho"]) * k)


# UNA MASA CON LAS DOS MITADES INDEPENDIENTES: 'arriba' y 'abajo' son los radios verticales de la
# mitad de arriba y la de abajo, y 'apoyo' es el punto donde toca el suelo.
#
# Es lo que permite que un slime se aplaste COMO SE APLASTA de verdad: la parte de abajo se chafa
# contra el suelo primero (abajo -> 0) mientras la de arriba sigue siendo una cupula redonda, y solo
# despues se va bajando el techo. Con una elipse normal -las dos mitades iguales- lo unico que se
# puede hacer es encogerla entera, y eso parece una bola que se desinfla, no algo que se estampa.
#
# El punto de APOYO no se mueve en todo el aplastamiento: la masa crece hacia los lados y hacia
# arriba, nunca hacia abajo. Si se dibujara centrada, al ensancharse se hundiria en el suelo.
func _masa(apoyo: Vector2, rx: float, arriba: float, abajo: float,
		col: Color, claro: Color, alfa: float) -> void:
	var centro: Vector2 = apoyo - Vector2(0.0, abajo)
	var pts := PackedVector2Array()
	var n := 22
	for i in n:
		var ang: float = TAU * float(i) / float(n)
		var y: float = sin(ang)
		# El radio vertical cambia segun se este dibujando la mitad de arriba o la de abajo.
		pts.append(centro + Vector2(cos(ang) * rx, -y * (arriba if y > 0.0 else abajo)))
	Poligono.relleno(_c, pts, Color(col.r, col.g, col.b, alfa))
	# El brillo, arriba a la izquierda: es lo que le da volumen de gelatina.
	_c.draw_circle(centro + Vector2(-rx * 0.32, -arriba * 0.42),
		maxf(1.0, minf(rx, maxf(arriba, 1.0)) * 0.3),
		Color(claro.r, claro.g, claro.b, 0.5 * alfa))


# Una masa gelatinosa: elipse rellena + brillo arriba. La usan el splat y el escupitajo.
func _blob(p: Vector2, rx: float, ry: float, col: Color, claro: Color, alfa: float) -> void:
	var pts := PackedVector2Array()
	var n := 16
	for i in n:
		var k: float = TAU * float(i) / float(n)
		pts.append(p + Vector2(cos(k) * rx, sin(k) * ry))
	Poligono.relleno(_c, pts, Color(col.r, col.g, col.b, alfa))
	# El brillo va ARRIBA A LA IZQUIERDA siempre: es lo que le da volumen y lo separa de una mancha.
	_c.draw_circle(p + Vector2(-rx * 0.3, -ry * 0.35), maxf(1.0, minf(rx, ry) * 0.32),
		Color(claro.r, claro.g, claro.b, 0.55 * alfa))


# ESCUPITAJO: una bola pequeña con PARABOLA. No va en linea recta como el proyectil de fuego: sube
# y cae, que es lo que hace que se lea como algo escupido y no como algo lanzado con puntería.
# Al llegar deja un goteron que se escurre.
func _pintar_escupitajo(e: Dictionary) -> void:
	var a: Vector2 = e["a"]
	var b: Vector2 = e["b"]
	var col: Color = e["col"]
	var r: float = e["r"] * 0.7   # pequeño a proposito: la Rociada son DOS de estos
	var t: float = e["t"]
	var dur: float = float(e["dur"])
	var claro := Color(minf(1.0, col.r + 0.3), minf(1.0, col.g + 0.3), minf(1.0, col.b + 0.3), 1.0)
	var u: float = clampf(t / maxf(dur, 0.01), 0.0, 1.0)
	if u < 1.0:
		# PARABOLA: interpolacion recta + una campana hacia arriba. La altura sale de la distancia,
		# asi que un escupitajo corto no hace un arco absurdo.
		var p: Vector2 = a.lerp(b, u)
		var alto: float = minf(70.0, a.distance_to(b) * 0.32)
		p.y -= sin(u * PI) * alto
		# Se aplasta un poco en la direccion de marcha (como una gota en el aire).
		_blob(p, r * 1.15, r * 0.85, col, claro, 0.92)
		# Estela de gotitas detras, que es lo que lo hace baboso.
		for i in 3:
			var ur: float = u - 0.07 * float(i + 1)
			if ur <= 0.0:
				continue
			var q: Vector2 = a.lerp(b, ur)
			q.y -= sin(ur * PI) * alto
			_c.draw_circle(q, maxf(1.0, r * (0.4 - 0.1 * float(i))),
				Color(col.r, col.g, col.b, 0.4 - 0.1 * float(i)))
		return
	# IMPACTO: se abre y se escurre hacia abajo.
	var v: float = clampf((t - dur) / 0.22, 0.0, 1.0)
	var alfa: float = 1.0 - v
	_blob(b, r * (1.0 + 1.3 * v), r * (1.0 - 0.4 * v), col, claro, 0.85 * alfa)
	_c.draw_line(b, b + Vector2(0.0, r * 1.8 * v), Color(col.r, col.g, col.b, 0.6 * alfa),
		maxf(1.0, r * 0.35), true)


# AURA: el bicho se enciende A SI MISMO. No viaja: se queda en su tarjeta, latiendo. Es la Ignicion
# del slime de fuego (y vale para cualquier buff: Caparazon, Muralla, Endurecerse).
func _pintar_aura(e: Dictionary) -> void:
	var b: Vector2 = e["b"]
	var col: Color = e["col"]
	var r: float = e["r"]
	var t: float = e["t"]
	# Vive bastante mas que su "vuelo": un buff tiene que lucir.
	var u: float = clampf(t / maxf(float(e["dur"]) + 0.55, 0.05), 0.0, 1.0)
	if u >= 1.0:
		return
	var claro := Color(minf(1.0, col.r + 0.4), minf(1.0, col.g + 0.35), minf(1.0, col.b + 0.2), 1.0)
	# Entra deprisa y se va despacio, para que se vea el estallido inicial.
	var alfa: float = (u / 0.18) if u < 0.18 else (1.0 - (u - 0.18) / 0.82)
	var g: float = float(e["semilla"])
	# LENGUAS que suben, repartidas alrededor y ondeando. Son lo que lo lee como fuego y no como
	# un circulo de color.
	for i in 10:
		var ang: float = g + TAU * float(i) / 10.0
		var onda: float = sin(t * 9.0 + float(i) * 1.7)
		var largo: float = r * (1.5 + 0.5 * onda)
		var base: Vector2 = b + Vector2(cos(ang) * r * 1.25, sin(ang) * r * 0.75)
		var punta: Vector2 = base + Vector2(onda * r * 0.35, -largo)
		_c.draw_line(base, punta, Color(claro.r, claro.g, claro.b, 0.55 * alfa),
			maxf(1.5, r * 0.22), true)
	# Y un halo pegado al cuerpo, que late.
	_c.draw_arc(b, r * (1.5 + 0.12 * sin(t * 7.0)), 0.0, TAU, 26,
		Color(col.r, col.g, col.b, 0.45 * alfa), maxf(2.0, r * 0.3), true)


# VORTICE: una espiral que se CIERRA sobre la victima. Es lo del abismo: no te golpea, te succiona.
# Brazos que giran hacia dentro y un nucleo negro que se traga la luz.
func _pintar_vortice(e: Dictionary) -> void:
	var b: Vector2 = e["b"]
	var col: Color = e["col"]
	# Igual que la explosion: si se traga a tres, es UN remolino ancho. Los brazos ya se abren a
	# 3 x r, asi que el factor va bajo (0.17) para que con cuatro objetivos no salga de la pantalla.
	var r: float = _radio_grupo(e, 0.17, 8.0)
	var t: float = e["t"]
	var u: float = clampf(t / maxf(float(e["dur"]) + 0.35, 0.05), 0.0, 1.0)
	if u >= 1.0:
		return
	var alfa: float = 1.0 - u * u
	var claro := Color(minf(1.0, col.r + 0.5), minf(1.0, col.g + 0.5), minf(1.0, col.b + 0.55), 1.0)
	# Los brazos se cierran: el radio exterior encoge segun avanza.
	var rad: float = r * (3.0 - 1.9 * u)
	var giro: float = float(e["semilla"]) + t * 5.5
	# Cinco brazos, cada uno una polilinea que va enroscandose hacia el centro.
	for i in 5:
		var pts := PackedVector2Array()
		var base_ang: float = giro + TAU * float(i) / 5.0
		for j in 9:
			var k: float = float(j) / 8.0
			# El angulo crece con k: eso es lo que lo curva (una espiral, no un radio recto).
			var ang: float = base_ang + k * 2.1
			var d: float = rad * (1.0 - k * 0.85)
			pts.append(b + Vector2(cos(ang) * d, sin(ang) * d * 0.72))
		_c.draw_polyline(pts, Color(claro.r, claro.g, claro.b, 0.5 * alfa), maxf(1.5, r * 0.16), true)
	# NUCLEO: negro de verdad, que es lo que le da el fondo de pozo.
	var nr: float = rad * 0.30
	_c.draw_circle(b, nr, Color(0.02, 0.01, 0.05, 0.85 * alfa))
	_c.draw_arc(b, nr, 0.0, TAU, 22, Color(col.r, col.g, col.b, 0.7 * alfa), maxf(1.5, r * 0.2), true)


# ARRASTRE: el bicho embiste (de eso se encarga CombatFX) y SE LLEVA UNA LLAMA por delante. La
# Llamarada del slime de fuego no se lanza: le sale el fuego encima y avanza con el.
#
# Se dibuja a lo largo del trayecto a->b, que es el mismo que recorre su tarjeta al embestir.
func _pintar_arrastre(e: Dictionary) -> void:
	var a: Vector2 = e["a"]
	var b: Vector2 = e["b"]
	var col: Color = e["col"]
	var r: float = e["r"]
	var t: float = e["t"]
	var dur: float = float(e["dur"])
	var claro := Color(minf(1.0, col.r + 0.45), minf(1.0, col.g + 0.35), minf(1.0, col.b + 0.1), 1.0)
	var u: float = clampf(t / maxf(dur, 0.01), 0.0, 1.0)
	var fin: float = clampf((t - dur) / 0.20, 0.0, 1.0)
	var alfa: float = 1.0 if u < 1.0 else 1.0 - fin
	if alfa <= 0.0:
		return
	var p: Vector2 = a.lerp(b, minf(u, 1.0))
	var g: float = float(e["semilla"])
	# CUANTO ABARCA A LO ANCHO. Es la diferencia entre la Llamarada (uno solo: una lengua estrecha
	# que va con el bicho) y la Combustion (area: el slime se pone al rojo y ARRASA de lado a lado).
	# Sale de lo alcanzado, no del daño, por lo mismo que en _radio_grupo.
	var media: float = maxf(r * 1.6, float(e["ancho"]) * 0.42)
	var dir: Vector2 = (b - a).normalized() if a.distance_to(b) > 1.0 else Vector2.RIGHT
	var lado := Vector2(-dir.y, dir.x)
	# Mas lenguas cuanto mas ancho, o al ensanchar quedaban cuatro pelos sueltos y se veia el hueco.
	var n: int = clampi(int(media / 14.0), 7, 26)
	for i in n:
		var k: float = float(i) / float(n - 1) - 0.5
		var onda: float = sin(t * 16.0 + float(i) * 1.3 + g)
		# Las de los bordes son mas cortas: le da forma de frente de fuego y no de peine.
		var perfil: float = 1.0 - 0.45 * absf(k) * 2.0
		var largo: float = r * (1.3 + 0.6 * onda) * maxf(0.35, perfil)
		var base: Vector2 = p + lado * k * media * 2.0
		_c.draw_line(base, base + dir * largo + lado * onda * r * 0.25,
			Color(claro.r, claro.g, claro.b, 0.7 * alfa), maxf(1.5, r * 0.26), true)
	# Nucleo caliente pegado al bicho. Se estira a lo ancho con el frente.
	var pts := PackedVector2Array()
	for i in 14:
		var ang: float = TAU * float(i) / 14.0
		pts.append(p + lado * cos(ang) * media * 0.7 + dir * sin(ang) * r * 0.75)
	Poligono.relleno(_c, pts, Color(col.r, col.g, col.b, 0.7 * alfa))
