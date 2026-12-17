# ============================================================
#  PRUEBA: LOS ENEMIGOS NO ANDAN CONTRA LAS PAREDES (17/12, scripts/actors/enemy/bicho/camino_paseo.gd)
#  En un piso de verdad, con su sala: todos los bichos paseando un rato sin nadie cerca. Cuenta el tiempo que pasan pidiendo
#  moverse sin acercarse a ningun sitio (empujando o rozando roca), y que ademas paseen (no vale quedarse quietos).
#    godot --headless --path . res://tools/prueba_enemigos_pasean.tscn
# ============================================================
extends Node

const SEGUNDOS := 40.0
const TOPE := 0.03   # parte del tiempo andando que puede irse contra algo

var mi_sala = null
var _mal: int = 0


func _ready() -> void:
	call_deferred("_empezar")


func _empezar() -> void:
	reparent(get_tree().root)
	process_mode = Node.PROCESS_MODE_ALWAYS
	var hueco := Node.new()
	get_tree().root.add_child(hueco)
	get_tree().current_scene = hueco
	_correr()


func _ver(ok: bool, que: String) -> void:
	print("  %s: %s" % ["BIEN" if ok else "MAL", que])
	if not ok:
		_mal += 1


func _correr() -> void:
	mi_sala = preload("res://tools/prueba_sala_propia.gd").new()
	add_child(mi_sala)
	if not await mi_sala.arrancar("prueba_enemigos_pasean", 4, 424242, false):
		print("MAL: no arranca la sala")
		get_tree().quit(1)
		return
	for _i in 30:
		await get_tree().process_frame
	var bichos: Array = mi_sala.piso.nodos(&"enemy").filter(func(b): return b.has_method("recolocar") and not b.esta_muerto())
	# (a los que estan lejos de ti el juego los duerme, piso/lejanos.gd: esos no cuentan)
	bichos = bichos.filter(func(b): return b.is_physics_processing())
	# Que nadie los distraiga: sin vista ni oido.
	for b in bichos:
		b.set("_detectar_t", INF)
	_ver(bichos.size() >= 4, "hay bichos que mirar (%d)" % bichos.size())
	var t_anda: float = 0.0
	var t_choca: float = 0.0
	var largo: Dictionary = {}
	var peor: Dictionary = {}
	var antes: Dictionary = {}
	for b in bichos:
		antes[b] = b.global_position
		largo[b] = 0.0
		peor[b] = 0.0
	var t: float = 0.0
	while t < SEGUNDOS:
		await get_tree().physics_frame
		var dt: float = get_physics_process_delta_time()
		t += dt
		for b in bichos:
			if not is_instance_valid(b) or b.esta_muerto():
				continue
			var p: Vector2 = b.global_position
			var paso: float = p.distance_to(antes[b])
			antes[b] = p
			largo[b] += paso
			if b._state != b.State.WANDER and b._state != b.State.RETURN:
				continue
			if b.camino.dir != Vector2.ZERO and (paso > 0.01 or b.get_slide_collision_count() > 0):
				t_anda += dt
				if b.get_slide_collision_count() > 0:
					t_choca += dt
					peor[b] += dt
	var paseado: int = largo.values().filter(func(l): return l > 40.0).size()
	_ver(paseado >= int(bichos.size() * 0.7), "pasean: %d de %d se han movido mas de 40 px" % [paseado, bichos.size()])
	_ver(t_choca <= t_anda * TOPE, "contra la pared %.1f s de %.1f andando (%.1f %%)" % [t_choca, t_anda, 100.0 * t_choca / maxf(t_anda, 0.01)])
	_ver(peor.values().max() < 2.0, "el peor, %.1f s seguidos o sueltos contra algo" % peor.values().max())
	print("FIN: %s" % ("TODO BIEN" if _mal == 0 else "%d MAL" % _mal))
	get_tree().quit(1 if _mal > 0 else 0)
