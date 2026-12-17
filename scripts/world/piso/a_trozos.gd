# ============================================================
#  a_trozos.gd  (sin class_name: por preload)  --  MONTAR EL PISO REPARTIDO ENTRE FOTOGRAMAS (17/12).
#  Montar un piso eran ~2 s en UN fotograma: la pantalla de carga se quedaba clavada y encima no cabia una animacion. Con
#  'activo' (solo en el juego del jugador y con la pantalla tapada) quien monta va soltando el fotograma cada MS; sin el
#  (la sala, las pruebas sin ventana) pausa() y aparte() vuelven en el acto y todo se hace de golpe, como siempre.
# ============================================================
extends RefCounted

const MS := 8   # lo que se trabaja por fotograma

static var activo: bool = false
static var _desde: int = 0


static func pausa() -> void:
	if not activo or Time.get_ticks_msec() - _desde < MS:
		return
	await (Engine.get_main_loop() as SceneTree).process_frame
	_desde = Time.get_ticks_msec()


# Una cuenta de puros datos (sin nodos), en otro hilo. Devuelve lo que devuelva 'que'.
static func aparte(que: Callable) -> Variant:
	if not activo:
		return que.call()
	var caja: Array = []
	var id: int = WorkerThreadPool.add_task(func() -> void: caja.append(que.call()))
	while not WorkerThreadPool.is_task_completed(id):
		await (Engine.get_main_loop() as SceneTree).process_frame
	WorkerThreadPool.wait_for_task_completion(id)
	_desde = Time.get_ticks_msec()
	return caja[0] if not caja.is_empty() else null
