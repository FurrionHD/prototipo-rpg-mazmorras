# ============================================================
#  eclipse_engendros.gd -- LOS ENGENDROS (13/12, el jefe: "que se abran varias grietas en el cielo y que salgan de todas las
#  direcciones hacia los enemigos; asi tiene mas sentido cuando solo es un enemigo"; "que sean como el grande pero en pequeñito").
#  Solo datos: donde se abren las grietas pequeñas (alrededor y por encima del circulo) y el camino y los tiempos de cada
#  gusanito (sale de su grieta, va a por un enemigo, le muerde y se mete en la grieta del suelo). Los dibuja eclipse_abismo
#  con el MISMO dibujo del gusano grande, a escala.
# ============================================================
extends RefCounted

const N_GRIETAS := 5
const N_GUSANOS := 7          # los 7 golpes de los Engendros
const ESC := 0.2              # su tamaño (del radio del circulo; el grande es 1)
const VUELO := 0.85
const MUERDE := 0.04
const HUNDE := 0.35
const ESCALONA := 0.13        # uno tras otro


# las grietas: en abanico por encima del circulo, de un lado al otro, cada una algo torcida
static func sitios(centro: Vector2, radio: float, semilla: int) -> Array:
	var g := RandomNumberGenerator.new()
	g.seed = semilla * 13 + 7
	var out: Array = []
	for i in N_GRIETAS:
		var a: float = deg_to_rad(lerpf(-168.0, -12.0, float(i) / float(N_GRIETAS - 1)) + g.randf_range(-8.0, 8.0))
		var p: Vector2 = centro + Vector2(cos(a) * radio * 1.5, sin(a) * radio * 0.85 - radio * 0.12)
		out.append({"sitio": p, "alto": radio * g.randf_range(0.5, 0.62), "lado": -1.0 if g.randf() < 0.5 else 1.0})
	return out


# cada gusanito: de que grieta sale, a quien va y cuando (el formato que entiende eclipse_abismo._gusano)
static func gusanos(centro: Vector2, radio: float, blancos: Array, grietas: Array, semilla: int, t0: float) -> Array:
	var g := RandomNumberGenerator.new()
	g.seed = semilla * 29 + 3
	var out: Array = []
	var orden: Array = range(grietas.size())
	for k in N_GUSANOS:
		var p3: Vector2 = centro + Vector2.from_angle(g.randf_range(0.0, TAU)) * radio * Vector2(0.6, 0.42) * sqrt(g.randf())
		if not blancos.is_empty():
			p3 = blancos[k % blancos.size()]   # (sin nadie dentro, muerden el suelo)
		var p0: Vector2 = grietas[orden[k % orden.size()]]["sitio"]
		var fuera: Vector2 = (p0 - centro).normalized()
		out.append({
			"p0": p0,
			"p1": p0 + fuera * radio * 0.35 + Vector2(0.0, -radio * 0.6),
			"p2": p3 + Vector2(g.randf_range(-0.3, 0.3) * radio, -radio * 1.0),
			"p3": p3,
			"t0": t0 + ESCALONA * float(k) + g.randf_range(0.0, 0.05),
			"vuelo": VUELO, "muerde": MUERDE, "hunde": HUNDE, "rr": radio * ESC,
		})
	return out


static func t_ultimo_mordisco(t0: float) -> float:
	return t0 + ESCALONA * float(N_GUSANOS - 1) + 0.05 + VUELO
