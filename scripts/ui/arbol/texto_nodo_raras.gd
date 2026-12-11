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


static func _elem(d: SpellData) -> String:
	return Elementos.nombre(int(d.elemento)).to_lower()


static func _estado(d: SpellData) -> String:
	return String(StatusEffects.def(int(d.imbue_estado)).get("nombre", "su estado")) if d.imbue_estado >= 0 else "su estado"


static func frase(c: String, a: SpellData, d: SpellData) -> String:
	match c:
		"imbue_pct", "filo_mult":
			if d.imbue_tipo <= 0:
				return ""
			var antes: float = a.imbue_pct * a.filo_mult
			var ahora: float = d.imbue_pct * d.filo_mult
			var fijo: String = (" (con un x%s que se queda en todos los niveles)" % str(snappedf(d.filo_mult, 0.01))) \
				if d.filo_mult > 1.0 and not is_equal_approx(d.filo_mult, a.filo_mult) else ""
			return "Cada golpe del portador añade un %s de su Ataque como daño de %s (antes %s)%s." % [
				_pct(ahora), _elem(d), _pct(antes), fijo]
		"imbue_prob":
			return "Probabilidad de %s en cada golpe: %s → %s." % [_estado(d), _pct(a.imbue_prob), _pct(d.imbue_prob)]
		"imbue_usos":
			return "Golpes que dura: %d → %d." % [a.imbue_usos, d.imbue_usos]
		"filo_grupo":
			if d.filo_grupo <= 0.0:
				return ""
			return "Ya no a uno: a todos los tuyos que estén a %s de ti." % _dist(d.filo_grupo)
		"filo_salta", "filo_salta_radio":
			if d.filo_salta <= 0.0:
				return ""
			return "Cuando prende la %s, un %s de probabilidad de que salte al que tenga al lado (a %s)." % [
				_estado(d), _pct(d.filo_salta), _dist(d.filo_salta_radio)]
		"filo_chispa":
			return "Cada golpe suelta una chispa a otro enemigo a %s con el %s del daño de rayo del golpe." % [
				_dist(d.filo_salta_radio), _pct(d.filo_chispa)]
		"filo_corriente":
			return "Cada golpe aparta al que golpea %s." % _dist(d.filo_corriente)
		"filo_sangre":
			return "Cada golpe le quema al portador un %s de su vida máxima (nunca le deja por debajo de 1)." % _pct(d.filo_sangre)
		"filo_presteza":
			return "Mientras dura, el portador tiene Presteza." if d.filo_presteza else ""
		"filo_cura":
			return "Cada golpe le cura al portador el %s del daño de agua que hace." % _pct(d.filo_cura)
		"filo_escudo":
			return "Al ponerlo, cada portador recibe un escudo de agua del %s de su vida máxima." % _pct(d.filo_escudo)
		"filo_final", "filo_final_mult":
			match d.filo_final:
				1:
					return "Al acabarse los golpes, cada quemado que golpeó revienta con el %s del fuego de un golpe del filo." % _pct(d.filo_final_mult)
				2:
					return "Al acabarse los golpes, sale una Descarga en cadena desde el último que golpeó: 4 saltos al %s del rayo de un golpe del filo." % _pct(d.filo_final_mult)
				3:
					return "El último golpe del filo lleva otro de agua del %s del agua de un golpe del filo." % _pct(d.filo_final_mult)
				4:
					return "Al acabarse los golpes, cura a los tuyos a %s del último portador un %s de su vida máxima, más hasta un %s según tu Magia. Una vez por lanzamiento." % [
						_dist(preload("res://scripts/ui/magia/nodos_filos_epicos.gd").AMANECER_RADIO), _pct(d.filo_final_mult),
						_pct(preload("res://scripts/items/magia/formula_cura.gd").PCT_MAGIA_MAX)]
				5:
					return "Al acabarse los golpes, cada Cegado que golpearon recibe una carga de Miedo. Una vez por lanzamiento."
				6:
					return "Al acabarse los golpes (o al volver a ponérselo), el manto revienta alrededor del último portador: a cada enemigo a %s, un %s de su Ataque como daño de %s y una carga de %s. Una vez por lanzamiento." % [
						_dist(preload("res://scripts/ui/magia/nodos_mantos.gd").ESTALLA_RADIO), _pct(d.filo_final_mult),
						Elementos.nombre(d.elemento), _estado(d)]
			return ""
		"filo_alumbra", "filo_alumbra_radio":
			return "Cada golpe del portador cura a los tuyos a %s de él el %s del daño del golpe (como mucho, el %s de la vida máxima de cada uno)." % [
				_dist(d.filo_alumbra_radio), _pct(d.filo_alumbra), _pct(d.filo_alumbra)]
		"filo_a_la_vista":
			return "Contra los Vulnerables, cada golpe añade un %s más del daño de luz del golpe." % _pct(d.filo_a_la_vista)
		"filo_verdadero":
			return "Contra los Cegados, un %s del daño de cada golpe entra además como daño verdadero (no lo para nada)." % _pct(d.filo_verdadero)
		"filo_sin_avisar":
			return "El portador entra en Sigilo al ponérselo y cada %d golpes." % d.filo_sin_avisar
		"filo_campo", "filo_campo_radio", "filo_campo_turnos":
			var dura: String = "%d turnos, a %s de donde apuntas" % [d.filo_campo_turnos, _dist(d.filo_campo_radio)]
			match d.filo_campo:
				1:
					return "Deja un campo de brasas (%s): cada golpe de los tuyos a un enemigo dentro le añade una llamarada del 40 %% de ese golpe." % dura
				2:
					return "Deja un campo de tormenta (%s): cada golpe de los tuyos a un enemigo dentro carga la tormenta; con 6, cae un rayo del 150 %% de un golpe sobre el que más golpes llevó." % dura
				3:
					return "Deja un campo de charcos (%s): los enemigos que empiecen su turno dentro quedan Mojados y Lentos." % dura
				4:
					return "Deja un campo de claridad (%s): los enemigos dentro no pueden esquivar los golpes de los tuyos ni esconderse (pierden el sigilo)." % dura
				5:
					return "Deja un campo de sombras (%s): cada golpe de los tuyos a un enemigo dentro le mete una carga de Miedo." % dura
			return ""
		"fort_turnos_mult":
			if d.fort_turnos_mult >= 1.0:
				return ""
			return "Dura un %s menos de turnos (redondeado): 3 → 2, con Dura más 4 → 3." % _pct(1.0 - d.fort_turnos_mult)
		"fort_fuerza":
			return "Ataque que da: +%s → +%s." % [_pct(a.fort_fuerza), _pct(d.fort_fuerza)]
		"fort_turnos":
			return "Turnos que dura: %d → %d." % [a.fort_turnos if a.fort_turnos > 0 else 3, d.fort_turnos]
		"fort_distancia", "forma_apunte":
			if not d.fort_distancia:
				return ""
			return "Ya no sale de ti: apuntas a un sitio a %s o menos y les llega a los tuyos de alrededor." % _dist(d.forma_rango)
		"fort_sin_miedo":
			return "Les quita el Miedo y el Débil, y no les entran mientras dura." if d.fort_sin_miedo else ""
		"fort_furia":
			return "Si te pilla a ti, además un %s más de daño mágico." % _pct(d.fort_furia)
		"fort_aguante":
			return "Al lanzarla, a cada uno un %s de su energía máxima." % _pct(d.fort_aguante)
		"fort_aguante_campo":
			return "En el campo: quien ACABA su turno dentro recupera un %s de su energía máxima." % _pct(d.fort_aguante_campo)
		"fort_campo":
			if not d.fort_campo:
				return ""
			return "La fuerza se queda en el suelo los turnos del efecto: quien de los tuyos empiece su turno dentro la recibe, y si acaba su turno fuera, la pierde."
		"deb_fuerza":
			return "Ataque que le quita la Débil: -%s → -%s." % [_pct(a.deb_fuerza), _pct(d.deb_fuerza)]
		"deb_turnos":
			return "Turnos que dura (también el campo): %d → %d." % [a.deb_turnos if a.deb_turnos > 0 else 3, d.deb_turnos]
		"deb_turnos_mult":
			if d.deb_turnos_mult >= 1.0:
				return ""
			return "Dura un %s menos de turnos (redondeado): con Dura más, 6 → 4." % _pct(1.0 - d.deb_turnos_mult)
		"deb_vulnerable":
			return "Además de la Débil, le pone Vulnerable (-20 % de defensa)." if d.deb_vulnerable else ""
		"deb_roba":
			return "Quien de los tuyos golpea a un maldito gana Fuerza robada (+5 % de ataque, hasta 3 veces, 2 turnos)." if d.deb_roba else ""
		"deb_quita":
			return "Un %s de probabilidad de quitarle una de sus mejoras al caerle." % _pct(d.deb_quita)
		"deb_campo":
			if not d.deb_campo:
				return ""
			return "El círculo se queda en el suelo los turnos del efecto: los enemigos que estén dentro tienen un 20 % menos de defensa (Vulnerable); al salir se les va."
		"deb_recibe":
			return "Dentro del campo, reciben un %s más de todo el daño." % _pct(d.deb_recibe)
		"deb_cargas", "deb_puas_dano":
			if d.deb_cargas <= 0:
				return ""
			return "Cada golpe a uno de dentro carga el campo; con %d SALEN PÚAS DEL SUELO a todos los de dentro (daño de magia: como una bola de la Andanada x1,5, sube con el nivel)." % d.deb_cargas
	return _TEpicas.frase(c, a, d)   # (11/12) los de las epicas, en el suyo
