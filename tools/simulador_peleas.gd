# HERRAMIENTA. No forma parte del juego.
#
#   godot --headless --fixed-fps 60 --path . res://tools/simulador_peleas.tscn -- pisos=1,6 grupos=duo escenarios=piso veces=3
#   (o el lanzador: python tools/simulador.py, que reparte el trabajo entre varios Godot a la vez y junta los numeros)
#
# EL SIMULADOR DE PELEAS (19/11/2026, memoria stats-misma-formula-todos). Peleas DE VERDAD, no formulas copiadas: la
# misma pantalla de combate en el mapa, en la ARENA DE PRUEBAS (una sala grande: nadie se engancha en esquinas), abierta
# por donde la abre la sala (tools/prueba_sala_propia.gd). Un PILOTO AUTOMATICO hace de jugador con CADA uno de los tuyos:
# anda (con las teclas de mover), elige y pulsa los botones, apunta las huellas y recita las frases.
#
# EL PERSONAJE DE REFERENCIA de cada piso (la progresion que aprobo, la de tools/tabla_formulas.gd): nivel, habilidades
# del nivel, lo bakeado de los anteriores y equipo del tier del piso con sus mejoras. CUATRO ROLES:
#   guerrero  mandoble + placas; sus 4 habilidades del arma; un Filo (la imbuicion del elemento que mejor entra al
#             enemigo principal), Manto de brasas y Vendaje de luz. 'arma=<resources/weapons>' le cambia el arma.
#   tanque    espada corta + escudo grande + placas; Provocacion, Muro, Golpe de escudo y Tajo quebrantador.
#   arquero   arco + cuero; las habilidades del arco.
#   mago      baston + tela; seis magias de todo tipo: debiles, fuertes, de area, la cura, y de elementos que le entran
#             al enemigo y que resiste (solo: Pulso menor, Brasa, Torrente, Tormenta, Voragine, Vendaje; en grupo la
#             Fortaleza en vez de la Brasa).
# GRUPOS: solo_guerrero, solo_mago, duo (tanque + mago), trio (+ guerrero), cuatro (+ arquero).
#
# ESCENARIOS (lo de enfrente):
#   uno     cada enemigo del piso suelto, CADA UNA DE SUS MUTACIONES y el jefe del piso (medir a cada uno)
#   piso    un corro como sale en el piso: su tamaño de la tabla de manada del juego segun cuantos vais
#           (Enemy.MANADA_POR_GRUPO) y cada bicho de la tabla de spawns del piso, con su 2 % de mutante
#   manada  3-5 del mismo (las areas y el reparto de golpes)
#   jefe    el jefe del piso SOLO (19/11): lo que salga en la pelea lo saca el (sus invocaciones)
#
# EL PILOTO, por rol (cada turno):
#   - TODOS: con un «¡Apartate!» encima (la huella de lo que carga un enemigo) primero se salen, el tanque tambien (19/11);
#     solo si no hay sitio a salvo, Defender. Y andando hacia su objetivo no se vuelven a meter: antes se paran y Defender. El mago y el arquero guardan la distancia (se alejan del que tengan encima).
#   - tanque: Muro sobre el fragil (mago/arquero) si va tocado; Provocacion si hay alguien cerca de los fragiles; si no
#     su golpe que mas pega o Atacar, al enemigo que mas cerca este de los fragiles.
#   - guerrero / arquero: el Filo y el Manto al empezar (el guerrero); la habilidad que mas pega o Atacar; objetivo:
#     el que antes caiga (poca vida y cerca).
#   - mago: cura al que este por debajo del 45 %; la Fortaleza al empezar (en grupo); si no, el hechizo y el sitio que mas
#     daño esperan por turno de recitado contando A CUANTOS pilla su area (StatsMath.resolve_spell: sus resistencias),
#     solo de una frase si tiene a alguien encima o le van a dar (no le tiran el conjuro).
#   - anda hasta tenerlo a tiro; si no llega, Defender (o Pasar).
#
# SALIDA: una linea por pelea, 'R|...' (ver CABECERA). 'trozo=i/n' juega solo los casos i, i+n... (varios procesos).
extends Node

const BasicoArbol = preload("res://scripts/core/basico_arbol.gd")
const Mejoras = preload("res://scripts/core/mejoras.gd")

var sala = null


# LOS TEMAS (03/12): cada cosa en su archivo de tools/simulador/. LO NUEVO VA EN SU TEMA, no aqui.
const _TEquipoSim = preload("res://tools/simulador/equipo_sim.gd")
var equipo_sim: _TEquipoSim = _TEquipoSim.new(self)   # el equipo de la tanda
const _TPersonajeSim = preload("res://tools/simulador/personaje_sim.gd")
var personaje_sim: _TPersonajeSim = _TPersonajeSim.new(self)   # el personaje
const _TCasosSim = preload("res://tools/simulador/casos_sim.gd")
var casos_sim: _TCasosSim = _TCasosSim.new(self)   # los casos
const _TCorrerSim = preload("res://tools/simulador/correr_sim.gd")
var correr_sim: _TCorrerSim = _TCorrerSim.new(self)   # correr la tanda
const _TPeleaSim = preload("res://tools/simulador/pelea_sim.gd")
var pelea_sim: _TPeleaSim = _TPeleaSim.new(self)   # una pelea
const _TPilotoSim = preload("res://tools/simulador/piloto_sim.gd")
var piloto_sim: _TPilotoSim = _TPilotoSim.new(self)   # el piloto
const _TPlanesSim = preload("res://tools/simulador/planes_sim.gd")
var planes_sim: _TPlanesSim = _TPlanesSim.new(self)   # los planes
# <<< FIN DE LOS TEMAS >>>


func _ready() -> void:
	call_deferred("_empezar")


func _empezar() -> void:
	reparent(get_tree().root)
	process_mode = Node.PROCESS_MODE_ALWAYS
	var hueco := Node.new()
	get_tree().root.add_child(hueco)
	get_tree().current_scene = hueco
	_hueco = hueco
	OS.set_environment("PRUEBA_SIN_MUTANTES", "1")   # los mutantes los pone el simulador, no salen solos
	personaje_sim._leer_args()
	if OS.get_cmdline_user_args().has("progresion"):
		equipo_sim._ver_progresion()
		get_tree().quit(0)
		return
	await correr_sim._correr()
	correr_sim._marca("entre_peleas")
	var tot: float = 0.0
	for k in _crono:
		if not String(k).begins_with("~"):
			tot += float(_crono[k])
	var partes: Array = []
	for k in _crono:
		partes.append("%s %.1f s (%.0f %%)" % [k, float(_crono[k]) / 1000.0, 100.0 * float(_crono[k]) / maxf(1.0, tot)])
	print("[sim] TIEMPOS ", ", ".join(partes))
	# (23/11) cuantas veces ha saltado cada facultad del arbol del basico (para ver que de verdad actuan)
	var CB = load("res://scripts/ui/combat_basico.gd")
	if not (CB.saltos as Dictionary).is_empty():
		print("[sim] FACULTADES ", JSON.stringify(CB.saltos))
	print("[sim] FIN")
	get_tree().quit(0)
var _hueco: Node = null


# CRONOMETROS (19/11, para optimizar el simulador): ms gastados en cada tramo, sumados; salen al acabar ("[sim] TIEMPOS").
var _crono: Dictionary = {}
