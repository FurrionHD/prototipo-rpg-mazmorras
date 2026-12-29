# ============================================================
#  cuerpo_enemigo.gd -- SI UN CUERPO DE LA PELEA ES DE UN ENEMIGO (29/12, banco)
#  Lo usa CombatTactico._puede_estar para saber si mira el borde de la zona con todo el cuerpo. Antes salia de quien
#  tenia el turno: un enemigo movido en el turno de otro (empujado, apartado por el Aplastamiento) no lo miraba.
# ============================================================
extends RefCounted


static func es_enemigo(t, cuerpo: Node2D) -> bool:
	if t._quien != null and cuerpo == t.cuerpo_de(t._quien):
		return t._pantalla._enemies.has(t._quien)
	for c in t._pantalla._enemies:
		if t.cuerpo_de(c) == cuerpo:
			return true
	return false
