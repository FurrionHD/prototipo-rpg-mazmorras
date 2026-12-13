# ============================================================
#  dano_verdadero.gd -- EL NUMERO DEL DAÑO VERDADERO (13/12, el jefe: "por separado y debajo"). Lo que entra sin que lo pare
#  ninguna defensa sale en SU numero (plata arcoiris: numeros_fx.gd), debajo del golpe que lo trae. Aqui solo se apunta al
#  golpe y se manda a las otras pantallas; el daño lo hace quien lo hacia.
#    dentro()  la parte verdadera que YA va en el daño del golpe (runas de Daño final, Bestia entera): se le resta al numero
#              de arriba, que los dos sumen lo que ha perdido.
#    aparte()  daño de mas, que no iba en el golpe (Golpe en la oscuridad, Liderazgo): el de arriba se queda como estaba.
#    elemental()  (13/12) la parte del golpe que pone la imbuicion del arma, para quien elige ver los tres por separado
#              (Opciones, «Números de daño»: Preferencias.numeros_dano). Se apunta SIEMPRE; cada pantalla elige como lo enseña.
#  VIAJA: un bloque MARCA detras de su golpe en el paquete de impactos (impactos_red.gd); el espejo lo lee con de_red().
#  Lo tiene CombatEfectos (efectos.verdadero). Sin class_name: se usa por preload.
# ============================================================
extends RefCounted

const Pantalla = preload("res://scripts/ui/combat.gd")
const _THeraldo = preload("res://scripts/ui/magia/nodos_heraldo.gd")
const MARCA := -13            # [MARCA, codigo de la victima, daño (bits), CLAVES: aparte, dentro o elemental, 0]
const CLAVES := ["verdadero_aparte", "verdadero_dentro", "parte_elemental"]
enum Que { APARTE, DENTRO, ELEMENTAL }
const ESPERA_MS := 1000       # lo que espera a su golpe el que se apunta ANTES de que se dibuje (los contraataques)

var _pantalla: Pantalla
var _pendiente: Dictionary = {}   # Combatant -> [daño aparte, cuando (ms)]


func _init(pantalla: Pantalla) -> void:
	_pantalla = pantalla


# La parte de un daño ya multiplicado por las runas de Daño final que es de ellas (un +4 % es 0,04 de 1,04).
static func parte_runa(runa: float) -> float:
	return runa / (1.0 + runa) if runa > 0.0 else 0.0


# Tras el _fx_golpe de un golpe de arma o de un hechizo de 'quien': sus runas. 'mas' = otra parte verdadera del golpe (0..1).
# 'elemento' = que parte del golpe (0..1) es de la imbuicion del arma (StatsMath.resolve_attack, "parte_imbue").
func de_golpe(quien: Combatant, victima: Combatant, dmg: float, magico: bool, mas: float = 0.0, elemento: float = 0.0) -> void:
	if quien == null:
		return
	var r: float = parte_runa(quien.runa_final_mag if magico else quien.runa_final_fis)
	var verdad: float = dmg * (r + (1.0 - r) * clampf(mas, 0.0, 1.0))
	if elemento > 0.0 and not magico and not _pantalla._espejo:
		_THeraldo.herir(quien, victima, dmg, elemento)   # (13/12) un arma de Vacío hiere por SU parte, no por el golpe entero
	dentro(victima, verdad)
	_poner(victima, (dmg - verdad) * clampf(elemento, 0.0, 1.0), Que.ELEMENTAL)


func dentro(victima: Combatant, d: float) -> void:
	_poner(victima, d, Que.DENTRO)


func aparte(victima: Combatant, d: float) -> void:
	if d > 0.0 and not _poner(victima, d, Que.APARTE) and not _pantalla._espejo:
		var ya: Array = _pendiente.get(victima, [0.0, 0])
		_pendiente[victima] = [float(ya[0]) + d, Time.get_ticks_msec()]


func de_red(victima: Combatant, d: float, que: int) -> void:
	if que >= 0 and que < CLAVES.size():
		_poner(victima, d, que)


# CombatEfectos._dibujar_golpe, al encolar un golpe: si le esperaba uno, va con el.
func golpe_encolado(victima: Combatant) -> void:
	if _pendiente.is_empty() or not _pendiente.has(victima):
		return
	var p: Array = _pendiente[victima]
	if Time.get_ticks_msec() - int(p[1]) > ESPERA_MS:
		_pendiente.erase(victima)
	elif _poner(victima, float(p[0]), Que.APARTE):
		_pendiente.erase(victima)


# Al ultimo golpe en cola de esa victima que todavia no ha soltado su numero. false = no hay ninguno.
func _poner(victima: Combatant, d: float, que: int) -> bool:
	if victima == null or d <= 0.0 or _pantalla._fx == null:
		return false
	var bv: Dictionary = _pantalla._bloque_de(victima)
	var cola: Array = _pantalla._fx._cola
	for i in range(cola.size() - 1, -1, -1):
		var ev: Dictionary = cola[i]
		if not is_same(ev["bv"], bv) or bool(ev["solo_dibujo"]) or bool(ev["evadido"]) or bool(ev["lanzado"]) \
				or float(ev["dmg"]) <= 0.0:
			continue
		var clave: String = CLAVES[que]
		ev[clave] = float(ev.get(clave, 0.0)) + d
		_pantalla.espejo.impactos_red.apuntar_verdadero(victima, d, que)
		return true
	return false
