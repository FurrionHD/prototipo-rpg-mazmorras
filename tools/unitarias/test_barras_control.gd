extends "res://tools/unitarias/caso.gd"
# Cubre: res://scripts/core/combatant.gd, res://scripts/core/status_effects.gd (LAS BARRAS DE CONTROL)
# 01/12, idea del jefe: ningun control entra directo; cada uno tiene SU barra. Un control que prende mete 3 cargas; entra al
# llenarla. Aturdido 3/5/7/9, Miedo y Paralisis 3/4/5/6 (normal / mutante 1 / mutante 2 / jefe); +25 % cada vez que cae;
# las cargas bajan 1 por turno suyo sin recibir; 4 turnos sin caer = un escalon atras.

const AT := StatusEffects.Id.ATURDIDO
const MI := StatusEffects.Id.MIEDO


func _uno(jefe: bool = false, mut: bool = false, grado: int = 0) -> Combatant:
	var c := Combatant.new("x", 1, Abilities.new(), 1000.0, 1.0, 1.0, 1.0)
	c.es_jefe = jefe
	c.mutante = mut
	c.grado_mut = grado
	return c


func test_lo_que_pide_cada_uno() -> void:
	igual(_uno().umbral_control(AT), 3, "normal: Aturdido 3")
	igual(_uno(false, true, 1).umbral_control(AT), 5, "mutante 1: 5")
	igual(_uno(false, true, 2).umbral_control(AT), 7, "mutante 2: 7")
	igual(_uno(true).umbral_control(AT), 9, "jefe: 9")
	igual(_uno(true).umbral_control(MI), 6, "jefe: Miedo 6")
	igual(_uno(false, true, 1).umbral_control(MI), 4, "mutante 1: Miedo 4")


func test_normal_cae_al_primero_y_luego_pide_mas() -> void:
	var c := _uno()
	c.apply_status(AT)
	cierto(c.has_status(AT), "al normal el primer aturdido le entra")
	cierto(not c.ultimo_control_cargas, "y no se queda en la barra")
	igual(c.cargas_control(AT), 0, "la barra se vacia al caer")
	igual(c.umbral_control(AT), 4, "la siguiente pide 4 (3 x 1,25)")
	c.quitar_estado(AT)
	c.apply_status(AT)
	cierto(not c.has_status(AT), "el segundo seguido solo mete cargas")
	cierto(c.ultimo_control_cargas, "y lo dice")
	igual(c.texto_barra(AT), "Mareo 3/4", "su texto")
	cierto(c.sumar_cargas_control(AT, 1), "una carga suelta (un nodo de Mareo) la llena")
	cierto(c.has_status(AT), "y entra")
	igual(c.umbral_control(AT), 5, "la tercera pide 5")


func test_el_jefe_necesita_tres() -> void:
	var c := _uno(true)
	c.apply_status(AT)
	c.apply_status(AT)
	cierto(not c.has_status(AT), "dos aturdidos: 6 de 9, no cae")
	c.apply_status(AT)
	cierto(c.has_status(AT), "el tercero lo llena")
	igual(c.umbral_control(AT), 12, "y el siguiente pide 12 (9 x 1,25 hacia arriba)")


func test_las_cargas_bajan_si_no_recibe() -> void:
	var c := _uno(true)
	c.apply_status(AT)
	igual(c.cargas_control(AT), 3, "3 cargas")
	c.tick_statuses()
	igual(c.cargas_control(AT), 3, "el turno en que las recibio no baja")
	c.tick_statuses()
	igual(c.cargas_control(AT), 2, "un turno suyo sin recibir: baja 1")
	c.tick_statuses()
	c.tick_statuses()
	c.tick_statuses()
	igual(c.cargas_control(AT), 0, "y no baja de 0")


func test_la_barra_vuelve_un_escalon() -> void:
	var c := _uno()
	c.apply_status(AT)
	c.quitar_estado(AT)
	igual(c.umbral_control(AT), 4, "tras caer, pide 4")
	for i in Combatant.CONTROL_RESET:
		c.tick_statuses()
	igual(c.umbral_control(AT), 3, "4 turnos suyos sin caer: vuelve a 3")


func test_cada_barra_va_por_su_cuenta() -> void:
	var c := _uno(true)
	c.apply_status(AT)
	c.apply_status(MI)
	igual(c.cargas_control(AT), 3, "Aturdido 3")
	igual(c.cargas_control(MI), 3, "Miedo 3, en su barra")
	c.apply_status(MI)
	cierto(c.has_status(MI), "Miedo 6 de 6: entra")
	cierto(not c.has_status(AT), "y el Aturdido sigue a 3 de 9")


func test_lo_que_no_es_control_entra_directo() -> void:
	var c := _uno(true)
	c.apply_status(StatusEffects.Id.LENTO)
	cierto(c.has_status(StatusEffects.Id.LENTO), "el Lento no tiene barra")
	cierto(not c.ultimo_control_cargas, "ni se queda en ella")


func test_la_vuelta_de_una_pelea_no_pasa_por_la_barra() -> void:
	var c := _uno(true)
	StatusEffects._TInstancias.aplicar_a(c, [{"id": AT, "turns": 1}])
	cierto(c.has_status(AT), "un control que ya llevaba vuelve tal cual")
	c.quitar_estado(AT)
	c.apply_status(AT)
	cierto(not c.has_status(AT), "y la marca no se queda puesta para el siguiente")


func test_inmune_no_suma() -> void:
	var c := _uno()
	c.inmune_estados = [AT]
	c.apply_status(AT)
	cierto(not c.sumar_cargas_control(AT, 5), "inmune: los nodos no le meten cargas")
	igual(c.cargas_control(AT), 0, "su barra sigue a 0")


# (01/12, la maza) EL DERRIBADO: su barra 3/4/5/6, no quita el turno, se levanta al llegarle y avisa al combate (media barra).
func test_derribado() -> void:
	var DE := StatusEffects.Id.DERRIBADO
	igual(_uno(true).umbral_control(DE), 6, "jefe: Derribado 6")
	var c := _uno()
	c.apply_status(DE)
	cierto(c.has_status(DE), "al normal le entra al primero")
	cierto(c.derribo_pendiente, "y el combate se entera para quitarle media barra")
	cierto(not c.aturdido(), "no es un aturdido: no pierde el turno")
	var ev: Dictionary = c.tick_statuses()
	cierto(not bool(ev.stunned), "le llega su turno y juega")
	cierto(not c.has_status(DE), "se levanta al llegarle el turno")


# (01/12, la maza) LA COJERA: -5 % de velocidad por carga, hasta 3; no se limpia y no sale de la pelea.
func test_cojera() -> void:
	var CO := StatusEffects.Id.COJERA
	var c := _uno()
	var v0: float = c.spd()
	for i in 4:
		c.apply_status(CO)
	igual(c.stacks_de(CO), 3, "tres cargas como mucho")
	cerca(c.spd() / v0, 0.85, 0.001, "-15 % de velocidad")
	c.limpiar_debuffs()
	cierto(c.has_status(CO), "no se limpia")
	igual(StatusEffects._TInstancias.estados_que_salen(c.statuses).size(), 0, "y no sale de la pelea")
	for i in 10:
		c.tick_statuses()
	cierto(c.has_status(CO), "ni se va con los turnos")
