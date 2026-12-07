# EL ESCUDO DE LUZ POR RED (06/12, paso 4): A le lanza desde el mapa la Luz restauradora CON SUS NODOS (Amparo + Escudo de
# luz) al grupo de B, por la sala. A B le tiene que llegar la Luz entera, no la pelada: la cura, y como tiene la vida
# llena, lo que sobra se le queda de ESCUDO (con su tope). Y A lo ve: el halo y las alas sobre el muñeco de B en su
# pantalla (viaja en el codigo de la imbuicion). Guion de A; el de B en prueba_escudo_luz_red_b_guion.gd.
#   <godot> --headless --path . res://tools/prueba_escudo_luz_red.tscn -- nube_local
extends "res://tools/prueba_town_sala_comun.gd"

const LUZ := "res://resources/spells/luz_restauradora.tres"
const Mejoras = preload("res://scripts/core/mejoras.gd")


func _ready() -> void:
	slot = 95
	puerto = 24627
	registro_b = "user://logs/prueba_escudo_luz_red_b.log"
	if not await empezar("prueba_escudo_luz_red_b"):
		await _fin()
		return
	await _guion()
	await _fin()


func _guion() -> void:
	# A SABE la Luz con Amparo + Escudo de luz (se lo apunta en la sala: este proceso es de pruebas, con el panel de desarrollo).
	var yo: PersonajeData = Game.grupo.lider()
	if not yo.hechizos_aprendidos.has(load(LUZ)):
		yo.hechizos_aprendidos.append(load(LUZ))
	yo.nodos_elegidos[LUZ] = ["amparo", "escudo_de_luz"]
	yo.base_mp = maxf(yo.base_mp, 400.0)   # (el Escudo de luz es de nivel 3: su mana sube x2,5 por nivel; a nivel 1 no llega)
	yo.current_mp = -1.0
	Net.ficha.declarar()
	await _esperar(1.0)
	var sp: SpellData = Mejoras.montar(load(LUZ), ["amparo", "escudo_de_luz"]) as SpellData
	var ruta: String = String(sp.resource_path)
	var uid: String = String(yo.uid)
	_ok(IdsRed.de_o_texto(sp) is String, "con nodos viaja ENTERA (su ruta montada), no solo el numero de la ficha")
	escribir_fase(1)
	_ok(await _dato_de_b("listo", 30.0) == 1, "B esta en el pueblo con la vida llena")
	# SIN PAGAR la sala no la deja salir: a B no le llega nada.
	var r0 = await Net.ficha.hacer("magia_mapa.apoyo", [uid, ruta, [], [[_b(), 99, ""]], false])
	_ok(not (r0 is Dictionary and bool(r0.get("ok", false))), "sin recitarla (sin pagar) la sala no la deja salir")
	# Recitada entera: la SALA cobra el mana. Luego se la echo a B por el camino del juego (magia_mapa_cliente).
	var mp0: float = Game.numeros_jugador.player_mp(yo)
	_ok(await Net.ficha.hacer("magia_mapa.recitar", [uid, ruta]) == true, "recitada: la sala la cobra")
	_ok(Game.numeros_jugador.player_mp(yo) < mp0 - 1.0, "y me llega mi mana ya cobrado por la sala (%.0f -> %.0f)" % [
		mp0, Game.numeros_jugador.player_mp(yo)])
	var jug: Node = get_tree().get_first_node_in_group("player")
	preload("res://scripts/ui/magia_mapa_cliente.gd").apoyo(jug, sp, [], [[_b(), 99, "", Net._avatares.get(_b()), 0.0]], false)
	falta_b = -1
	var esc: int = await _dato_de_b("escudo", 30.0)
	var tope: int = await _dato_de_b("tope", 5.0)
	_ok(esc > 0, "a B le llega la Luz CON el Escudo de luz, puesto por la sala (%d)" % esc)
	_ok(esc > 0 and esc <= tope, "y con su tope (%d de %d)" % [esc, tope])
	_ok(await _dato_de_b("aviso", 10.0) == 1, "a B le llega el aviso y el dibujo de la cura (lo pinta, no lo calcula)")
	# LA CURA DE AREA a la vez a mi grupo y a B: la sala la reparte entre todos y me pone a mi tambien mi escudo.
	yo.current_hp = -1.0
	yo.escudo_luz = 0.0
	Net.ficha.declarar()
	await _esperar(0.5)
	_ok(await Net.ficha.hacer("magia_mapa.recitar", [uid, ruta]) == true, "otra vez recitada (cobrada)")
	var ra = await Net.ficha.hacer("magia_mapa.apoyo", [uid, ruta, [uid], [[_b(), 0, ""]], true])
	_ok(ra is Dictionary and bool(ra.get("ok", false)) and (ra["mios"] as Dictionary).has(uid), "la de area sale a los dos")
	_ok(yo.escudo_luz > 0.0, "y a mi la sala me pone mi escudo (%.0f), sin calcularlo mi juego" % yo.escudo_luz)
	_ok(await _dato_de_b("halo", 10.0) == 1, "B se ve el halo y las alas en su pantalla")
	# Y yo se lo veo a B: su muñeco en mi pantalla lleva el halo (el codigo de la imbuicion, por la sala).
	var t := 0.0
	var visto := false
	while t < 20.0 and not visto:
		var av = Net._avatares.get(_b())
		visto = av != null and is_instance_valid(av) and CapaPixel.hijo_de(av, "EscudoLuzMapa") != null
		await _esperar(0.25)
		t += 0.25
	_ok(visto, "yo veo el halo y las alas sobre B (%.1f s)" % t)
