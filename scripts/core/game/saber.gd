# ============================================================
# HECHIZOS Y HABILIDADES: saberlos, llevarlos y sus arboles
# ============================================================
extends Node

const Mejoras = preload("res://scripts/core/mejoras.gd")
const BasicoArbol = preload("res://scripts/core/basico_arbol.gd")


# Cuantos hechizos caben en la cabeza a la vez. Aprender no es gratis: al llegar al tope hay
# que OLVIDAR uno para meter otro (el objeto que devuelve un hechizo a su libro vendra luego,
# caro o dificil de fabricar a proposito: cambiar de repertorio tiene que doler).
#
# SEIS Y NO SIETE, y el motivo es de PANTALLA: los submenus de magia se pintan a 3 columnas (en
# combate y en el mapa), asi que 6 son dos filas exactas y 7 dejan una tercera fila con un solo
# boton suelto. Con 6 el panel es siempre igual de alto y siempre cabe, se mire donde se mire.
const MAX_HECHIZOS := 6

# EL SET DE MAGIAS, saneado y CON LOS HUECOS: MAX_HECHIZOS posiciones, cada una con un hechizo o
# con null. Es el gemelo de _set_guardado (habilidades) y existe por el mismo motivo: la ranura la
# eliges TU al arrastrar, asi que la posicion es parte del guardado y no un detalle de pintado.
# Con la lista compacta que habia antes, soltar en la ranura 4 con tres vacias delante caia en un
# append() y el hechizo aparecia en la 1 -- y "colocar en la 2" pisaba a quien no era.
#
# Devuelve el array VIVO (el que cuelga del personaje): quien lo escriba, escribe el equipo. Para
# leer estan hechizos_con_huecos (copia, con huecos) y hechizos_equipados (copia, compacta).
#
# A diferencia de las habilidades NO autorrellena: un hueco vacio es siempre tuyo y se respeta.
#
# OJO, QUE ESTO YA NO ES DEL TODO CIERTO: desde el hechizo de serie del arma (WeaponData.hechizo_base)
# SI hay una magia que depende del equipo. Lo que sigue siendo verdad es que no se autorrellena: el
# prestado entra UNA vez, al equipar el arma (_equipar_hechizo_del_arma), y si lo quitas de la ranura
# no vuelve. Lo que si pasa por aqui es lo contrario: al SOLTAR el arma el prestado deja de estar
# disponible y el saneado de abajo vacia su ranura solo, sin codigo de desequipar en ningun sitio.
#
# Y una lista vieja (compacta, de 3) se convierte
# en [a,b,c,null,null,null] al primer paso por aqui: mismo contenido, mismas posiciones, sin paso
# de carga aparte.
func _set_hechizos(p: PersonajeData) -> Array:
	var crudo: Array = p.equipped_spells
	if crudo.size() != MAX_HECHIZOS:
		crudo.resize(MAX_HECHIZOS)
	var sabidos: Array = hechizos_disponibles(p)
	for i in MAX_HECHIZOS:
		var s = crudo[i]
		if s == null:
			continue
		# Lo que ya no se sabe (o esta repetido por una ficha a medio migrar) deja el hueco VACIO,
		# no se compacta: las demas no se mueven de su sitio por eso.
		if not sabidos.has(s) or crudo.find(s) != i:
			crudo[i] = null
	p.equipped_spells = crudo
	return crudo


# El set con los huecos, en COPIA. Para quien necesita el indice de la ranura: el gestor donde se
# arrastra y cualquier pantalla que numere "1. / 2. / 3.".
func hechizos_con_huecos(pj: PersonajeData = null) -> Array:
	var p: PersonajeData = pj if pj != null else Game.grupo.lider()
	return _set_hechizos(p).duplicate()


# LO QUE LLEVA PUESTO de verdad, sin los huecos. Para quien solo quiere saber CUALES lleva y le da
# igual donde (contar, listar en combate, validar). Si te importa el ORDEN, usa hechizos_con_huecos.
func hechizos_equipados(pj: PersonajeData = null) -> Array:
	var p: PersonajeData = pj if pj != null else Game.grupo.lider()
	var out: Array = []
	for s in _set_hechizos(p):
		if s != null:
			out.append(s)
	return out


func hechizos_llenos(pj: PersonajeData = null) -> bool:
	var p: PersonajeData = pj if pj != null else Game.grupo.lider()
	return not _set_hechizos(p).has(null)


# TODO lo que este personaje SABE lanzar, lleve puesto lo que lleve. Sin tope: aprender es para
# siempre y un grimorio caro no se puede quedar sin abrir por no tener hueco.
#
# Migra al vuelo las partidas anteriores al reparto (ver PersonajeData.hechizos_aprendidos): antes
# 'equipped_spells' era la lista UNICA, asi que lo que hubiera ahi es justo lo que se sabia. Se
# repara aqui y no en un paso de carga aparte porque por aqui pasan TODOS los caminos -- el save
# propio, la ficha que llega por red y el personaje reclutado -- y con un solo sitio no hay forma
# de que a alguno se le olvide.
func hechizos_sabidos(pj: PersonajeData = null) -> Array:
	var p: PersonajeData = pj if pj != null else Game.grupo.lider()
	# EL HECHIZO DEL ARMA SE SALTA LAS DOS MIGRACIONES DE ABAJO, y es la parte delicada de todo el
	# asunto: va EQUIPADO SIN ESTAR APRENDIDO, que es un estado que antes no existia. Las dos
	# migraciones dan por hecho lo contrario ("si lo llevas puesto, es que te lo sabes") y apuntarian
	# el prestado como sabido en la primera lectura. A partir de ahi ya no se perderia al soltar el
	# baston -- lo contrario de lo que tiene que pasar -- y como 'sabidos' es lo UNICO que se guarda
	# (ver d.hechizos_aprendidos en el volcado del save), se quedaria ahi para siempre.
	# Son DOS bucles y hay que saltarlo en LOS DOS: saltarlo solo en el segundo no sirve de nada,
	# porque el primero se dispara justo en el caso que importa (mago recien hecho, sin nada
	# aprendido todavia).
	var prestado: SpellData = hechizo_del_arma(p)
	if p.hechizos_aprendidos.is_empty() and not p.equipped_spells.is_empty():
		# Sin los huecos: desde que el set de magias los guarda (ver _set_hechizos), copiarlo tal cual
		# metia nulls en la lista de SABIDOS, y eso es una magia fantasma en todas las pantallas.
		for s0 in p.equipped_spells:
			if s0 != null and s0 != prestado:
				p.hechizos_aprendidos.append(s0)
	# Y al reves: un equipado que no figure como sabido (una ficha a medio migrar) se apunta. Un
	# hechizo que puedes lanzar y que la pantalla no lista es peor que uno de mas.
	for s in p.equipped_spells:
		if s != null and s != prestado and not p.hechizos_aprendidos.has(s):
			p.hechizos_aprendidos.append(s)
	return p.hechizos_aprendidos


# EL HECHIZO QUE TE PRESTA EL ARMA, o null. El baston lo lleva en la principal y la varita en la
# secundaria; no pueden coincidir (el baston es de dos manos), pero si alguna vez coincidieran manda
# la principal.
func hechizo_del_arma(pj: PersonajeData = null) -> SpellData:
	var p: PersonajeData = pj if pj != null else Game.grupo.lider()
	var main = p.equipped_main
	if main is WeaponData and main.hechizo_base != null:
		return main.hechizo_base
	var off = p.equipped_off
	if off is WandData and off.hechizo_base != null:
		return off.hechizo_base
	return null


# LO QUE PUEDES LANZAR AHORA MISMO: lo aprendido MAS lo que te presta el arma. Es lo que hay que
# mirar para equipar, para colocar y para pintar la lista; 'hechizos_sabidos' es lo que has
# aprendido DE VERDAD y es lo unico que se guarda.
#
# Estan separadas justo por eso: mezclarlas hacia que el prestado acabara en el save.
func hechizos_disponibles(pj: PersonajeData = null) -> Array:
	var p: PersonajeData = pj if pj != null else Game.grupo.lider()
	var out: Array = hechizos_sabidos(p).duplicate()
	var prestado: SpellData = hechizo_del_arma(p)
	if prestado != null and not out.has(prestado):
		out.append(prestado)
	return out


# Ajusta el kit de magias al CAMBIAR DE ARMA. Recibe el hechizo que se prestaba ANTES del cambio
# porque hacen falta los dos lados y, una vez cambiada el arma, el de antes ya no hay quien lo sepa.
#
#   - EL DE ANTES SALE de su ranura, si ya no lo presta nadie y no lo has aprendido. Y tiene que
#     salir AQUI, no en el saneado de _set_hechizos: para cuando llega alli, el arma ya no lo presta
#     y un hechizo puesto-pero-no-sabido es indistinguible de una ficha a medio migrar, asi que la
#     reparacion de hechizos_sabidos lo "arregla" APRENDIENDOLO -- y entonces ya no se pierde nunca
#     y ademas se cuela en el save. Es exactamente el fallo que cazo dev_magia_arma.
#   - EL DE AHORA ENTRA en el primer hueco libre, y solo por aqui: metido en _set_hechizos se
#     reinyectaria en cada lectura y no habria forma de quitarlo a mano.
func _sincronizar_hechizo_del_arma(p: PersonajeData, antes: SpellData) -> void:
	var ahora: SpellData = hechizo_del_arma(p)
	if antes != null and antes != ahora and not p.hechizos_aprendidos.has(antes):
		var i: int = p.equipped_spells.find(antes)
		if i >= 0:
			p.equipped_spells[i] = null   # deja el hueco en su sitio; las demas no se mueven
	if ahora == null:
		return
	var crudo: Array = _set_hechizos(p)
	if crudo.has(ahora):
		return
	var hueco: int = crudo.find(null)
	if hueco >= 0:
		crudo[hueco] = ahora


# APRENDER: entra en la lista de sabidos y, si hay hueco, se equipa solo. Lo segundo es para que
# leer un grimorio siga sintiendose igual que siempre mientras te caben; con la cabeza llena se
# aprende igual y ya lo colocaras tu.
# Devuelve false solo si ya te lo sabias.
func aprender_hechizo(spell: SpellData, pj: PersonajeData = null) -> bool:
	var p: PersonajeData = pj if pj != null else Game.grupo.lider()
	if spell == null or hechizos_sabidos(p).has(spell):
		return false
	p.hechizos_aprendidos.append(spell)
	equipar_hechizo(spell, p)   # si hay hueco entra solo; si no, se queda sabido y ya lo colocara
	return true


# EQUIPAR uno que ya te sabes, en el PRIMER hueco libre (igual que equipar_habilidad: el boton
# "Poner" no elige sitio; para eso esta el arrastre, que llama a colocar_hechizo).
# false si no te lo sabes, si ya lo llevas o si no te queda ningun hueco.
func equipar_hechizo(spell: SpellData, pj: PersonajeData = null) -> bool:
	var p: PersonajeData = pj if pj != null else Game.grupo.lider()
	if spell == null:
		return false
	if not hechizos_disponibles(p).has(spell):
		return false
	var crudo: Array = _set_hechizos(p)
	if crudo.has(spell):
		return false
	var hueco: int = crudo.find(null)
	if hueco < 0:
		return false
	crudo[hueco] = spell
	return true


# CONCEDER UN HECHIZO Y PONERSELO, que es lo que hace la casilla del panel de DEBUG. Devuelve si
# ha acabado PUESTO.
#
# Vive aqui y no dentro del panel porque lo llaman dos sitios (el panel y su visor), y una copia por
# sitio es la receta para que la prueba siga pasando mientras el panel se rompe.
#
# Las dos cosas que hace falta saber para escribirlo bien:
#   - equipar_hechizo corta en seco si el hechizo no esta entre los DISPONIBLES. Marcar la casilla de
#     uno sin aprender no hacia NADA; solo se dejaban poner y quitar los que ya te sabias.
#   - aprender_hechizo YA LO COLOCA si habia hueco, y entonces equipar_hechizo devuelve false por
#     "ya lo llevas". Por eso se mira el ESTADO FINAL y no lo que devuelve nadie: fiarse de ese
#     false desmarcaba la casilla de un hechizo que si habia entrado.
func conceder_y_equipar_hechizo(spell: SpellData, pj: PersonajeData = null) -> bool:
	var p: PersonajeData = pj if pj != null else Game.grupo.lider()
	if spell == null:
		return false
	if not hechizos_sabidos(p).has(spell):
		aprender_hechizo(spell, p)
	if not hechizos_con_huecos(p).has(spell):
		equipar_hechizo(spell, p)
	return hechizos_con_huecos(p).has(spell)


# QUITARLO DE LAS MANOS, que no es olvidarlo: sigue en la lista de sabidos y se puede volver a
# poner cuando quieras. Deja el hueco VACIO en su sitio: las otras magias no se mueven por esto
# (antes el erase() las corria todas una posicion hacia delante).
func quitar_hechizo(spell: SpellData, pj: PersonajeData = null) -> void:
	var p: PersonajeData = pj if pj != null else Game.grupo.lider()
	var crudo: Array = _set_hechizos(p)
	var i: int = crudo.find(spell)
	if i >= 0:
		crudo[i] = null


# ============================================================
#  HABILIDADES de arma: saber, equipar y el tope de 4
# ------------------------------------------------------------
# El arma sigue siendo la fuente de verdad del POOL (WeaponData/ShieldData/WandData.habilidades):
# es lo que tu equipo te DEJA hacer. Encima van dos filtros que son la parte de juego:
#   1. lo que SABES  -> ab.inicial o esta en pj.habilidades_aprendidas (te lo enseña el maestro)
#   2. lo que LLEVAS -> como mucho MAX_HABILIDADES, guardado POR TIPO DE ARMA
# Sin el tope, un arma con 6 habilidades te las daba las 6 y no habia nada que elegir.
# ============================================================

# Cuantas caben en la barra a la vez. Bajo a proposito: con 4 huecos, meter la utilitaria de
# turno (Provocacion, En guardia) te cuesta un hueco de daño. Ese es todo el juego.
const MAX_HABILIDADES := 4

# LAS HABILIDADES QUE APORTA UNA PIEZA, leidas de su PLANTILLA y no de la copia.
#
# Un item equipado es base.duplicate() (ver crear_item), y al guardar la partida esa copia se graba
# DENTRO del .tres del save como sub-recurso: con su lista `habilidades` congelada tal y como estaba
# el dia que se compro el arma. Cuando se le cuelgan habilidades NUEVAS a una plantilla, las armas
# que ya existian en los guardados no se enteran: el lider veia DOS tecnicas de bastón mientras la
# pestaña Aprender le enseñaba las cinco (esa lee las plantillas de CatalogoEquipo, no la copia), y
# el arma recien comprada de un compañero si las traia todas. No era un bug de multi ni de lider:
# era arma vieja contra arma nueva.
#
# La plantilla se resuelve con ruta_base_de, que ademas REPARA la meta de las piezas antiguas por
# nombre. Si no hay forma de saber de que plantilla salio, se cae a la lista de la copia: peor que
# nada no es.
var _cache_habs_plantilla: Dictionary = {}   # ruta -> Array de AbilityData

func habilidades_de_item(it: Resource) -> Array:
	if it == null:
		return []
	var ruta: String = Game.plantillas_item.ruta_base_de(it)
	if ruta == "":
		return it.get("habilidades") if "habilidades" in it else []
	if not _cache_habs_plantilla.has(ruta):
		var base: Resource = load(ruta)
		_cache_habs_plantilla[ruta] = base.get("habilidades") if base != null and "habilidades" in base \
			else (it.get("habilidades") if "habilidades" in it else [])
	return _cache_habs_plantilla[ruta]


# El POOL: todo lo que aporta el equipo que lleva puesto, sepa usarlo o no. Es el bucle que
# antes vivia dentro de _aplicar_loadout; se saco aqui porque ahora lo miran tambien el menu
# del maestro y habilidades_equipadas.
func pool_habilidades(pj: PersonajeData = null) -> Array:
	var p: PersonajeData = pj if pj != null else Game.grupo.lider()
	var pool: Array = []
	var tiene_escudo: bool = p.equipped_off is ShieldData
	# Mano secundaria LIBRE = vacia o con varita (WandData no pesa ni estorba el movimiento).
	var off_libre: bool = p.equipped_off == null or p.equipped_off is WandData
	for it in [p.equipped_main, p.equipped_off]:
		if it is WeaponData or it is ShieldData or it is WandData:
			for ab in habilidades_de_item(it):
				if ab == null or pool.has(ab):
					continue
				# Tecnicas de arma+escudo: solo si llevas escudo (ej: Guardia rota), y de los tamaños que pida
				# (26/11: el Avance cubierto del estoque, solo con rodela; ver AbilityData.escudos_tamanos).
				if ab.requiere_escudo and not (tiene_escudo and ab.vale_con_escudo(p.equipped_off)):
					continue
				# Tecnicas de una mano libre: solo con la otra mano vacia o con varita
				# (ej: el estoque, "En guardia" / contraataque de duelo), o con el escudo que admita (En guardia, rodela).
				if ab.requiere_off_libre and not off_libre and not (tiene_escudo and ab.vale_con_escudo(p.equipped_off)):
					continue
				pool.append(ab)
	# LAS QUE SE TAPAN (26/11): si sale una que sustituye a otra, esa otra no (En guardia con rodela -> sin Postura de rodela).
	var tapadas: Array = []
	for ab in pool:
		for s in (ab as AbilityData).sustituye:
			if s != null:
				tapadas.append(s)
	if not tapadas.is_empty():
		pool = pool.filter(func(ab): return not tapadas.has(ab))
	return pool


# Con cuantas MANOS la usaria este personaje: 2 solo si las DOS armas la traen (daga+daga), que es
# como el dual sube golpes y coste. Es la version FUERA de combate de Combatant.ability_manos, para
# que el menu del maestro pueda enseñar el mismo resumen() que veras luego en la pelea.
func manos_de(ab: AbilityData, pj: PersonajeData = null) -> int:
	var p: PersonajeData = pj if pj != null else Game.grupo.lider()
	if ab == null:
		return 1
	# Por la PLANTILLA de cada arma, no por la copia guardada (ver habilidades_de_item): con la copia,
	# una habilidad nueva a dos dagas no se detectaba como dual y salia con los numeros de una mano.
	if p.equipped_main is WeaponData and habilidades_de_item(p.equipped_main).has(ab) \
			and p.equipped_off is WeaponData and habilidades_de_item(p.equipped_off).has(ab):
		return 2
	return 1


# El TIER del arma con la que la usaria (1 si ahora no lleva una que se la de): lo pide el texto del Filo emponzoñado.
func tier_de(ab: AbilityData, pj: PersonajeData = null) -> int:
	var p: PersonajeData = pj if pj != null else Game.grupo.lider()
	if p == null or not (p.equipped_main is WeaponData) or not habilidades_de_item(p.equipped_main).has(ab):
		return 1
	return maxi(1, Game.desgaste.equip_tier("main", p))


# ¿Sabe usarla? Las `inicial` vienen con el arma; el resto hay que pagarlas.
func habilidad_desbloqueada(ab: AbilityData, pj: PersonajeData = null) -> bool:
	if ab == null:
		return false
	if ab.inicial:
		return true
	var p: PersonajeData = pj if pj != null else Game.grupo.lider()
	return p.habilidades_aprendidas.has(ab)


# Se la enseña el maestro del pueblo. Cobra AQUI (mismo patron que fichar_en_taberna): si no
# llega el dinero no se cobra nada y no se aprende nada.
#
# Y SE LA PONE SOLA si lleva el arma que la da y le queda hueco. Es lo mismo que hace un grimorio
# con las magias, y hace falta desde que el maestro dejo de tener pestaña de equipar: pagar 320
# monedas por una tecnica y que no aparezca en ningun sitio se lee como que se ha perdido. Si no
# cabe (los cuatro huecos llenos) o no lleva esa arma, se queda sabida y la coloca en su ficha:
# el tope es lo que obliga a elegir, y eso no se toca.
func aprender_habilidad(ab: AbilityData, pj: PersonajeData = null) -> bool:
	var p: PersonajeData = pj if pj != null else Game.grupo.lider()
	if ab == null or habilidad_desbloqueada(ab, p):
		return false
	if not Game.tienda.gastar(ab.precio):
		return false
	p.habilidades_aprendidas.append(ab)
	equipar_habilidad(ab, p)   # solo entra si su equipo la da y hay hueco; si no, no hace nada
	print("[maestro] %s aprende %s por %d monedas." % [p.nombre, ab.nombre, ab.precio])
	return true


# LOS ARBOLES (22/11, memoria rangos-magias-y-habilidades): COGER UN NODO del arbol de una habilidad o magia. Pide lo
# que diga el nodo (Mejoras.motivo_no: los anteriores, la rama que cierra, nivel, dominio y oro) y cobra el oro.
# Devuelve "" si lo coge, o por que no (para la pantalla). Lo de antes no se pierde: el nodo se SUMA.
func coger_nodo(base: Resource, id: StringName, pj: PersonajeData = null) -> String:
	var p: PersonajeData = pj if pj != null else Game.grupo.lider()
	if base == null:
		return "no hay habilidad"
	var motivo: String = Mejoras.motivo_no(p, base, id, int(p.level), Game.money)
	if motivo != "":
		return motivo
	var n: Resource = Mejoras.nodo(base, id)
	if not Game.tienda.gastar(int(n.oro)):
		return "pide %d de oro" % int(n.oro)
	var ruta: String = String(base.resource_path)
	var cogidos: Array = (p.nodos_elegidos.get(ruta, []) as Array).duplicate()
	cogidos.append(String(id))
	p.nodos_elegidos[ruta] = cogidos
	print("[arbol] %s coge '%s' en %s por %d monedas." % [p.nombre, n.nombre, base.get("nombre"), int(n.oro)])
	return ""


# EL INTERRUPTOR que pidio el jefe: llevar una habilidad o magia a la pelea SIN sus mejoras (la ficha tal cual).
func poner_sin_mejoras(base: Resource, sin: bool, pj: PersonajeData = null) -> void:
	var p: PersonajeData = pj if pj != null else Game.grupo.lider()
	if base == null:
		return
	if sin:
		p.sin_mejoras[String(base.resource_path)] = true
	else:
		p.sin_mejoras.erase(String(base.resource_path))


# ------------------------------------------------------------------------------------------------
# EL ARBOL DEL BASICO (23/11, ver basico_arbol.gd y PersonajeData.basico_arbol)
# ------------------------------------------------------------------------------------------------
# Lo que lleva un personaje en el basico de un TIPO de arma: {"pasos": n, "fac": {id: rango}} (vacio = nada).
func basico_de(tipo: int, pj: PersonajeData = null) -> Dictionary:
	var p: PersonajeData = pj if pj != null else Game.grupo.lider()
	var d = (p.basico_arbol as Dictionary).get(str(tipo))
	return d if d is Dictionary else {"pasos": 0, "fac": {}}


# COMPRAR EL PASO SIGUIENTE de la linea del basico de ese tipo de arma. "" si lo compra; si no, por que.
func comprar_paso_basico(tipo: int, pj: PersonajeData = null) -> String:
	var p: PersonajeData = pj if pj != null else Game.grupo.lider()
	if tipo == WeaponData.Tipo.PUNOS:
		return "los puños no tienen árbol"
	var d: Dictionary = basico_de(tipo, p).duplicate(true)
	var pasos: int = int(d.get("pasos", 0))
	# El del piso 12 no se compra aqui: es el nodo de facultad que se elige en el arbol (comprar_nodo_basico).
	if pasos % 3 == 2:
		return "el del piso 12 se elige en el árbol"
	var motivo: String = BasicoArbol.motivo_no_paso(pasos, int(p.level), int(p.piso_hondo), Game.money)
	if motivo != "":
		return motivo
	var oro: int = BasicoArbol.oro_paso(pasos)
	if not Game.tienda.gastar(oro):
		return "pide %d de oro" % oro
	d["pasos"] = pasos + 1
	if not d.has("fac"):
		d["fac"] = {}
	p.basico_arbol[str(tipo)] = d
	print("[arbol] %s compra el paso %d del basico (%s) por %d monedas." % [p.nombre, pasos + 1, str(tipo), oro])
	return ""


# COGER UN NODO DEL ARBOL DEL BASICO: el paso del piso 12 de ese nivel con su facultad (nueva o +1 rango). "" si lo coge.
func comprar_nodo_basico(tipo: int, col: int, id: String, pj: PersonajeData = null) -> String:
	var p: PersonajeData = pj if pj != null else Game.grupo.lider()
	var d: Dictionary = basico_de(tipo, p)
	var motivo: String = BasicoArbol.motivo_no_nodo(tipo, d, col, id, int(p.level), int(p.piso_hondo), Game.money)
	if motivo != "":
		return motivo
	var oro: int = BasicoArbol.oro_paso(col * 3 + 2)
	if not Game.tienda.gastar(oro):
		return "pide %d de oro" % oro
	p.basico_arbol[str(tipo)] = BasicoArbol.con_nodo(d, id, BasicoArbol.es_escudo(tipo))
	print("[arbol] %s coge %s en el nivel %d del basico (%s) por %d monedas." % [p.nombre, id, col + 2, str(tipo), oro])
	return ""


# PONER UN PUNTO DE FACULTAD (una nueva al rango 1, o +1 rango). "" si lo pone; si no, por que. No cuesta oro: el
# punto ya lo pago el paso del piso 12.
func poner_facultad_basico(tipo: int, id: String, pj: PersonajeData = null) -> String:
	var p: PersonajeData = pj if pj != null else Game.grupo.lider()
	var d: Dictionary = basico_de(tipo, p).duplicate(true)
	var motivo: String = BasicoArbol.motivo_no_facultad(tipo, d, id)
	if motivo != "":
		return motivo
	var fac: Dictionary = d.get("fac", {})
	fac[id] = int(fac.get(id, 0)) + 1
	d["fac"] = fac
	p.basico_arbol[str(tipo)] = d
	print("[arbol] %s pone un punto en %s (rango %d)." % [p.nombre, id, int(fac[id])])
	return ""


# LA LINEA SIN FACULTADES de la varita ("varita") o de un escudo ("escudo_<tamaño>"): un paso por nivel, en su piso 12.
func linea_extra(clave: String, pj: PersonajeData = null) -> int:
	var p: PersonajeData = pj if pj != null else Game.grupo.lider()
	return int((p.basico_lineas as Dictionary).get(clave, 0))


func comprar_linea_extra(clave: String, pj: PersonajeData = null) -> String:
	var p: PersonajeData = pj if pj != null else Game.grupo.lider()
	var n: int = linea_extra(clave, p)
	# El paso 'n' de esta linea es el del piso 12 del nivel n+1: el mismo requisito que un paso de piso 12.
	var motivo: String = BasicoArbol.motivo_no_paso(n * 3 + 2, int(p.level), int(p.piso_hondo), Game.money)
	if motivo != "":
		return motivo
	var oro: int = BasicoArbol.oro_paso(n * 3 + 2)
	if not Game.tienda.gastar(oro):
		return "pide %d de oro" % oro
	p.basico_lineas[clave] = n + 1
	return ""


# La clave del set: el TIPO del arma principal (los puños incluidos, que tambien son un tipo).
# Deliberadamente NO es el arma concreta: por eso la misma espada a otro tier o mejorada te
# conserva el set, y cambiar a un arma distinta te pone el de esa.
func clave_loadout(pj: PersonajeData = null) -> int:
	var p: PersonajeData = pj if pj != null else Game.grupo.lider()
	return int(Game.numeros_jugador.arma_main(p).tipo)


# El set GUARDADO de la clave actual, saneado y con los huecos explicitos. MAX_HABILIDADES
# posiciones, cada una con una habilidad o con null. Lo llama todo lo demas; el de fuera es
# habilidades_equipadas(), que devuelve lo mismo sin los huecos.
#
# El null es lo que distingue los dos tipos de hueco, y sin esa distincion el sistema no funciona:
#   - el que haces TU al quitar una habilidad -> se queda vacio y NO se rellena. Si se rellenara,
#     quitar algo no serviria de nada (la siguiente lectura te la volvia a meter).
#   - el que aparece SOLO porque lo que habia ahi ya no vale (soltaste el escudo, o cambiaste de
#     escudo pequeño a grande, que traen habilidades distintas) -> se rellena con lo primero del
#     pool que no lleves, para no dejarte un hueco muerto que tu no has pedido.
# Y una clave que aun NO EXISTE (arma que no habias tocado) llega vacia y se llena entera: eso es
# lo que hace que cambiar de arma "te ponga las suyas" sin escribir ni una linea de reseteo.
func _set_guardado(p: PersonajeData) -> Array:
	var pool: Array = pool_habilidades(p)
	var clave: int = clave_loadout(p)
	# El array guardado mide SIEMPRE MAX_HABILIDADES, huecos incluidos. Que midiera lo que llevas
	# puesto parece mas limpio pero rompe el sistema: si te quitas la ultima, el hueco desaparece
	# del array en vez de quedarse, y al releer no hay forma de saber que estaba vacio a proposito
	# -> se autorrellenaba con la que acababas de quitar.
	var crudo: Array = []
	crudo.resize(MAX_HABILIDADES)
	if not p.loadout_habilidades.has(clave):
		# Arma que este personaje no habia tocado nunca: se le ponen las suyas y listo. Este es
		# TODO el "cambiar de arma te cambia las habilidades": no hay codigo de reseteo.
		var i: int = 0
		for ab in pool:
			if i >= MAX_HABILIDADES:
				break
			if habilidad_desbloqueada(ab, p):
				crudo[i] = ab
				i += 1
		p.loadout_habilidades[clave] = crudo
		return crudo

	var guardado: Array = p.loadout_habilidades[clave]
	# Primero, lo que sigue valiendo se queda donde estaba.
	for i in mini(guardado.size(), MAX_HABILIDADES):
		var ab = guardado[i]
		if ab != null and pool.has(ab) and not crudo.has(ab) and habilidad_desbloqueada(ab, p):
			crudo[i] = ab
	# Y ahora los huecos, que NO son todos iguales:
	#   - lo que habia ahi y ya no vale (soltaste el escudo, cambiaste de escudo pequeño a grande,
	#     vendiste el arma) -> se sustituye por lo primero del pool que no lleves, para no dejarte
	#     un hueco muerto que tu no has pedido.
	#   - un null que estaba GUARDADO es un hueco TUYO y se respeta: si se rellenara, quitar una
	#     habilidad no serviria de nada.
	for i in MAX_HABILIDADES:
		if crudo[i] != null:
			continue
		if i < guardado.size() and guardado[i] == null:
			continue
		for ab in pool:
			if not crudo.has(ab) and habilidad_desbloqueada(ab, p):
				crudo[i] = ab
				break
	p.loadout_habilidades[clave] = crudo
	return crudo


# EL SET CON LOS HUECOS: MAX_HABILIDADES posiciones, con null donde no llevas nada. Es lo mismo que
# _set_guardado, expuesto para quien SI necesita el indice del hueco.
#
# Lo necesitan los tres sitios donde el orden es el producto, no un detalle: el gestor (donde
# arrastras), el menu del maestro y el submenu de habilidades del combate. Todos leian
# habilidades_equipadas(), que compacta, y entonces el hueco 2 se pintaba en el 1 -- con el agravante
# de que el gestor usa la posicion VISUAL como indice al soltar, asi que arrastrar apuntaba mal.
#
# Se devuelve una copia: el array de dentro es el que vive en loadout_habilidades y lo tocan
# equipar/desequipar/colocar_habilidad. Que un lector lo modifique sin querer seria un cambio de
# equipo fantasma.
func habilidades_con_huecos(pj: PersonajeData = null) -> Array:
	var p: PersonajeData = pj if pj != null else Game.grupo.lider()
	return _set_guardado(p).duplicate()


# LO QUE LLEVA PUESTO de verdad, sin los huecos. Para quien solo quiere saber QUE llevas y le da
# igual donde (contar, buscar, validar). Si te importa el ORDEN, usa habilidades_con_huecos.
func habilidades_equipadas(pj: PersonajeData = null) -> Array:
	var p: PersonajeData = pj if pj != null else Game.grupo.lider()
	var out: Array = []
	for ab in _set_guardado(p):
		if ab != null:
			out.append(ab)
	return out


func habilidades_llenas(pj: PersonajeData = null) -> bool:
	return habilidades_equipadas(pj).size() >= MAX_HABILIDADES


# Mete una en el primer hueco libre. false si no la sabe, si su arma no la da, si ya la lleva
# o si no hay hueco (hay que quitar otra antes: el tope es el que obliga a elegir).
func equipar_habilidad(ab: AbilityData, pj: PersonajeData = null) -> bool:
	var p: PersonajeData = pj if pj != null else Game.grupo.lider()
	var crudo: Array = _set_guardado(p)   # sanea y deja el dict al dia
	if ab == null or crudo.has(ab):
		return false
	if not habilidad_desbloqueada(ab, p) or not pool_habilidades(p).has(ab):
		return false
	var hueco: int = crudo.find(null)
	if hueco < 0:
		return false   # sin huecos: hay que quitar una antes
	crudo[hueco] = ab
	p.loadout_habilidades[clave_loadout(p)] = crudo
	return true


# La saca de la barra dejando el hueco VACIO (null), que es lo que impide que se autorrellene.
func desequipar_habilidad(ab: AbilityData, pj: PersonajeData = null) -> void:
	var p: PersonajeData = pj if pj != null else Game.grupo.lider()
	var crudo: Array = _set_guardado(p)
	var i: int = crudo.find(ab)
	if i >= 0:
		crudo[i] = null
	p.loadout_habilidades[clave_loadout(p)] = crudo


# ============================================================
#  COLOCAR EN UN HUECO CONCRETO (arrastrar y soltar)
#  equipar_habilidad() mete en el PRIMER hueco libre, que es lo que quiere un boton "Poner". Al
#  arrastrar, en cambio, el jugador esta eligiendo EL SITIO: el orden de los cuatro es suyo y es
#  parte de como se juega (el hueco 1 es el que tienes mas a mano en combate).
# ============================================================

# Deja 'ab' en el hueco 'hueco'. Lo que hubiera ahi se va (se queda sabido, pero sin poner), y si
# 'ab' ya estaba en OTRO hueco, los dos se INTERCAMBIAN -- que es lo que espera quien arrastra una
# encima de otra: cambiarlas de sitio, no perder una.
func colocar_habilidad(ab: AbilityData, hueco: int, pj: PersonajeData = null) -> bool:
	var p: PersonajeData = pj if pj != null else Game.grupo.lider()
	if ab == null or hueco < 0 or hueco >= MAX_HABILIDADES:
		return false
	if not habilidad_desbloqueada(ab, p) or not pool_habilidades(p).has(ab):
		return false
	var crudo: Array = _set_guardado(p)
	var antes: int = crudo.find(ab)
	var desplazada = crudo[hueco]
	crudo[hueco] = ab
	if antes >= 0 and antes != hueco:
		crudo[antes] = desplazada   # venia de otro hueco: se cruzan
	p.loadout_habilidades[clave_loadout(p)] = crudo
	return true


# Deja 's' en la ranura 'pos'. Es el gemelo exacto de colocar_habilidad, y por el mismo motivo:
# quien arrastra esta eligiendo EL SITIO. Lo que hubiera ahi se va (se queda sabido, sin poner), y
# si 's' ya estaba en OTRA ranura, las dos se INTERCAMBIAN.
#
# Antes esto no podia cumplirse: equipped_spells era compacta, asi que "ponlo en la 4" con tres
# ranuras vacias delante acababa en un append() y el hechizo salia en la 1.
func colocar_hechizo(s: SpellData, pos: int, pj: PersonajeData = null) -> bool:
	var p: PersonajeData = pj if pj != null else Game.grupo.lider()
	if s == null or pos < 0 or pos >= MAX_HECHIZOS:
		return false
	if not hechizos_disponibles(p).has(s):
		return false
	var crudo: Array = _set_hechizos(p)
	var antes: int = crudo.find(s)
	var desplazado = crudo[pos]
	crudo[pos] = s
	if antes >= 0 and antes != pos:
		crudo[antes] = desplazado   # venia de otra ranura: se cruzan
	return true
