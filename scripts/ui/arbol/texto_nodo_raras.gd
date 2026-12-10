# ============================================================
# LO QUE DICE LA FICHA DE LOS NODOS DE LAS MAGIAS RARAS (10/12): los Filos (y Fortaleza y Debilidad al programarlas). Lo
# llama texto_nodo_poco.frase al final. Sin class_name: se usa por preload. Los numeros salen de la ficha.
# ============================================================
extends RefCounted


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
			return ""
		"filo_campo", "filo_campo_radio", "filo_campo_turnos":
			var dura: String = "%d turnos, a %s de donde apuntas" % [d.filo_campo_turnos, _dist(d.filo_campo_radio)]
			match d.filo_campo:
				1:
					return "Deja un campo de brasas (%s): cada golpe de los tuyos a un enemigo dentro le añade una llamarada del 40 %% de ese golpe." % dura
				2:
					return "Deja un campo de tormenta (%s): cada golpe de los tuyos a un enemigo dentro carga la tormenta; con 6, cae un rayo del 150 %% de un golpe sobre el que más golpes llevó." % dura
				3:
					return "Deja un campo de charcos (%s): los enemigos que empiecen su turno dentro quedan Mojados y Lentos." % dura
			return ""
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
	return ""
