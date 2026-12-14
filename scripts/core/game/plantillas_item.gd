# ============================================================
# LAS RUTAS DE LAS PLANTILLAS: de una pieza a su .tres, y el catalogo
# ============================================================
extends Node


# Lista para el panel de debug (añadir pociones al inventario).
var _dev_consumables: Array[String] = [
	"res://resources/consumables/pocion_menor.tres",
	"res://resources/consumables/pocion_menor_1.tres",
	"res://resources/consumables/pocion_menor_2.tres",
	"res://resources/consumables/pocion_mana_menor.tres",
	"res://resources/consumables/pocion_mana_menor_1.tres",
	"res://resources/consumables/pocion_mana_menor_2.tres",
]


# --- LA RUTA DE LA PLANTILLA de una pieza -----------------------------------------------------
#
# Un item es base.duplicate(), y la copia PIERDE su resource_path: por eso crear_item apunta la ruta
# de su plantilla en meta["ruta_base"]. Pero eso se añadio con el cofre compartido (hito 4), asi que
# TODO el equipo forjado o comprado antes se quedo sin ella — y sin ruta no se puede reconstruir en
# otra maquina: el que se unia a una pelea entraba DESNUDO y peleaba con los puños.
#
# Se recupera atando la pieza a su plantilla por el NOMBRE (la copia conserva todos sus campos), y
# se apunta en la meta: asi la pieza queda reparada para siempre (se guarda en el save) y no hay que
# volver a buscarla.
const _CARPETAS_PLANTILLAS := ["res://resources/weapons", "res://resources/shields",
	"res://resources/wands", "res://resources/backpacks", "res://resources/armor",
	"res://resources/tools"]

# MANIFIESTO de plantillas: la lista EXPLICITA de todas las piezas base del juego. Es la fuente de
# verdad en el .exe EXPORTADO, donde DirAccess NO enumera los recursos del .pck (devolvia "indice: 0"
# y por eso el arma de un compañero no viajaba y peleaba con los puños). load() por ruta SI funciona
# en el .pck, asi que basta con tener las rutas. En el EDITOR se contrasta con un escaneo real y se
# avisa si el manifiesto se ha quedado corto (al añadir una plantilla nueva hay que apuntarla aqui).
const _MANIFIESTO_PLANTILLAS := [
	"res://resources/weapons/baston.tres", "res://resources/weapons/daga.tres",
	"res://resources/weapons/espada_corta.tres", "res://resources/weapons/espada_larga.tres",
	"res://resources/weapons/estoque.tres", "res://resources/weapons/hacha_grande.tres",
	"res://resources/weapons/mandobles.tres", "res://resources/weapons/martillo_grande.tres",
	"res://resources/weapons/maza_peq.tres", "res://resources/weapons/punos.tres",
	"res://resources/weapons/arco.tres", "res://resources/weapons/ballesta.tres",
	"res://resources/shields/escudo_grande.tres", "res://resources/shields/escudo_normal.tres",
	"res://resources/shields/escudo_pequeno.tres",
	"res://resources/wands/varita.tres",
	"res://resources/backpacks/mochila_basica.tres",
	"res://resources/tools/pico_basico.tres", "res://resources/tools/hoz_basica.tres",
	"res://resources/tools/hacha_basica.tres",
	"res://resources/tools/cana_basica.tres", "res://resources/tools/cuchillo_basico.tres",
	"res://resources/tools/farolillo_basico.tres",
	"res://resources/armor/cuero_botas.tres", "res://resources/armor/cuero_casco.tres",
	"res://resources/armor/cuero_manos.tres", "res://resources/armor/cuero_pantalones.tres",
	"res://resources/armor/cuero_pecho.tres",
	"res://resources/armor/hierro_botas.tres", "res://resources/armor/hierro_casco.tres",
	"res://resources/armor/hierro_manos.tres", "res://resources/armor/hierro_pantalones.tres",
	"res://resources/armor/hierro_pecho.tres",
	"res://resources/armor/hierro_completo_botas.tres", "res://resources/armor/hierro_completo_casco.tres",
	"res://resources/armor/hierro_completo_manos.tres", "res://resources/armor/hierro_completo_pantalones.tres",
	"res://resources/armor/hierro_completo_pecho.tres",
	"res://resources/armor/placas_botas.tres", "res://resources/armor/placas_casco.tres",
	"res://resources/armor/placas_manos.tres", "res://resources/armor/placas_pantalones.tres",
	"res://resources/armor/placas_pecho.tres",
	# La TELA (08/10, fase 2 de los planes tras el playtest): sin apuntar no viajaba en el .exe.
	"res://resources/armor/tela_botas.tres", "res://resources/armor/tela_casco.tres",
	"res://resources/armor/tela_manos.tres", "res://resources/armor/tela_pantalones.tres",
	"res://resources/armor/tela_pecho.tres",
]
var _indice_plantillas: Dictionary = {}   # "clase|nombre" -> ruta (perezoso, ver _plantillas)


func _clave_plantilla(item: Resource) -> String:
	if item == null:
		return ""
	var clase: String = "ArmorData" if item is ArmorData else \
		("BackpackData" if item is BackpackData else \
		("ToolData" if item is ToolData else "WeaponData"))
	return "%s|%s" % [clase, str(item.get("nombre"))]


# Indice nombre -> ruta de TODAS las plantillas. Se monta una vez desde el MANIFIESTO (funciona en el
# .exe; ver arriba) y se cachea. En el editor, ademas, se contrasta con un escaneo real para cazar
# plantillas nuevas sin apuntar.
func _plantillas() -> Dictionary:
	if not _indice_plantillas.is_empty():
		return _indice_plantillas
	_indice_plantillas = _indexar_rutas(_MANIFIESTO_PLANTILLAS)
	print("[equipo] indice de plantillas: %d" % _indice_plantillas.size())
	if OS.has_feature("editor"):
		_avisar_manifiesto_corto()
	return _indice_plantillas


# Construye el indice "clase|nombre" -> ruta cargando cada ruta de la lista. Los nombres repetidos se
# descartan (dos plantillas con el mismo nombre: no hay forma de adivinar cual). .tres o .res (al
# exportar "convertir texto a binario" cambia la extension).
func _indexar_rutas(rutas: Array) -> Dictionary:
	var out: Dictionary = {}
	var repetidas: Dictionary = {}
	for ruta in rutas:
		var res: Resource = load(ruta)
		if res == null:
			continue
		var clave: String = _clave_plantilla(res)
		if clave.ends_with("|"):
			continue   # sin nombre: no hay por donde atarla
		if out.has(clave):
			repetidas[clave] = true
			continue
		out[clave] = ruta
	for clave in repetidas:
		out.erase(clave)
	return out


# SOLO EDITOR: compara el manifiesto con un escaneo real de las carpetas y avisa de las plantillas
# que existen pero no estan en la lista (habria que apuntarlas, o en el .exe no viajarian).
func _avisar_manifiesto_corto() -> void:
	var faltan: Array = []
	for carpeta in _CARPETAS_PLANTILLAS:
		var dir := DirAccess.open(carpeta)
		if dir == null:
			continue
		for f in dir.get_files():
			if not (f.ends_with(".tres") or f.ends_with(".res")):
				continue
			var ruta: String = carpeta + "/" + f
			if not _MANIFIESTO_PLANTILLAS.has(ruta):
				faltan.append(ruta)
	if not faltan.is_empty():
		push_warning("[equipo] plantillas SIN apuntar en _MANIFIESTO_PLANTILLAS (no viajaran en el .exe): %s" % ", ".join(faltan))


# ¿Esa ruta apunta a una PLANTILLA de verdad? Tiene que ser un fichero propio del juego:
#   - bajo res:// (una pieza guardada en user:// es de una PARTIDA, no una plantilla);
#   - y SIN "::", que marca un SUB-RECURSO dentro de otro fichero.
# Esta comprobacion es el corazon del arreglo: una pieza equipada que viene de un save es un
# sub-recurso suyo, asi que Godot le pone resource_path = "user://saves/slot_N.tres::Resource_xxx".
# Dar eso por bueno mandaba por la red la ruta DEL GUARDADO: al otro lado no cargaba nada, el doble
# entraba sin arma y peleaba con los puños... sin un solo error por consola.
func _ruta_plantilla_valida(r: String) -> bool:
	return r != "" and r.begins_with("res://") and not r.contains("::")


# ============================================================
#  MANIFIESTOS de contenido escaneable (mismo problema y misma solucion que
#  _MANIFIESTO_PLANTILLAS, ver arriba): DirAccess NO enumera los recursos del .pck, asi que en el
#  .exe EXPORTADO cualquier lista construida escaneando una carpeta de res:// sale VACIA. Y aunque
#  enumerase, al exportar los .tres se convierten a binario y aparecen como .res + .tres.remap, con
#  lo que el filtro por extension fallaria igual. load() por ruta SI funciona en el .pck.
#
#  Lo sufrian tres herramientas de dev: el colocador de materiales de la arena (en el .exe no salia
#  NINGUNO), el panel de debug y dev_curva_drops. Y el colocador de ENEMIGOS ni siquiera escaneaba:
#  tenia 4 bichos escritos a mano de los 20 que hay.
#
#  Al añadir un material o un enemigo nuevo hay que apuntarlo aqui. En el EDITOR se contrasta con un
#  escaneo real y se avisa por consola si la lista se ha quedado corta.
# ------------------------------------------------------------
const _CARPETA_MATERIALES := "res://resources/materials"
const _MANIFIESTO_MATERIALES := [
	"res://resources/materials/aceite.tres", "res://resources/materials/acero.tres",
	"res://resources/materials/acero_espejo.tres", "res://resources/materials/acero_plegado.tres",
	"res://resources/materials/ajo.tres", "res://resources/materials/anguila_pozo.tres",
	"res://resources/materials/baba_abisal.tres",
	"res://resources/materials/baba_fuego.tres", "res://resources/materials/baba_profunda.tres",
	"res://resources/materials/baba_rey_slime.tres", "res://resources/materials/baba_slime.tres",
	"res://resources/materials/baba_venenosa.tres", "res://resources/materials/bagre_legamo.tres",
	"res://resources/materials/botin_ruinas_p1.tres", "res://resources/materials/botin_ruinas_p2.tres",
	"res://resources/materials/botin_ruinas_p3.tres", "res://resources/materials/botin_ruinas_p4.tres",
	"res://resources/materials/botin_ruinas_p5.tres", "res://resources/materials/botin_ruinas_p6.tres",
	"res://resources/materials/botin_ruinas_p7.tres", "res://resources/materials/botin_ruinas_p8.tres",
	"res://resources/materials/botin_ruinas_p9.tres", "res://resources/materials/botin_ruinas_p10.tres",
	"res://resources/materials/botin_ruinas_p11.tres", "res://resources/materials/botin_ruinas_p12.tres",
	"res://resources/materials/carbon_anillado.tres", "res://resources/materials/carbon_calcinada.tres",
	"res://resources/materials/carbon_duro.tres", "res://resources/materials/carbon_ferreo.tres",
	"res://resources/materials/carbon_latente.tres", "res://resources/materials/carbon_mineral.tres",
	"res://resources/materials/carbon_negro.tres", "res://resources/materials/carbon_petrificado.tres",
	"res://resources/materials/carbon_vegetal.tres", "res://resources/materials/carbon_veta.tres",
	"res://resources/materials/carne_bestia.tres", "res://resources/materials/carne_insecto.tres",
	"res://resources/materials/carne_jabali.tres", "res://resources/materials/carne_rata.tres",
	"res://resources/materials/cebolla.tres",
	"res://resources/materials/chapa_acero.tres",
	"res://resources/materials/chapa_acero_espejo.tres", "res://resources/materials/chapa_acero_plegado.tres",
	"res://resources/materials/chapa_cobre.tres", "res://resources/materials/chapa_cobre_profundo.tres",
	"res://resources/materials/chapa_cobre_veteado.tres", "res://resources/materials/chapa_hierro.tres",
	"res://resources/materials/chapa_hierro_negro.tres", "res://resources/materials/chapa_hierro_templado.tres",
	"res://resources/materials/cobre.tres", "res://resources/materials/cobre_profundo.tres",
	"res://resources/materials/cobre_veteado.tres", "res://resources/materials/correa_cuero.tres",
	"res://resources/materials/correa_reforzada.tres", "res://resources/materials/cuero_brunido.tres",
	"res://resources/materials/cuerda_cuero.tres", "res://resources/materials/cuerda_curada.tres",
	"res://resources/materials/cuerda_brunida.tres", "res://resources/materials/cuerda_reforzada.tres",
	"res://resources/materials/cuerda_endurecida.tres", "res://resources/materials/cuerda_placada.tres",
	"res://resources/materials/flecha_cobre.tres", "res://resources/materials/flecha_cobre_veteado.tres",
	"res://resources/materials/flecha_cobre_profundo.tres", "res://resources/materials/flecha_hierro.tres",
	"res://resources/materials/flecha_hierro_templado.tres", "res://resources/materials/flecha_hierro_negro.tres",
	"res://resources/materials/flecha_acero.tres", "res://resources/materials/flecha_acero_plegado.tres",
	"res://resources/materials/flecha_acero_espejo.tres", "res://resources/materials/virote_cobre.tres",
	"res://resources/materials/virote_cobre_veteado.tres", "res://resources/materials/virote_cobre_profundo.tres",
	"res://resources/materials/virote_hierro.tres", "res://resources/materials/virote_hierro_templado.tres",
	"res://resources/materials/virote_hierro_negro.tres", "res://resources/materials/virote_acero.tres",
	"res://resources/materials/virote_acero_plegado.tres", "res://resources/materials/virote_acero_espejo.tres",
	"res://resources/materials/cuero_curado.tres", "res://resources/materials/cuero_curtido.tres",
	"res://resources/materials/cuero_endurecido.tres", "res://resources/materials/cuero_placado.tres",
	"res://resources/materials/cuero_reforzado.tres", "res://resources/materials/cuero_simple.tres",
	"res://resources/materials/cuero_t3.tres", "res://resources/materials/curtido_brunido.tres",
	"res://resources/materials/curtido_curado.tres", "res://resources/materials/curtido_endurecido.tres",
	"res://resources/materials/curtido_placado.tres", "res://resources/materials/curtido_reforzado.tres",
	"res://resources/materials/espejo_abisal.tres",
	"res://resources/materials/esquirla_basalto.tres",
	"res://resources/materials/flor_de_sima.tres", "res://resources/materials/gobio_palido.tres",
	"res://resources/materials/hebillas_acero.tres",
	"res://resources/materials/hebillas_cobre.tres", "res://resources/materials/hebillas_hierro.tres",
	"res://resources/materials/hierba_palida.tres", "res://resources/materials/hierro.tres",
	"res://resources/materials/hierro_negro.tres", "res://resources/materials/hierro_templado.tres",
	"res://resources/materials/hongo_azufre.tres",
	"res://resources/materials/icor.tres", "res://resources/materials/lechuga.tres",
	"res://resources/materials/lingote_acero.tres",
	"res://resources/materials/lingote_acero_espejo.tres", "res://resources/materials/lingote_acero_plegado.tres",
	"res://resources/materials/lingote_cobre.tres", "res://resources/materials/lingote_cobre_profundo.tres",
	"res://resources/materials/lingote_cobre_veteado.tres", "res://resources/materials/lingote_hierro.tres",
	"res://resources/materials/lingote_hierro_negro.tres", "res://resources/materials/lingote_hierro_templado.tres",
	"res://resources/materials/liquen_abisal.tres", "res://resources/materials/lubina_mazmorra.tres",
	"res://resources/materials/madera_anillada.tres",
	"res://resources/materials/madera_calcinada.tres",
	"res://resources/materials/madera_comun.tres", "res://resources/materials/madera_de_veta.tres",
	"res://resources/materials/madera_dura.tres", "res://resources/materials/madera_ferrea.tres",
	"res://resources/materials/madera_latente.tres",
	"res://resources/materials/madera_negra.tres", "res://resources/materials/madera_petrificada.tres",
	"res://resources/materials/moho_simas.tres", "res://resources/materials/musgo_ciego.tres",
	"res://resources/materials/nucleo_aberracion.tres",
	"res://resources/materials/nucleo_arana.tres", "res://resources/materials/nucleo_bestia.tres",
	"res://resources/materials/nucleo_ciempies.tres", "res://resources/materials/nucleo_coloso.tres",
	"res://resources/materials/nucleo_escarabajo.tres", "res://resources/materials/nucleo_fuego.tres",
	"res://resources/materials/nucleo_gargola.tres", "res://resources/materials/nucleo_golem.tres",
	"res://resources/materials/nucleo_jabali.tres", "res://resources/materials/nucleo_minotauro.tres",
	"res://resources/materials/nucleo_rata.tres", "res://resources/materials/nucleo_rey_rata.tres",
	"res://resources/materials/nucleo_rey_slime.tres", "res://resources/materials/nucleo_slime.tres",
	"res://resources/materials/nucleo_slime_abisal.tres", "res://resources/materials/nucleo_trent.tres",
	"res://resources/materials/nucleo_venenoso.tres", "res://resources/materials/pan.tres",
	"res://resources/materials/patata.tres", "res://resources/materials/piedra_sal.tres",
	"res://resources/materials/pimiento.tres", "res://resources/materials/placa_antigua.tres",
	"res://resources/materials/puerro_gruta.tres", "res://resources/materials/queso.tres",
	"res://resources/materials/quitina.tres",
	# El bloque T2 rehecho: los cuatro bichos nuevos de los pisos 7-12 y sus nucleos, mas los tres
	# equivalentes que le dan destino a lo que antes solo se vendia.
	"res://resources/materials/cuero_acorazado.tres",
	"res://resources/materials/esporas_densas.tres",
	"res://resources/materials/humor_ciego.tres",
	"res://resources/materials/polvo_de_alas.tres",
	"res://resources/materials/quitina_segada.tres",
	"res://resources/materials/nucleo_acechador.tres",
	"res://resources/materials/nucleo_chillon.tres",
	"res://resources/materials/nucleo_miconido.tres",
	"res://resources/materials/nucleo_polilla.tres",
	"res://resources/materials/nucleo_profundo.tres",
	"res://resources/materials/nucleo_sanguijuela.tres",
	"res://resources/materials/nucleo_segadora.tres",
	"res://resources/materials/raiz_amarga.tres",
	"res://resources/materials/raiz_umbria.tres", "res://resources/materials/runa_arcilla.tres",
	# Las RUNAS de los mutantes (08/10/2026, fase 5): para el Taller de runas.
	"res://resources/materials/runa_slime.tres", "res://resources/materials/runa_venenosa.tres",
	"res://resources/materials/runa_fuego.tres", "res://resources/materials/runa_abisal.tres",
	"res://resources/materials/runa_profunda.tres", "res://resources/materials/runa_real.tres",
	"res://resources/materials/runa_rata.tres",
	"res://resources/materials/runa_rey_rata.tres",
	"res://resources/materials/runa_jabali.tres",
	"res://resources/materials/runa_trent.tres",
	"res://resources/materials/runa_escarabajo.tres",
	"res://resources/materials/runa_arana.tres",
	"res://resources/materials/runa_ciempies.tres",
	"res://resources/materials/runa_segadora.tres",
	"res://resources/materials/runa_miconido.tres",
	"res://resources/materials/runa_polilla.tres",
	"res://resources/materials/runa_aberracion.tres",   # (13/11) la del set Jaula de Faraday
	"res://resources/materials/runa_chupasimas.tres",   # (18/11) la del set Boca de las simas
	"res://resources/materials/runa_chillon.tres",   # (18/11) la del set Ecolocalizacion
	"res://resources/materials/runa_acechador.tres",   # (20/11) la del set Noche de luna
	"res://resources/materials/runa_minotauro.tres",   # (14/12) la del set Estampida
	"res://resources/materials/sanguinaria.tres", "res://resources/materials/seta_simas.tres",
	"res://resources/materials/tablon_anillada.tres",
	"res://resources/materials/tablon_calcinada.tres",
	# Las TELAS (08/10/2026, fase 2): se hilan en la peleteria. Faltaban aqui y no habrian salido en el .exe.
	"res://resources/materials/tela_hierba.tres", "res://resources/materials/tela_liquen.tres",
	"res://resources/materials/tela_moho.tres", "res://resources/materials/tela_raiz.tres",
	"res://resources/materials/tela_sanguina.tres", "res://resources/materials/tela_umbria.tres",
	"res://resources/materials/tablon_comun.tres", "res://resources/materials/tablon_de_veta.tres",
	"res://resources/materials/tablon_duro.tres", "res://resources/materials/tablon_ferrea.tres",
	"res://resources/materials/tablon_latente.tres",
	"res://resources/materials/tablon_negro.tres", "res://resources/materials/tablon_petrificada.tres",
	"res://resources/materials/tomate.tres", "res://resources/materials/tuberculo_palido.tres",
	"res://resources/materials/veneno_insecto.tres", "res://resources/materials/zanahoria.tres",
	"res://resources/materials/zarza_retorcida.tres",
	# LA FRUTA (22/09/2026): la vende el puesto de fruta del mercadillo (VendedoresPlan).
	"res://resources/materials/manzana.tres", "res://resources/materials/naranja.tres",
	"res://resources/materials/limon.tres", "res://resources/materials/uvas.tres",
]
const _CARPETA_ENEMIGOS := "res://scenes/actors/enemy"
const _MANIFIESTO_ENEMIGOS := [
	"res://scenes/actors/enemy/aberracion.tres", "res://scenes/actors/enemy/acechador.tres",
	"res://scenes/actors/enemy/arana.tres", "res://scenes/actors/enemy/bestia_acorazada.tres",
	"res://scenes/actors/enemy/ciempies.tres", "res://scenes/actors/enemy/coloso.tres",
	"res://scenes/actors/enemy/escarabajo.tres", "res://scenes/actors/enemy/gargola.tres",
	"res://scenes/actors/enemy/golem_arcilla.tres", "res://scenes/actors/enemy/guardian_rango.tres",
	"res://scenes/actors/enemy/jabali.tres", "res://scenes/actors/enemy/rata.tres",
	"res://scenes/actors/enemy/rey_rata.tres", "res://scenes/actors/enemy/rey_slime.tres",
	"res://scenes/actors/enemy/slime.tres", "res://scenes/actors/enemy/slime_abisal.tres",
	"res://scenes/actors/enemy/slime_fuego.tres", "res://scenes/actors/enemy/slime_profundo.tres",
	"res://scenes/actors/enemy/slime_veneno.tres", "res://scenes/actors/enemy/trent.tres",
	# Los seis de las simas (pisos 7-12; la Polilla de luto, 12/11).
	"res://scenes/actors/enemy/chillon.tres", "res://scenes/actors/enemy/chupasimas.tres",
	"res://scenes/actors/enemy/miconido.tres", "res://scenes/actors/enemy/polilla.tres",
	"res://scenes/actors/enemy/polilla_luto.tres", "res://scenes/actors/enemy/segadora.tres",
]


# Todas las rutas de MaterialData del juego. Las consumen material_spawner, debug_panel y
# dev_curva_drops, que antes hacian su propio DirAccess cada uno.
func rutas_materiales() -> Array:
	return _rutas_de(_CARPETA_MATERIALES, _MANIFIESTO_MATERIALES, "materiales")


# Todos los CONSUMIBLES del juego (pociones, grimorios, tochos, platos, cebos, piedras), para el panel
# de debug. Salen de las carpetas, como los materiales: antes el panel tenia seis pociones escritas a
# mano (_dev_consumables) y todo lo demas no se podia añadir para probar. La lista vieja queda de
# respaldo por si el listado saliera vacio.
func rutas_consumibles() -> Array:
	var out: Array = []
	for carpeta in ["res://resources/consumables", "res://resources/consumables/tochos"]:
		for f in ResourceLoader.list_directory(carpeta):
			if f.ends_with(".tres") or f.ends_with(".res"):
				out.append(carpeta + "/" + f)
	if out.is_empty():
		return Array(_dev_consumables)
	out.sort()
	return out


# Todas las rutas de EnemyData del juego (el spawner de la arena y dev_curva_drops).
func rutas_enemigos() -> Array:
	return _rutas_de(_CARPETA_ENEMIGOS, _MANIFIESTO_ENEMIGOS, "enemigos")


# EL MANIFIESTO MAS LO QUE HAYA EN LA CARPETA, y esa suma es el arreglo de un problema real: la lista
# se queda corta SOLA. Al meter los cinco bichos de las simas nadie la toco, asi que la arena de
# pruebas (la tecla T) no los colocaba -- y no fallaba, simplemente no estaban, que es la forma mas
# facil de no enterarte.
#
# En el EDITOR se escanea la carpeta de verdad y se usa TODO lo que aparezca: un bicho nuevo sale en
# la arena desde el minuto cero, sin tener que acordarse de apuntarlo. En el .EXE se devuelve el
# manifiesto tal cual, porque ahi no queda otra: DirAccess no enumera los recursos del .pck y un
# escaneo saldria VACIO (ver la cabecera de los manifiestos).
#
# El aviso por consola se queda: apuntar el bicho en la lista SIGUE siendo obligatorio para que
# viaje en el .exe. Lo que cambia es que olvidarlo ya no te rompe las pruebas en el editor, solo te
# canta que lo apuntes.
#
# Y AHORA TAMBIEN EN EL .EXE: ResourceLoader.list_directory (Godot 4.4+) SI enumera los recursos del
# .pck, con sus nombres de antes de exportar (sin el .remap). Con eso la carpeta manda en los dos
# sitios y un material nuevo sale en el menu de debug sin tocar la lista (lo pidio el jefe: probar
# sin editar codigo cada vez). El manifiesto se queda de RESPALDO, por si el listado saliera vacio.
func _rutas_de(carpeta: String, manifiesto: Array, que: String) -> Array:
	if OS.has_feature("editor"):
		_avisar_manifiesto_corto_de(carpeta, manifiesto, que)
	var nombres: PackedStringArray = ResourceLoader.list_directory(carpeta)
	if nombres.is_empty():
		return manifiesto
	var fuera: Array = []
	for f in nombres:
		if not (f.ends_with(".tres") or f.ends_with(".res")):
			continue
		var ruta: String = carpeta + "/" + f
		if not manifiesto.has(ruta):
			fuera.append(ruta)
	# Ordenadas, para que la arena no cambie de orden entre arranques segun como liste el disco.
	fuera.sort()
	return manifiesto + fuera if not fuera.is_empty() else manifiesto


# SOLO EDITOR: escanea la carpeta de verdad y canta lo que no este en la lista. Es el mismo servicio
# que _avisar_manifiesto_corto le hace a las plantillas, pero parametrizado.
func _avisar_manifiesto_corto_de(carpeta: String, manifiesto: Array, que: String) -> void:
	var dir := DirAccess.open(carpeta)
	if dir == null:
		return
	var faltan: Array = []
	for f in dir.get_files():
		if not (f.ends_with(".tres") or f.ends_with(".res")):
			continue
		var ruta: String = carpeta + "/" + f
		if not manifiesto.has(ruta):
			faltan.append(ruta)
	if not faltan.is_empty():
		push_warning("[dev] %s SIN apuntar en su manifiesto (no saldran en el .exe): %s" % [que, ", ".join(faltan)])


# La ruta de la plantilla de 'item' ("" si no hay forma de saberla). REPARA la meta si la encuentra.
# EL % DE MANA AL ACERTAR EL BASICO (WeaponData / WandData.mana_golpe_pct) DE LA FICHA BASE, no de la copia guardada
# en la partida (crear_item duplica el .tres): asi un numero nuevo en la ficha llega tambien a los bastones y varitas
# que ya tiene la gente.
func mana_golpe_pct_de(item: Resource) -> float:
	if item == null or not ("mana_golpe_pct" in item):
		return 0.0
	var ruta: String = ruta_base_de(item)
	if ruta != "" and ResourceLoader.exists(ruta):
		var base: Resource = load(ruta)
		if base != null and "mana_golpe_pct" in base:
			return float(base.mana_golpe_pct)
	return float(item.mana_golpe_pct)


func ruta_base_de(item: Resource) -> String:
	if item == null:
		return ""
	var m: Dictionary = Game.desgaste.meta_de(item)
	var ruta: String = str(m.get("ruta_base", ""))
	if _ruta_plantilla_valida(ruta):
		return ruta
	# Si la guardada NO es valida se ignora a proposito (y se sustituye abajo): una version anterior
	# llego a grabar aqui rutas "user://...::..." y hay que limpiarlas.
	# ¿No es una copia? Entonces su propia ruta vale (piezas asignadas directas del .tres).
	if _ruta_plantilla_valida(str(item.resource_path)):
		m["ruta_base"] = str(item.resource_path)
		return str(item.resource_path)
	ruta = str(_plantillas().get(_clave_plantilla(item), ""))
	if ruta != "":
		m["ruta_base"] = ruta   # reparada: se persiste en el proximo guardado
		print("[equipo] recuperada la plantilla de '%s' -> %s" % [str(item.get("nombre")), ruta])
	return ruta
