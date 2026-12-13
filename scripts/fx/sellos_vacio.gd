# ============================================================
#  sellos_vacio.gd -- LAS RECETAS DEL CIRCULO DEL VACIO (13/12, el jefe: "un circulo magico unico por ser de vacio, con color
#  propio y formas nuevas unicas"). Las mismas capas que todos (SellosMagicos: nucleo, anillo, satelites, corona), pero con las
#  piezas del vacio (circulo_piezas_vacio.gd): nada entero, todo partido como las brechas.
#    NUCLEO  la raja en el centro sobre un pozo negro, fracturas que salen de ella y el anillo roto en trozos.
#    ANILLO  el anillo roto (corrido a trozos), grietas cortas en el hueco (donde los demas llevan su friso) y, si es de ataque,
#            esquirlas sueltas en vez de dientes.
#    SATELITE una rajita en un anillo roto en tres.   CORONA  una raja en su anillo roto, con esquirlas.
# ============================================================
extends RefCounted



static func nucleo(rng: RandomNumberGenerator, rareza: int) -> Array:
	var r: float = SellosMagicos.R_NUCLEO
	var ps: Array = [{"p": "anillo_roto", "r": r, "n": 5, "hueco": 0.32, "rot": rng.randf_range(0.0, TAU), "sem": rng.randi(), "g": 1.2}]
	if rareza >= 2:
		ps.append({"p": "anillo_roto", "r": r - 2.4, "n": 7, "hueco": 0.4, "rot": rng.randf_range(0.0, TAU), "sem": rng.randi(), "g": 0.55, "a": 0.7})
	ps.append({"p": "pozo", "r": r * 0.42})
	ps.append({"p": "fracturas", "r0": r * 0.3, "r1": r - 1.5, "n": 6, "rot": rng.randf_range(0.0, TAU), "sem": rng.randi(), "g": 0.7})
	ps.append({"p": "raja", "r": r * 0.62, "w": r * 0.22, "rot": rng.randf_range(-0.3, 0.3), "sem": rng.randi(), "g": 1.0})
	return ps


static func anillo(tipo: int, rng: RandomNumberGenerator, rareza: int) -> Array:
	var r0: float = SellosMagicos.R_NUCLEO + 1.5
	var r1: float = SellosMagicos.R_ANILLO
	var ps: Array = [{"p": "anillo_roto", "r": r1, "n": 8, "hueco": 0.16, "rot": rng.randf_range(0.0, TAU), "sem": rng.randi(), "g": 1.1}]
	ps.append({"p": "fracturas", "r0": r0 + 1.0, "r1": r1 - 1.5, "n": 14, "rot": rng.randf_range(0.0, TAU), "sem": rng.randi(), "g": 0.55})
	if tipo == SpellData.TipoEfecto.ATAQUE:
		ps.append({"p": "esquirlas", "r": r1 + 2.0, "n": [14, 18][rng.randi_range(0, 1)], "h": 3.5, "rot": rng.randf_range(0.0, TAU),
			"sem": rng.randi(), "g": 0.85})
	else:
		ps.append({"p": "anillo_roto", "r": r1 + 2.4, "n": 5, "hueco": 0.5, "rot": rng.randf_range(0.0, TAU), "sem": rng.randi(), "g": 0.6})
	if rareza >= 3:
		ps.append({"p": "esquirlas", "r": r1 + 7.0, "n": 6, "h": 2.0, "rot": rng.randf_range(0.0, TAU), "sem": rng.randi(), "g": 0.6})
	return ps


static func satelite(rng: RandomNumberGenerator, rareza: int) -> Array:
	var r: float = SellosMagicos.R_SAT
	var ps: Array = [{"p": "anillo_roto", "r": r, "n": 3, "hueco": 0.5, "rot": rng.randf_range(0.0, TAU), "sem": rng.randi(), "g": 0.9}]
	ps.append({"p": "raja", "r": r * 0.7, "w": r * 0.28, "rot": rng.randf_range(-0.4, 0.4), "sem": rng.randi(), "g": 0.7})
	if rareza >= 4:
		ps.append({"p": "esquirlas", "r": r + 1.5, "n": 4, "h": 1.8, "rot": rng.randf_range(0.0, TAU), "sem": rng.randi(), "g": 0.5})
	return ps


static func corona(tipo: int, rng: RandomNumberGenerator) -> Array:
	var r: float = SellosMagicos.R_CORONA
	var ps: Array = [{"p": "anillo_roto", "r": r, "n": 4, "hueco": 0.35, "rot": rng.randf_range(0.0, TAU), "sem": rng.randi(), "g": 1.0}]
	ps.append({"p": "raja", "r": r * 0.75, "w": r * 0.25, "rot": 0.0, "sem": rng.randi(), "g": 0.8})
	if tipo == SpellData.TipoEfecto.ATAQUE:
		ps.append({"p": "esquirlas", "r": r + 1.0, "n": 10, "h": 3.0, "rot": rng.randf_range(0.0, TAU), "sem": rng.randi(), "g": 0.8})
	return ps
