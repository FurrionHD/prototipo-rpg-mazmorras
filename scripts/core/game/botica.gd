# ============================================================
# POCIONES Y COCINA: recetas y craftear
# ============================================================
extends Node


const MEZCLA_EXP_POR_POCION := 1.0
const COCINA_EXP_POR_PLATO := 1.0


# De MEJOR a peor. Es el mismo orden que ya usan recortar_seleccion y _peor_calidad_de al reves:
# el enum no sirve para comparar calidades, asi que el orden se escribe una vez y se comparte.
const CAL_MEJOR_A_PEOR: Array = [MaterialItem.Calidad.PURO, MaterialItem.Calidad.INTACTO,
	MaterialItem.Calidad.NORMAL, MaterialItem.Calidad.DANADO]


# La poción del SIGUIENTE escalon de la cadena de esta receta (lo que puede regalarte la Mezcla),
# o null si ya es la tope. NO hace falta ningun dato nuevo en los .tres: la cadena ya esta escrita
# en las propias recetas de MEJORA (la que consume esta poción como 'pocion_base' es, por
# definicion, la que da el escalon de arriba). Ver RecipeData.es_mejora().
func pocion_siguiente(receta: RecipeData) -> ConsumableData:
	if receta == null or receta.resultado == null:
		return null
	for r in recetas_boticaria():
		var rec: RecipeData = r as RecipeData
		if rec != null and rec.pocion_base == receta.resultado:
			return rec.resultado
	return null


# Puntuacion de calidad del material para las tiradas que dependen de él (RAREZA al forjar y DOBLE
# en la boticaria). MISMA escala que MaterialItem.score_calidad, y tiene que seguir siéndolo: aquí
# se OLVIDABA el PURO y devolvia 0, asi que forjar/mezclar con material puro (el mejor del juego, el
# que saca la Metalurgia alta) no subia la rareza NADA. El PURO se sale del 0..1 a proposito: es lo
# que deja pasar del techo del material recolectado.
func _score_calidad(cal: int) -> float:
	match cal:
		MaterialItem.Calidad.PURO: return 1.5
		MaterialItem.Calidad.INTACTO: return 1.0
		MaterialItem.Calidad.NORMAL: return 0.5
		_: return 0.0   # DAÑADO / ROTO


# Fabrica CUANTAS pociones cubra la seleccion (pociones_de_seleccion) y, si es mejora, gasta una
# poción base por cada una; el bonus de doble se tira POR SEPARADO en cada poción (cada una
# puede salir doble). Devuelve true si fabricó algo.
#
# Solo se gasta lo NECESARIO: si metes de mas, el sobrante se queda en el baul, y lo que sobra
# del ultimo trozo puede volver (mismo trato que en la forja; ver crafting.gd).
# Devuelve el TOTAL de pociones fabricadas (contando los dobles); 0 = no se pudo. Antes devolvia
# bool; el menu lo usa con un 'if' y en GDScript if 0 = falso, if N>0 = verdadero, asi que sigue
# valiendo, pero ahora la botanica puede decir CUANTAS salieron (como la forja dice que forja).
func craftear_con(receta: RecipeData, seleccion: Array) -> int:
	var n: int = Game.mejora.pociones_de_seleccion(receta, seleccion)
	if n < 1:
		return 0
	# Lo que se gasta DE VERDAD, por ingrediente. La prob. de doble se calcula con esto y no con
	# lo elegido: un dañado que ni se llega a usar no tiene por que bajarte la media.
	var gasto: Array = Game.mejora.gasto_crafteo(receta, seleccion)
	# Y una prob. de doble POR PIEZA, con el material que le toca a cada una: las que se llevan lo
	# bueno no tienen por que pagar el dañado que entra en las ultimas (ver lotes_de_seleccion).
	var probs: Array = Game.mejora.probs_doble_por_pieza(receta, gasto, n)
	# MEZCLA: cada poción tira TAMBIEN por salir del escalon de arriba. Sin la habilidad,
	# mezcla_activa() = 0 -> prob 0, y el tally se queda todo en receta.resultado (como antes).
	var prob_subir: float = Forge.prob_subir_pocion(Game.materiales_taller.mezcla_activa())
	var mejor: ConsumableData = pocion_siguiente(receta)
	# Que sale de la tanda: {ConsumableData: cuantas}. Ya no es un solo add_consumable, porque
	# una misma tanda puede escupir dos pociones DISTINTAS (la normal y la que subio de escalon).
	var salida: Dictionary = {}
	var total: int = 0
	var subidas: int = 0
	for _k in range(n):
		if receta.es_mejora():
			if not Game.consumo.gastar_consumible(receta.pocion_base):
				Net.ficha.falto_material()
		# El doble se tira por UNIDAD fabricada, con la calidad de SU lote; la subida, por cada
		# poción que sale de ella.
		var prob: float = float(probs[_k]) if _k < probs.size() else 0.0
		var cuantas: int = 2 if randf() < prob else 1
		# Lo que RINDE una hornada. 1 en las pociones (como siempre); los platos de cocina rinden 2,
		# porque cocinar obliga a subir al pueblo con los ingredientes a cuestas.
		cuantas *= maxi(1, receta.unidades_resultado)
		for _p in range(cuantas):
			var sale: ConsumableData = receta.resultado
			if mejor != null and randf() < prob_subir:
				sale = mejor
				subidas += 1
			salida[sale] = int(salida.get(sale, 0)) + 1
			total += 1
	for i in receta.ingredientes.size():
		var ing = receta.ingredientes[i]
		if ing == null or ing.material == null:
			continue
		_consumir_seleccion_material(ing.material, gasto[i])
		Game.forja._tirar_devolucion(ing.material, gasto[i], n * ing.unidades)
	for cons in salida:
		Game.consumo.add_consumable(cons as ConsumableData, int(salida[cons]))
	# MEZCLA: crear pociones (no comprarlas) alimenta el parametro oculto. Cuenta por poción
	# fabricada (incluidas las que salen dobles). El tier de la poción = el mayor tier de sus
	# ingredientes (una T2 usa baba profunda/rey slime = tier 2), y da mas puntos si ya tienes Mezcla.
	var pocion_tier: int = 1
	for ing in receta.ingredientes:
		if ing != null and ing.material != null:
			pocion_tier = maxi(pocion_tier, int(ing.material.tier))
	# Y va al oficio QUE TOCA. Hasta el 05/08 esto sumaba siempre a mezcla_exp, asi que cocinar
	# engordaba el desarrollo de la Boticaria: hacer platos te desbloqueaba la Mezcla.
	if Game.materiales_taller._es_receta_cocina(receta):
		Game.cocina_exp += Game.desarrollos._puntos_oficio("cocina", pocion_tier) * COCINA_EXP_POR_PLATO * float(total)
	else:
		Game.mezcla_exp += Game.desarrollos._puntos_oficio("mezcla", pocion_tier) * MEZCLA_EXP_POR_POCION * float(total)
	var detalle: PackedStringArray = []
	for cons in salida:
		detalle.append("%d x %s" % [int(salida[cons]), (cons as ConsumableData).nombre])
	# La prob. de doble ya no es una sola: se dice el RANGO de la tanda (la mejor pieza y la peor).
	var p_min: float = 1.0
	var p_max: float = 0.0
	for p in probs:
		p_min = minf(p_min, float(p))
		p_max = maxf(p_max, float(p))
	if probs.is_empty():
		p_min = 0.0
	print("[boticaria] Fabricas ", n, " poción(es) -> ", ", ".join(detalle),
		"  (prob. doble ", roundi(p_min * 100.0), "-", roundi(p_max * 100.0),
		"% por poción; subir de escalón ",
		roundi(prob_subir * 100.0), "% -> ", subidas, " subida(s))  ·  Mezcla ", snappedf(Game.mezcla_exp, 0.1))
	return total


# Quita del baul `cantidad` items de cada (material, calidad) de la seleccion.
func _consumir_seleccion_material(mat: MaterialData, dict: Dictionary) -> void:
	for cal in dict:
		if Game.baul.quitar_material(mat, int(cal), int(dict[cal])) < int(dict[cal]):
			Net.ficha.falto_material()


# Seleccion AUTO que cubre las unidades de `veces` piezas de cada ingrediente. La usan los dos
# botones "Auto" del menu para rellenar de un clic; luego el jugador la retoca a mano.
#
# `mejor_primero` = por que punta de la escalera empieza a gastar (puro..dañado o al reves). El PURO
# entra en las dos: "mejor primero" significa lo mejor que tengas, sin excepciones.
#
# Si no llega para las `veces` que pides, rellena lo que salga: el menu ya recalcula cuantas piezas
# cubre eso y el boton de fabricar lo dice. Lee DISPONIBLE (no el stock a secas) para no pedir en
# multijugador lo que el compañero ya tiene reservado.
func seleccion_auto(receta: RecipeData, veces: int, mejor_primero: bool) -> Array:
	var sel: Array = []
	if receta == null:
		return sel
	var orden: Array = CAL_MEJOR_A_PEOR.duplicate()
	if not mejor_primero:
		orden.reverse()
	for ing in receta.ingredientes:
		var dict: Dictionary = {}
		if ing != null and ing.material != null:
			var restante: int = ing.unidades * maxi(1, veces)
			for cal in orden:
				if restante <= 0:
					break
				var disp: int = Game.mejora.disponible_calidad_en_hogar(ing.material, int(cal))
				var uds: int = Game.mejora._uds_calidad(int(cal))
				if disp <= 0 or uds <= 0:
					continue
				var quiero: int = int(ceil(float(restante) / float(uds)))
				var usar: int = mini(quiero, disp)
				if usar > 0:
					dict[cal] = usar
					restante -= usar * uds
		sel.append(dict)
	return sel


# Recetas de la boticaria, partidas por TIER: MENORES (T1) y MEDIANAS (T2). El menu las agrupa en
# submenus (tier -> tipo vida/maná). Dentro de cada tier, primero vida y luego maná.
const _RECIPE_PATHS_MENORES: Array[String] = [
	"res://resources/recipes/pocion_vida_base.tres",
	"res://resources/recipes/pocion_vida_1.tres",
	"res://resources/recipes/pocion_vida_2.tres",
	"res://resources/recipes/pocion_vida_3.tres",
	"res://resources/recipes/pocion_mana_base.tres",
	"res://resources/recipes/pocion_mana_1.tres",
	"res://resources/recipes/pocion_mana_2.tres",
	"res://resources/recipes/pocion_mana_3.tres",
	# LAS UNTURAS (03/10) del arco y la ballesta: una por enemigo, hacen lo que hace el.
	"res://resources/recipes/untura_venenosa.tres",
	"res://resources/recipes/untura_ignea.tres",
	"res://resources/recipes/untura_umbria.tres",
]
const _RECIPE_PATHS_MEDIANAS: Array[String] = [
	"res://resources/recipes/pocion_vida_t2_base.tres",
	"res://resources/recipes/pocion_vida_t2_1.tres",
	"res://resources/recipes/pocion_vida_t2_2.tres",
	"res://resources/recipes/pocion_vida_t2_3.tres",
	"res://resources/recipes/pocion_mana_t2_base.tres",
	"res://resources/recipes/pocion_mana_t2_1.tres",
	"res://resources/recipes/pocion_mana_t2_2.tres",
	"res://resources/recipes/pocion_mana_t2_3.tres",
	# EL ANTIDOTO. No cura ni da mana: corta el veneno que llevas y te deja inmune un rato (estado
	# Resguardo). Es el destino de las tres cosas que sueltan los bichos nuevos de los pisos 7-12 y
	# que si no se quedarian en mercancia -- y cada una va acompañada de su PLANTA, como el resto de
	# la boticaria.
	"res://resources/recipes/antidoto_base.tres",
	"res://resources/recipes/antidoto_1.tres",
	"res://resources/recipes/ponzona_ciempies.tres",
	"res://resources/recipes/ponzona_polilla.tres",
	"res://resources/recipes/untura_esporas.tres",
	"res://resources/recipes/untura_marea.tres",
	"res://resources/recipes/untura_icor.tres",
]

# RECETAS DE COCINA (el Cocinero del pueblo), por tiers como las de la boticaria. Ocho platos, uno
# por eje de juego, cada uno con su version T1 y T2.
#
# El T2 no se DESBLOQUEA con nada: pide carne/pescado/planta de los pisos 7+, asi que la receta se ve
# desde el primer dia y sencillamente no se puede cocinar hasta que bajas. Por eso no hay aqui un
# equivalente de medianas_desbloqueadas(): el gate es el ingrediente, y ademas asi el jugador ve a
# donde va la cosa.
const _RECIPE_PATHS_PLATOS_T1: Array[String] = [
	"res://resources/recipes/plato_kebab_rata.tres",
	"res://resources/recipes/plato_parrillada_jabali.tres",
	"res://resources/recipes/plato_gobio_sal.tres",
	"res://resources/recipes/plato_lubina_horno.tres",
	"res://resources/recipes/plato_sopa_setas.tres",
	"res://resources/recipes/plato_caldo_puerro.tres",
	"res://resources/recipes/plato_encurtidos_sal.tres",
	# EL DE LA SUERTE (🍀). No toca ninguna stat: toca lo que sueltan los bichos. Es el unico plato
	# que se nota FUERA de tu ficha, y por eso pide las dos setas (el que las junta ya ha rebuscado).
	"res://resources/recipes/plato_revuelto_setas.tres",
	# LOS DE FRUTA (22/09/2026): todo lo que piden se COMPRA en el mercadillo, y por eso duran la MITAD
	# (10 min; su 'turns' en el .tres): lo decidio el usuario, "no me puedes dar lo mismo por algo que he
	# tenido que recoger con mi esfuerzo que por algo que compro". El efecto es el de siempre; lo que se
	# paga es el rato.
	"res://resources/recipes/plato_macedonia.tres",
	"res://resources/recipes/plato_compota.tres",
	"res://resources/recipes/plato_tarta_manzana.tres",
]
const _RECIPE_PATHS_PLATOS_T2: Array[String] = [
	"res://resources/recipes/plato_kebab_bestia.tres",
	"res://resources/recipes/plato_parrillada_insecto.tres",
	"res://resources/recipes/plato_anguila_ajillo.tres",
	"res://resources/recipes/plato_bagre_guisado.tres",
	"res://resources/recipes/plato_crema_hongo.tres",
	"res://resources/recipes/plato_pure_tuberculo.tres",
	"res://resources/recipes/plato_encurtidos_hongo.tres",
	# El T2 de la suerte pide el ESPEJO ABISAL, el pez trofeo: la version buena de la fortuna te la
	# tienes que ganar con un golpe de fortuna. Es el gate mas duro de la cocina, a proposito.
	"res://resources/recipes/plato_espejo_sal.tres",
]

func recetas_cocina() -> Array:
	return _cargar_recetas(_RECIPE_PATHS_PLATOS_T1) + _cargar_recetas(_RECIPE_PATHS_PLATOS_T2)

func recetas_cocina_tier(tier: int) -> Array:
	return _cargar_recetas(_RECIPE_PATHS_PLATOS_T2 if tier >= 2 else _RECIPE_PATHS_PLATOS_T1)


# Las recetas se RECUERDAN por ruta: son plantillas fijas y un load() por receta en cada pregunta se notaba (la ficha
# de la boticaria preguntaba decenas de veces por repintado: ~15 ms). La lista que se devuelve es nueva cada vez.
var _recetas_cargadas: Dictionary = {}   # ruta -> Resource

func _cargar_recetas(rutas: Array) -> Array:
	var out: Array = []
	for ruta in rutas:
		var r: Resource = _recetas_cargadas.get(ruta)
		if r == null:
			r = load(ruta)
			if r != null:
				_recetas_cargadas[ruta] = r
		if r != null:
			out.append(r)
	return out

# Todas las recetas (compatibilidad): menores + medianas.
func recetas_boticaria() -> Array:
	return _cargar_recetas(_RECIPE_PATHS_MENORES) + _cargar_recetas(_RECIPE_PATHS_MEDIANAS)

# Las recetas de un TIER (1 = menores, 2 = medianas). Es lo que pinta el submenu.
func recetas_boticaria_tier(tier: int) -> Array:
	return _cargar_recetas(_RECIPE_PATHS_MEDIANAS if tier >= 2 else _RECIPE_PATHS_MENORES)

# ¿Se puede ver ya la categoria MEDIANAS (T2)? Se desbloquea al CONSEGUIR (haber visto) alguno de
# los materiales que piden sus recetas (baba profunda, moho de las simas...). Hasta entonces, ni
# aparece la pestaña: no tiene sentido enseñar recetas que no puedes ni empezar.
func medianas_desbloqueadas() -> bool:
	for r in _cargar_recetas(_RECIPE_PATHS_MEDIANAS):
		for ing in (r as RecipeData).ingredientes:
			if ing != null and ing.material != null and Game.materiales_taller.material_visto(ing.material as MaterialData):
				return true
	return false
