extends "res://tools/unitarias/caso.gd"
# (17/12, playtest: "hacen demasiadas emboscadas") Durante el respiro el medidor no sube: antes se quedaba lleno y la
# siguiente emboscada saltaba nada mas acabar.


func test_en_el_respiro_no_sube() -> void:
	var r = Game.reloj_pisos
	var pv := PisoVivo.new()
	pv.alboroto_enfriando = r._segundos_motor() + 50.0
	r._sumar_alboroto_piso(pv, 100.0, 1)
	igual(pv.alboroto, 0.0, "en el respiro")
	entre(r.respiro_de(pv), 49, 51, "lo que queda")   # (51: se redondea hacia arriba y 50 puede quedar en 50,00001)
	pv.alboroto_enfriando = 0.0
	r._sumar_alboroto_piso(pv, 100.0, 1)
	igual(pv.alboroto, 100.0, "despues")
	r._sumar_alboroto_piso(pv, -30.0, 1)
	igual(pv.alboroto, 70.0, "y el sigilo lo baja")
	pv.free()
