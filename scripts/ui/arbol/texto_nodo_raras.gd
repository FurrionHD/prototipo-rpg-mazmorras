# ============================================================
# LO QUE DICE LA FICHA DE LOS NODOS DE LAS MAGIAS RARAS (10/12): los Filos (y Fortaleza y Debilidad al programarlas). Lo
# llama texto_nodo_poco.frase al final. Sin class_name: se usa por preload. Los numeros salen de la ficha.
# ============================================================
extends RefCounted

const _TEpicas = preload("res://scripts/ui/arbol/texto_nodo_epicas.gd")


static func _pct(f: float) -> String:
	return "%d %%" % roundi(f * 100.0)


static func _dist(px: float) -> String:
	return AbilityData.casillas_txt(px)


static func _elem(d: SpellData) -> String:   # (12/12) con mayuscula: es tipo de daño («Daño de Fuego», guia de textos)
	return Elementos.nombre(int(d.elemento))


static func _estado(d: SpellData) -> String:
	return String(StatusEffects.def(int(d.imbue_estado)).get("nombre", "su estado")) if d.imbue_estado >= 0 else "su estado"


static func frase(c: String, a: SpellData, d: SpellData) -> String:
	match c:
		"imbue_pct", "filo_mult":
			if d.imbue_tipo <= 0:
				return ""
			var antes: float = a.imbue_pct * a.filo_mult
			var ahora: float = d.imbue_pct * d.filo_mult
			var fijo: String = (" Incluye un aumento de ×%s que se mantiene en los niveles siguientes." % _TEpicas._num(d.filo_mult)) \
				if d.filo_mult > 1.0 and not is_equal_approx(d.filo_mult, a.filo_mult) else ""
			return "Daño de %s que añade cada golpe del portador: %s → %s de su Ataque físico.%s" % [
				_elem(d), _pct(antes), _pct(ahora), fijo]
		"imbue_prob":
			return "Probabilidad de %s en cada golpe: %s → %s." % [_estado(d), _pct(a.imbue_prob), _pct(d.imbue_prob)]
		"imbue_usos":
			return "Golpes que dura: %d → %d." % [a.imbue_usos, d.imbue_usos]
		"filo_grupo":
			if d.filo_grupo <= 0.0:
				return ""
			return "Ya no se lanza sobre un aliado: lo reciben todos los aliados que estén a %s o menos del lanzador." % _dist(d.filo_grupo)
		"filo_salta", "filo_salta_radio":
			if d.filo_salta <= 0.0:
				return ""
			return "Cuando causa %s, un %s de probabilidad de que la cause también a otro enemigo a %s o menos." % [
				_estado(d), _pct(d.filo_salta), _dist(d.filo_salta_radio)]
		"filo_chispa":
			return "Cada golpe suelta una chispa a otro enemigo a %s o menos, que recibe el %s del Daño de Rayo del golpe." % [
				_dist(d.filo_salta_radio), _pct(d.filo_chispa)]
		"filo_corriente":
			return "Cada golpe aparta al que golpea %s." % _dist(d.filo_corriente)
		"filo_sangre":
			return "Cada golpe le quita al portador un %s de su vida máxima. No le deja por debajo de 1 de vida." % _pct(d.filo_sangre)
		"filo_presteza":
			return "Mientras dura, el portador tiene Presteza." if d.filo_presteza else ""
		"filo_cura":
			return "Cada golpe cura al portador un %s del Daño de Agua que inflige." % _pct(d.filo_cura)
		"filo_escudo":
			return "Al ponérselo, cada portador recibe un escudo de Agua del %s de su vida máxima." % _pct(d.filo_escudo)
		"filo_final", "filo_final_mult":
			match d.filo_final:
				1:
					return "Al acabarse los golpes, cada enemigo con Quemadura al que golpeó revienta y recibe un %s del Ataque físico del portador como Daño Mágico de Fuego. Se activa 1 vez por lanzamiento." % _pct(d.imbue_pct * d.filo_final_mult)
				2:
					return "Al acabarse los golpes, sale una descarga en cadena desde el último enemigo golpeado: 4 saltos, cada uno de un %s del Ataque físico del portador como Daño Mágico de Rayo. Se activa 1 vez por lanzamiento." % _pct(d.imbue_pct * d.filo_final_mult)
				3:
					return "El último golpe del filo añade otro golpe de un %s del Ataque físico del portador como Daño Mágico de Agua. Se activa 1 vez por lanzamiento." % _pct(d.imbue_pct * d.filo_final_mult)
				4:
					return "Al acabarse los golpes, cura a los aliados que estén a %s o menos del último portador un %s de su vida máxima, más hasta un %s según la Magia del lanzador. Se activa 1 vez por lanzamiento." % [
						_dist(preload("res://scripts/ui/magia/nodos_filos_epicos.gd").AMANECER_RADIO), _pct(d.filo_final_mult),
						_pct(preload("res://scripts/items/magia/formula_cura.gd").PCT_MAGIA_MAX)]
				5:
					return "Al acabarse los golpes, cada enemigo con Ceguera al que golpearon recibe 1 carga en su barra de Miedo. Se activa 1 vez por lanzamiento."
				6:
					return "Al acabarse los golpes (o al volver a ponérselo), el manto estalla alrededor del último portador: cada enemigo a %s o menos recibe un %s de su Ataque físico como Daño de %s y queda con %s. Se activa 1 vez por lanzamiento." % [
						_dist(preload("res://scripts/ui/magia/nodos_mantos.gd").ESTALLA_RADIO), _pct(d.filo_final_mult),
						Elementos.nombre(d.elemento), _estado(d)]
			return ""
		"filo_alumbra", "filo_alumbra_radio":
			return "Cada golpe del portador cura a los aliados que estén a %s o menos de él un %s del daño del golpe, hasta un máximo del %s de la vida máxima de cada uno." % [
				_dist(d.filo_alumbra_radio), _pct(d.filo_alumbra), _pct(d.filo_alumbra)]
		"filo_a_la_vista":
			return "Contra los enemigos con Vulnerable, el Daño de Luz de cada golpe aumenta en un %s." % _pct(d.filo_a_la_vista)
		"filo_verdadero":
			return "Contra los enemigos con Ceguera, cada golpe inflige además un daño verdadero adicional equivalente al %s del daño del golpe, que ninguna defensa reduce." % _pct(d.filo_verdadero)
		"filo_sin_avisar":
			return "El portador entra en Sigilo al ponérselo y cada %d golpes." % d.filo_sin_avisar
		"filo_campo", "filo_campo_radio", "filo_campo_turnos":
			var dura: String = "durante %d turnos, a %s o menos de donde se apunta" % [d.filo_campo_turnos, _dist(d.filo_campo_radio)]
			match d.filo_campo:
				1:
					return "Deja un campo de brasas (%s): cada golpe de un aliado a un enemigo de dentro le añade una llamarada que inflige un daño adicional equivalente al %s del daño de ese golpe." % [
						dura, _pct(preload("res://scripts/ui/magia/campo_filo.gd").LLAMARADA)]
				2:
					return "Deja un campo de tormenta (%s): cada golpe de un aliado a un enemigo de dentro carga la tormenta; con %d golpes, cae sobre el enemigo que más golpes ha recibido un rayo que inflige un daño equivalente al %s del daño del golpe que la ha cargado." % [
						dura, preload("res://scripts/ui/magia/campo_filo.gd").CARGAS, _pct(preload("res://scripts/ui/magia/campo_filo.gd").RAYO)]
				3:
					return "Deja un campo de charcos (%s): los enemigos que empiecen su turno dentro quedan Mojados y Lentos." % dura
				4:
					return "Deja un campo de claridad (%s): los enemigos de dentro no pueden esquivar los golpes de los aliados ni estar en Sigilo." % dura
				5:
					return "Deja un campo de sombras (%s): cada golpe de un aliado a un enemigo de dentro le suma 1 carga a su barra de Miedo." % dura
			return ""
		"fort_turnos_mult":
			if d.fort_turnos_mult >= 1.0:
				return ""
			return "Dura un %s menos de turnos, redondeando: 3 → 2 (con Dura más, 4 → 3)." % _pct(1.0 - d.fort_turnos_mult)
		"fort_fuerza":
			return "Aumento de Ataque físico: +%s → +%s." % [_pct(a.fort_fuerza), _pct(d.fort_fuerza)]
		"fort_turnos":
			return "Turnos que dura: %d → %d." % [a.fort_turnos if a.fort_turnos > 0 else 3, d.fort_turnos]
		"fort_distancia", "forma_apunte":
			if not d.fort_distancia:
				return ""
			return "Ya no sale del lanzador: se apunta a un sitio a %s o menos y la reciben los aliados de alrededor." % _dist(d.forma_rango)
		"fort_sin_miedo":
			return "Les quita el Miedo y el Débil, y no pueden volver a tenerlos mientras dura." if d.fort_sin_miedo else ""
		"fort_furia":
			return "Si el lanzador está dentro, su daño mágico aumenta además en un %s." % _pct(d.fort_furia)
		"fort_aguante":
			return "Al lanzarla, cada aliado alcanzado recupera un %s de su energía máxima." % _pct(d.fort_aguante)
		"fort_aguante_campo":
			return "El aliado que acaba su turno dentro del campo recupera un %s de su energía máxima." % _pct(d.fort_aguante_campo)
		"fort_campo":
			if not d.fort_campo:
				return ""
			return "La fuerza se queda en el suelo mientras dura el efecto: el aliado que empieza su turno dentro la recibe, y si acaba su turno fuera, la pierde."
		"deb_fuerza":
			return "Ataque físico y Ataque mágico que le quita el Débil: −%s → −%s." % [_pct(a.deb_fuerza), _pct(d.deb_fuerza)]
		"deb_turnos":
			return "Turnos que dura (también el campo): %d → %d." % [a.deb_turnos if a.deb_turnos > 0 else 3, d.deb_turnos]
		"deb_turnos_mult":
			if d.deb_turnos_mult >= 1.0:
				return ""
			return "Dura un %s menos de turnos, redondeando (con Dura más, 6 → 4)." % _pct(1.0 - d.deb_turnos_mult)
		"deb_vulnerable":
			return "Además del Débil, le causa Vulnerable (Defensa física y Defensa mágica −20 %)." if d.deb_vulnerable else ""
		"deb_roba":
			return "El aliado que golpea a un enemigo con Débil gana Fuerza robada (Ataque físico +5 %) durante 2 turnos. Hasta un máximo de 3 acumulaciones." if d.deb_roba else ""
		"deb_quita":
			return "Un %s de probabilidad de quitarle al enemigo uno de sus estados positivos." % _pct(d.deb_quita)
		"deb_campo":
			if not d.deb_campo:
				return ""
			return "El círculo se queda en el suelo mientras dura el efecto: los enemigos que estén dentro tienen Vulnerable (Defensa física y Defensa mágica −20 %), y al salir lo pierden."
		"deb_recibe":
			return "El daño de cualquier tipo que reciben los enemigos dentro del campo aumenta en un %s." % _pct(d.deb_recibe)
		"deb_cargas", "deb_puas_dano":
			if d.deb_cargas <= 0:
				return ""
			return "Cada golpe a un enemigo de dentro carga el campo; con %d golpes, salen púas del suelo que infligen Daño Mágico a todos los de dentro." % d.deb_cargas
	return _TEpicas.frase(c, a, d)   # (11/12) los de las epicas, en el suyo
