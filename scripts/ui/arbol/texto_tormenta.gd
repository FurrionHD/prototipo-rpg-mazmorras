# ============================================================
# LO QUE DICEN LOS NODOS DE LA TORMENTA (13/12; campos en campos_epicas.gd, lo hace scripts/ui/magia/nodos_tormenta.gd). Lo llama
# texto_nodo_epicas.frase. Salen en la carta del arbol y, sin las de «→», en la descripcion de la magia (texto_del_arbol).
# Sin class_name: se usa por preload. Los numeros salen de la ficha y de las reglas (elements.gd, combat_reacciones.gd).
# ============================================================
extends RefCounted

const _TRaras = preload("res://scripts/ui/arbol/texto_nodo_raras.gd")
const _TD = preload("res://scripts/ui/arbol/dano_en_stat.gd")


static func _pct(f: float) -> String:
	return "%d %%" % roundi(f * 100.0)


static func _nom(id: int) -> String:
	return String(StatusEffects.def(id).get("nombre", "?"))


static func frase(c: String, a: SpellData, d: SpellData) -> String:
	match c:
		"elemento_mix":
			var partes: Array = []
			for e in d.elemento_mix:
				partes.append("de %s: %s → %s" % [Elementos.nombre(int(e)), _pct(a.peso_elemento(int(e))), _pct(d.peso_elemento(int(e)))])
			return "Probabilidad de que cada golpe sea %s." % "; ".join(PackedStringArray(partes))
		"vendaval":
			if d.vendaval <= 0.0:
				return ""
			return ("Tras la mitad de los golpes entra un vendaval: cada enemigo del círculo recibe un golpe de Viento que le inflige %s y lo arrastra"
				+ " hasta %s hacia el centro. El golpe de Viento tiene un 100 %% de probabilidad base de extender la Quemadura, el Mojado, el"
				+ " Electrizado y el Frío de cada uno a los enemigos que queden pegados a él.") % [_TD.total(d, d.vendaval, Elementos.Elemento.VIENTO), _TRaras._dist(d.vendaval_px)]
		"supercelula":
			if d.supercelula <= 1:
				return ""
			return "La nube se queda en el cielo: vuelve a descargar al empezar los %d turnos siguientes del lanzador, con %d golpes cada vez. Antes de cada una de esas descargas se mueve hasta %s hacia donde haya más enemigos." % [
				d.supercelula - 1, d.golpes(), _TRaras._dist(d.supercelula_paso)]
		"agua_no_se_va":
			if not d.agua_no_se_va:
				return ""
			var mas: float = float(Elementos.AMPLIFICA_POR_ESTADO[StatusEffects.Id.MOJADO][Elementos.Elemento.RAYO]) - 1.0
			return "Sus golpes de Rayo no gastan el %s: todos los que caen sobre un enemigo con %s infligen un %s más de daño, no solo el primero." % [
				_nom(StatusEffects.Id.MOJADO), _nom(StatusEffects.Id.MOJADO), _pct(mas)]
		"trueno_mojado":
			if d.trueno_mojado <= 0:
				return ""
			return "Cada golpe de Rayo que cae sobre un enemigo con %s suma %d carga%s a su barra de %s; %s." % [_nom(StatusEffects.Id.MOJADO),
				d.trueno_mojado, "" if d.trueno_mojado == 1 else "s", _nom(StatusEffects.Id.ATURDIDO),
				load("res://scripts/items/texto_control.gd").si_llena(StatusEffects.Id.ATURDIDO, "este golpe el que")]
		"rayo_mayor":
			if d.rayo_mayor <= 0.0:
				return ""
			return "%s cae un rayo mayor sobre el enemigo que más golpes ha recibido: le inflige %s, más un %s por cada golpe recibido, hasta un máximo de un %s." % [
				"Al acabar la última descarga" if d.supercelula > 1 else "Tras el último golpe",
				_TD.total(d, d.rayo_mayor, Elementos.Elemento.RAYO), d._pct_am(d.dano_objetivo * d.rayo_mayor_golpe),
				d._pct_am(d.dano_objetivo * d.rayo_mayor_tope)]
	return ""
