# ============================================================
# EL RELOJ DE UNA PANTALLA DE MINIJUEGO (07/12): convierte el tiempo de los fotogramas en PASOS FIJOS del modelo
# (modelo_*.gd), le pasa la tecla en cada uno y apunta en que paso CAMBIA (lo que se manda a la sala para que lo repita).
# La sala lo repite con faena_sala._repetir, que lee esos cambios igual. Sin class_name: se usa por preload.
# ============================================================
extends RefCounted

var mo
var acum: float = 0.0
var pasos: int = 0
var cambios: Array = []
var pulsado: bool = false


func _init(modelo) -> void:
	mo = modelo
	pulsado = modelo.INICIAL_PULSADO


# Avanza lo que quepa en 'delta' con la tecla como esta. Devuelve los golpes que han salido (sus tipos).
func avanzar(delta: float, pressed: bool) -> Array:
	acum += delta
	var out: Array = []
	while acum >= mo.DT and not mo.acabado:
		acum -= mo.DT
		if pressed != pulsado:
			pulsado = pressed
			cambios.append(pasos)
		var t: int = mo.paso(pressed)
		pasos += 1
		if t >= 0:
			out.append(t)
	return out
