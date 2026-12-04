extends "res://tools/unitarias/caso.gd"
# NADA DE LA CARTERA FUERA DE LA SALA (SALA DUENA, 04/12). Busca en scripts/ todo lo que cambia el dinero o la bolsa y mira
# que este en un sitio que conocemos. DENTRO = las funciones que ejecuta la sala (o la carga de la partida). POR_PASAR = lo
# que aun cambia en el juego del jugador y le llega a la sala como DECLARADO: es de las tandas 2 a 4 y solo puede BAJAR.
# Si falla por algo nuevo: que vaya por Net.cartera.pedir (cartera_ops.gd), no lo apuntes aqui.

const CAMBIA := r"(tienda\.(ingresar|gastar|comprar_[a-z_]+|vender_[a-z_]+|recomprar)" \
	+ r"|consumo\.(add_consumable|quitar_consumible|gastar_consumible|sacar_municion_de_bolsa|devolver_municion_a_bolsa)" \
	+ r"|bolsa_pesca\.guardar_material|al_suelo\.(embolsar|soltar_item|soltar_desde|_sacar_de_bolsa)" \
	+ r"|Game\.(bolsa|cristales|carbonera)\.(anadir[a-z_]*|quitar[a-z_]*|sacar_uno|vaciar))\(" \
	+ r"|Game\.money *[-+]?= |Game\.consumables(\[[^\]]*\] *[-+]?= |\.(erase|clear)\()"

const DENTRO: Array[String] = ["core/game/cartera_jd.gd", "core/game/cartera_cuenta.gd", "core/game/cartera_ops.gd",
	"core/game/cartera_ops_botin.gd", "core/game/botin_cuerpo.gd", "core/game/tienda.gd", "core/game/consumo.gd",
	"core/game/al_suelo.gd", "core/game/bolsa_pesca.gd", "core/game/utiles.gd", "core/game/recolectar.gd",
	"core/game/partidas.gd", "core/arena_foto.gd", "core/game/escaparate.gd", "core/game/cartera_ops_baul.gd"]

const POR_PASAR := {
	# TANDA 2: el taller y el baul del hogar (el baul se trabaja con el candado y se sube entero al cerrarlo)
	"core/game/botica.gd": 2, "core/game/materiales_taller.gd": 1,
	# TANDAS 2 y 3: comprar, vender y reparar EQUIPO, y el pack inicial
	"core/game/desgaste.gd": 2, "core/game/objetos.gd": 2, "net/net_hogar.gd": 1, "ui/shop_menu.gd": 1,
	"ui/tienda/tienda_comprar.gd": 1, "ui/tienda/tienda_vender.gd": 1,
	# TANDA 4: contratar, aprender y el gacha
	"core/game/grupo.gd": 1, "core/game/saber.gd": 5, "ui/maestro/meditar.gd": 2,
	# Solo corren SIN RED o en la pelea que no es un espejo (pruebas); y el panel de desarrollo
	"actors/player/jugador/interaccion.gd": 1, "core/game/en_pelea.gd": 1, "ui/combat_objetos.gd": 1,
	"ui/habilidades/municion_hab.gd": 2, "ui/debug_panel.gd": 2,
}


func test_nada_nuevo_fuera_de_la_sala() -> void:
	var re := RegEx.create_from_string(CAMBIA)
	var hay: Dictionary = {}
	_recorrer("res://scripts", re, hay)
	for ruta in hay:
		igual(int(hay[ruta]), int(POR_PASAR.get(ruta, 0)), "%s cambia la cartera fuera de la sala" % ruta)
	for ruta in POR_PASAR:
		cierto(hay.has(ruta), "%s ya no cambia nada: quitalo de POR_PASAR" % ruta)


func _recorrer(dir: String, re: RegEx, hay: Dictionary) -> void:
	for d in DirAccess.get_directories_at(dir):
		_recorrer(dir.path_join(d), re, hay)
	for f in DirAccess.get_files_at(dir):
		var ruta: String = dir.path_join(f).trim_prefix("res://scripts/")
		if not f.ends_with(".gd") or DENTRO.has(ruta):
			continue
		for linea in FileAccess.get_file_as_string(dir.path_join(f)).split("\n"):
			if re.search(linea.get_slice("#", 0)) != null:
				hay[ruta] = int(hay.get(ruta, 0)) + 1
