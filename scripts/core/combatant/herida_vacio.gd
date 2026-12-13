# ============================================================
#  herida_vacio.gd -- LA HERIDA DEL VACIO (13/12, el jefe: "la mitica herida"; "que el herido reciba mas daño de vacio";
#  "permanente mientras exploras hasta que vuelvas a el hogar"). Todo el daño de Vacio, de quien sea y a quien sea, ademas:
#    - se come VIDA MAXIMA: un 30 % de lo que le entra (sin lo que paren los escudos), hasta un 10 % de su vida maxima por golpe
#      y un 50 % en total;
#    - y por cada 1 % de herida, recibe un 1 % mas de daño de Vacio (Elementos.mult_recibido).
#  Se guarda como PARTE de la vida maxima entera (c.herida, 0..0,5) y c.max_hp es ya la que le queda: asi las curas, las
#  pociones y todo lo que mira max_hp la respetan sin saber de ella, y un bufo que suba la vida maxima la arrastra.
#  En los personajes SIGUE al salir de la pelea (PersonajeData.herida_vacio) y se cierra al volver al PUEBLO (town.gd en su
#  juego; net_ficha.en_el_pueblo en la sala) o al caer. La hace quien lleva la pelea (CombatEfectos._fx_golpe).
#  La barra: scripts/ui/tramo_herida.gd. Sin class_name: se usa por preload.
# ============================================================
extends RefCounted

const PARTE := 0.30        # (13/12, el jefe: "10 % y maximo 5 % es muy poco; a 30 % y 10 %")
const TOPE_GOLPE := 0.10
const TOPE := 0.50
const MAS_DANO := 1.0     # por cada 1 de herida (un 30 % de herida: +30 % de daño de Vacio)


# Su vida maxima ENTERA, sin la herida (la que mide la barra).
static func entera(c: Combatant) -> float:
	return c.max_hp / (1.0 - c.herida)


# Le deja la herida en 'h' (0..TOPE).
static func fijar(c: Combatant, h: float) -> void:
	h = clampf(h, 0.0, TOPE)
	if is_equal_approx(h, c.herida):
		return
	if c.vis_herida < 0.0:
		c.vis_herida = c.herida   # lo que se ve espera a su golpe (CombatEfectos.tick_capas)
	var todo: float = entera(c)
	c.herida = h
	c.max_hp = todo * (1.0 - h)
	c.current_hp = minf(c.current_hp, c.max_hp)


# Le ha entrado 'dmg' de Vacio. 'mult' y 'mult_tope' = lo que multiplica la herida y su tope por golpe (el Heraldo:
# nodos_heraldo.gd); 'sin_golpe' = no viene de un golpe que le haya entrado (lo que para el Escudo del Vacío).
static func golpe(c: Combatant, dmg: float, mult_parte: float = 1.0, mult_tope: float = 1.0, sin_golpe: bool = false) -> void:
	if c == null or not c.is_alive() or dmg <= 0.0 or c.invulnerable:
		return
	var entra: float = -1.0 if sin_golpe else c.golpe_de_ahora()
	if entra >= 0.0:
		dmg = minf(dmg, entra)   # lo que se han comido los escudos no hiere
	var todo: float = entera(c)
	fijar(c, c.herida + minf(dmg * PARTE * mult_parte / maxf(todo, 1.0), TOPE_GOLPE * mult_tope))


# Lo que multiplica el daño de Vacio que recibe.
static func mult(c: Combatant) -> float:
	return 1.0 + c.herida * MAS_DANO


# Lo que se ve ahora mismo (la de verdad, o la de antes mientras su golpe no ha caido).
static func vista(c: Combatant) -> float:
	return c.vis_herida if c.vis_herida >= 0.0 else c.herida


# El tope que pone el numero de la barra (lo que le queda de vida maxima, con la herida que se ve).
static func tope_visto(c: Combatant) -> float:
	return entera(c) * (1.0 - vista(c))


# Los personajes, en casa.
static func curar(pjs: Array) -> void:
	for pj in pjs:
		if pj != null and pj.herida_vacio > 0.0:
			pj.herida_vacio = 0.0
			Game.estados_mapa.refrescar_cache_estados(pj)


# Su icono, en la pelea y en el mapa: [etiqueta, texto, icono, color] (el dibujo sale del 🛸: StatusChip.PREFIJOS).
static func chip(h: float) -> Array:
	var p: String = ("%.1f" % (h * 100.0)).trim_suffix(".0").replace(".", ",")
	return ["🛸 %s %%" % p, ("Herida del Vacío (%s %%)\nSu vida máxima se reduce en un %s %% y ninguna curación la recupera. El Daño de "
		+ "Vacío que recibe aumenta en un %s %%.\nSe cierra al volver al pueblo. Hasta un máximo de un %d %%.") % [p, p, p, roundi(TOPE * 100.0)],
		"", Elementos.color(Elementos.Elemento.VACIO)]


# La regla, al final de la descripcion de una magia o habilidad de Vacio.
static func regla() -> String:
	return ("Daño de Vacío: nadie lo resiste. Además, quien lo recibe pierde vida máxima: un %d %% del daño recibido, hasta un máximo de un %d %% "
		+ "de su vida máxima por golpe y de un %d %% en total. Por cada 1 %% que haya perdido, el Daño de Vacío que recibe aumenta en un 1 %%. "
		+ "Dura hasta volver al pueblo.") % [
		roundi(PARTE * 100.0), roundi(TOPE_GOLPE * 100.0), roundi(TOPE * 100.0)]
