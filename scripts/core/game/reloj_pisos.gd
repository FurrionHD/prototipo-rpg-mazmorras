# ============================================================
# EL PISO Y EL RELOJ DEL MUNDO: fijar piso, piso de red, reloj, sellos, alboroto, segundos del motor, epocas y semilla del pueblo
# ============================================================
extends Node


# LA ARENA DE PRUEBAS es, PARA LA RED, un piso mas con este numero ("piso:1000"): asi la lleva la sala
# como cualquier piso (dueña, enemigos por la red, peleas en la sala) sin un camino aparte. PARA EL JUEGO es el piso ARENA_PISO_JUEGO: current_floor lo leen 140 sitios (fuerza de
# los enemigos, botin, luz...) y con 1000 los enemigos saldrian con 1,10^999 de vida. Se construye como
# una sola sala grande (DungeonGenerator.generar_arena) y nada de lo tuyo sobrevive a salir de ella
# (ver entrar_en_arena / salir_de_arena).
const PISO_ARENA := 1000
const ARENA_PISO_JUEGO := 1
# EL PISO QUE SIMULA LA ARENA AHORA (el del boton Aplicar del panel, Net.pisos.pedir_piso_arena). Se guarda aunque no
# estes dentro: al volver a entrar (o al volver a montarla la sala) sigue siendo ese, no el 1 (playtest 09/10: el
# Minotauro del piso 12 volvio con stats del piso 1 al salir y entrar uno de los dos).
var arena_piso_juego: int = ARENA_PISO_JUEGO
var arena_activa := false

# El UNICO sitio que traduce "voy al piso N" a current_floor (y enciende o apaga la arena).
func fijar_piso(p: int) -> void:
	# LA FOTO DE LA ARENA se saca AL LLEGAR (23/10), no al pedirla: en multi la sala puede no dar el viaje (te pilla una
	# pelea justo entonces) y la foto puesta te habria quitado al salir lo ganado en esa pelea.
	if p == PISO_ARENA and not Net.soy_sala:
		Game.dev.entrar_en_arena()
	arena_activa = p == PISO_ARENA
	Game.current_floor = arena_piso_juego if arena_activa else maxi(1, p)
	# EL PISO MAS HONDO de cada uno del grupo (23/11, lo pide el arbol del basico). La arena no cuenta.
	# (06/12) EN RED lo apunta la SALA al llegar (sala_cuenta.piso_hondo): aqui solo sin red.
	if not arena_activa and not Net.activo:
		for pj in [Game.grupo.lider()] + Game.grupo.companeros():
			if pj != null and Game.current_floor > int(pj.piso_hondo):
				pj.piso_hondo = Game.current_floor

# El numero de piso PARA LA RED y la memoria del piso: 1000 en la arena, current_floor fuera.
func piso_de_red() -> int:
	return PISO_ARENA if arena_activa else Game.current_floor

# EL RELOJ DE PARED, en segundos. Es el que gobierna todo lo que el jugador espera mirando el reloj:
# los jefes, las vetas picadas y el banco de peces. Sale de Encargos.ahora() (unix time con su
# desfase de pruebas) para que haya UNA sola fuente de hora real en el juego y las pruebas puedan
# adelantarla desde un solo sitio.
func reloj_mundo() -> float:
	return float(Encargos.ahora())

# PARTIDAS DE ANTES DEL RELOJ DE PARED. Los sellos de los nodos agotados se guardaban contra
# tiempo_mazmorra, que arranca en 0 y llega a unos pocos miles; el reloj de pared anda por los
# 1.7e9. Comparar los dos da una resta absurda y, aunque el resultado sea el bueno (todo ha
# cumplido su tiempo, todo vuelve a nacer), dejar numeros de otra escala en el save es la clase de
# cosa que muerde tres versiones despues. Se tiran: perder el sello solo significa que esa veta ya
# esta de pie, que es justo lo que queremos al cargar una partida vieja.
const _SELLO_UNIX_MIN := 1_000_000_000.0   # ~2001; por debajo de esto, es un sello de la escala vieja

func _migrar_sellos_a_reloj_de_pared() -> void:
	var limpiados: int = 0
	for piso in Game.mazmorra_persistente:
		var d: Dictionary = Game.mazmorra_persistente[piso]
		var ag: Dictionary = d.get("agotados", {})
		for celda in ag.keys():
			if float(ag[celda]) < _SELLO_UNIX_MIN:
				ag.erase(celda)
				limpiados += 1
	if limpiados > 0:
		print("[mazmorra] %d sellos de la escala vieja: esos nodos vuelven a estar de pie." % limpiados)

# ============================================================
#  MEDIDOR DE ALBOROTO (dispara los BROTES de pared)
#  La mazmorra te "oye". Todo lo ruidoso -correr, pelear, picar- llena un medidor oculto; ir en
#  sigilo o parado lo baja. Cuando se llena, revienta un cacho de pared cerca de ti y salen varios
#  bichos EMBISTIENDO (ver DungeonFloor._TDepurarPiso.provocar_brote). Es una MECANICA, no un dado: puedes
#  provocarlo (armar escandalo para forzar la pelea gorda) o esquivarlo (ir de puntillas).
#
#  Es estado de EXPEDICION: no va al save, se reinicia al morir o volver al pueblo. Los numeros son
#  de PLAYTEST -> Excel. Solo corre en la mazmorra (en el pueblo no hay paredes que paran).
# ============================================================
# El medidor lo lleva la SALA, uno por piso (PisoVivo.alboroto): ver _sumar_alboroto_piso.
const ALBOROTO_MAX := 300.0         # (17/12, playtest: demasiadas emboscadas) era 150: llenarlo corriendo, ~50 s
const ALBOROTO_CORRER := 6.0        # por segundo corriendo
const ALBOROTO_SIGILO := -3.0       # por segundo en sigilo o parado (baja)
const ALBOROTO_ANDAR := 0.0         # andar normal no suma ni resta
# Tras un brote, el medidor no puede volver a dispararse en este tiempo (evita encadenarlos).
# (17/12) Y mientras tanto NO SUBE: antes se llenaba durante el respiro y la siguiente saltaba nada mas acabar.
const ALBOROTO_ENFRIAMIENTO := 180.0   # era 120


# El movimiento del jugador llama a esto cada frame con su modo (0 sigilo, 1 andar, 2 correr).
# Sube o baja el medidor segun el ruido y, si se llena, dispara el brote.
func tick_alboroto(delta: float, movement_mode: int) -> void:
	if Game.en_pueblo() or Net.cartera._hay_sala():
		return   # (07/12) con sala, el ruido de moverse lo cuenta ELLA con tu sombra (net/red/paso_sala.gd)
	var ritmo: float = ALBOROTO_ANDAR
	if movement_mode == 2:
		ritmo = ALBOROTO_CORRER
	elif movement_mode == 0:
		ritmo = ALBOROTO_SIGILO
	sumar_alboroto(ritmo * delta)


# Suma (o resta) ruido al medidor y dispara el brote si se llena. Publico: lo llaman el combate y
# los minijuegos, no solo el movimiento.
#
# 'causante' = el peer que hizo el ruido (0 = yo): lo pone la red al entregarle al dueño el ruido de otro.
func sumar_alboroto(cuanto: float, causante: int = 0, lugar: String = "") -> void:
	# EN LA SALA (etapa 2) cada piso lleva su medidor: 'lugar' dice de cual es el ruido.
	if lugar != "" and not PisoVivo.un_sitio():
		var pv: PisoVivo = PisoVivo.del_lugar(lugar)
		if pv != null and pv.soy_dueno:
			_sumar_alboroto_piso(pv, cuanto, causante)
		return
	if Game.en_pueblo():
		return
	# El alboroto es del PISO y lo lleva quien lo SIMULA, la sala (es la unica que puede engendrar bichos por la
	# pared: ver dungeon_floor.poblacion.hay_sitio): mi ruido SE LE MANDA.
	Net.pisos.aportar_alboroto(cuanto, causante)


# Lo mismo, con el medidor de UN piso de la sala. El brote revienta la pared de ESE piso a la vista de quien hizo el
# ruido (o del primer humano que haya en el, si ese ya no esta).
func _sumar_alboroto_piso(pv: PisoVivo, cuanto: float, causante: int) -> void:
	if cuanto > 0.0 and respiro_de(pv) > 0:
		return
	pv.alboroto = clampf(pv.alboroto + cuanto, 0.0, ALBOROTO_MAX)
	if cuanto > 0.0:
		pv.alboroto_causante = causante
	if pv.alboroto < ALBOROTO_MAX:
		return
	var suelo: Node = pv.primero(&"dungeon_floor")
	if suelo == null or not (suelo.get("depurar_piso") != null):
		return
	var donde: Vector2 = Net.posicion_de_peer(pv.alboroto_causante)
	if donde == Vector2.INF or PisoVivo.de(Net._avatares.get(pv.alboroto_causante)) != pv:
		donde = Vector2.INF
		for a in pv.nodos(&"aliado"):
			if is_instance_valid(a) and a.has_meta("peer_id"):
				donde = (a as Node2D).global_position
				break
	if donde != Vector2.INF and suelo.depurar_piso.provocar_brote(donde):
		pv.alboroto = 0.0
		pv.alboroto_enfriando = _segundos_motor() + ALBOROTO_ENFRIAMIENTO
		print("[alboroto] ¡el jaleo ha llamado a algo en %s! Brote disparado." % pv.lugar)


# Los segundos que le quedan de respiro a un piso tras su ultima emboscada (0 = ya puede subir).
func respiro_de(pv: PisoVivo) -> int:
	return maxi(0, ceili(pv.alboroto_enfriando - _segundos_motor()))


func _segundos_motor() -> float:
	return float(Time.get_ticks_msec()) / 1000.0

# ÉPOCA de la mazmorra: el numero que distingue ESTA expedicion de la siguiente.
#
# La semilla del piso decide la FORMA (trazado, salas, donde hay charco y donde hay sitios de
# recoleccion) y esa no se mueve nunca: el piso 3 es siempre el mismo piso 3. Lo que decide la
# epoca es el CONTENIDO: que material y que sub-tier sale en cada veta, y que especie y que talla
# de pez hay en el charco. Antes eso tambien colgaba de la semilla a secas, asi que una partida
# entera veia SIEMPRE los mismos peces y los mismos tiers en los mismos sitios.
#
# Cambia solo cuando se CIERRA la mazmorra (ver olvidar_mazmorra): morir, salir por la puerta del
# jefe o cerrar el juego. Dentro de una expedicion es constante, asi que subir al pueblo y volver a
# bajar NO rebaraja nada. Lo que si rebaraja es el respawn de una celda concreta, que lleva su
# propio nonce (ver DungeonFloor._TEstanqueRecolectables._material_del_sitio).
#
# MULTIJUGADOR: manda la del host y viaja con el resto del estado de expedicion (Net.pisos._entrar_ok).
var epoca_mazmorra: int = 0


# La epoca que rige AHORA. En sesion es la del host: si cada maquina usara la suya, el invitado
# veria otra especie de pez y otro sub-tier en la misma veta.
func epoca_actual() -> int:
	if Net.activo and Net.epoca_sesion != 0:
		return Net.epoca_sesion
	if epoca_mazmorra == 0:
		renovar_epoca()   # partida anterior a la epoca (o recien creada): estrena una al vuelo
	return epoca_mazmorra


# Estrena epoca. El 0 esta reservado para "no hay", asi que nunca puede salir.
func renovar_epoca() -> void:
	epoca_mazmorra = randi()
	if epoca_mazmorra == 0:
		epoca_mazmorra = 1


# LA SEMILLA DEL PUEBLO: decide lo que se coloca al azar en el pueblo (hoy, las cañas de pescar del
# muelle). Lo pidio el usuario asi: que cambie al cerrar el juego o al bajar a la mazmorra y volver, pero
# que en multijugador lo veais TODOS igual.
#   - En solitario es esta: nace al azar al arrancar (no se guarda) y la renueva el pueblo al irte de el
#     (town.gd _exit_tree), que es bajar a la mazmorra.
#   - En sesion manda la del HOST (Net.semilla_pueblo), que la renueva cada vez que alguien baja.
var semilla_pueblo: int = randi() | 1


func semilla_pueblo_actual() -> int:
	if Net.activo and Net.semilla_pueblo != 0:
		return Net.semilla_pueblo
	return semilla_pueblo
