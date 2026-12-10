extends RefCounted
# (10/12, el jefe tras el playtest de las ruinas: "el de los enemigos es en base al nivel del enemigo, no del personaje")
# EL VENENO QUE TE METEN LOS BICHOS va por la tabla fija (StatusEffects.VENENO_A_PERSONAJES) y el NIVEL DEL PISO donde
# se pelea, como el que les entra a ellos. Antes miraba TU nivel de personaje: con Nv.4 en el piso 1 te entraba la
# Hiel negra (130/turno, la de los pisos 37-48).
#
# El piso: el de la pelea donde esta ese combatiente (PeleaViva.piso; en la sala hay varias a la vez). Si no esta en
# ninguna (fuera de combate), el piso en el que estas.


static func nivel(c) -> int:
	return 1 + (maxi(piso_de(c), 1) - 1) / StatsMath.PISOS_NIVEL


static func piso_de(c) -> int:
	for pe in PeleaViva._vivas:
		if pe != null and pe.aliados_cs.has(c):
			if pe.piso != null and is_instance_valid(pe.piso):
				return int(pe.piso.numero)
			break
	return int(Game.current_floor)
