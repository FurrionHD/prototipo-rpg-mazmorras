# ============================================================
#  ataque_vacio.gd -- LOS ATAQUES DE ARMA CON EL VACIO PUESTO (13/12): en vez del efecto de siempre, la realidad rota con SU forma y SU
#  tiempo: los filos dejan la raja del cielo sin abrir (raja.gd) por donde pasan; los contundentes hunden el suelo (boquete.gd);
#  en el golpe suelto, la raja en el cuerpo (o el cristal roto, si es de maza). Sin class_name: por preload.
# ============================================================
extends RefCounted

const Raja = preload("res://scripts/fx/vacio/raja.gd")
const Boquete = preload("res://scripts/fx/vacio/boquete.gd")
const Rota = preload("res://scripts/fx/vacio/realidad_rota.gd")

enum Arma { FILO, PUNTA, CONTUNDENTE }

# CON QUE PEGA cada estilo de arma (CombatFX.Estilo). Lo que no esta aqui no es un golpe de arma: -1.
const _E := CombatFX.Estilo
const _PUNTAS := [_E.PUNALADA, _E.ESTOQUE_PUNZADA, _E.ESTOCADA_PENETRANTE, _E.FINTAS, _E.PASO_LIGERO, _E.PUNZADA_NERVIO,
	_E.DANZA_ACERO, _E.ESTOCADA_MARCIAL, _E.SENALAR_HUECO]
const _FILOS := [_E.DAGA_CORTE, _E.DAGA_RAFAGA, _E.ESPADA_TAJO, _E.TAJO_QUEBRANTADOR, _E.DOBLE_TAJO, _E.CAMBIO_RITMO, _E.CORTE_TENDONES,
	_E.ESPADA_LARGA_TAJO, _E.TAJO_PESADO, _E.TAJO_DESARMANTE, _E.GUARDIA_ROTA, _E.MANDOBLE_TAJO, _E.TAJO_DEVASTADOR, _E.MOLINETE,
	_E.TAJO_VERDUGO, _E.SEGAR, _E.HACHA_TAJO, _E.HENDEDURA, _E.HACHAZO_BRUTAL, _E.CARNICERIA, _E.DESGARRO]
const _CONTUNDENTES := [_E.ESCUDAZO, _E.EMBESTIDA_ESCUDO, _E.MAZA_GOLPE, _E.GOLPE_DEMOLEDOR, _E.ROMPEPIERNAS, _E.APLASTAMIENTO, _E.CULATAZO,
	_E.MARTILLO_GOLPE, _E.GOLPE_SISMICO, _E.ONDA_EXPANSIVA, _E.ROMPECORAZAS, _E.MARTILLO_GUERRA, _E.TEMBLOR_SUELO, _E.BASTON_GOLPE,
	_E.BASTONAZO, _E.PUNOS_GOLPE, _E.CHISPA_VINCULADA]
# las flechas y los virotes VUELAN como siempre; al llegar, ademas, la raja de una punta
const _DISPAROS := [_E.FLECHA, _E.VIROTE, _E.VIROTE_PASA, _E.FLECHA_CARGADA, _E.FLECHA_PERFORA, _E.FLECHA_LLUVIA, _E.FLECHA_CLAVA,
	_E.VIROTE_PESADO, _E.VIROTE_PERNO, _E.VIROTE_CLAVO, _E.FLECHA_SALTO, _E.ANDANADA]


static func arma_de_estilo(estilo: int) -> int:
	if estilo in _FILOS:
		return Arma.FILO
	if estilo in _PUNTAS or estilo in _DISPAROS:
		return Arma.PUNTA
	return Arma.CONTUNDENTE if estilo in _CONTUNDENTES else -1


# EL SUELO DE UN ATAQUE CON EL VACIO PUESTO viaja como el de siempre (combat_efectos.fijar_suelo), con el tipo disfrazado:
# SUELO + arma x 100000 + golpes x 1000 + tipo. Asi sale igual en la pantalla de todos.
const SUELO := 1000000


static func disfrazar(tipo: int, quien: Combatant, estilo: int, golpes: int = 1) -> int:
	if quien == null or quien.imbue_usos <= 0 or quien.imbue_elemento != Elementos.Elemento.VACIO:
		return tipo
	var arma: int = arma_de_estilo(estilo)
	return tipo if arma < 0 else SUELO + arma * 100000 + clampi(golpes, 1, 9) * 1000 + tipo


# {tipo, arma, veces} de un tipo disfrazado (o {tipo} si es el de siempre).
static func leer(tipo: int) -> Dictionary:
	if tipo < SUELO:
		return {"tipo": tipo}
	var t: int = tipo - SUELO
	# las pasadas, solo las que dan varias (los golpes de las demas caen todos en la misma)
	var base: int = t % 1000
	return {"tipo": base, "arma": t / 100000, "veces": (t / 1000) % 100 if PASADAS.has(base) else 0}


# En el cuerpo de quien lo recibe (dibujos.gd). true = ya esta pintado: no hace falta el efecto de siempre.
static func en_cuerpo(padre: Node, tm, ev: Dictionary, a: Combatant, v: Combatant, vuelo: float, ritmo: float) -> bool:
	if int(ev.get("elem", 0)) != Elementos.Elemento.VACIO or v == null or tm.cuerpo_de(v) == null:
		return false
	var estilo: int = int(ev.get("estilo", 0))
	var arma: int = arma_de_estilo(estilo)
	if arma < 0:
		return false
	if float(ev.get("retraso_suelo", -1.0)) >= 0.0:
		return true   # lo suyo ya lo ha pintado suelo()
	var caja: Rect2 = tm.bulto_de(v)
	var desde: Vector2 = tm.pies_de(a) + Vector2(0.0, -18.0) if a != null and tm.cuerpo_de(a) != null else caja.get_center() - Vector2(20.0, 0.0)
	var semilla: int = (int(ev.get("semilla", 1)) ^ (int(ev.get("pos_tanda", 0)) * 7919)) | 1
	# cada golpe de una tanda cruza al anterior (golpe() mira si la semilla es par)
	golpe(padre, arma, desde, caja, semilla + int(ev.get("pos_tanda", 0)), vuelo, ritmo, 1.25 if bool(ev.get("crit", false)) else 1.0)
	return not estilo in _DISPAROS

# LAS QUE DAN VARIAS PASADAS (13/12, el jefe: "segar, molinete, carniceria, que dan varios hits, solo muestran 1 grieta"): una raja por
# pasada, cada BarridoAire.T_ENTRE, que es cuando caen sus golpes. (Con el nodo de un golpe mas, 'veces' lo dice quien lo lanza.)
const PASADAS := {SueloRoto.Tipo.GIRO: 2, SueloRoto.Tipo.SIEGA: 2, SueloRoto.Tipo.CARNICERIA: 3, SueloRoto.Tipo.ESPADA_CRUZ: 2,
	SueloRoto.Tipo.MAZA_ROMPE_DOS: 2, SueloRoto.Tipo.MAZA_DEMOLEDOR_DOS: 2}


# Un golpe suelto sobre un cuerpo (caja global).
static func golpe(padre: Node, arma: int, desde: Vector2, caja: Rect2, semilla: int, espera: float, ritmo: float, fuerza: float = 1.0) -> void:
	var c: Vector2 = caja.get_center()
	var d: Vector2 = (c - desde).normalized() if c.distance_to(desde) > 1.0 else Vector2.RIGHT
	var z: int = Game.Z_ENCIMA_PERSONAJES + 12
	if arma == Arma.CONTUNDENTE:
		if espera > 0.0 and padre.is_inside_tree():
			padre.get_tree().create_timer(espera / maxf(ritmo, 0.05)).timeout.connect(func():
				if is_instance_valid(padre):
					Rota.crear(padre, c, d, 0, semilla, 0.75 * fuerza))
		else:
			Rota.crear(padre, c, d, 0, semilla, 0.75 * fuerza)
		return
	var l: float = clampf(maxf(caja.size.x, caja.size.y) * 0.95, 20.0, 60.0) * fuerza
	var pts := PackedVector2Array()
	var cu := PackedFloat32Array()
	if arma == Arma.PUNTA:
		# entra por delante y sale por detras
		for i in 5:
			pts.append(c + d * l * (float(i) / 4.0 - 0.42) * 1.25)
			cu.append(espera + 0.012 * float(i))
		Raja.crear(padre, pts, cu, 2.2, 0.6, semilla, z, ritmo, 0.36)
		return
	# el filo: cruzado, cada golpe de un lado, con la curva del brazo
	var cruza: float = -1.0 if semilla % 2 == 0 else 1.0
	var eje: Vector2 = d.rotated(cruza * (1.05 + 0.2 * float(semilla % 3)))
	for i in 7:
		var u: float = float(i) / 6.0 * 2.0 - 1.0
		pts.append(c + eje * u * l * 0.72 + d * (1.0 - u * u) * l * 0.2)
		cu.append(espera + 0.014 * float(i))
	Raja.crear(padre, pts, cu, 3.4, 0.7, semilla, z, ritmo)


# El efecto que cubre una huella (el que pinta SueloRoto). Devuelve false si esa forma no se sabe hacer: entonces, el de siempre.
static func suelo(padre: Node, f: CombatFormas.Forma, tipo: int, arma: int, semilla: int, espera: float, ritmo: float, veces: int = 0) -> bool:
	if veces <= 0:
		veces = int(PASADAS.get(tipo, 1))
	var en_suelo: int = SueloRoto.Z_SUELO
	match f.tipo:
		CombatFormas.Tipo.CIRCULO:
			if arma == Arma.CONTUNDENTE:
				for k in veces:   # cada mazazo, el suyo: se reparten a los lados, y el ultimo en medio
					var c: Vector2 = f.centro + (Vector2(f.radio * 0.4, 0).rotated(f.dir.angle() + PI * (0.5 + k)) if k < veces - 1 else Vector2.ZERO)
					Boquete.reventar(padre, c, f.radio * (1.0 if k == veces - 1 else 0.6), semilla + k, espera + k * BarridoAire.T_ENTRE + SueloRoto.retraso(f, f.centro, tipo), ritmo)
			else:
				_barridos(padre, f, f.centro, f.radio, -PI * 0.5, TAU, tipo, semilla, espera, ritmo, veces)
			return true
		CombatFormas.Tipo.CONO:
			var ab: float = deg_to_rad(f.apertura)
			if arma == Arma.CONTUNDENTE:
				Boquete.reventar(padre, f.origen + f.dir * f.radio * 0.6, f.radio * 0.6, semilla, espera + SueloRoto.retraso(f, f.origen + f.dir * f.radio * 0.6, tipo), ritmo)
			else:
				_barridos(padre, f, f.origen, f.radio, f.dir.angle() - ab * 0.5, ab, tipo, semilla, espera, ritmo, veces)
			return true
		CombatFormas.Tipo.LINEA:
			var pts := PackedVector2Array()
			var cu := PackedFloat32Array()
			for i in 13:
				var p: Vector2 = f.origen + f.dir * f.largo * float(i) / 12.0
				pts.append(p)
				cu.append(espera + SueloRoto.retraso(f, p, tipo))
			Raja.crear(padre, pts, cu, clampf(f.ancho * 0.32, 4.0, 14.0), 1.0, semilla, en_suelo, ritmo, 0.75)
			return true
	return false


# TODAS LAS PASADAS, y SE CRUZAN (13/12, el jefe: "no se si me gusta que en ningun caso se crucen"). En abanico: la ida entra de lejos y
# acaba cerca, y la vuelta igual desde el otro lado: un ASPA (con angulo de verdad; casi paralelas parecian una sola gorda); la
# tercera, por fuera. En redondo: una vuelta se cierra en espiral y la siguiente se abre. Aguantan hasta que ha caido la ultima.
static func _barridos(padre: Node, f: CombatFormas.Forma, o: Vector2, r: float, a0: float, barre: float, tipo: int, semilla: int, espera: float, ritmo: float, veces: int) -> void:
	for k in veces:
		var r0: float = 0.8
		var r1: float = 0.8
		if veces > 1 and barre > PI:
			r0 = 0.92 if k % 2 == 0 else 0.5
			r1 = 0.5 if k % 2 == 0 else 0.92
		elif veces > 1:
			r0 = [1.0, 1.0, 0.76, 0.5][k % 4]
			r1 = [0.42, 0.42, 0.76, 0.5][k % 4]
		var al_reves: bool = barre <= PI and k % 2 == 1
		var sale: float = espera + float(k) * BarridoAire.T_ENTRE
		_arco(padre, f, o, r * r0, r * r1, a0 + (barre if al_reves else 0.0), -barre if al_reves else barre, tipo, semilla + k * 17, sale, ritmo, veces,
			float(veces - 1 - k) * BarridoAire.T_ENTRE)


# Una pasada: la raja sigue el arco del arma, a su paso, de radio r0 a r1. 'aguanta' = lo que espera a las que faltan.
static func _arco(padre: Node, f: CombatFormas.Forma, o: Vector2, r0: float, r1: float, a0: float, barre: float, tipo: int, semilla: int, espera: float, ritmo: float, veces: int, aguanta: float) -> void:
	var pts := PackedVector2Array()
	var cu := PackedFloat32Array()
	var r: float = maxf(r0, r1)
	var redondo: bool = absf(barre) > PI
	var n: int = maxi(int(absf(barre) * r / 9.0), 8)
	for i in n + 1:
		var u: float = float(i) / float(n)
		var p: Vector2 = o + Vector2.from_angle(a0 + barre * u) * lerpf(r0, r1, u)
		if veces > 1 and not redondo and not is_equal_approx(r0, r1):
			# el aspa: casi RECTA, de lejos y hacia el medio a cerca y en la otra punta (en curva, las dos se pegaban por fuera)
			var recta: Vector2 = o + (Vector2.from_angle(a0 + barre * 0.17) * r0).lerp(Vector2.from_angle(a0 + barre) * r1, u)
			p = recta + (p - recta) * 0.18 * sin(PI * u)
		pts.append(p)
		cu.append(espera + SueloRoto.retraso(f, p, tipo))
	# si el golpe alcanza a todo el arco a la vez, el filo tarda lo suyo en pasar
	var lo: float = cu[0]
	var hi: float = cu[0]
	for c in cu:
		lo = minf(lo, c)
		hi = maxf(hi, c)
	if hi - lo < 0.05 or cu[n / 3] < cu[0] - 0.02 or cu[2 * n / 3] < cu[n / 3] - 0.02:
		for i in n + 1:
			cu[i] = lo + (BarridoAire.T_ENTRE if redondo else 0.13) * float(i) / float(n)
	Raja.crear(padre, pts, cu, clampf(r * 0.09, 4.0, 8.0) if veces == 1 or redondo else clampf(r * 0.045, 1.8, 4.0), 1.0 if veces == 1 or redondo else 0.8, semilla, Game.Z_ENCIMA_PERSONAJES + 12, ritmo, (0.28 if redondo else 0.4) + aguanta)
