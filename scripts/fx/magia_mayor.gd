# ============================================================
#  magia_mayor.gd
#  LOS EFECTOS DE LAS MAGIAS DE 3 FRASES en el mapa (26/09/2026, los eligio el usuario). Van aparte de MagiaAire
#  (que ya pasa de las 1900 lineas) pero con sus mismas piezas (MagiaAire._TFormasAire._anillo, BarridoAire.brillo...).
#  POR EL SUELO (SueloRoto.Tipo.MAGIA_SOL.., en el orden de Modo: no reordenar, viajan por red):
#    SOL       Estallido solar: una CHISPA sale de tu mano con estela de destellos y se para en el sitio; ahi NACE un
#              sol pequeño con su corona de rayos girando, crece, se aprieta un instante y REVIENTA en una onda de luz
#              que llena el circulo del centro hacia fuera; el resplandor que deja se apaga desde el centro.
#    VORAGINE  Voragine de sombra (sus referencias: remolino negro en media luna con pinceladas rotas y un ojo rojo de
#              anillos; "ojos de muerte" negros con iris rojo): un ORBE negro sale de tu mano con estela de humo y se
#              HUNDE en el sitio; se abre un REMOLINO de mechones negros de tinta (26/09, su referencia: llamas oscuras
#              con puntas y vetas grises de pincel girando hacia dentro) con un OJO DE ECLIPSE dorado en medio (pupila
#              negra, aro claro, halo y destello en cruz). En cada tiron los mechones se enroscan y se cierran de golpe,
#              el ojo se enciende y el humo y los trozos caen dentro. Al final se cierra en un punto.
#              (Los ojos de muerte se probaron aqui y no; _ojo_muerte queda para una magia futura.)
#    SHOCK     Shock termico (26/09: todo EN EL SITIO, nada sale de ti): el suelo se pone AL ROJO desde el centro con
#              grietas de lava y llamas (el golpe de fuego); encima se junta una ESFERA DE AGUA que cae de golpe, vapor
#              (el golpe de agua); el suelo se enfria a negro y REVIENTA en pinchos y esquirlas de OBSIDIANA con vetas
#              de lava que se apagan.
#    TORMENTA  Tormenta (el OJO DE TORMENTA que eligio): un remolino de viento sube de tu mano al cielo del sitio; alli
#              la nube se enrosca en tres brazos alrededor de un ojo, llueve en espiral y relampaguea dentro. Los golpes
#              de rayo caen del BORDE DEL OJO sobre quien reciben (rayo_tormenta, sobre el cuerpo) y saltan en arco a los
#              de al lado (el salpicon). Al acabar el ojo se abre y la nube se deshace.
#    LUZ       Luz restauradora (pilar y onda dorada): un PILAR de luz sube de quien la lanza y arriba se abre en FLOR;
#              de el sale una ONDA calida por el suelo hasta el borde, levantando motas, y lo que deja se apaga desde el
#              centro. A cada uno de los tuyos le cae su COLUMNA DE LUZ cuando le llega (columna_luz, sobre el cuerpo):
#              plumas que bajan, motas que suben y un halo sobre la cabeza. Tambien fuera de combate (AreaCuracion).
#    PRISMA    Manto prismatico (27/09): motas de arcoiris se juntan en el pecho del que lo lanza, destello y un anillo
#              multicolor que se abre por el suelo; a cada uno de los tuyos le vuela un CHORRO DE PETALOS de arcoiris
#              con pinchos y anillos (su referencia) que le envuelve y revienta en chispas (petalos_prisma).
#    ECLIPSE   Eclipse (27/09, sus referencias): un orbe sube de tu mano al cielo del circulo y alli nace un DISCO NEGRO
#              con su CORONA de llamas blanco-azuladas de borde magenta; en el golpe de oscuridad revientan ESQUIRLAS
#              negras con aberracion cromatica (cian, magenta, amarillo) y el circulo se oscurece; en el de luz la corona
#              ESTALLA en petalos de luz. Al final el disco se cierra en un punto.
#  Criterio (el suyo): siluetas llenas de 3-4 tonos con halo, efecto previo que lo dispare, nada de rayas peladas.
#  Coordenadas de MUNDO; el suelo SIN achatar; lo que va en el aire, a su altura por K. Todo sale de una semilla.
# ============================================================
extends Node2D
class_name MagiaMayor

# Los cinco primeros van en el orden de SueloRoto.Tipo.MAGIA_SOL..; los de despues son SOBRE UN CUERPO (no viajan
# como suelo).
enum Modo { SOL, VORAGINE, SHOCK, TORMENTA, LUZ, PRISMA, ECLIPSE, RAYO_TORMENTA, COLUMNA_LUZ, PETALOS_PRISMA }

const K := 0.7071
const Z_ENCIMA := Game.Z_ENCIMA_PERSONAJES + 80

# EL SOL
const T_CARGA_SOL := 0.14        # la chispa se concentra en tu mano
const V_CHISPA := 340.0          # y vuela a esta velocidad hasta el sitio
const T_CRECE := 0.42            # el sol nace y crece
const T_APRIETA := 0.12          # se aprieta antes de reventar
const T_ONDA_SOL := 0.3          # lo que tarda la onda en llegar al borde
const T_RESPLANDOR := 0.75       # y lo que dura el resplandor que deja

# LA VORAGINE
const V_ORBE_SOMBRA := 300.0
const T_HUNDE := 0.14            # el orbe se mete en el suelo
const T_ABRE_POZO := 0.3         # el pozo se abre hasta su tamaño
const T_PULSO := 0.22            # entre tiron y tiron (los tres golpes)
const TIRONES := 3
const T_CIERRA := 0.35           # y lo que tarda en cerrarse en un punto
const ECLIPSE := Color(0.55, 0.62, 0.72)

# EL SHOCK TERMICO
const T_CALIENTA := 0.28         # el frente al rojo llega al borde (el golpe de fuego)
const T_ROMPE := 0.58            # cuando revienta en obsidiana
const T_VIVE_OBSIDIANA := 0.8    # lo que se queda antes de deshacerse
const T_FORMA_ECLIPSE := 0.45    # el disco nace (el primer golpe, el de oscuridad, cae con el hecho)
const T_VIVE_ECLIPSE := 0.9
const T_CIERRA_ECLIPSE := 0.3

# EL MANTO PRISMATICO
const T_CARGA_PRISMA := 0.3
const T_ESPIRAL_PRISMA := 0.7

# LA LUZ RESTAURADORA
const T_PILAR_LUZ := 0.26        # el pilar sube (y arriba se abre la flor)
const T_ONDA_LUZ := 0.45         # la onda llega al borde
const T_APAGA_LUZ := 0.5

# LA TORMENTA
const T_SUBE_VIENTO := 0.22      # el remolino sube de tu mano a la nube
const T_FORMA_NUBE := 0.35       # la nube se enrosca (el primer golpe cae con ella hecha)
const T_SE_VA_TORMENTA := 0.5
const T_RAYO_TORMENTA := 0.3
const ALFA_NUBE_TORMENTA := 0.68
const Z_RAYOS_TORMENTA := Z_ENCIMA - 3   # los rayos y la lluvia, por DEBAJO de la nube
const T_BARRE_SHOCK := 0.35      # lo que tarda el deshacerse en ir del centro al borde
const T_DESHACE_SHOCK := 0.3     # lo que tarda cada trozo en irse

var modo: int = Modo.SOL
var forma: CombatFormas.Forma = null
var _t: float = 0.0
var _ritmo: float = 1.0
var _rng := RandomNumberGenerator.new()
var _c: Vector2 = Vector2.ZERO       # el centro del circulo (en el suelo)
var _o: Vector2 = Vector2.ZERO       # de donde sale (tus pies)
var _r: float = 30.0
var _motas: Array = []
var _trozos: Array = []
var _rayos: Array = []
var _gotas: Array = []
# LA DEFORMACION de la boca del Eclipse (27/09: "¿siempre se genera con la misma deformacion?"): sale de la semilla de
# cada lanzamiento (que viaja por red: el espejo ve el mismo monstruo). [fases del ruido x6, desfase de dientes y pinchos]
var _forma_boca: Array = [0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0]
var _esquirlas: Array = []
var _suelo: Node2D = null
var _delante: Node2D = null
var _brillo: Node2D = null
var _lluvia: Node2D = null


# LOS TEMAS (03/12): cada cosa en su archivo de scripts/fx/magia_mayor/. LO NUEVO VA EN SU TEMA, no aqui.
const _TSolMayor = preload("res://scripts/fx/magia_mayor/sol_mayor.gd")
var sol_mayor: _TSolMayor = _TSolMayor.new(self)   # el sol
const _TVoragine = preload("res://scripts/fx/magia_mayor/voragine.gd")
var voragine: _TVoragine = _TVoragine.new(self)   # la voragine
const _TLlamasShock = preload("res://scripts/fx/magia_mayor/llamas_shock.gd")
var llamas_shock: _TLlamasShock = _TLlamasShock.new(self)   # llamas, agua, losas y el shock
const _TTormenta = preload("res://scripts/fx/magia_mayor/tormenta.gd")
var tormenta: _TTormenta = _TTormenta.new(self)   # la tormenta
const _TLuzMayor = preload("res://scripts/fx/magia_mayor/luz_mayor.gd")
var luz_mayor: _TLuzMayor = _TLuzMayor.new(self)   # la luz
const _TEclipse = preload("res://scripts/fx/magia_mayor/eclipse.gd")
var eclipse: _TEclipse = _TEclipse.new(self)   # el eclipse
const _TPrisma = preload("res://scripts/fx/magia_mayor/prisma.gd")
var prisma: _TPrisma = _TPrisma.new(self)   # el prisma
const _TGusano = preload("res://scripts/fx/magia_mayor/gusano.gd")
var gusano: _TGusano = _TGusano.new(self)   # la boca y el gusano del eclipse
# <<< FIN DE LOS TEMAS >>>

# (03/12) Variables de cada instancia (las rellenan desde fuera): viven en el nodo, no en los temas.
var _semilla: int = 1
var _deforma: float = 1.0
var _escala_boca: float = 1.0
var _duracion_vuelo: float = 0.6


static func area(padre: Node, f: CombatFormas.Forma, m: int, semilla: int, espera: float) -> MagiaMayor:
	if padre == null or f == null:
		return null
	var e := MagiaMayor.new()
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
	e._preparar()
	return e


# DE DONDE SALE lo que se lanza a un circulo: tus pies, 'ancho' px hacia atras por su 'dir' (ver
# CombatTactico.forma_hechizo, que lo guarda ahi porque por red solo viaja el centro).
static func origen(f: CombatFormas.Forma) -> Vector2:
	var d: Vector2 = f.dir.normalized() if f.dir.length_squared() > 0.0001 else Vector2.RIGHT
	return f.centro - d * f.ancho


# Lo que tarda la chispa (o lo que se lance) en llegar al centro, carga incluida.
static func t_llega(f: CombatFormas.Forma) -> float:
	return T_CARGA_SOL + maxf(f.ancho - 6.0, 0.0) / V_CHISPA


# CUANDO LE LLEGA a 'p', en segundos desde que se lanza.
# MAS DESPACIO (21/11, el jefe: "torrente, eclipse y algunas magias son demasiado rapidas, no da tiempo a apreciarlas"):
# cuantas veces mas lento va el dibujo de cada una. Se estira TODO a la vez (su reloj, cuando llega el golpe -retraso- y
# cuando sale -t_salir-), asi que el daño sigue cayendo con el dibujo.
const LENTO := {Modo.ECLIPSE: 1.8, Modo.VORAGINE: 1.5, Modo.SHOCK: 1.5, Modo.TORMENTA: 1.4, Modo.PRISMA: 1.4,
	Modo.SOL: 1.3, Modo.LUZ: 1.3}

static func lento(m: int) -> float:
	return float(LENTO.get(m, 1.0))


# CUANDO LE LLEGA a 'p', en segundos desde que se lanza (ya estirado por lento()).
static func retraso(m: int, f: CombatFormas.Forma, p: Vector2) -> float:
	return _retraso_base(m, f, p) * lento(m)


static func _retraso_base(m: int, f: CombatFormas.Forma, p: Vector2) -> float:
	if f == null:
		return 0.0
	match m:
		Modo.SOL:
			var u: float = clampf(p.distance_to(f.centro) / maxf(f.radio, 1.0), 0.0, 1.0)
			# La onda avanza como 1 - (1 - k)^2: llega a 'u' en k = 1 - sqrt(1 - u).
			return t_llega(f) + T_CRECE + T_APRIETA + T_ONDA_SOL * (1.0 - sqrt(1.0 - u))
		Modo.VORAGINE:
			# El primer tiron, con el pozo ya abierto (los otros dos van detras, al paso de los golpes).
			return t_llega_orbe(f) + T_HUNDE + T_ABRE_POZO
		Modo.TORMENTA:
			return _TTormenta.t_llega_tormenta(f) + T_FORMA_NUBE
		Modo.ECLIPSE:
			return _TEclipse.t_llega_eclipse(f) + T_FORMA_ECLIPSE
		Modo.PRISMA:
			return T_CARGA_PRISMA
		Modo.LUZ:
			var u_l: float = clampf(p.distance_to(f.centro) / maxf(f.radio, 1.0), 0.0, 1.0)
			return T_PILAR_LUZ + T_ONDA_LUZ * (1.0 - sqrt(1.0 - u_l))
		Modo.SHOCK:
			# El de fuego, cuando el suelo al rojo le llega (el de agua va detras, al paso de los golpes).
			return _TLlamasShock._llega_calor(p.distance_to(f.centro) / maxf(f.radio, 1.0))
	return 0.0


static func t_llega_orbe(f: CombatFormas.Forma) -> float:
	return T_CARGA_SOL + maxf(f.ancho - 6.0, 0.0) / V_ORBE_SOMBRA


static func t_salir(m: int) -> float:
	return _t_salir_base(m) * lento(m)


static func _t_salir_base(m: int) -> float:
	match m:
		Modo.SOL: return T_CARGA_SOL + T_CRECE + T_APRIETA + T_ONDA_SOL
		Modo.VORAGINE: return T_CARGA_SOL + T_HUNDE + T_ABRE_POZO
		Modo.SHOCK: return T_CALIENTA
		Modo.TORMENTA: return T_CARGA_SOL + T_SUBE_VIENTO + T_FORMA_NUBE
		Modo.LUZ: return T_PILAR_LUZ + T_ONDA_LUZ
		Modo.ECLIPSE: return T_CARGA_SOL + T_FORMA_ECLIPSE
		Modo.PRISMA: return T_CARGA_PRISMA
	return 0.3


func duracion() -> float:
	match modo:
		Modo.SOL: return t_llega(forma) + T_CRECE + T_APRIETA + T_ONDA_SOL + T_RESPLANDOR + 0.3
		Modo.VORAGINE: return _t_cierra() + T_CIERRA + 0.3
		Modo.SHOCK: return T_ROMPE + T_VIVE_OBSIDIANA + T_BARRE_SHOCK + T_DESHACE_SHOCK + 0.1
		Modo.TORMENTA: return tormenta._t_se_va_tormenta() + T_SE_VA_TORMENTA + 0.1
		Modo.RAYO_TORMENTA: return T_RAYO_TORMENTA + 0.5
		Modo.LUZ: return T_PILAR_LUZ + T_ONDA_LUZ + T_APAGA_LUZ + 0.3
		Modo.COLUMNA_LUZ: return 1.0
		Modo.ECLIPSE: return eclipse.t_llega_eclipse(forma) + T_FORMA_ECLIPSE + T_VIVE_ECLIPSE + T_CIERRA_ECLIPSE + 0.2
		Modo.PRISMA: return T_CARGA_PRISMA + 0.7
		Modo.PETALOS_PRISMA: return T_ESPIRAL_PRISMA + 0.9
	return 1.0


# Desde que se lanza hasta que el pozo empieza a cerrarse: se queda abierto un rato tras el ultimo tiron.
func _t_cierra() -> float:
	return t_llega_orbe(forma) + T_HUNDE + T_ABRE_POZO + T_PULSO * float(TIRONES) + 0.35


func _preparar() -> void:
	_c = forma.centro
	_o = origen(forma)
	_r = maxf(forma.radio, 8.0)
	match modo:
		Modo.SOL:
			# Motas de luz que se meten en tu mano (la carga) y las que el sol se traga al apretarse.
			for i in 10:
				_motas.append({"a": _rng.randf_range(0.0, TAU), "d": _rng.randf_range(12.0, 22.0),
					"t0": _rng.randf_range(0.0, 0.05), "tam": _rng.randf_range(1.2, 2.0)})
			# Los TROZOS de luz que salen despedidos al reventar (siluetas de destello, no puntos).
			for i in 22:
				var a: float = _rng.randf_range(0.0, TAU)
				_trozos.append({"d": Vector2(cos(a), sin(a)), "v": _rng.randf_range(0.7, 1.15),
					"sube": _rng.randf_range(10.0, 40.0), "tam": _rng.randf_range(3.0, 6.0), "giro": _rng.randf_range(0.0, TAU)})
			# Los RAYOS ANCHOS del estallido: cuñas rellenas que salen del centro.
			for i in 8:
				_rayos.append({"a": TAU * float(i) / 8.0 + _rng.randf_range(-0.12, 0.12),
					"largo": _rng.randf_range(0.8, 1.05), "ancho": _rng.randf_range(0.2, 0.28)})
		Modo.VORAGINE:
			for i in 10:
				_motas.append({"a": _rng.randf_range(0.0, TAU), "d": _rng.randf_range(12.0, 22.0),
					"t0": _rng.randf_range(0.0, 0.05), "tam": _rng.randf_range(1.4, 2.4)})
			# Los OJOS DE MUERTE alrededor del area: donde, cuanto miden, su giro y cuando se abren.
			# Los MECHONES del remolino: de fuera hacia dentro, cada uno una llama de tinta que se enrosca.
			for i in 42:
				var d0: float = _rng.randf_range(0.25, 1.0)
				_rayos.append({"a": _rng.randf_range(0.0, TAU), "d": d0, "vuelta": _rng.randf_range(0.9, 1.7),
					"cae": _rng.randf_range(0.18, 0.42), "ancho": _rng.randf_range(0.08, 0.14) * (0.6 + 0.6 * d0),
					"sem": _rng.randf_range(0.0, 50.0), "claro": _rng.randf() < 0.45, "t0": _rng.randf_range(0.0, 0.18) * (1.0 - d0)})
			# Gotas de tinta sueltas alrededor.
			for i in 14:
				_gotas.append({"a": _rng.randf_range(0.0, TAU), "d": _rng.randf_range(0.9, 1.2), "t0": _rng.randf_range(0.0, 0.3),
					"tam": _rng.randf_range(0.8, 1.8)})
			# El HUMO y los TROZOS de suelo que el pozo arrastra hacia dentro.
			for i in 26:
				_trozos.append({"a": _rng.randf_range(0.0, TAU), "d": _rng.randf_range(0.5, 1.1), "tam": _rng.randf_range(2.0, 4.5),
					"t0": _rng.randf_range(0.0, T_PULSO * float(TIRONES) + 0.2), "piedra": _rng.randf() < 0.4,
					"giro": _rng.randf_range(0.0, TAU)})
		Modo.ECLIPSE:
			_forma_boca = []
			for i in 6:
				_forma_boca.append(_rng.randf_range(0.0, TAU))
			_forma_boca.append(_rng.randf_range(0.0, 100.0))
			for i in 34:
				var a_e: float = _rng.randf_range(0.0, TAU)
				_esquirlas.append({"dir": Vector2(cos(a_e), sin(a_e)), "d": _rng.randf_range(0.25, 1.0),
					"alto": _rng.randf_range(0.4, 1.0), "largo": _rng.randf_range(22.0, 46.0), "ancho": _rng.randf_range(7.0, 15.0)})
		Modo.PRISMA:
			for i in 12:
				_motas.append({"a": _rng.randf_range(0.0, TAU), "d": _rng.randf_range(14.0, 24.0),
					"t0": _rng.randf_range(0.0, 0.08), "h": float(i) / 12.0})
		Modo.LUZ:
			for i in 30:
				_motas.append({"a": _rng.randf_range(0.0, TAU), "d": sqrt(_rng.randf()) * 0.97, "tam": _rng.randf_range(3.0, 5.0)})
		Modo.TORMENTA:
			_tormenta_c = _c
			_tormenta_r = _r
			_tormenta_hay = true
			# Los BULTOS de la nube en tres brazos: 'u' de dentro (el ojo) a fuera, y cuando entran.
			for brazo in 3:
				for k in 11:
					var u_b: float = (float(k) + _rng.randf_range(0.0, 0.6)) / 11.0
					_motas.append({"a": TAU * float(brazo) / 3.0 + _rng.randf_range(-0.25, 0.25), "u": u_b,
						"r": _rng.randf_range(0.11, 0.17) * _r, "t0": (1.0 - u_b) * 0.12 + _rng.randf_range(0.0, 0.06)})
			for i in 90:
				_gotas.append({"a": _rng.randf_range(0.0, TAU), "d": sqrt(_rng.randf()) * 0.98, "t0": _rng.randf_range(0.0, 0.35)})
			for i in 9:
				var ac: float = _rng.randf_range(0.0, TAU)
				_trozos.append({"dir": Vector2(cos(ac), sin(ac)), "d": sqrt(_rng.randf()) * 0.85, "tam": _rng.randf_range(6.0, 11.0)})
		Modo.SHOCK:
			_rayos = llamas_shock._losas_circulo()
			for i in 16:
				_gotas.append({"a": _rng.randf_range(0.0, TAU), "d": 0.9 * sqrt(_rng.randf()), "tam": _rng.randf_range(4.0, 7.0),
					"sem": _rng.randf_range(0.0, 50.0)})
			for i in 10:
				_motas.append({"a": _rng.randf_range(0.0, TAU), "d": _rng.randf_range(8.0, 14.0), "tam": _rng.randf_range(1.5, 2.5)})
			for i in 16:
				var av: float = _rng.randf_range(0.0, TAU)
				_trozos.append({"dir": Vector2(cos(av), sin(av)), "d": _rng.randf_range(0.2, 0.9), "t0": _rng.randf(),
					"vida": _rng.randf_range(0.6, 1.0), "sube": _rng.randf_range(25.0, 50.0), "tam": _rng.randf_range(9.0, 16.0)})
			for i in 10:
				var ap2: float = _rng.randf_range(0.0, TAU)
				var dp: float = _rng.randf_range(0.15, 0.85)
				_esquirlas.append({"pincho": true, "dir": Vector2(cos(ap2), sin(ap2)), "d": dp, "tam": _rng.randf_range(5.0, 9.0),
					"t0": dp * 0.1})
			for i in 22:
				var ae: float = _rng.randf_range(0.0, TAU)
				_esquirlas.append({"pincho": false, "dir": Vector2(cos(ae), sin(ae)), "d": _rng.randf_range(0.0, 0.8),
					"vel": Vector2(_rng.randf_range(50.0, 110.0), _rng.randf_range(80.0, 140.0)), "tam": _rng.randf_range(3.5, 7.0),
					"giro": _rng.randf_range(0.0, TAU), "gira": _rng.randf_range(-12.0, 12.0), "lados": _rng.randi_range(3, 4),
					"sem": _rng.randf_range(0.0, 50.0), "t0": _rng.randf_range(0.0, 0.05)})
	_suelo = _capa(SueloRoto.Z_SUELO, false)
	_delante = _capa(Z_ENCIMA, false)
	_brillo = _capa(Z_ENCIMA + 1, true)
	if modo == Modo.TORMENTA:
		# (26/09: "la nube mas transparente" y "los rayos parecen estar por encima") la NUBE en un CanvasGroup para
		# que sea transparente de una pieza (sin que los solapes se oscurezcan); la LLUVIA y los RAYOS por debajo.
		_delante.queue_free()
		var g := CanvasGroup.new()
		g.z_as_relative = false
		g.z_index = Z_ENCIMA
		g.self_modulate = Color(1.0, 1.0, 1.0, ALFA_NUBE_TORMENTA)
		add_child(g)
		# Lo que se dibuja va en un HIJO del grupo (el CanvasGroup junta a sus hijos, no su propio dibujo).
		var hoja_n := Node2D.new()
		g.add_child(hoja_n)
		hoja_n.draw.connect(_dibujar_capa.bind(hoja_n))
		_delante = hoja_n
		_lluvia = _capa(Z_RAYOS_TORMENTA + 1, false)


func _capa(z: int, aditiva: bool) -> Node2D:
	var n := Node2D.new()
	n.z_as_relative = false
	n.z_index = z
	if aditiva:
		var mat := CanvasItemMaterial.new()
		mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
		n.material = mat
	add_child(n)
	n.draw.connect(_dibujar_capa.bind(n))
	return n


func _process(delta: float) -> void:
	_t += delta * _ritmo
	if _t >= duracion():
		queue_free()
		return
	for n in [_suelo, _delante, _brillo, _lluvia]:
		if n != null:
			(n as Node2D).queue_redraw()


func _dibujar_capa(capa: Node2D) -> void:
	match modo:
		Modo.SOL: sol_mayor._sol(capa)
		Modo.VORAGINE: voragine._voragine(capa)
		Modo.SHOCK: llamas_shock._shock(capa)
		Modo.TORMENTA: tormenta._tormenta(capa)
		Modo.RAYO_TORMENTA: tormenta._rayo_tormenta(capa)
		Modo.LUZ: luz_mayor._luz(capa)
		Modo.COLUMNA_LUZ: luz_mayor._columna_luz(capa)
		Modo.ECLIPSE: eclipse._eclipse(capa)
		Modo.PRISMA: prisma._prisma(capa)
		Modo.PETALOS_PRISMA: prisma._petalos_prisma(capa)


# ------------------------------------------------------------
#  PIEZAS
# ------------------------------------------------------------
static func _alto(h: float) -> Vector2:
	return Vector2(0.0, -h * K)


# ------------------------------------------------------------
#  LA TORMENTA (el ojo de tormenta)
# ------------------------------------------------------------
# Donde esta la ultima tormenta que se abrio en ESTA maquina (quien resuelve y el espejo la lanzan cada uno): de ahi
# salen los rayos de cada golpe (rayo_tormenta), del borde de su ojo.
static var _tormenta_c: Vector2 = Vector2.ZERO
static var _tormenta_r: float = 0.0
static var _tormenta_hay: bool = false
