# ============================================================
#  cartera_avisos.gd  (sin class_name: los menus de compra y venta lo usan por preload)
#  QUE DECIR CUANDO LA SALA DICE QUE NO (SALA DUENA, tanda 1, 04/12). Antes cualquier fallo era "No te llega": ahora
#  la sala dice POR QUE (cartera_ops.gd) y el jugador tiene que saberlo, sobre todo si la sala no ha contestado
#  (en ese caso NO se ha cobrado nada, y hay que decirlo para que no lo vuelva a intentar con miedo).
# ============================================================
extends RefCounted


# 'que' es lo que intentabas, ya escrito ("para la Poción menor ×3").
static func texto(r: Dictionary, que: String = "") -> String:
	match String(r.get("msg", "")):
		"sin_dinero":
			return "No te llega%s." % (" " + que if que != "" else "")
		"no_a_la_venta":
			return "Eso ya no está a la venta."
		"no_tienes", "nada":
			return "Ya no lo tienes."
		"no_es_tuyo":
			return "Ya no estaba ahí para ti."
		"ocupado":
			return "Tu compañero está usando el baúl justo ahora: inténtalo de nuevo."
		"falta_material":
			return "Ya no hay material para eso."
		"sin_bote":
			return "No hay tanto en la hucha."
		"sin_respuesta":
			return "No hay respuesta del mundo: no se ha cobrado nada. Vuelve a intentarlo."
		"sin_jugador":
			return "Aún estás entrando en el mundo: espera un momento."
	return "No se ha podido."
