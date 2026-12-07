# ============================================================
# BOLSA, HOGAR Y PESCA: migraciones, lo que hay en bolsa y hogar, guardar material, peces, rarezas, coronas, ficha de pesca y curas pendientes
# ============================================================
extends Node

const TABLA_PECES := preload("res://resources/world/peces.tres")


# EL EMBUDO. Todo lo que entra en tus manos recolectando pasa por aqui, y aqui se decide en que
# contenedor cae. Antes cada minijuego hacia su propio materiales.append(), asi que un tipo de
# material con otro destino obligaba a acordarse de los cuatro sitios.
# MIGRACION de las partidas anteriores a la carbonera. Antes el carbon vivia en la bolsa (y desde
# ahi se colaba en el almacen al guardar materiales en casa), asi que al cargar hay que recogerlo
# de los dos sitios y traerlo aqui. Sin esto te encuentras el carbon en la bolsa, el farolillo
# diciendo "0 trozos" y ninguna forma de relacionar una cosa con la otra.
# METALURGIA FUSIONADA EN HERRERIA (16/09/2026, decision del usuario): cada taller tiene un solo
# oficio, como la Carpinteria, que ya hacia las dos cosas en la madera. Quien la tuviera se queda con
# el MEJOR de los dos rangos y con la SUMA de la experiencia. Idempotente: tras migrar, la metalurgia
# queda a cero y no vuelve a sumar nada.
func _migrar_metalurgia() -> void:
	for pj in Game.plantilla:
		var p: PersonajeData = pj as PersonajeData
		if p == null:
			continue
		var rango_m: int = int(p.desarrollos_rango.get("metalurgia", 0))
		if rango_m <= 0 and p.metalurgia_exp <= 0.0:
			continue
		if rango_m > 0:
			p.desarrollos_rango["herreria"] = maxi(rango_m, int(p.desarrollos_rango.get("herreria", 0)))
		p.desarrollos_rango.erase("metalurgia")
		p.herreria_exp += p.metalurgia_exp
		print("[oficio] %s: la Metalurgia pasa a Herreria (rango %d, %.1f de experiencia)." % [
			p.nombre, int(p.desarrollos_rango.get("herreria", 0)), p.herreria_exp])
		p.metalurgia_exp = 0.0


func _migrar_carbon() -> void:
	var movidos: int = 0
	for origen in [Game.bolsa, Game.baul]:
		for e in (origen as Monton).montones().duplicate():
			if e == null or e.data == null or int(e.data.tipo) != MaterialData.Tipo.COMBUSTIBLE:
				continue
			var cuantos: int = (origen as Monton).quitar(e, int(e.n))
			Game.carbonera.anadir(e, cuantos)
			movidos += cuantos
	if movidos > 0:
		print("[carbonera] %d de carbon recogidos de la bolsa/almacen de una partida anterior." % movidos)


# LECTORES de lo que hay en la bolsa y en el baul del hogar, en UNIDADES (piezas), de un material de una calidad
# (o de todas con calidad < 0). Existen para que las pruebas y las pantallas pregunten sin saber como se guarda
# por dentro (plan de optimizacion, fase 1A: las listas pasan a ir contadas). Prueba: unitarias/test_baul_juego
func en_bolsa(mat: MaterialData, calidad: int = -1) -> int:
	return Game.bolsa.cantidad(mat, calidad) + Game.carbonera.cantidad(mat, calidad)

func en_hogar(mat: MaterialData, calidad: int = -1) -> int:
	return Game.baul.cantidad(mat, calidad)

# Cristales que llevas: de una categoria y calidad, o de todas (< 0).
func cristales_en_bolsa(categoria: int = -1, calidad: int = -1) -> int:
	var n: int = 0
	for c in Game.cristales.montones():
		if (categoria < 0 or c.categoria == categoria) and (calidad < 0 or int(c.calidad) == calidad):
			n += int(c.n)
	return n

func total_en_bolsa() -> int:
	return Game.bolsa.total() + Game.carbonera.total()

func total_en_hogar() -> int:
	return Game.baul.total()

func guardar_material(m: MaterialItem) -> void:
	if m == null:
		return
	if int(m.data.tipo) == MaterialData.Tipo.COMBUSTIBLE:
		Game.carbonera.anadir(m)
		return
	Game.bolsa.anadir(m)

func peces() -> Array:
	var out: Array = []
	for e in (TABLA_PECES as MaterialTable).entradas:
		if e != null and e.material != null:
			out.append(e.material)
	return out


# RAREZA de una especie: se deriva del PESO en la tabla, nunca de un campo escrito a mano. Asi el
# libro no puede mentir el dia que se retoquen los pesos. Devuelve un peldaño 0..4 de la misma
# escala que MaterialData.Rango (gris..amarillo), para que un "raro" signifique lo mismo aqui que
# en una veta o en una espada.
func rareza_pez(data: MaterialData) -> int:
	if data == null:
		return 0
	var mayor: float = 0.0
	var menor: float = INF
	var mio: float = 0.0
	for e in (TABLA_PECES as MaterialTable).entradas:
		if e == null or e.material == null or e.peso <= 0.0:
			continue
		mayor = maxf(mayor, e.peso)
		menor = minf(menor, e.peso)
		if e.material == data:
			mio = e.peso
	if mayor <= 0.0 or mio <= 0.0 or menor >= mayor:
		return 0
	# La escala se ESTIRA sobre la tabla de verdad: el pez mas comun es 0 (Común) y el MAS RARO DE
	# TODOS es 4 (Legendario), con los demas repartidos por su orden de magnitud. Va en logaritmos
	# porque los pesos se mueven en ordenes de magnitud, no linealmente.
	#
	# Antes eran pasos FIJOS de x4 (x4, x16, x64, x256) y el resultado era absurdo: el espejo abisal
	# —el trofeo, el pez que no se cocina y se cuelga en la pared— sale x240 veces menos que el gobio
	# y se quedaba en "Épico" por no llegar al x256, empatado con la anguila. Con la escala estirada,
	# el mejor pez de la tabla es siempre el Legendario, y si algun dia se retocan los pesos o entra
	# una especie nueva, la etiqueta se recoloca sola en vez de mentir.
	var veces: float = log(mayor / mio)
	var span: float = log(mayor / menor)
	return clampi(roundi(4.0 * veces / span), 0, 4)


# Apunta una captura. Devuelve true si esta pieza es tu MAYOR de la especie (para cantarlo).
# 'coronas' guarda, en una mascara de bits, que premios de talla has conseguido ya de esta especie:
# el libro los enseña como una coleccion aparte y NO se pierden al sacar otro pez.
func apuntar_pesca(id: StringName, cm: float) -> bool:
	if id == &"" or cm <= 0.0:
		return false
	var r: Dictionary = Game.registro_pesca.get(id, {}) as Dictionary
	var primera: bool = r.is_empty()
	var record: bool = primera or cm > float(r.get("cm_max", 0.0))
	Game.registro_pesca[id] = {
		"capturas": int(r.get("capturas", 0)) + 1,
		"cm_min": cm if primera else minf(float(r["cm_min"]), cm),
		"cm_max": cm if primera else maxf(float(r["cm_max"]), cm),
		"coronas": int(r.get("coronas", 0)),
	}
	return record


# Marca una corona como conseguida en esta especie. Se llama aparte de apuntar_pesca porque la
# corona la decide el MaterialData (la talla contra la horquilla) y no el registro.
func apuntar_corona(id: StringName, corona: int) -> void:
	if id == &"" or corona == MaterialData.Corona.NINGUNA:
		return
	var r: Dictionary = Game.registro_pesca.get(id, {}) as Dictionary
	if r.is_empty():
		return
	r["coronas"] = int(r.get("coronas", 0)) | (1 << corona)
	Game.registro_pesca[id] = r


func tiene_corona(id: StringName, corona: int) -> bool:
	var r: Dictionary = Game.registro_pesca.get(id, {}) as Dictionary
	return (int(r.get("coronas", 0)) & (1 << corona)) != 0


# Lo apuntado de una especie, siempre con las claves puestas (vacio = aun no has pescado ninguno).
func ficha_pesca(id: StringName) -> Dictionary:
	var r: Dictionary = Game.registro_pesca.get(id, {}) as Dictionary
	return {
		"capturas": int(r.get("capturas", 0)),
		"cm_min": float(r.get("cm_min", 0.0)),
		"cm_max": float(r.get("cm_max", 0.0)),
		"coronas": int(r.get("coronas", 0)),
	}

# Borra las curas a medias de TODO el grupo (cargar partida, morir): nadie arrastra el goteo
# de la sesion/expedicion anterior. Y con ellas, todo lo demas que es "lo que llevas encima ahora
# mismo" y no parte de la persona: los estados alterados, las cargas de Foco y la imbuicion.
# Morir te limpia el veneno; cargar una partida te devuelve entero.
# 'estados' = tambien borrar los estados alterados. Por defecto SI (morir o entrar a un mundo te
# deja limpio), pero al CARGAR una partida va en false: desde que existen los platos de cocina los
# estados se guardan (ver SaveData.player_estados) y limpiarlos aqui se cargaria de un plumazo un
# buff de 20 minutos que costo ingredientes. Las colas de poción se borran siempre: esas si son de
# sesion, y arrastrar un goteo a medias entre partidas no significa nada.
func limpiar_curas_pendientes(estados: bool = true) -> void:
	for pj in Game.party:
		pj.heal_left = 0.0
		pj.heal_rate = 0.0
		pj.heal_turnos = 0.0
		pj.mana_heal_left = 0.0
		pj.mana_heal_rate = 0.0
		pj.mana_heal_turnos = 0.0
		pj.foco_cargas = 0
		pj.imbue = {}
		pj.escudo_luz = 0.0   # (06/12) el Escudo de luz, igual que la imbuicion: de sesion (en la sala: net_ficha.ha_caido)
		pj.escudo_luz_max = 0.0
		pj.conjuro_pagado = ""
		if estados:
			pj.estados = []
			pj.estados_reloj = 0.0
		Game.estados_mapa.refrescar_cache_estados(pj)   # deja las caches (spd/chips/mochila) acordes a lo que quede
