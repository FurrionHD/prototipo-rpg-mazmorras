# ============================================================
# LA LLAMA DEL FAROLILLO LA GASTA LA SALA (barrida del servidor, tanda 3, 07/12; memoria barrida-servidor-plan).
# Antes la quemaba el juego de cada uno y se la mandaba con el guardado (_mi_estado): un juego tocado no la gastaba nunca.
# Ahora arde aqui, en su JugadorData, mientras esta en un piso de la mazmorra con farolillo; al acabarse el trozo, la sala
# prende el siguiente (la op "prender" de siempre, sobre su cartera) y se la empuja. Su juego la sigue bajando por su cuenta
# para pintar la luz (utiles.gastar_llama) y se corrige con cada cartera que le llega.
# MISMA REGLA QUE EL RELOJ (reloj_sala.gd): en UN jugador se para con su menu; en multi corre siempre. En la pelea tambien
# arde (como siempre: los menus paraban el arbol, la pelea no).
# Sin class_name: se usa por preload.
# ============================================================
extends RefCounted

# SOLO LAS PRUEBAS (DO_LLAMA_X=100): arde N veces mas deprisa, para ver acabarse un trozo sin esperar minutos.
static var _x: float = maxf(1.0, float(OS.get_environment("DO_LLAMA_X"))) if OS.has_environment("DO_LLAMA_X") else 1.0


static func tick(dt: float) -> void:
	dt *= _x
	for pid in Net._peers:
		var lugar: String = String((Net._peers[pid] as Dictionary).get("lugar", ""))
		if not lugar.begins_with("piso:") or int(lugar.trim_prefix("piso:")) < 1:
			continue   # el carbon SOLO arde en la mazmorra
		var jd: JugadorData = Net.cartera._jd_de(pid)
		if jd == null or jd.equipped_lampara == null:
			continue
		jd.lampara_llama -= dt
		if jd.lampara_llama > 0.0:
			continue
		jd.lampara_llama = 0.0
		if jd.carbon.is_empty():
			continue   # a oscuras hasta que tenga carbon
		if bool(Net.cartera.ejecutar_para(jd, "prender", [], pid).get("ok", false)):
			Net.cartera._contestar(pid, "", {"ok": true, "msg": "", "res": null})   # se la empujo, con su trozo nuevo
