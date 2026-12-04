# ============================================================
#  mapa_dif.gd  (sin class_name: partidas.gd lo usa por preload)
#  EL MAPA DE LA EXPEDICION SE GUARDA COMO DIFERENCIA DE LA LIBRETA.
#
#  mapa_trabajo lleva los pisos tocados en esta bajada, y cada uno ENTERO (capturar_mapa rehace el piso
#  explorado completo): casi todo es lo mismo que ya esta en mapa_snapshot. Guardar las dos cosas era
#  guardar el mapa dos veces. Ahora, por piso:
#  - cada clave IGUAL a la de la libreta no se guarda: solo su nombre en "_iguales";
#  - las listas de celdas (CLAVES_CELDAS) van como "<clave>+" (las que la libreta no tiene) y "<clave>-"
#    (las de la libreta que aqui no estan). Con las dos la vuelta es EXACTA, tambien en multi, donde la
#    libreta de la sesion puede traer celdas de un compañero que mi trabajo no tiene;
#  - el resto de claves, tal cual.
#  Va por CLAVES y no por los nombres de hoy a proposito: el mapa nuevo (mazmorras no cuadradas)
#  podra cambiar lo que guarda cada piso sin tocar esto.
#
#  Un piso SIN la marca "_dif" se lee entero: asi cargan las partidas de antes y el trabajo que
#  exportar_partida_invitado devuelve de mi mundo congelado.
# ============================================================
extends RefCounted

const MARCA := "_dif"
const IGUALES := "_iguales"
# Listas de celdas (o de lo que sea) donde importa el CONJUNTO y no el orden.
const CLAVES_CELDAS: Array[String] = ["suelo"]


# trabajo (piso -> piso entero) -> trabajo en diferencias contra `libreta`.
static func a_dif(trabajo: Dictionary, libreta: Dictionary) -> Dictionary:
	var out: Dictionary = {}
	for p in trabajo:
		var t = trabajo[p]
		var l = libreta.get(p)
		if not (t is Dictionary) or not (l is Dictionary):
			out[p] = t.duplicate(true) if t is Dictionary else t   # piso nuevo: entero
			continue
		var d: Dictionary = {MARCA: true, IGUALES: []}
		for k in t:
			var v = t[k]
			if l.has(k) and typeof(l[k]) == typeof(v) and l[k] == v:
				(d[IGUALES] as Array).append(k)
			elif CLAVES_CELDAS.has(String(k)) and v is Array and l.get(k) is Array:
				d[String(k) + "+"] = _resta(v, l[k])
				d[String(k) + "-"] = _resta(l[k], v)
			else:
				d[k] = v.duplicate(true) if (v is Array or v is Dictionary) else v
		out[p] = d
	return out


# La vuelta: trabajo en diferencias + la MISMA libreta con que se hizo -> trabajo entero.
static func de_dif(trabajo: Dictionary, libreta: Dictionary) -> Dictionary:
	var out: Dictionary = {}
	for p in trabajo:
		var d = trabajo[p]
		if not (d is Dictionary) or not (d as Dictionary).get(MARCA, false):
			out[p] = d.duplicate(true) if d is Dictionary else d   # entero (partida de antes)
			continue
		var l: Dictionary = libreta.get(p, {}) if libreta.get(p) is Dictionary else {}
		var t: Dictionary = {}
		for k in d.get(IGUALES, []):
			var v = l.get(k)
			t[k] = v.duplicate(true) if (v is Array or v is Dictionary) else v
		for k in d:
			if k == MARCA or k == IGUALES:
				continue
			var s := String(k)
			if s.ends_with("+") and CLAVES_CELDAS.has(s.left(-1)):
				var base := s.left(-1)
				var quitar: Dictionary = _conjunto(d.get(base + "-", []))
				var lista: Array = []
				for c in l.get(base, []):
					if not quitar.has(c):
						lista.append(c)
				lista.append_array(d[k])
				t[base] = lista
			elif s.ends_with("-") and CLAVES_CELDAS.has(s.left(-1)):
				continue   # ya usado con su "+"
			else:
				var v = d[k]
				t[k] = v.duplicate(true) if (v is Array or v is Dictionary) else v
		out[p] = t
	return out


static func _conjunto(a: Array) -> Dictionary:
	var s: Dictionary = {}
	for x in a:
		s[x] = true
	return s


static func _resta(a: Array, b: Array) -> Array:
	var sb := _conjunto(b)
	var r: Array = []
	for x in a:
		if not sb.has(x):
			r.append(x)
	return r
