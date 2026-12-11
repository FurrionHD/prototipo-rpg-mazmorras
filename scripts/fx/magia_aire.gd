# ============================================================
#  magia_aire.gd
#  LOS EFECTOS DE LAS MAGIAS en el mapa (26/09/2026, las comunes de 1 frase; los eligio el usuario):
#  POR EL SUELO (SueloRoto: la ficha del hechizo dice cual en SpellData.suelo_mapa; MAGIA_* en el orden de Modo):
#    ALIENTO   Brasa: un aliento de dragon. BOCANADAS de fuego que salen de la mano y se abren por el cono, crecen,
#              suben en puntas y se hacen humo (blancas por dentro, rojas por fuera), humo oscuro detras y el suelo
#              ennegrecido con ascuas que se apagan.
#    LLUVIA    Rocio: una nube baja sobre la franja y una lluvia fuerte que la recorre desde ti; cada gota salpica
#              al caer y deja charcos que luego se secan.
#    ORBE      Pulso menor: una bolita violeta con estela que va recta; en el primero revienta en un anillo
#              relleno y un destello. ORBE_FALLA: no habia nadie, se apaga al final del recorrido.
#    BOLA      Descarga: una bola electrica chisporroteando hasta el primero; revienta en un fogonazo y de ella
#              salen los ARCOS de la cadena. BOLA_FALLA: se deshace en chispas.
#    ANDANADA  Andanada ignea: cuatro bolas de fuego caen del cielo, una tras otra, en sus puntos del circulo
#              (puntos_andanada); su sombra crece en el suelo antes y cada una revienta en una bocanada.
#    OLA       Torrente: una ola de verdad se levanta delante de ti y recorre la franja, con cresta de espuma y
#              rociada por delante; detras deja el suelo mojado. Arrastra (el empuje lo pone la ficha).
#    RAYO_CIELO Rayo: un relampago cae del cielo sobre el primero (fogonazo, onda y chamusquina); de ahi salen los
#              ARCOS de la cadena.
#    HELICE    Pulso arcano (su dibujo): DOS orbes que avanzan girando uno alrededor del otro y se cruzan (doble
#              helice); se juntan al llegar y revientan dos veces. HELICE_FALLA: se apagan al final.
#  SOBRE UN CUERPO (CombatTactico._on_dibujo_mapa):
#    ARCO      el salto de una cadena: un rayo quebrado RELLENO de pecho a pecho que chisporrotea.
#    CURA      Vendaje de luz: una columna de luz calida cae sobre el aliado, una venda de luz le rodea el pecho
#              y suben destellos.
#    MALDICION Debilidad: una niebla violeta cae sobre el enemigo y lo aplasta (galones hacia abajo, anillo que
#              se cierra a sus pies, gotas oscuras).
#    FORTALECER Fortaleza: un aura roja sube por el cuerpo (galones hacia arriba, anillo que se abre, destello).
#    FILO      los Filos: el elemento viaja en arco de tu mano a su arma y revienta en ella. Con 'cuerpo' (los
#              MANTOS, 26/09): la esfera le envuelve entero y DOS CINTAS le suben en espiral de los pies a la cabeza
#              (tres vueltas) y rematan en un destello sobre ella; el aura que se queda es la de ImbueVisual.
#  Y POR EL SUELO, tambien:
#    LAVA      Mar de brasas: el suelo se raja desde ti, las grietas se llenan de lava, salen llamas y luego se
#              enfria (rojo -> negro).
#    JABALINA  Venablo de tormenta: dos lanzas de rayo, una tras otra, rectas al primero; revientan en chispazos.
#    MIASMA    Debilidad (26/09: "no hay un efecto previo que dispare la debilidad"): una bola de maldicion baja sobre
#              el centro del circulo, revienta y una ola de miasma se abre por el suelo; a cada uno le entra la
#              MALDICION (sobre el cuerpo) cuando le alcanza.
#    ONDA_FUERZA Fortaleza (lo mismo, 26/09): concentras el poder (motas rojas que se juntan en tu pecho), un
#              fogonazo y una onda de fuerza sale de ti por el suelo; a cada uno de los tuyos le entra el aura
#              (FORTALECER) cuando le llega.
#  NADA DE LINEAS peladas (bandas rellenas con halo, cometas y destellos de BarridoAire). Coordenadas de MUNDO;
#  el suelo SIN achatar; lo que va en el aire, a su altura por K. Todo sale de una semilla.
# ============================================================
extends Node2D
class_name MagiaAire

# Los del suelo van en el orden de SueloRoto.Tipo.MAGIA_*: no reordenar.
enum Modo { ALIENTO, LLUVIA, ORBE, BOLA, ORBE_FALLA, BOLA_FALLA, ANDANADA, OLA, RAYO_CIELO, HELICE, HELICE_FALLA,
	LAVA, JABALINA, JABALINA_FALLA, MIASMA, ONDA_FUERZA,
	ARCO, CURA, MALDICION, FORTALECER, FILO, VIENTO_HIELO }   # VIENTO_HIELO (06/12): la Barrida helada, viento_hielo.gd

const K := 0.7071
const Z_ENCIMA := Game.Z_ENCIMA_PERSONAJES + 80

# EL ALIENTO
const T_ALIENTO := 0.34          # lo que tarda el frente de llama en llegar al fondo del cono
const T_SOSTIENE := 0.22         # lo que se queda entero
const T_RECOGE := 0.3            # y lo que tarda la cola en alcanzar al frente (se va hacia delante)
const BOCANADAS := 30
const T_EMITE := 0.5             # lo que dura el soplo (salen bocanadas todo ese rato)

# LA LLUVIA
const T_FRENTE := 0.32           # lo que tarda la lluvia en recorrer la franja desde ti
const T_LLUEVE := 1.0            # lo que llueve en total
const T_CAIDA := 0.16            # lo que tarda una gota en caer
const GOTAS := 170

# EL ORBE Y LA BOLA
const V_ORBE := 380.0
const V_BOLA := 300.0
const T_REVIENTA := 0.3
const RAYO := Color(1.0, 0.9, 0.25)

# LA ANDANADA
const T_ENTRE_BOLAS := 0.1       # entre una bola y la siguiente
const T_CAE_BOLA := 0.24         # lo que tarda una bola en caer

# LA OLA
const T_OLA := 0.55              # lo que tarda en recorrer la franja

# EL RAYO DEL CIELO
const T_RAYO_CAE := 0.08

# LA HELICE
const V_HELICE := 260.0

# LA LAVA
const T_LAVA := 0.8              # lo que tarda el frente de lava en llegar al fondo (se ve avanzar, como el martillo)
# Cada trozo vive a SU ritmo desde que se abre (se abre desde ti hacia delante y se va igual): arde, se enfria y
# se deshace en polvo.
const T_VIVE_LAVA := 0.9
const T_ENFRIA_LAVA := 0.5
const T_DESHACE_LAVA := 0.45
const LAVA := Color(1.0, 0.45, 0.08)

# LA JABALINA
const V_JABALINA := 520.0
const T_ENTRE_LANZAS := 0.1

# LA MIASMA (la Debilidad por el suelo)
const T_CAE_MALDICION := 0.3
const T_EXPANDE := 0.32

# LA ONDA DE FUERZA (la Fortaleza por el suelo)
const T_CARGA := 0.24
const T_ONDA_FUERZA := 0.3

# LA MALDICION Y LA FORTALEZA
const T_SOBRE := 0.8

# LA CURA
const T_CURA := 0.95

# EL ARCO
const T_ARCO := 0.28

var modo: int = Modo.ORBE
var forma: CombatFormas.Forma = null
var color: Color = RAYO
var _t: float = 0.0
var _ritmo: float = 1.0
var _rng := RandomNumberGenerator.new()
var _o: Vector2 = Vector2.ZERO
var _dir: Vector2 = Vector2.RIGHT
var _lat: Vector2 = Vector2.DOWN
var _r: float = 30.0
var _largo: float = 60.0
var _ancho: float = 30.0
var _humos: Array = []
var _bocanadas: Array = []
var _manchas: Array = []
var _ascuas: Array = []
var _chispas: Array = []
var _gotas: Array = []
var _charcos: Array = []
var _nubes: Array = []
var _motas: Array = []
var _puntos: Array = []
var _cuerpo_filo: bool = false
var _suelo: Node2D = null
var _delante: Node2D = null
var _brillo: Node2D = null


# LA ANDANADA: donde cae cada bola dentro del circulo apuntado. Sale SOLO de la forma (su centro, en la rejilla
# de 1/16 en la que viaja por red), asi que quien resuelve, el dibujo y el espejo sacan los mismos puntos.
const R_BOLA := 16.0
# LO QUE ALCANZA EL REVENTON de cada bola (10/11, "que exploten minimo a 40 o 45 px"): a quien le da y lo que se dibuja.
# Igual que CombatTactico.SALPICON_MIN. R_BOLA sigue siendo solo para repartir los puntos donde caen.
const R_REVIENTA := 45.0
const BOLAS := 4

# Donde caen las bolas de ESTA Andanada: las elegidas al soltarla (sobre los enemigos de dentro, Forma.puntos) o, sin
# nadie dentro, las de siempre.
# LOS TEMAS (03/12): cada cosa en su archivo de scripts/fx/magia_aire/. LO NUEVO VA EN SU TEMA, no aqui.
const _TFormasAire = preload("res://scripts/fx/magia_aire/formas_aire.gd")
var formas_aire: _TFormasAire = _TFormasAire.new(self)   # las formas que se arrastran
const _TLluviaOrbes = preload("res://scripts/fx/magia_aire/lluvia_orbes.gd")
var lluvia_orbes: _TLluviaOrbes = _TLluviaOrbes.new(self)   # lluvia, orbes, bolas y arcos
const _TReventones = preload("res://scripts/fx/magia_aire/reventones.gd")
var reventones: _TReventones = _TReventones.new(self)   # reventones
const _TAndanadaOla = preload("res://scripts/fx/magia_aire/andanada_ola.gd")
var andanada_ola: _TAndanadaOla = _TAndanadaOla.new(self)   # la andanada, la ola, el rayo del cielo, la helice y la cura
const _TLava = preload("res://scripts/fx/magia_aire/lava.gd")
var lava: _TLava = _TLava.new(self)   # la lava y sus franjas
const _TJabalinaFilo = preload("res://scripts/fx/magia_aire/jabalina_filo.gd")
var jabalina_filo: _TJabalinaFilo = _TJabalinaFilo.new(self)   # jabalina, galon, sobre y el filo elemental
const _TMantoMiasma = preload("res://scripts/fx/magia_aire/manto_miasma.gd")
var manto_miasma: _TMantoMiasma = _TMantoMiasma.new(self)   # el manto, el miasma, la onda de fuerza y las losas
const _TVientoHielo = preload("res://scripts/fx/magia_aire/viento_hielo.gd")
const _TOndaLanza = preload("res://scripts/fx/lanza_onda.gd")   # (11/12) la Lanza del cielo
var viento_hielo: _TVientoHielo = _TVientoHielo.new(self)   # el viento de escarcha de la Barrida helada
# <<< FIN DE LOS TEMAS >>>

# (03/12) Variables de cada instancia (las rellenan desde fuera): viven en el nodo, no en los temas.
var _elem_filo: int = 0
var _desde: Vector2 = Vector2.ZERO
var _pies_filo: Vector2 = Vector2.ZERO
var _alto_manto: float = 20.0   # lo que mide el cuerpo que envuelve el manto (de los pies a la cabeza), en "altura"
var _hasta: Vector2 = Vector2.ZERO
var _semilla: int = 1
var sopla_en: float = -1.0   # (06/12) LLUVIA con el viento de la Barrida detras: cuando sale (su nube se la lleva el viento)


static func bolas_de(f: CombatFormas.Forma) -> Array:
	if f != null and not f.puntos.is_empty():
		return f.puntos
	return puntos_andanada(f)


# 'n': cuantas bolas (10/12: Mas bolas, Oracion corta; -1 = BOLAS).
static func puntos_andanada(f: CombatFormas.Forma, n: int = -1) -> Array:
	var out: Array = []
	if f == null:
		return out
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(Vector2i(roundi(f.centro.x * 16.0), roundi(f.centro.y * 16.0)))
	var r: float = maxf(f.radio - R_BOLA * 0.5, 4.0)
	var intentos: int = 0
	var cuantas: int = BOLAS if n < 0 else n
	if cuantas == 1:
		return [f.centro]   # (10/12) una sola (la Bola rezagada): justo donde se apunta
	while out.size() < cuantas and intentos < 60:
		intentos += 1
		var a: float = rng.randf_range(0.0, TAU)
		var d: float = r * sqrt(rng.randf())
		var p: Vector2 = f.centro + Vector2(cos(a), sin(a)) * d
		var lejos: bool = true
		for q in out:
			if (q as Vector2).distance_to(p) < R_BOLA * 1.3:
				lejos = false
				break
		if lejos or intentos > 45:
			out.append(p)
	return out


# ------------------------------------------------------------
#  EN EL SUELO
# ------------------------------------------------------------
static func area(padre: Node, f: CombatFormas.Forma, m: int, semilla: int, espera: float) -> MagiaAire:
	if padre == null or f == null:
		return null
	var e := MagiaAire.new()
	e.modo = m
	e.forma = f
	e._semilla = semilla
	e._rng.seed = hash(semilla)
	e._ritmo = maxf(BarridoAire.ritmo, 0.05) / lento(m)
	e._t = -espera * e._ritmo
	e.z_as_relative = false
	e.z_index = SueloRoto.Z_SUELO
	e.process_mode = Node.PROCESS_MODE_ALWAYS
	padre.add_child(e)
	CapaPixel.meter(e, true)   # en pixel art, en los lienzos GRUESOS de las magias (memoria magias-pixel-mas-grueso)
	e._preparar_area()
	return e


# CUANDO LE LLEGA a 'p', en segundos desde que se lanza.
# MAS DESPACIO (21/11, el jefe: "torrente, eclipse y algunas magias son demasiado rapidas, no da tiempo a apreciarlas"):
# cuantas veces mas lento va el dibujo de cada una. Se estira TODO a la vez (su reloj, cuando llega el golpe -retraso- y
# cuando sale -t_salir-), asi que el daño sigue cayendo con el dibujo.
const LENTO := {Modo.OLA: 1.6, Modo.LLUVIA: 1.3, Modo.ANDANADA: 1.3, Modo.VIENTO_HIELO: 1.3}

static func lento(m: int) -> float:
	return float(LENTO.get(m, 1.0))


# CUANDO LE LLEGA a 'p', en segundos desde que se lanza (ya estirado por lento()).
static func retraso(m: int, f: CombatFormas.Forma, p: Vector2) -> float:
	return _retraso_base(m, f, p) * lento(m)


static func _retraso_base(m: int, f: CombatFormas.Forma, p: Vector2) -> float:
	if f == null:
		return 0.0
	var o: Vector2 = SueloRoto.origen_de(f)
	match m:
		Modo.ALIENTO:
			return clampf(p.distance_to(o) / maxf(f.radio, 1.0), 0.0, 1.0) * T_ALIENTO
		Modo.LLUVIA:
			var a: float = clampf((p - o).dot(f.dir) / maxf(f.largo, 1.0), 0.0, 1.0)
			return a * T_FRENTE + T_CAIDA
		Modo.ORBE, Modo.ORBE_FALLA:
			return maxf(0.0, (p - o).dot(f.dir)) / V_ORBE
		Modo.BOLA, Modo.BOLA_FALLA:
			return maxf(0.0, (p - o).dot(f.dir)) / V_BOLA
		Modo.ANDANADA:
			# La bola MAS CERCANA a 'p' (la que le cae encima).
			var pts: Array = bolas_de(f)
			var mejor: int = 0
			for i in pts.size():
				if (pts[i] as Vector2).distance_squared_to(p) < (pts[mejor] as Vector2).distance_squared_to(p):
					mejor = i
			return T_ENTRE_BOLAS * float(mejor) + T_CAE_BOLA
		Modo.OLA:
			return clampf((p - o).dot(f.dir) / maxf(f.largo, 1.0), 0.0, 1.0) * T_OLA
		Modo.RAYO_CIELO:   # (11/12) la Lanza del cielo tarda lo que cae (su forma lleva la marca)
			return _TOndaLanza.T_CIELO if _TAndanadaOla.es_lanza_cielo(f) else T_RAYO_CAE
		Modo.HELICE, Modo.HELICE_FALLA:
			return maxf(0.0, (p - o).dot(f.dir)) / V_HELICE
		Modo.LAVA:
			return clampf((p - o).dot(f.dir) / maxf(f.largo, 1.0), 0.0, 1.0) * T_LAVA + 0.08
		Modo.JABALINA, Modo.JABALINA_FALLA:
			return maxf(0.0, (p - o).dot(f.dir)) / V_JABALINA
		Modo.MIASMA:
			return T_CAE_MALDICION + clampf(p.distance_to(f.centro) / maxf(f.radio, 1.0), 0.0, 1.0) * T_EXPANDE
		Modo.ONDA_FUERZA:
			return T_CARGA + clampf(p.distance_to(f.centro) / maxf(f.radio, 1.0), 0.0, 1.0) * T_ONDA_FUERZA
		Modo.VIENTO_HIELO:
			return _TVientoHielo.retraso(f, p)
	return 0.0


static func t_salir(m: int) -> float:
	return _t_salir_base(m) * lento(m)


static func _t_salir_base(m: int) -> float:
	match m:
		Modo.ALIENTO: return T_ALIENTO
		Modo.LLUVIA: return T_FRENTE + T_CAIDA
		Modo.ANDANADA: return T_ENTRE_BOLAS * float(BOLAS - 1) + T_CAE_BOLA
		Modo.OLA: return T_OLA
		Modo.RAYO_CIELO: return T_RAYO_CAE
		Modo.LAVA: return T_LAVA
		Modo.MIASMA: return T_CAE_MALDICION + T_EXPANDE
		Modo.ONDA_FUERZA: return T_CARGA + T_ONDA_FUERZA
		Modo.VIENTO_HIELO: return _TVientoHielo.T_VIENTO
	return 0.3


func duracion() -> float:
	match modo:
		Modo.ALIENTO: return T_ALIENTO + T_SOSTIENE + T_RECOGE + 1.3
		Modo.LLUVIA: return T_LLUEVE + 1.8
		Modo.ORBE, Modo.ORBE_FALLA: return _largo / V_ORBE + T_REVIENTA + 0.5
		Modo.BOLA, Modo.BOLA_FALLA: return _largo / V_BOLA + T_REVIENTA + 0.7
		Modo.ANDANADA: return T_ENTRE_BOLAS * float(BOLAS - 1) + T_CAE_BOLA + (1.3 if REVENTON_VIEJO else T_GRIETAS + 0.1)
		Modo.OLA: return T_OLA + 1.6
		Modo.RAYO_CIELO: return (_TOndaLanza.T_CIELO if _TAndanadaOla.es_lanza_cielo(forma) else T_RAYO_CAE) + 0.9
		Modo.HELICE, Modo.HELICE_FALLA: return _largo / V_HELICE + T_REVIENTA + 0.5
		Modo.LAVA: return T_LAVA + T_VIVE_LAVA + T_ENFRIA_LAVA + T_DESHACE_LAVA + 0.4
		Modo.JABALINA, Modo.JABALINA_FALLA: return _largo / V_JABALINA + T_ENTRE_LANZAS + T_REVIENTA + 0.5
		Modo.MIASMA: return T_CAE_MALDICION + T_EXPANDE + 1.1
		Modo.ONDA_FUERZA: return T_CARGA + T_ONDA_FUERZA + 0.8
		Modo.VIENTO_HIELO: return viento_hielo.duracion()
		Modo.ARCO: return T_ARCO + 0.05
		Modo.CURA: return T_CURA
		Modo.MALDICION, Modo.FORTALECER: return T_SOBRE
		Modo.FILO: return (T_MANTO_IMPACTO if _cuerpo_filo else T_FILO_IMPACTO) + 0.05
	return 1.0


func _preparar_area() -> void:
	_o = SueloRoto.origen_de(forma)
	_dir = forma.dir.normalized() if forma.dir.length_squared() > 0.0001 else Vector2.RIGHT
	_lat = _dir.orthogonal()
	_r = maxf(forma.radio, 8.0)
	_largo = maxf(forma.largo if forma.tipo == CombatFormas.Tipo.LINEA else forma.radio, 4.0)
	_ancho = maxf(forma.ancho, 8.0)
	match modo:
		Modo.ALIENTO:
			var mitad: float = deg_to_rad(forma.apertura * 0.5)
			for i in BOCANADAS:
				var lado: float = -1.0 if _rng.randf() < 0.5 else 1.0
				_bocanadas.append({"t0": T_EMITE * float(i) / float(BOCANADAS) + _rng.randf_range(0.0, 0.03),
					"a": lado * pow(_rng.randf(), 1.3) * mitad * 0.8, "u": _rng.randf_range(0.82, 1.02),
					"vida": _rng.randf_range(0.45, 0.6), "tam": _rng.randf_range(0.8, 1.2), "fase": _rng.randf_range(0.0, 50.0)})
			# La primera sale derecha y llega al fondo: marca el frente (lo que dice retraso).
			_bocanadas[0]["t0"] = 0.0
			_bocanadas[0]["a"] = 0.0
			_bocanadas[0]["u"] = 1.0
			for i in 16:
				var u: float = _rng.randf_range(0.15, 1.0)
				_humos.append({"u": u, "a": _rng.randf_range(-mitad, mitad) * 0.8, "t0": u * T_ALIENTO + _rng.randf_range(0.05, 0.3),
					"r": _rng.randf_range(4.0, 8.0), "sube": _rng.randf_range(12.0, 24.0), "vida": _rng.randf_range(0.7, 1.1)})
			for i in 12:
				var u2: float = _rng.randf_range(0.2, 0.95)
				_manchas.append({"u": u2, "a": _rng.randf_range(-mitad, mitad) * 0.85, "r": _rng.randf_range(5.0, 10.0)})
			for i in 26:
				var u3: float = _rng.randf_range(0.15, 1.0)
				_ascuas.append({"u": u3, "a": _rng.randf_range(-mitad, mitad) * 0.9, "tam": _rng.randf_range(0.8, 1.6),
					"fase": _rng.randf_range(0.0, TAU), "vida": _rng.randf_range(0.9, 1.5)})
			for i in 12:
				var u4: float = _rng.randf_range(0.3, 1.0)
				_chispas.append({"u": u4, "a": _rng.randf_range(-mitad, mitad) * 0.8, "t0": u4 * T_ALIENTO + _rng.randf_range(0.0, 0.3),
					"v": Vector2(_rng.randf_range(-12.0, 12.0), _rng.randf_range(-55.0, -30.0))})
		Modo.LLUVIA:
			for i in GOTAS:
				var u: float = _rng.randf()
				var llega: float = u * T_FRENTE
				_gotas.append({"u": u, "v": _rng.randf_range(-0.5, 0.5), "t0": llega + _rng.randf_range(0.0, maxf(0.05, T_LLUEVE - llega - T_CAIDA)),
					"largo": _rng.randf_range(11.0, 17.0)})
			var n_ch: int = int(clampf(_largo / 18.0, 5.0, 12.0))
			for i in n_ch:
				var u2: float = (float(i) + _rng.randf_range(0.1, 0.9)) / float(n_ch)
				_charcos.append({"u": u2, "v": _rng.randf_range(-0.32, 0.32), "r": _rng.randf_range(5.0, 10.0),
					"ex": _rng.randf_range(0.7, 1.3), "giro": _rng.randf_range(0.0, PI)})
			var n_nu: int = int(clampf(_largo / 14.0, 6.0, 14.0))
			for i in n_nu:
				_nubes.append({"u": (float(i) + 0.5) / float(n_nu), "v": _rng.randf_range(-0.25, 0.25),
					"r": _rng.randf_range(0.34, 0.5) * _ancho, "fase": _rng.randf_range(0.0, TAU)})
		Modo.ANDANADA:
			_puntos = bolas_de(forma)
			for i in 20:
				_ascuas.append({"b": i % maxi(_puntos.size(), 1), "a": _rng.randf_range(0.0, TAU),
					"d": _rng.randf_range(2.0, R_REVIENTA * 0.8), "tam": _rng.randf_range(0.8, 1.5),
					"fase": _rng.randf_range(0.0, TAU), "vida": _rng.randf_range(0.7, 1.2)})
		Modo.OLA:
			for i in 26:
				_gotas.append({"v": _rng.randf_range(-0.5, 0.5), "t0": _rng.randf_range(0.0, T_OLA * 0.95),
					"vel": Vector2(_rng.randf_range(40.0, 80.0), _rng.randf_range(-50.0, -20.0)), "largo": _rng.randf_range(4.0, 7.0)})
			for i in int(clampf(_largo / 14.0, 8.0, 16.0)):
				_charcos.append({"u": (float(i) + _rng.randf_range(0.1, 0.9)) / clampf(_largo / 14.0, 8.0, 16.0),
					"v": _rng.randf_range(-0.38, 0.38), "r": _rng.randf_range(5.0, 11.0)})
		Modo.VIENTO_HIELO:
			viento_hielo.preparar()
		Modo.ONDA_FUERZA:
			for i in 12:
				var a2: float = _rng.randf_range(0.0, TAU)
				_motas.append({"a": a2, "d": _rng.randf_range(16.0, 28.0), "t0": _rng.randf_range(0.0, 0.1),
					"tam": _rng.randf_range(1.2, 2.0)})
			for i in 10:
				_humos.append({"a": _rng.randf_range(0.0, TAU), "r": _rng.randf_range(4.0, 7.0), "vida": _rng.randf_range(0.4, 0.6)})
		Modo.MIASMA:
			for i in 14:
				var a: float = _rng.randf_range(0.0, TAU)
				_humos.append({"a": a, "d": _rng.randf_range(0.35, 1.0), "r": _rng.randf_range(5.0, 9.0),
					"fase": _rng.randf_range(0.0, TAU), "vida": _rng.randf_range(0.6, 0.95)})
		Modo.LAVA:
			# EL SUELO QUE SE RAJA EN LOSAS (26/09, sus referencias: piedra oscura rota y la lava brillando por las
			# grietas). Celdas de Voronoi dentro de la franja, encogidas: el hueco entre losas es la grieta, y por
			# el se ve la malla de lava que va debajo.
			_charcos = manto_miasma._losas_de_la_franja()
			for i in 26:
				_motas.append({"u": _rng.randf_range(0.05, 0.97), "v": _rng.randf_range(-0.38, 0.38),
					"t0": _rng.randf_range(0.0, 1.3), "r": _rng.randf_range(2.0, 4.0)})
			for i in 16:
				_bocanadas.append({"u": _rng.randf_range(0.03, 0.98), "v": _rng.randf_range(-0.4, 0.4),
					"t0": _rng.randf_range(0.0, 0.3), "vida": _rng.randf_range(0.45, 0.7), "tam": _rng.randf_range(0.9, 1.5),
					"fase": _rng.randf_range(0.0, 50.0)})
			for i in 30:
				_ascuas.append({"u": _rng.randf_range(0.0, 1.0), "v": _rng.randf_range(-0.45, 0.45), "tam": _rng.randf_range(0.8, 1.5),
					"fase": _rng.randf_range(0.0, TAU), "vida": _rng.randf_range(1.2, 1.9)})
			# LOS GEISERES de lava.
			for i in 6:
				_gotas.append({"u": (float(i) + _rng.randf_range(0.2, 0.8)) / 6.0, "v": _rng.randf_range(-0.3, 0.3),
					"t0": _rng.randf_range(0.02, 0.12), "fuerza": _rng.randf_range(90.0, 130.0), "giro": _rng.randf_range(-0.3, 0.3)})
			# LAS PIEDRAS que salta el frente al abrirse (como el suelo que rompe el martillo).
			for i in 22:
				_chispas.append({"u": _rng.randf_range(0.02, 1.0), "v": _rng.randf_range(-0.4, 0.4),
					"vel": Vector2(_rng.randf_range(10.0, 30.0), _rng.randf_range(-70.0, -40.0)), "tam": _rng.randf_range(1.4, 2.6),
					"piedra": _rng.randf() < 0.6})
		Modo.RAYO_CIELO:
			for i in 7:
				var a: float = _rng.randf_range(0.0, TAU)
				_motas.append({"d": Vector2(cos(a), sin(a) * K), "v": _rng.randf_range(25.0, 55.0), "tam": _rng.randf_range(1.0, 1.8)})
		Modo.ORBE, Modo.ORBE_FALLA, Modo.BOLA, Modo.BOLA_FALLA, Modo.HELICE, Modo.HELICE_FALLA, Modo.JABALINA, Modo.JABALINA_FALLA:
			for i in 7:
				var a: float = _rng.randf_range(0.0, TAU)
				_motas.append({"d": Vector2(cos(a), sin(a) * K), "v": _rng.randf_range(20.0, 45.0), "tam": _rng.randf_range(1.0, 1.8)})
	_suelo = _capa(SueloRoto.Z_SUELO, false)
	_delante = _capa(Z_ENCIMA, false)
	_brillo = _capa(Z_ENCIMA + 1, true)


# ------------------------------------------------------------
#  SOBRE UN CUERPO: el arco de una cadena, de pecho a pecho
# ------------------------------------------------------------
static func arco(padre: Node, desde: Vector2, hasta: Vector2, col: Color, semilla: int, espera: float,
		ritmo: float) -> MagiaAire:
	if padre == null:
		return null
	var e := MagiaAire.new()
	e.modo = Modo.ARCO
	e.color = col
	e._semilla = semilla
	e._rng.seed = hash(semilla)
	e._ritmo = maxf(ritmo, 0.05)
	e._t = -maxf(espera, 0.0)
	e._desde = desde
	e._hasta = hasta
	e.z_as_relative = false
	e.z_index = Z_ENCIMA
	e.process_mode = Node.PROCESS_MODE_ALWAYS
	padre.add_child(e)
	CapaPixel.meter(e, true)   # en pixel art, en los lienzos GRUESOS de las magias (memoria magias-pixel-mas-grueso)
	e._brillo = e._capa(Z_ENCIMA + 1, true)
	return e


# LA MALDICION y la FORTALEZA sobre un cuerpo ('caja').
static func sobre_cuerpo(padre: Node, m: int, caja: Rect2, col: Color, semilla: int, espera: float, ritmo: float) -> MagiaAire:
	if padre == null:
		return null
	var e := MagiaAire.new()
	e.modo = m
	e.color = col
	e._semilla = semilla
	e._rng.seed = hash(semilla)
	e._ritmo = maxf(ritmo, 0.05)
	e._t = -maxf(espera, 0.0)
	e._desde = Vector2(caja.get_center().x, caja.end.y)
	e._hasta = caja.get_center()
	e._ancho = maxf(caja.size.x, 10.0)
	e._largo = maxf(caja.size.y, 16.0)
	e.z_as_relative = false
	e.z_index = Z_ENCIMA
	e.process_mode = Node.PROCESS_MODE_ALWAYS
	padre.add_child(e)
	CapaPixel.meter(e, true)   # en pixel art, en los lienzos GRUESOS de las magias (memoria magias-pixel-mas-grueso)
	for i in 8:
		e._motas.append({"x": e._rng.randf_range(-0.55, 0.55), "t0": e._rng.randf_range(0.0, 0.45),
			"tam": e._rng.randf_range(2.5, 4.0)})
	e._suelo = e._capa(SueloRoto.Z_SUELO, m == Modo.FORTALECER)
	e._delante = e._capa(Z_ENCIMA, false)
	e._brillo = e._capa(Z_ENCIMA + 1, true)
	return e


# EL FILO: de 'desde' (el pecho de quien lo lanza) al arma de quien lo recibe ('caja', su cuerpo).
static func filo(padre: Node, desde: Vector2, caja: Rect2, col: Color, semilla: int, espera: float, ritmo: float,
		elem: int = 0, cuerpo: bool = false) -> MagiaAire:
	if padre == null:
		return null
	var e := MagiaAire.new()
	e.modo = Modo.FILO
	e.color = col
	e._semilla = semilla
	e._rng.seed = hash(semilla)
	e._ritmo = maxf(ritmo, 0.05)
	# El viaje ocupa el vuelo: sale 'espera' segundos antes de llegar.
	e._t = -maxf(espera, 0.0)
	e._largo = maxf(espera, 0.05)
	e._desde = desde
	e._cuerpo_filo = cuerpo
	e._alto_manto = maxf(caja.size.y, 16.0) / K
	# Al ARMA (por la mano del arma); el MANTO, al pecho.
	e._hasta = caja.get_center() + (Vector2.ZERO if cuerpo else Vector2(caja.size.x * 0.35, 0.0))
	e._ancho = maxf(caja.size.x, 10.0)
	e._pies_filo = Vector2(caja.get_center().x, caja.end.y)
	e._elem_filo = elem
	e.z_as_relative = false
	e.z_index = Z_ENCIMA
	e.process_mode = Node.PROCESS_MODE_ALWAYS
	padre.add_child(e)
	CapaPixel.meter(e, true)   # en pixel art, en los lienzos GRUESOS de las magias (memoria magias-pixel-mas-grueso)
	for i in 14:
		var a: float = e._rng.randf_range(0.0, TAU)
		e._motas.append({"d": Vector2(cos(a), sin(a) * K), "v": e._rng.randf_range(30.0, 70.0), "tam": e._rng.randf_range(1.4, 2.6),
			"giro": e._rng.randf_range(0.0, TAU)})
	e._suelo = e._capa(SueloRoto.Z_SUELO, true)
	e._brillo = e._capa(Z_ENCIMA + 1, true)
	return e


# EL VENDAJE DE LUZ sobre un aliado: 'caja' = su cuerpo.
static func cura(padre: Node, caja: Rect2, semilla: int, espera: float, ritmo: float) -> MagiaAire:
	if padre == null:
		return null
	var e := MagiaAire.new()
	e.modo = Modo.CURA
	e._semilla = semilla
	e._rng.seed = hash(semilla)
	e._ritmo = maxf(ritmo, 0.05)
	e._t = -maxf(espera, 0.0)
	e._desde = Vector2(caja.get_center().x, caja.end.y)   # sus pies
	e._hasta = caja.get_center()                          # su pecho
	e._ancho = maxf(caja.size.x, 10.0)
	e._largo = maxf(caja.size.y, 16.0)
	e.z_as_relative = false
	e.z_index = Z_ENCIMA
	e.process_mode = Node.PROCESS_MODE_ALWAYS
	padre.add_child(e)
	CapaPixel.meter(e, true)   # en pixel art, en los lienzos GRUESOS de las magias (memoria magias-pixel-mas-grueso)
	for i in 9:
		e._motas.append({"x": e._rng.randf_range(-0.6, 0.6), "t0": e._rng.randf_range(0.1, 0.55),
			"sube": e._rng.randf_range(18.0, 30.0), "tam": e._rng.randf_range(3.0, 5.5)})
	e._suelo = e._capa(SueloRoto.Z_SUELO, true)
	e._brillo = e._capa(Z_ENCIMA + 1, true)
	return e


func _capa(z: int, aditiva: bool) -> Node2D:
	var n := Node2D.new()
	n.z_as_relative = false
	n.z_index = z
	if aditiva:
		var mat := CanvasItemMaterial.new()
		mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
		n.material = mat
	add_child(n)
	n.draw.connect(formas_aire._dibujar_capa.bind(n))
	return n


func _process(delta: float) -> void:
	_t += delta * _ritmo
	if _t >= duracion():
		queue_free()
		return
	for n in [_suelo, _delante, _brillo]:
		if n != null:
			(n as Node2D).queue_redraw()


# ------------------------------------------------------------
#  PIEZAS
# ------------------------------------------------------------
static func _alto(h: float) -> Vector2:
	return Vector2(0.0, -h * K)


static func _ruido(x: float, k: float) -> float:
	return fmod(absf(sin(x * 12.9898 + k * 78.233) * 43758.5453), 1.0)
const T_GRIETAS := 2.4


# REVENTON_VIEJO pinta el de antes (anillo de linea, aro oscuro y bola fina), solo para comparar en tools/ver_andanada.
static var REVENTON_VIEJO: bool = false
const T_FILO_IMPACTO := 0.95
const T_MANTO_IMPACTO := 1.1
