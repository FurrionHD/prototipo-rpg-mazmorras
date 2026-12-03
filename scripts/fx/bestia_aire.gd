# ============================================================
#  bestia_aire.gd
#  LOS EFECTOS DE LAS BESTIAS DE LOS PISOS BAJOS en el mapa (28/09/2026): rata, rey rata, jabali y trent, uno a
#  uno y con su visto bueno (ver la memoria enemigos-bajos-tactico). Empieza por la RATA:
#  SOBRE UN CUERPO (CombatTactico._on_dibujo_mapa, CombatFX.Estilo.BESTIA_*):
#    MORDISCO        el basico: dos MANDIBULAS en media luna, con sus colmillos, que se cierran de golpe sobre el
#                    cuerpo; un destello al cerrar y un tiron hacia quien muerde. Orientadas segun de donde viene
#                    el golpe, y cada una con su variacion.
#    MORDISCO_SANGRA el Mordisco sangrante: lo mismo (la sangre la pone CombatTactico._on_impacto, solo si entra).
#    FRENESI         el Frenesi de dentelladas: mandibulas mas pequeñas y rapidas, cada una desde un angulo
#                    cualquiera: un remolino de mordiscos.
#  Y EL REY RATA (29/09):
#    DENTELLADA      la Dentellada real: los mismos paletos, tres tarascadas mas lentas y con mas peso.
#    YUGULAR         A la yugular: paletos mas grandes que muerden ALTO, al cuello, y el destello rojo en estrella.
#    TEMBLOR         al que le pasa el Chillido por encima: el cuerpo tiembla y le vibra el sonido a los lados de
#                    la cabeza.
#  POR EL SUELO (SueloRoto.Tipo.BESTIA_*, en el orden de Modo):
#    POLVO           el aterrizaje del Frenesi: un anillo de polvo que se abre desde donde cae y unas piedrecitas.
#    CHILLIDO        el Chillido del rey rata: cuatro frentes de sonido finos y seguidos que se abren en el cono y
#                    TIEMBLAN (el Grito del mandoble, pero agudo). Mas vivos en el tramo de cerca. Sin polvo.
#    ESTELA          la estela de polvo corta de la Yugular, por la linea, detras del cuerpo que se lanza.
#  EL JABALI (29/09):
#    SURCO           la Embestida por el suelo: las rodadas de las pezuñas, terrones que saltan a los lados y polvo.
#    PISOTON         los dos pisotones: grietas cortas desde sus patas (las del martillo, en pequeño) y un anillo
#                    de polvo a ras; el segundo agranda las grietas del primero.
#    COLMILLO        (sobre un cuerpo) el basico: una media luna de hueso que engancha de ABAJO ARRIBA (la pincelada
#                    del mandoble, en hueso).
#    CORNADA         (sobre un cuerpo) lo mismo, mas grande y mas lento, terrones y un desgarro en la punta, y al
#                    que engancha lo LEVANTA un palmo (su dibujo sube y cae).
#    CHOQUE          (sobre un cuerpo) lo que arrolla la Embestida: el frente del choque y un chorro de polvo hacia
#                    donde sale despedido.
#  EL TRENT (29/09):
#    SAVIA           la Savia corrosiva: el goteron que llega por el aire desde su lado y revienta al caer (el charco
#                    que se queda lo pinta CHARCO, aparte).
#    RAICES          Raices atenazantes: el suelo se agrieta y las raices ASOMAN y se vuelven a meter, de vez en
#                    cuando, hasta que salen del todo (lo pidio el). Las que se quedan agarrando son ATADO.
#    RAMAZO          el Ramazo: la rama que barre el cono dos veces, ida y vuelta (el Segar del mandoble), con hojas.
#    RAMALAZO        (sobre un cuerpo) el basico: un ramalazo de madera que cae de arriba abajo, con astillas y hojas.
#    PEGOTE          (sobre un cuerpo) los pegotes de savia que deja el Ramazo (el Pegajoso), escurriendo.
#    CHARCO          (se queda) el charco de savia que envenena al que lo pise: burbujea y se seca (CombatTactico).
#    ATADO           (se queda) las raices enroscadas en las piernas de un Enraizado, mientras le dure.
#  NADA DE LINEAS: siluetas llenas con filo duro y un halo difuminado detras (ver efectos-sin-lineas).
#  Coordenadas de MUNDO.
# ============================================================
extends Node2D
class_name BestiaAire

# Los del suelo van en el orden de SueloRoto.Tipo.BESTIA_*: no reordenar.
enum Modo { POLVO, CHILLIDO, ESTELA, SURCO, PISOTON, SAVIA, RAICES, RAMAZO,
	MORDISCO, MORDISCO_SANGRA, FRENESI, DENTELLADA, YUGULAR, TEMBLOR, COLMILLO, CORNADA, CHOQUE,
	RAMALAZO, PEGOTE, CHARCO, ATADO }
const Z_ENCIMA := Game.Z_ENCIMA_PERSONAJES + 80
const TOCA_MORDISCO := 3.0 / 14.0 # en el marco 3 de su hoja se cierra: ese ha de ser el golpe
const TOCA_COLMILLO := 2.0 / 14.0
const TOCA_RAMALAZO := 2.0 / 14.0
const CHARCOS := [6, 9, 13, 18]      # los tamanos de su hoja (radio en mundo)
const PAL_SAVIA: PackedColorArray = [Color8(44, 78, 22), Color8(92, 142, 34), Color8(158, 200, 62), Color8(226, 244, 140), Color8(20, 38, 10)]
const PAL_NEGRA: PackedColorArray = [Color8(14, 8, 22), Color8(34, 20, 54), Color8(84, 56, 138), Color8(190, 160, 250), Color8(6, 3, 10)]
const T_POLVO := 0.28             # lo que tarda el anillo de polvo en llegar al borde
const T_CERRADO := 0.22           # lo que se quedan las mandibulas cerradas antes de irse
const T_IRSE := 0.18
const T_ONDA_CH := 0.36           # lo que tarda el Chillido en llegar a su borde (el Grito, 0.45: el agudo corre mas)
const T_ENTRE_CH := 0.07          # entre frente y frente del Chillido
const T_ESTELA := 0.2             # = CombatTactico.T_EMBESTIDA_BICHO (la estela va con el cuerpo, como el Placaje)
const T_TIEMBLA := 0.45           # lo que tiembla el que se come el Chillido
const T_PISA_ENTRE := 0.2         # entre los dos pisotones (CombatFX.T_ENCADENADO)
const T_GRIETA := 0.1             # lo que tarda una grieta del pisoton en abrirse entera
const T_LEVANTA := 0.32           # lo que dura el palmo que levanta la Cornada (sube y cae)
const T_SAVIA_CAE := 0.35         # lo que vuela el goteron de savia hasta el suelo
const T_RAICES := 0.8             # de que se agrieta el suelo a que salen del todo (asoman dos veces antes)
const T_RAMA := 0.14              # lo que tarda un barrido del Ramazo (BarridoAire.T_BARRIDO)
const T_RAMA_ENTRE := 0.2         # entre la ida y la vuelta (CombatFX.T_ENCADENADO)
const T_SECA := 0.5               # lo que tarda en irse un charco o unas raices que sueltan
const HOJA := Color(0.36, 0.56, 0.2)
const SAVIA := Color(0.7, 0.6, 0.14)
const POLVO := Color(0.55, 0.47, 0.38)

var modo: int = Modo.MORDISCO
var forma: CombatFormas.Forma = null
var _t: float = 0.0
var _ritmo: float = 1.0
var _rng := RandomNumberGenerator.new()
var _desde: Vector2 = Vector2.ZERO
var _hasta: Vector2 = Vector2.ZERO
var _ancho: float = 16.0
var _tam: float = 10.0
var _o: Vector2 = Vector2.ZERO
var _largo: float = 40.0
var _lento: float = 1.0               # la Dentellada y la Yugular cierran y sueltan mas despacio: pesan mas
var mudo: bool = false                # TEMBLOR sin las ondas de sonido: solo el meneo (el apreton del ciempies)
var _dibujo: CanvasItem = null        # lo que tiembla (el muñeco de los tuyos, el sprite de un enemigo)
var _base_dibujo: Vector2 = Vector2.ZERO
var queda: float = 1.0                # CHARCO: lo que le queda antes de secarse (1 = recien caido); se encoge con ello
# LA BABA (06/10, las mutaciones del slime normal, ver vestir_baba): el charco de siempre con el color de SU slime, sin el
# vaho de la savia y, el de pinchos, con puas de cristal clavadas.
var _col_charco: Color = SAVIA
var _secando: float = -1.0            # CHARCO / ATADO: desde cuando se esta yendo (-1 = sigue)
var _delante: Node2D = null
var _brillo: Node2D = null
var _suelo: Node2D = null


# ------------------------------------------------------------
#  EN EL SUELO
# ------------------------------------------------------------
# LOS TEMAS (03/12): cada cosa en su archivo de scripts/fx/bestia_aire/. LO NUEVO VA EN SU TEMA, no aqui.
const _TMordiscosBa = preload("res://scripts/fx/bestia_aire/mordiscos_ba.gd")
var mordiscos_ba: _TMordiscosBa = _TMordiscosBa.new(self)   # mordiscos y chillidos
const _TGolpesBa = preload("res://scripts/fx/bestia_aire/golpes_ba.gd")
var golpes_ba: _TGolpesBa = _TGolpesBa.new(self)   # colmillos, choques y raices
const _TCharcosBa = preload("res://scripts/fx/bestia_aire/charcos_ba.gd")
var charcos_ba: _TCharcosBa = _TCharcosBa.new(self)   # agujeros, pegotes y charcos
# <<< FIN DE LOS TEMAS >>>

# (03/12) Variables de cada instancia (las rellenan desde fuera): viven en el nodo, no en los temas.
var _col_charco_osc: Color = _TCharcosBa.SAVIA_OSCURA
var _col_charco_cla: Color = _TCharcosBa.SAVIA_CLARA
var _es_baba: bool = false
var _col_vaho: Color = Color(0.75, 0.8, 0.45)   # (03/11) el de la Savia negra del Espantajo, violeta (vestir_savia_negra)
var _pinchos: Array = []              # {x, y, a, l}: las puas de cristal del rastro de pinchos
var _raices: Array = []               # RAICES / ATADO: cada raiz {x, d, h, curva, g, fase}
var _puffs: Array = []
var _piedras: Array = []
var _viaje: float = 0.12
var _eje: Vector2 = Vector2.RIGHT     # hacia donde muerde (de quien muerde a quien recibe): el tiron va al reves
var _r: float = 25.0
var _dir: Vector2 = Vector2.RIGHT
var _a_colmillo: float = 0.0          # hacia donde se comba la media luna del colmillo (el lado de quien embiste)
var _grietas: Array = []              # las del pisoton: {pts, w0, w1, t0}
var _hojas: Array = []                # RAMAZO / RAMALAZO: hojas y astillas que salen volando
var _sonido_puesto: bool = false
var _boca: Vector2 = Vector2.RIGHT    # el eje en el que se cierran las mandibulas (el del mordisco, variado)


static func area(padre: Node, f: CombatFormas.Forma, m: int, semilla: int, espera: float) -> Node2D:
	if padre == null or f == null:
		return null
	# EN PIXEL ART (04/11/2026, memoria efectos-a-pixel-art): el polvo del Frenesi de la rata, el Chillido y el polvo de la Yugular del
	# Rey Rata. Lo demas, cuando le llegue a cada enemigo.
	var r_p: float = maxf(BarridoAire.ritmo, 0.05)
	match m:
		Modo.POLVO:
			if f.radio <= 30.0:
				return EfectoPixel.lanzar(padre, "rata", "polvo", SueloRoto.origen_de(f), 0, null, espera, -1.0, r_p)
		Modo.CHILLIDO:
			return EfectoPixel.lanzar(padre, "rey_rata", "chillido", SueloRoto.origen_de(f), SpriteLienzo.dir8(f.dir), null, espera, -1.0, r_p)
		Modo.ESTELA:
			return EfectoPixel.lanzar(padre, "rey_rata", "yugular_polvo", f.origen, SpriteLienzo.dir8(f.dir), null, espera, -1.0, r_p)
		Modo.RAMAZO:
			return EfectoPixel.lanzar(padre, "trent", "ramazo", SueloRoto.origen_de(f), SpriteLienzo.dir8(f.dir), null, espera, -1.0, r_p)
		Modo.RAICES:
			var rz: EfectoPixel = EfectoPixel.lanzar(padre, "trent", "raices", f.centro, 0, null, espera, -1.0, r_p)
			if rz != null:
				rz.set_meta("raices", f.radio)
			return rz
		Modo.SAVIA:
			var dir_s: Vector2 = f.dir.normalized() if f.dir.length_squared() > 0.0001 else Vector2.RIGHT
			var sv: EfectoPixel = EfectoPixel.lanzar(padre, "trent", "cae_savia", f.centro, 0, null, espera + T_SAVIA_CAE, -1.0, r_p)
			if sv != null:
				sv.poner_vuelo("trent", "gota_savia", f.centro - dir_s * 60.0 - Vector2(0.0, 18.0), f.centro, 34.0, T_SAVIA_CAE)
			return sv
		Modo.SURCO:
			if f.largo <= 100.0:   # (el jabali; el del minotauro, cuando le llegue)
				return EfectoPixel.lanzar(padre, "jabali", "surco", f.origen, SpriteLienzo.dir8(f.dir), null, espera, -1.0, r_p)
		Modo.PISOTON:
			if f.radio <= 35.0:
				return EfectoPixel.lanzar(padre, "jabali", "pisoton", SueloRoto.origen_de(f), 0, null, espera, -1.0, r_p)
			if f.radio <= 50.0:   # (el pisoton de trueno de la Tormentosa)
				return EfectoPixel.lanzar(padre, "arana", "pisoton", SueloRoto.origen_de(f), 0, null, espera, -1.0, r_p)
	var e := BestiaAire.new()
	e.modo = m
	e.forma = f
	e._rng.seed = hash(semilla)
	e._ritmo = maxf(BarridoAire.ritmo, 0.05)
	e._t = -espera * e._ritmo
	e.z_as_relative = false
	e.z_index = SueloRoto.Z_SUELO
	e.process_mode = Node.PROCESS_MODE_ALWAYS
	padre.add_child(e)
	e._o = SueloRoto.origen_de(f)
	e._r = maxf(f.radio, 8.0)
	e._dir = f.dir.normalized() if f.dir.length_squared() > 0.0001 else Vector2.RIGHT
	e._largo = maxf(f.largo if f.tipo == CombatFormas.Tipo.LINEA else f.radio, 4.0)
	e._ancho = maxf(f.ancho, 8.0)
	match m:
		Modo.POLVO:
			for i in 16:
				var a: float = TAU * (float(i) + e._rng.randf_range(0.0, 0.8)) / 16.0
				e._puffs.append({"a": a, "u": e._rng.randf_range(0.7, 1.05), "tam": e._rng.randf_range(0.18, 0.3),
					"sube": e._rng.randf_range(4.0, 10.0), "sem": e._rng.randf_range(0.0, 9.0)})
			for i in 7:
				var a2: float = e._rng.randf_range(0.0, TAU)
				e._piedras.append({"a": a2, "v": e._rng.randf_range(40.0, 75.0), "sube": e._rng.randf_range(14.0, 26.0),
					"tam": e._rng.randf_range(1.2, 2.0)})
		Modo.ESTELA, Modo.SURCO:
			# Bocanadas por la linea, que se levantan al paso del cuerpo. Solo hasta el 85%: el ultimo trozo es donde
			# se queda pegado al que muerde, y ahi no hay carrera.
			var n: int = int(clampf(e._largo / 5.0, 6.0, 14.0))
			for i in n:
				e._puffs.append({"u": (float(i) + e._rng.randf_range(0.0, 0.8)) / float(n) * 0.85,
					"v": e._rng.randf_range(-0.5, 0.5), "tam": e._rng.randf_range(0.35, 0.6),
					"sube": e._rng.randf_range(3.0, 7.0)})
			# El SURCO del jabali, ademas: terrones que saltan a los dos lados al paso de las pezuñas.
			if m == Modo.SURCO:
				for i in int(clampf(e._largo / 7.0, 6.0, 16.0)):
					e._piedras.append({"u": e._rng.randf_range(0.05, 0.85), "lado": -1.0 if i % 2 == 0 else 1.0,
						"v": e._rng.randf_range(18.0, 34.0), "sube": e._rng.randf_range(10.0, 20.0),
						"tam": e._rng.randf_range(1.4, 2.4)})
		Modo.PISOTON:
			# LAS GRIETAS, las del martillo en pequeño: salen de debajo de sus patas (no del centro: ahi esta el) y el
			# segundo pisoton las alarga y abre alguna mas.
			# NACEN FUERA DE SU CUERPO (desde la mitad del radio): saliendo de debajo de el parecian patas de araña.
			var n_g: int = 6
			for i in n_g:
				var ang: float = TAU * (float(i) + e._rng.randf_range(-0.3, 0.3)) / float(n_g)
				var p1: PackedVector2Array = e._quebrada(ang, e._r * 0.5, e._r * 0.78)
				e._grietas.append({"pts": p1, "w0": 2.2, "w1": 1.0, "t0": 0.0})
				var sigue: PackedVector2Array = e._quebrada(ang + e._rng.randf_range(-0.2, 0.2), e._r * 0.76, e._r * 1.1,
					p1[p1.size() - 1])
				e._grietas.append({"pts": sigue, "w0": 1.2, "w1": 0.3, "t0": T_PISA_ENTRE})
			for i in 4:
				var ang2: float = TAU * (float(i) + 0.5 + e._rng.randf_range(-0.3, 0.3)) / 4.0
				e._grietas.append({"pts": e._quebrada(ang2, e._r * 0.52, e._r * 0.92), "w0": 1.6, "w1": 0.3,
					"t0": T_PISA_ENTRE})
			# EL BORDE DEL HUNDIMIENTO (el del martillo): un anillo quebrado alrededor de sus patas, de donde salen las
			# grietas. Es lo que las lee como suelo roto y no como patas.
			var borde := PackedVector2Array()
			for i in 41:
				var a4: float = TAU * float(i % 40) / 40.0
				borde.append(e._o + Vector2(cos(a4), sin(a4)) * e._r * 0.5 * (1.0 + 0.06 * sin(a4 * 5.0 + 1.3)
					+ e._rng.randf_range(-0.04, 0.04)))
			borde[40] = borde[0]
			e._grietas.push_front({"pts": borde, "w0": 2.4, "w1": 2.4, "t0": 0.0})
			# El anillo de polvo de cada pisoton (mas abajo).
			pass
		Modo.SAVIA:
			# Las gotas que salpican al reventar el goteron.
			for i in 9:
				e._piedras.append({"a": TAU * (float(i) + e._rng.randf_range(0.0, 0.7)) / 9.0,
					"v": e._rng.randf_range(0.5, 1.0) * e._r, "sube": e._rng.randf_range(8.0, 16.0),
					"tam": e._rng.randf_range(1.2, 2.2)})
		Modo.RAICES:
			# Seis raices repartidas por el circulo, cada una con su curva, su grosor y su FASE: asoman cada una a su
			# ritmo, no todas a la vez. Y grietas cortas donde salen.
			for i in 6:
				var ang_r: float = TAU * (float(i) + e._rng.randf_range(-0.3, 0.3)) / 6.0
				var d_r: float = e._r * e._rng.randf_range(0.15, 0.8)
				e._raices.append({"p": e._o + Vector2(cos(ang_r), sin(ang_r)) * d_r,
					"h": e._rng.randf_range(12.0, 18.0), "curva": e._rng.randf_range(-1.0, 1.0),
					"g": e._rng.randf_range(2.2, 3.4), "fase": e._rng.randf_range(0.0, 0.12)})
				var p_r: Vector2 = e._o + Vector2(cos(ang_r), sin(ang_r)) * d_r
				for k2 in 2:
					var a_g: float = e._rng.randf_range(0.0, TAU)
					var pts_g := PackedVector2Array([p_r])
					var q: Vector2 = p_r
					for s2 in 3:
						q += Vector2(cos(a_g + e._rng.randf_range(-0.5, 0.5)), sin(a_g + e._rng.randf_range(-0.5, 0.5))) * 3.0
						pts_g.append(q)
					e._grietas.append({"pts": pts_g, "w0": 1.6, "w1": 0.4, "t0": 0.0})
		Modo.RAMAZO:
			# Hojas que salen de la punta de la rama al barrer, en cada pasada.
			for k3 in 2:
				for i in 7:
					e._hojas.append({"k": k3, "s": e._rng.randf_range(0.1, 0.95), "v": e._rng.randf_range(20.0, 45.0),
						"gira": e._rng.randf_range(-8.0, 8.0), "tam": e._rng.randf_range(1.6, 2.6),
						"hoja": e._rng.randf() < 0.7})
	match m:
		Modo.PISOTON:
			# El anillo de polvo de cada pisoton.
			for k in 2:
				for i in 14:
					var a3: float = TAU * (float(i) + e._rng.randf_range(0.0, 0.8)) / 14.0
					e._puffs.append({"a": a3, "k": k, "u": e._rng.randf_range(0.75, 1.05),
						"tam": e._rng.randf_range(0.14, 0.24), "sube": e._rng.randf_range(2.0, 5.0)})
	e._suelo = e._capa(SueloRoto.Z_SUELO, false)
	e._delante = e._capa(Z_ENCIMA, false)
	return e


static func retraso(m: int, f: CombatFormas.Forma, p: Vector2) -> float:
	if f == null:
		return 0.0
	match m:
		Modo.POLVO:
			return clampf(p.distance_to(SueloRoto.origen_de(f)) / maxf(f.radio, 1.0), 0.0, 1.0) * T_POLVO
		# El Chillido le llega a cada uno cuando el PRIMER frente le pasa por encima (como el Grito).
		Modo.CHILLIDO:
			return clampf(p.distance_to(SueloRoto.origen_de(f)) / maxf(f.radio, 1.0), 0.0, 1.0) * T_ONDA_CH
		Modo.ESTELA, Modo.SURCO:
			return clampf((p - f.origen).dot(f.dir.normalized()) / maxf(f.largo, 1.0), 0.0, 1.0) * T_ESTELA
		# El goteron cae a la vez en todo el charco; las raices agarran cuando salen del todo.
		Modo.SAVIA: return T_SAVIA_CAE
		Modo.RAICES: return T_RAICES
	return 0.0


static func t_salir(m: int) -> float:
	match m:
		Modo.POLVO: return T_POLVO
		Modo.CHILLIDO: return T_ONDA_CH
		Modo.ESTELA, Modo.SURCO: return T_ESTELA
		Modo.PISOTON: return T_GRIETA
		Modo.SAVIA: return T_SAVIA_CAE
		Modo.RAICES: return T_RAICES
		Modo.RAMAZO: return T_RAMA
	return 0.2


# Una grieta quebrada que sale en 'ang' de r0 a r1 (desde _o, o desde 'desde' si se da: la que sigue a otra). Se
# tuerce pero vuelve a su rumbo, como las del martillo (SueloRoto._quebrada).
func _quebrada(ang: float, r0: float, r1: float, desde: Vector2 = Vector2.INF) -> PackedVector2Array:
	var p: Vector2 = desde if desde != Vector2.INF else _o + Vector2(cos(ang), sin(ang)) * r0
	var pts := PackedVector2Array([p])
	var rumbo: float = ang
	var paso: float = 3.0
	var r: float = r0
	while r < r1:
		rumbo = lerpf(rumbo, ang, 0.35) + _rng.randf_range(-0.55, 0.55)
		p += Vector2(cos(rumbo), sin(rumbo)) * paso
		pts.append(p)
		r += paso
	return pts


# ------------------------------------------------------------
#  SOBRE UN CUERPO
# ------------------------------------------------------------
# 'desde' = de donde viene (quien muerde), 'caja' = el cuerpo que lo recibe, 'espera' = lo que falta para el
# golpe: las mandibulas se van cerrando en ese tiempo y se juntan justo en el golpe.
static func sobre_cuerpo(padre: Node, m: int, desde: Vector2, caja: Rect2, semilla: int, espera: float,
		ritmo: float, boca: float = -1.0, dibujo: CanvasItem = null) -> Node2D:
	if padre == null:
		return null
	# EN PIXEL ART (04/11/2026): las mandibulas de la rata; las del Rey Rata son las mismas (su lamina).
	if m in [Modo.MORDISCO, Modo.MORDISCO_SANGRA, Modo.FRENESI, Modo.DENTELLADA, Modo.YUGULAR]:
		var hacia: Vector2 = caja.get_center() - desde
		var r_p: float = maxf(ritmo, 0.05)
		var toca: float = (TOCA_MORDISCO / r_p) if m != Modo.FRENESI else 0.0
		return EfectoPixel.lanzar(padre, "rata", "frenesi" if m == Modo.FRENESI else "mordisco", Vector2(caja.get_center().x, caja.end.y),
			SpriteLienzo.dir8(hacia) if hacia.length_squared() > 1.0 else 0, null, maxf(espera - toca, 0.0), -1.0, r_p)
	# El ramalazo del trent y los pegotes de su Ramazo.
	if m == Modo.RAMALAZO or m == Modo.PEGOTE:
		var eje_t: Vector2 = caja.get_center() - desde
		return EfectoPixel.lanzar(padre, "trent", "ramalazo" if m == Modo.RAMALAZO else "pegote", Vector2(caja.get_center().x, caja.end.y),
			SpriteLienzo.dir8(eje_t) if eje_t.length_squared() > 1.0 else 0, null, maxf(espera - (TOCA_RAMALAZO / maxf(ritmo, 0.05) if m == Modo.RAMALAZO else 0.0), 0.0), -1.0,
			maxf(ritmo, 0.05))
	# El colmillazo y el choque del jabali. (La Cornada levanta al que engancha: esa la sigue llevando este nodo, ver _colmillo.)
	if m == Modo.COLMILLO or m == Modo.CHOQUE:
		var eje_j: Vector2 = caja.get_center() - desde
		return EfectoPixel.lanzar(padre, "jabali", "colmillo" if m == Modo.COLMILLO else "choque", Vector2(caja.get_center().x, caja.end.y),
			SpriteLienzo.dir8(eje_j) if eje_j.length_squared() > 1.0 else 0, null, maxf(espera - (TOCA_COLMILLO / maxf(ritmo, 0.05) if m == Modo.COLMILLO else 0.0), 0.0), -1.0, maxf(ritmo, 0.05))
	var e := BestiaAire.new()
	e.modo = m
	e._rng.seed = hash(semilla)
	e._ritmo = maxf(ritmo, 0.05)
	match m:
		Modo.FRENESI: e._viaje = clampf(espera, 0.06, 0.12)
		Modo.DENTELLADA, Modo.CORNADA: e._viaje = clampf(espera, 0.12, 0.24)
		Modo.RAMALAZO: e._viaje = clampf(espera, 0.2, 0.32)   # brota, se alza y cae: necesita su rato
		Modo.CHOQUE: e._viaje = 0.0
		_: e._viaje = clampf(espera, 0.08, 0.2)
	e._t = -e._viaje
	e._desde = desde
	e._hasta = caja.get_center() + Vector2(e._rng.randf_range(-0.15, 0.15) * caja.size.x,
		e._rng.randf_range(-0.2, 0.1) * caja.size.y)
	# LA YUGULAR va al CUELLO: alto en el cuerpo, no en el centro.
	if m == Modo.YUGULAR:
		e._hasta = Vector2(caja.get_center().x + e._rng.randf_range(-0.08, 0.08) * caja.size.x,
			caja.position.y + caja.size.y * 0.28)
	e._ancho = maxf(caja.size.x, 10.0)
	var eje: Vector2 = (e._hasta - desde).normalized() if e._hasta.distance_squared_to(desde) > 1.0 else Vector2.RIGHT
	e._eje = eje
	# LAS MANDIBULAS VAN A LO LARGO DE LA LINEA DEL MORDISCO: una del lado de quien muerde y la otra al otro lado
	# del cuerpo, y se cierran sobre el (lo corrigio el usuario, 28/09: la boca no muerde de lado). Cada mordisco
	# con su variacion; el frenesi, mas revuelto, y la Dentellada un poco (tres tarascadas: que no caigan iguales).
	var revuelto: float = 2.0 if m == Modo.FRENESI else (1.4 if m == Modo.DENTELLADA else 1.0)
	e._boca = eje.rotated(e._rng.randf_range(-0.3, 0.3) * revuelto)
	# LA BOCA VA A ESCALA DE QUIEN MUERDE, no de quien recibe ("los mordiscos son muy grandes para el tamaño de la
	# rata", 28/09): 'boca' = el ancho del dibujo del que muerde. El rey rata muerde mas grande con lo mismo.
	var de_quien: float = boca if boca > 0.0 else e._ancho
	var escala: float = 1.0
	match m:
		Modo.FRENESI: escala = 0.8
		Modo.YUGULAR: escala = 1.15
		Modo.CORNADA: escala = 1.4
	e._tam = maxf(de_quien * 0.3, 4.0) * escala
	e._lento = 1.3 if m == Modo.DENTELLADA else (1.15 if m == Modo.YUGULAR else 1.0)
	# EL COLMILLO se comba hacia el lado de quien embiste (entra por ahi) y sube; si viene de arriba o de abajo, a un
	# lado cualquiera. Cada golpe con su variacion.
	if m == Modo.COLMILLO or m == Modo.CORNADA or m == Modo.RAMALAZO:
		var de_lado: float = -eje.x if absf(eje.x) > 0.25 else (1.0 if e._rng.randf() < 0.5 else -1.0)
		e._a_colmillo = (0.0 if de_lado > 0.0 else PI) + e._rng.randf_range(-0.3, 0.3)
		e._hasta = caja.get_center() + Vector2(e._rng.randf_range(-0.1, 0.1) * caja.size.x, -0.05 * caja.size.y)
	e._largo = maxf(caja.size.y, 10.0)   # lo alto del cuerpo: donde tiene los pies
	# EL RAMALAZO: astillas y hojas que saltan del golpe.
	if m == Modo.RAMALAZO:
		for i in 6:
			e._hojas.append({"vx": e._rng.randf_range(-30.0, 30.0), "sube": e._rng.randf_range(6.0, 16.0),
				"gira": e._rng.randf_range(-9.0, 9.0), "tam": e._rng.randf_range(1.5, 2.5), "hoja": i >= 3})
	# LOS PEGOTES: tres pegotes de savia repartidos por el cuerpo.
	if m == Modo.PEGOTE:
		for i in 3:
			e._puffs.append({"x": e._rng.randf_range(-0.35, 0.35), "y": e._rng.randf_range(-0.35, 0.25),
				"r": e._rng.randf_range(0.12, 0.2), "t0": float(i) * 0.04})
	if m == Modo.CORNADA:
		e._tomar_dibujo(dibujo)
		for i in 6:
			e._piedras.append({"vx": e._rng.randf_range(-22.0, 22.0), "sube": e._rng.randf_range(8.0, 16.0),
				"tam": e._rng.randf_range(1.4, 2.4)})
	e.z_as_relative = false
	e.z_index = Z_ENCIMA
	e.process_mode = Node.PROCESS_MODE_ALWAYS
	padre.add_child(e)
	e._delante = e._capa(Z_ENCIMA, false)
	e._brillo = e._capa(Z_ENCIMA + 1, true)
	return e


static func temblor(padre: Node, dibujo: CanvasItem, caja: Rect2, semilla: int, espera: float,
		ritmo: float) -> BestiaAire:
	if padre == null:
		return null
	var e := BestiaAire.new()
	e.modo = Modo.TEMBLOR
	e._rng.seed = hash(semilla)
	e._ritmo = maxf(ritmo, 0.05)
	e._t = -maxf(espera, 0.0)
	e._hasta = Vector2(caja.get_center().x, caja.position.y + caja.size.y * 0.22)
	e._ancho = maxf(caja.size.x, 10.0)
	e._tam = maxf(caja.size.y, 16.0)
	e.z_as_relative = false
	e.z_index = Z_ENCIMA
	e.process_mode = Node.PROCESS_MODE_ALWAYS
	padre.add_child(e)
	e._delante = e._capa(Z_ENCIMA, false)
	e._tomar_dibujo(dibujo)
	return e


# El radio que ocupa (y que PISA de verdad, CombatTactico._pisar_si) un charco: mengua segun se seca.
static func radio_charco(f: CombatFormas.Forma, que_queda: float) -> float:
	return f.radio * lerpf(0.6, 1.0, clampf(que_queda, 0.0, 1.0))


# EL CHARCO QUE SE QUEDA (la Savia): no se va solo; se va cuando CombatTactico lo seca (secar()). 'espera' = lo
# que falta para que caiga el goteron que lo hace.
static func charco(padre: Node, f: CombatFormas.Forma, _semilla: int, espera: float) -> PiezaPixel:
	if padre == null or f == null:
		return null
	# EN PIXEL ART (04/11/2026): la hoja del tamano mas parecido, tenida de savia (o de lo que le pongan con vestir_*).
	var r: int = CHARCOS[0]
	for c in CHARCOS:
		if absf(float(c) - f.radio) < absf(float(r) - f.radio):
			r = c
	var base: String = "charco_%d_" % r
	return PiezaPixel.crear(padre, "trent", base + "sale", base + "dura", base + "vete", f.centro, 0, PAL_SAVIA, maxf(espera, 0.0))


# Lo que le ponen al charco (CombatTactico._vestir_charco): la savia negra del Espantajo, con su vaho, y la baba de un slime.
static func vestir_savia_negra(p: PiezaPixel) -> void:
	if p == null:
		return
	p.tenir(PAL_NEGRA)
	EfectoPixel.lanzar(p, "trent", "vaho", Vector2.ZERO, 0, null, 0.3, -1.0, 1.0).set_meta("vaho", true)


static func vestir_baba(p: PiezaPixel, col: Color, _pinchos: bool) -> void:
	if p != null:
		p.tenir(SlimeAire.paleta_pixel(col))


# LAS RAICES QUE ATAN a un Enraizado: se enroscan en sus piernas y se quedan hasta que CombatTactico las seca. Si
# todavia estan saliendo las raices de la habilidad (RAICES) debajo de el, esperan a que salgan del todo: el estado
# se pone al resolver, antes de que se vea el golpe.
static func atado(padre: Node, caja: Rect2, pies: Vector2, _semilla: int) -> PiezaPixel:
	if padre == null:
		return null
	# EN PIXEL ART (04/11/2026). Si aun estan saliendo las raices de la habilidad debajo de el, espera a que salgan del todo.
	var espera: float = 0.0
	for hijo in padre.get_children():
		if hijo is EfectoPixel and hijo.has_meta("raices") and pies.distance_to((hijo as Node2D).position) <= float(hijo.get_meta("raices")) + 12.0:
			espera = maxf(espera, (T_RAICES - (hijo as EfectoPixel)._t) / maxf((hijo as EfectoPixel)._ritmo, 0.05))
	var p: PiezaPixel = PiezaPixel.crear(padre, "trent", "atado_sale", "atado_dura", "atado_vete", pies, 0, PackedColorArray(), espera, maxf(BarridoAire.ritmo, 0.05))
	if p != null:
		p.z_as_relative = false
		p.z_index = Z_ENCIMA
	return p


# Donde esta el atado (le siguen si se le mueve el dibujo: un tiron que no le mueve de sitio, el temblor).
func seguir(caja: Rect2, pies: Vector2) -> void:
	_hasta = pies
	_ancho = maxf(caja.size.x, 8.0)
	_largo = maxf(caja.size.y, 10.0)


# El charco se seca / las raices sueltan: se van en T_SECA y fuera.
func secar() -> void:
	if _secando < 0.0:
		_secando = maxf(_t, 0.0)


# EL SITIO DE VERDAD del dibujo que se mueve (el temblor, la Cornada), compartido con la esquiva (EstoqueAire) y
# entre ellos: el segundo no puede tomar como sitio el del primero, ya movido.
func _tomar_dibujo(dibujo: CanvasItem) -> void:
	if not is_instance_valid(dibujo):
		return
	if not dibujo.has_meta(&"esq_base"):
		dibujo.set_meta(&"esq_base", dibujo.get("position"))
	dibujo.set_meta(&"esq_n", int(dibujo.get_meta(&"esq_n", 0)) + 1)
	_base_dibujo = dibujo.get_meta(&"esq_base")
	_dibujo = dibujo


func duracion() -> float:
	match modo:
		Modo.POLVO: return T_POLVO + 0.7
		Modo.CHILLIDO: return T_ONDA_CH + 3.0 * T_ENTRE_CH + 0.2
		Modo.ESTELA: return T_ESTELA + 0.75
		Modo.TEMBLOR: return T_TIEMBLA
		Modo.SURCO: return T_ESTELA + 0.9
		Modo.PISOTON: return T_PISA_ENTRE + 1.2
		Modo.COLMILLO: return 0.3
		Modo.CORNADA: return maxf(0.45, T_LEVANTA + 0.05)
		Modo.CHOQUE: return 0.6
		Modo.SAVIA: return T_SAVIA_CAE + 0.5
		Modo.RAICES: return T_RAICES + 0.9
		Modo.RAMAZO: return T_RAMA_ENTRE + 0.45
		Modo.RAMALAZO: return 0.6
		Modo.PEGOTE: return 1.3
		Modo.CHARCO, Modo.ATADO: return INF if _secando < 0.0 else _secando + T_SECA
	return (T_CERRADO + T_IRSE) * _lento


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
		_devolver_dibujo()
		queue_free()
		return
	aplicar_temblor()
	for n in [_suelo, _delante, _brillo]:
		if n != null:
			(n as Node2D).queue_redraw()


func _exit_tree() -> void:
	_devolver_dibujo()


# Lo que se aparta el dibujo en este instante: un vaiven rapido de lado a lado que se va apagando. Publica para
# las hojas (ahi no corre _process: les ponen el tiempo a mano).
func aplicar_temblor() -> void:
	if not is_instance_valid(_dibujo):
		return
	var fuera := Vector2.ZERO
	if _t >= 0.0 and modo == Modo.TEMBLOR:
		var amp: float = 1.8 * (1.0 - _t / T_TIEMBLA)
		fuera = Vector2(sin(_t * 95.0) * amp, sin(_t * 61.0 + 1.3) * amp * 0.35).round()
	# LA CORNADA levanta un palmo: sube rapido y cae, con un botecito al caer.
	elif _t >= 0.0 and modo == Modo.CORNADA and _t < T_LEVANTA:
		var k: float = _t / T_LEVANTA
		fuera = Vector2(0.0, -round(6.0 * sin(PI * minf(k * 1.25, 1.0)) + 1.5 * sin(PI * clampf((k - 0.8) / 0.2, 0.0, 1.0))))
	_dibujo.set("position", _base_dibujo + fuera)


func _devolver_dibujo() -> void:
	if not is_instance_valid(_dibujo):
		return
	_dibujo.set("position", _base_dibujo)
	var n: int = int(_dibujo.get_meta(&"esq_n", 1)) - 1
	if n <= 0:
		_dibujo.remove_meta(&"esq_base")
		_dibujo.remove_meta(&"esq_n")
	else:
		_dibujo.set_meta(&"esq_n", n)
	_dibujo = null   # una sola vez (lo llaman el final y _exit_tree)


func _dibujar_capa(capa: Node2D) -> void:
	match modo:
		Modo.POLVO: mordiscos_ba._polvo(capa)
		Modo.CHILLIDO: mordiscos_ba._chillido(capa)
		Modo.ESTELA: mordiscos_ba._estela(capa)
		Modo.TEMBLOR: mordiscos_ba._temblor(capa)
		Modo.SURCO: golpes_ba._surco(capa)
		Modo.PISOTON: golpes_ba._pisoton(capa)
		Modo.COLMILLO, Modo.CORNADA, Modo.RAMALAZO: golpes_ba._colmillo(capa)
		Modo.CHOQUE: golpes_ba._choque(capa)
		Modo.SAVIA: golpes_ba._savia(capa)
		Modo.RAICES: golpes_ba._raices_suelo(capa)
		Modo.RAMAZO: golpes_ba._ramazo(capa)
		Modo.PEGOTE: charcos_ba._pegote(capa)
		Modo.CHARCO: charcos_ba._charco(capa)
		Modo.ATADO: charcos_ba._atado(capa)
		_: mordiscos_ba._mordisco(capa)
