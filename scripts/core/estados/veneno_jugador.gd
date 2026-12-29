extends RefCounted
# ============================================================
#  veneno_jugador.gd -- EL VENENO QUE PONES TU sale de TU BASICO (25/12, el jefe: "que salga de el basico como el filo,
#  mira todo lo que pueda aplicar venenos y que funcione con la formula nuestra, menos los enemigos que tendran la tabla
#  propia que ya tienen"). Antes solo el Filo emponzoñado (02/12) iba asi; las unturas, los on_hit, las habilidades,
#  los hechizos y las facultades del basico caian en la tabla vieja fija (StatusEffects.VENENO_A_ENEMIGOS por el nivel
#  del piso del bicho): con un arco bueno se quedaban cortos, con uno malo en pisos altos pegaban de mas.
#
#  Una dosis = StatusEffects.VENENO_FRACCION_BASICO (30 %) de lo que TU basico le haria a ESE enemigo (con su defensa),
#  por la 'fuerza' del dato (su magnitud contra VENENO_BASE_DMG: 3 = x1; sin magnitud, x1).
#  El NOMBRE (Veneno, Ponzoña...): el que diga quien lo pone ('forzado', p. ej. el tier del frasco) o el del piso.
#  Lo que te meten los bichos a ti NO pasa por aqui (VENENO_A_PERSONAJES y el piso, estados/veneno_piso.gd).
# ============================================================


# [magnitud, nivel_veneno] para Combatant.apply_status. Si no es veneno, o no lo pone uno de los tuyos a un bicho,
# devuelve lo de siempre ([mag, 0]) y apply_status hace lo de antes.
static func mag_y_nivel(id: int, aplicador, objetivo, mag: float, forzado: int = 0) -> Array:
	if id != StatusEffects.Id.VENENO or aplicador == null or objetivo == null:
		return [mag, 0]
	if bool(aplicador.es_enemigo) or not bool(objetivo.es_enemigo):
		return [mag, 0]
	var fuerza: float = mag / StatusEffects.VENENO_BASE_DMG if mag > 0.0 else 1.0
	var dosis: float = StatusEffects.VENENO_FRACCION_BASICO * float(aplicador.dano_basico_contra(objetivo)) * fuerza
	return [maxf(dosis, 0.5), -StatusEffects.veneno_nivel(objetivo, forzado)]
