# ============================================================
# LOS MATERIALES DEL TALLER: cueros, metales, telas, maderas y refinarlos
# ============================================================
extends Node


# FACTOR de rango del oficio (0..1): 0 si no lo tienes, 0.2 en rango I, 1.0 en rango S. Es lo que
# escala el bonus (ver Forge.bonus_herreria y cía, que ahora hacen MAX × factor).
# PELETERIA la pone EL ARTESANO que esté al mando en la peletería, no el líder: ver artesano().
func peleteria_activa() -> float:
	return Game.desarrollos.factor_desarrollo("peleteria", Game.artesano("peleteria"))

# HERRERIA y CARPINTERIA: UN factor que vale para refinar (subir la calidad) y para forjar (empujar la
# rareza). Los pone el artesano de su taller. Ver refinar() y forjar_tanda.
func herreria_activa() -> float:
	return Game.desarrollos.factor_desarrollo("herreria", Game.artesano("herreria"))

func carpinteria_activa() -> float:
	return Game.desarrollos.factor_desarrollo("carpinteria", Game.artesano("carpinteria"))

# Cocina: el oficio del COCINERO. Hermano de Mezcla, y por los mismos dos efectos (racion doble y
# platos mas potentes). Va aparte a proposito: hasta el 05/08 cocinar sumaba a mezcla_exp, o sea que
# hacer platos te desbloqueaba el desarrollo de la Boticaria.
# La pone EL ARTESANO de la cocina, tambien al COMER (comer_plato): "el cocinero de la casa" es quien
# hace que lo que se come alimente mas, no el que se lo come (decision del usuario, 16/09).
func cocina_activa() -> float:
	return Game.desarrollos.factor_desarrollo("cocina", Game.artesano("cocina"))

# El oficio de taller que empuja ESTA receta: Cocina si es un plato, Mezcla si es una poción. Es el
# hermano de _oficio_forja_activo (Carpinteria en armas magicas, Herreria en el resto), y existe por
# lo mismo: un solo craftear_con sirve para la boticaria y para el cocinero.
func _oficio_taller_activo(receta: RecipeData) -> float:
	return cocina_activa() if _es_receta_cocina(receta) else mezcla_activa()

func _es_receta_cocina(receta: RecipeData) -> bool:
	return receta != null and Game.botica.recetas_cocina().has(receta)

# La pone EL ARTESANO de la boticaria (ver artesano()).
func mezcla_activa() -> float:
	return Game.desarrollos.factor_desarrollo("mezcla", Game.artesano("mezcla"))

# Cada metal, su cadena: el TIER se conserva de la veta a la hebilla.
#   mineral -> lingote -> chapa (armaduras) / hebillas (mochilas)
#
# Cada TIER tiene ahora tres SUB-TIERS, y el sub-tier dice hasta que +N puedes llevar la pieza
# (via mejora_min/mejora_max del MaterialData; ver Game._material_de). Ya no vale con el tier para
# encontrar la fila: hacen falta los dos ejes. La lista sigue siendo plana a proposito — quien
# busca, busca por (tier, banda), no por posicion.
#   T1 cobre:  en bruto (+0..3) · veteado (+3..9) · profundo (+9..15)
#   T2 hierro: en bruto (+0..3) · templado (+3..9) · negro (+9..15)
#   T3 acero:  SIN sub-tiers todavia (sin banda = sirve para cualquier nivel).
const _FORJA_METALES: Array = [
	["res://resources/materials/cobre.tres",
		"res://resources/materials/lingote_cobre.tres",
		"res://resources/materials/chapa_cobre.tres",
		"res://resources/materials/hebillas_cobre.tres"],                    # T1 base
	["res://resources/materials/cobre_veteado.tres",
		"res://resources/materials/lingote_cobre_veteado.tres",
		"res://resources/materials/chapa_cobre_veteado.tres",
		"res://resources/materials/hebillas_cobre.tres"],            # T1 +1
	["res://resources/materials/cobre_profundo.tres",
		"res://resources/materials/lingote_cobre_profundo.tres",
		"res://resources/materials/chapa_cobre_profundo.tres",
		"res://resources/materials/hebillas_cobre.tres"],           # T1 +2
	["res://resources/materials/hierro.tres",
		"res://resources/materials/lingote_hierro.tres",
		"res://resources/materials/chapa_hierro.tres",
		"res://resources/materials/hebillas_hierro.tres"],                   # T2 base
	["res://resources/materials/hierro_templado.tres",
		"res://resources/materials/lingote_hierro_templado.tres",
		"res://resources/materials/chapa_hierro_templado.tres",
		"res://resources/materials/hebillas_hierro.tres"],          # T2 +1
	["res://resources/materials/hierro_negro.tres",
		"res://resources/materials/lingote_hierro_negro.tres",
		"res://resources/materials/chapa_hierro_negro.tres",
		"res://resources/materials/hebillas_hierro.tres"],             # T2 +2
	["res://resources/materials/acero.tres",
		"res://resources/materials/lingote_acero.tres",
		"res://resources/materials/chapa_acero.tres",
		"res://resources/materials/hebillas_acero.tres"],                    # T3 base
	["res://resources/materials/acero_plegado.tres",
		"res://resources/materials/lingote_acero_plegado.tres",
		"res://resources/materials/chapa_acero_plegado.tres",
		"res://resources/materials/hebillas_acero.tres"],            # T3 +1
	["res://resources/materials/acero_espejo.tres",
		"res://resources/materials/lingote_acero_espejo.tres",
		"res://resources/materials/chapa_acero_espejo.tres",
		"res://resources/materials/hebillas_acero.tres"],           # T3 +2
]
const _CUERO_CRUDO := "res://resources/materials/cuero_simple.tres"
const _CUERO_CURTIDO := "res://resources/materials/cuero_curtido.tres"
# Las PIELES que se curten, en el mismo orden que _CUEROS (su curtido). Cada bicho suelta la suya:
# rata / rey rata / jabali en el T1, y araña / bestia acorazada / (el de los pisos hondos) en el T2.
#
# HAY MAS DE UNA PIEL POR CASILLA, y no es un descuido. curtido_de() empareja por TIER y BANDA, no
# por posicion en esta lista, asi que dos pieles distintas de la misma casilla curten al MISMO
# cuero. Eso es lo que deja que cada bicho suelte lo suyo -- quitina el escarabajo, cuero el
# chupasimas -- sin que ninguno se quede con un drop que no sirve para nada y sin duplicar la
# cadena del peletero. Para meter otra equivalencia basta con el .tres y esta linea.
const _CUEROS_CRUDOS: Array = [
	"res://resources/materials/cuero_simple.tres",       # T1 base  <- rata
	"res://resources/materials/cuero_curado.tres",       # T1 +1    <- rey rata
	"res://resources/materials/cuero_brunido.tres",      # T1 +2    <- jabali
	"res://resources/materials/cuero_reforzado.tres",    # T2 base  <- araña
	"res://resources/materials/quitina.tres",            # T2 base  <- escarabajo (equivalente)
	"res://resources/materials/cuero_endurecido.tres",   # T2 +1    <- chupasimas
	"res://resources/materials/cuero_placado.tres",      # T2 +2    <- acechador
	"res://resources/materials/quitina_segada.tres",     # T2 +2    <- segadora (equivalente)
	# T3: existen las PIELES pero todavia no sus curtidos, asi que curtido_de() devuelve null y el
	# peletero no las ofrece. Se declaran ya para que el dia que entren los curtidos T3 se emparejen
	# solos por tier+banda, que es justo lo que hace esta tabla.
	"res://resources/materials/cuero_t3.tres",           # T3 base  <- minotauro
	"res://resources/materials/cuero_acorazado.tres",    # T3 +1    <- bestia acorazada
]
# Las CORREAS, por TIER, indexadas como _CUEROS: son los tirantes de la mochila, y cada tier se cose
# con las suyas. Una correa sale del CURTIDO BASE de su mismo tier (ver correa_de_tier), asi que la
# cadena entera de una mochila T2 es de T2: hebillas T2 + correa T2 + curtido base T2.
#
# Antes habia UNA sola correa y era T1, con lo que una mochila T2 se cosia con correa y cuero de T1 y
# el tier lo ponia solo la hebilla. Eso hacia que subir de tier saliera casi gratis por dos de los
# tres ingredientes.
#
# NO hay sub-tiers dentro de un tier a proposito: la mochila no tiene banda de mejora, asi que un
# "+1" de correa no tendria donde notarse (mismo criterio que las hebillas). T3 entrara cuando exista
# su curtido.
const _CORREAS: Array = [
	"res://resources/materials/correa_cuero.tres",        # T1  <- cuero curtido
	"res://resources/materials/correa_reforzada.tres",    # T2  <- cuero reforzado (el curtido T2)
]
# Las CUERDAS (02/10, armas a distancia), indexadas igual que _CUEROS: cada una sale de SU curtido (mismo
# tier y misma banda), asi que hay sub-tiers como en el cuero. Con la base se FABRICA el arco o la ballesta;
# las de banda (+1, +2: la del rey rata, la del jabali...) son las que piden las MEJORAS. T3 entrara con
# sus curtidos.
const _CUERDAS: Array = [
	"res://resources/materials/cuerda_cuero.tres",         # T1 base
	"res://resources/materials/cuerda_curada.tres",        # T1 +1
	"res://resources/materials/cuerda_brunida.tres",       # T1 +2
	"res://resources/materials/cuerda_reforzada.tres",     # T2 base
	"res://resources/materials/cuerda_endurecida.tres",    # T2 +1
	"res://resources/materials/cuerda_placada.tres",       # T2 +2
]
# LA MUNICION DE MATERIAL (02/10): flechas y virotes, uno por metal, en el orden de _FORJA_METALES. Se empareja
# con su lingote por TIER y BANDA (ver municion_de), como el tablon con su madera.
const _MUNICION: Array = [
	"res://resources/materials/flecha_cobre.tres",
	"res://resources/materials/flecha_cobre_veteado.tres",
	"res://resources/materials/flecha_cobre_profundo.tres",
	"res://resources/materials/flecha_hierro.tres",
	"res://resources/materials/flecha_hierro_templado.tres",
	"res://resources/materials/flecha_hierro_negro.tres",
	"res://resources/materials/flecha_acero.tres",
	"res://resources/materials/flecha_acero_plegado.tres",
	"res://resources/materials/flecha_acero_espejo.tres",
	"res://resources/materials/virote_cobre.tres",
	"res://resources/materials/virote_cobre_veteado.tres",
	"res://resources/materials/virote_cobre_profundo.tres",
	"res://resources/materials/virote_hierro.tres",
	"res://resources/materials/virote_hierro_templado.tres",
	"res://resources/materials/virote_hierro_negro.tres",
	"res://resources/materials/virote_acero.tres",
	"res://resources/materials/virote_acero_plegado.tres",
	"res://resources/materials/virote_acero_espejo.tres",
]
# CUEROS de forja por TIER (la fibra que acompaña a la CHAPA en la armadura, como la madera al
# lingote en el arma). T1 = cuero curtido (sale del peletero); T2 = cuero reforzado (viene ya
# curtido de los bichos hondos). Sin cuero a la altura del metal, la armadura de ese tier NO se
# forja (freno a proposito, ver fibra_de_forja). T3 se añadira cuando toque.
# Ahora TODOS pasan por el peletero, tambien los de T2: antes el cuero reforzado entraba directo
# a la forja (venia "ya curtido" del bicho), y eso dejaba a la Peleteria sin nada que hacer de los
# pisos 7 en adelante, justo cuando el oficio deberia estar en su mejor momento.
const _CUEROS: Array = [
	"res://resources/materials/cuero_curtido.tres",         # T1 base
	"res://resources/materials/curtido_curado.tres",        # T1 +1
	"res://resources/materials/curtido_brunido.tres",       # T1 +2
	"res://resources/materials/curtido_reforzado.tres",     # T2 base
	"res://resources/materials/curtido_endurecido.tres",    # T2 +1
	"res://resources/materials/curtido_placado.tres",       # T2 +2
]
# LA TELA (08/10/2026, fase 2 del plan de mecanicas): las PLANTAS de herboristeria se HILAN en la
# peleteria y salen telas, que es la fibra de la armadura de TELA (la de los magos: poca defensa
# fisica y mucha magica). Mismo molde que _CUEROS_CRUDOS -> _CUEROS: se empareja por TIER y BANDA
# (tela_de), asi que dos plantas de la misma casilla hilan la MISMA tela. T3 entrara con sus telas.
const _TELAS_CRUDAS: Array = [
	"res://resources/materials/hierba_palida.tres",     # T1 base
	"res://resources/materials/raiz_amarga.tres",       # T1 +1
	"res://resources/materials/sanguinaria.tres",       # T1 +2
	"res://resources/materials/moho_simas.tres",        # T2 base
	"res://resources/materials/esporas_densas.tres",    # T2 base (equivalente)
	"res://resources/materials/raiz_umbria.tres",       # T2 +1
	"res://resources/materials/polvo_de_alas.tres",     # T2 +1 (equivalente)
	"res://resources/materials/liquen_abisal.tres",     # T2 +2
]
const _TELAS: Array = [
	"res://resources/materials/tela_hierba.tres",       # T1 base
	"res://resources/materials/tela_raiz.tres",         # T1 +1
	"res://resources/materials/tela_sanguina.tres",     # T1 +2
	"res://resources/materials/tela_moho.tres",         # T2 base
	"res://resources/materials/tela_umbria.tres",       # T2 +1
	"res://resources/materials/tela_liquen.tres",       # T2 +2
]
# Las MADERAS, por tier. Son el MANGO del arma, y van indexadas igual que _FORJA_METALES: el
# mango tiene que estar a la altura del metal (ver Forge.madera_vale_para).
const _MADERAS: Array = [
	"res://resources/materials/madera_comun.tres",         # T1 base
	"res://resources/materials/madera_de_veta.tres",       # T1 +1
	"res://resources/materials/madera_anillada.tres",      # T1 +2
	"res://resources/materials/madera_dura.tres",          # T2 base
	"res://resources/materials/madera_ferrea.tres",        # T2 +1
	"res://resources/materials/madera_petrificada.tres",   # T2 +2
	"res://resources/materials/madera_negra.tres",         # T3 base
	"res://resources/materials/madera_calcinada.tres",     # T3 +1
	"res://resources/materials/madera_latente.tres",       # T3 +2
]
# Los TABLONES, por tier, indexados igual que _MADERAS: la madera CRUDA se recolecta y se asierra
# (carpintero) en el tablon del MISMO tier, que es lo que va de verdad al mango del arma.
const _TABLONES: Array = [
	"res://resources/materials/tablon_comun.tres",          # T1 base
	"res://resources/materials/tablon_de_veta.tres",        # T1 +1
	"res://resources/materials/tablon_anillada.tres",       # T1 +2
	"res://resources/materials/tablon_duro.tres",           # T2 base
	"res://resources/materials/tablon_ferrea.tres",         # T2 +1
	"res://resources/materials/tablon_petrificada.tres",    # T2 +2
	"res://resources/materials/tablon_negro.tres",          # T3 base
	"res://resources/materials/tablon_calcinada.tres",      # T3 +1
	"res://resources/materials/tablon_latente.tres",        # T3 +2
]

# {mineral, lingote, chapa, hebillas} de cada metal (para los menus del herrero).
func metales_forja() -> Array:
	var out: Array = []
	for t in _FORJA_METALES:
		var mineral: Resource = load(t[0])
		var lingote: Resource = load(t[1])
		var chapa: Resource = load(t[2])
		var hebillas: Resource = load(t[3])
		if mineral != null and lingote != null and chapa != null and hebillas != null:
			out.append({"mineral": mineral, "lingote": lingote, "chapa": chapa, "hebillas": hebillas})
	return out

# Las HEBILLAS que existen: UNA por tier, la del metal BASE (cobre / hierro / acero).
#
# NO hay hebillas de sub-tier, y no es un olvido: la mochila no tiene banda de mejora, asi que el
# sub-tier no tendria donde notarse -- fabricar_mochila solo mira Forge.tier_de_metal(hebillas), y
# bonus_metal tambien va por tier. Unas hebillas de cobre veteado costaban mejor metal para dar
# EXACTAMENTE el mismo resultado que las de cobre en bruto, asi que eran una trampa para el jugador.
func hebillas_forja() -> Array:
	var out: Array = []
	var tiers_puestos: Dictionary = {}
	for m in metales_forja():
		var h: MaterialData = m["hebillas"] as MaterialData
		if h == null or tiers_puestos.has(int(h.tier)):
			continue
		tiers_puestos[int(h.tier)] = true
		out.append(h)
	return out

# Las CORREAS que existen, por tier (espejo de cueros_forja).
func correas_forja() -> Array:
	var out: Array = []
	for ruta in _CORREAS:
		var c: Resource = load(ruta)
		if c != null:
			out.append(c)
	return out


# La correa de un TIER. null = no hay correa a esa altura, y entonces la mochila de ese tier NO se
# cose: mismo freno que la armadura sin cuero a la altura del metal (ver fibra_de_forja).
func correa_de_tier(tier: int) -> MaterialData:
	for c in correas_forja():
		if int((c as MaterialData).tier) == maxi(1, tier):
			return c as MaterialData
	return null


# La correa de T1. Se deja para quien solo quiera "la correa de siempre"; lo que decide de verdad es
# correa_de_tier, porque cada mochila pide la de SU tier.
func correa() -> MaterialData:
	return correa_de_tier(1)

# Las CUERDAS que existen (espejo de correas_forja).
func cuerdas_forja() -> Array:
	var out: Array = []
	for ruta in _CUERDAS:
		var c: Resource = load(ruta)
		if c != null:
			out.append(c)
	return out

# La cuerda de un TIER (y de la banda de 'nivel' al MEJORAR; -1 = la base, para fabricar). null = no hay
# a esa altura, y es el mismo freno que el cuero.
func cuerda_de_tier(tier: int, nivel: int = -1) -> MaterialData:
	return _material_de(cuerdas_forja(), tier, nivel)

# La cuerda que sale de ESTE curtido: mismo tier y misma banda (espejo de curtido_de).
func cuerda_de(curtido: MaterialData) -> MaterialData:
	if curtido == null:
		return null
	for c in cuerdas_forja():
		var md: MaterialData = c as MaterialData
		if md != null and int(md.tier) == int(curtido.tier) and int(md.mejora_min) == int(curtido.mejora_min):
			return md
	return null

# Los curtidos de los que el peletero te ENSEÑA a sacar cuerda: el T1 base siempre, el resto cuando has
# visto alguno (misma regla que las pieles).
func curtidos_para_cuerda() -> Array:
	var out: Array = []
	for c in cueros_forja():
		var md: MaterialData = c as MaterialData
		if cuerda_de(md) != null and ((int(md.tier) == 1 and int(md.mejora_min) == 0) or material_visto(md)):
			out.append(md)
	return out

func lingotes_forja() -> Array:
	var out: Array = []
	for m in metales_forja():
		out.append(m["lingote"])
	return out

func chapas_forja() -> Array:
	var out: Array = []
	for m in metales_forja():
		out.append(m["chapa"])
	return out

func cuero_crudo() -> MaterialData:
	return load(_CUERO_CRUDO) as MaterialData

# Todas las pieles curtibles.
func cueros_crudos() -> Array:
	var out: Array = []
	for ruta in _CUEROS_CRUDOS:
		var c: Resource = load(ruta)
		if c != null:
			out.append(c)
	return out

# Las pieles que el peletero te ENSEÑA. Misma regla que el metal y la madera: la T1 de la banda
# base siempre, el resto solo cuando has traido alguna.
func cueros_crudos_conocidos() -> Array:
	var out: Array = []
	for c in cueros_crudos():
		var md: MaterialData = c as MaterialData
		if (int(md.tier) == 1 and int(md.mejora_min) == 0) or material_visto(md):
			out.append(md)
	return out

# El curtido que sale de esta piel: mismo tier Y misma banda. Espejo de tablon_de.
func curtido_de(crudo: MaterialData) -> MaterialData:
	if crudo == null:
		return null
	for c in cueros_forja():
		var md: MaterialData = c as MaterialData
		if md != null and int(md.tier) == int(crudo.tier) and int(md.mejora_min) == int(crudo.mejora_min):
			return md
	return null

# El cuero que pide la FORJA es el curtido: el crudo se queda en el peletero. Este es el T1 base, y
# solo se usa como RESPALDO cuando algo no sabe de que tier tira; el cuero de cada pieza lo da
# cuero_de_tier a la altura de su metal.
func cuero_forja() -> MaterialData:
	return load(_CUERO_CURTIDO) as MaterialData

# Los CUEROS de forja que existen (curtidos, por tier). Espejo de maderas_forja.
func cueros_forja() -> Array:
	var out: Array = []
	for ruta in _CUEROS:
		var c: Resource = load(ruta)
		if c != null:
			out.append(c)
	return out

# --- BUSCAR EL MATERIAL DE REFUERZO QUE TOCA ---
# Un material de refuerzo (metal, madera, cuero) se identifica por DOS ejes:
#   - TIER: la gama del equipo (cobre T1 / hierro T2 / acero T3). Es lo de siempre.
#   - BANDA de mejora: hasta que +N sirve, via MaterialData.mejora_min/mejora_max. Es el eje NUEVO
#     (sub-tiers), y hoy todavia no lo usa ningun material: todos van sin banda y valen para todo.
#
# `nivel` = mejoras que YA tiene la pieza (llevarla a nivel+1 es lo que se paga). -1 = no filtrar
# por banda, que es lo que quiere la FORJA: el sub-tier gatea MEJORAR, no fabricar la pieza.
func _material_de(lista: Array, tier: int, nivel: int) -> MaterialData:
	for m in lista:
		var md: MaterialData = m as MaterialData
		if md == null or int(md.tier) != tier:
			continue
		if nivel >= 0 and not md.cubre_mejora(nivel):
			continue
		return md
	return null


# El cuero de un TIER dado (la fibra de la armadura de ese metal). null si no existe a esa altura:
# ese null es el FRENO (una armadura de acero T3 no se forja hasta que haya cuero T3). Espejo de
# madera_de_tier.
func cuero_de_tier(tier: int, nivel: int = -1) -> MaterialData:
	return _material_de(cueros_forja(), tier, nivel)


# --- LA TELA (ver _TELAS) ---
func telas_forja() -> Array:
	var out: Array = []
	for ruta in _TELAS:
		var c: Resource = load(ruta)
		if c != null:
			out.append(c)
	return out

func tela_de_tier(tier: int, nivel: int = -1) -> MaterialData:
	return _material_de(telas_forja(), tier, nivel)

# La tela que sale de esta planta: mismo tier Y misma banda (espejo de curtido_de).
func tela_de(planta: MaterialData) -> MaterialData:
	if planta == null:
		return null
	for c in telas_forja():
		var md: MaterialData = c as MaterialData
		if md != null and int(md.tier) == int(planta.tier) and int(md.mejora_min) == int(planta.mejora_min):
			return md
	return null

# Las plantas que el peletero te deja HILAR: la T1 base siempre, el resto cuando has traido alguna
# (misma regla que las pieles en cueros_crudos_conocidos).
func plantas_hilables_conocidas() -> Array:
	var out: Array = []
	for ruta in _TELAS_CRUDAS:
		var md: MaterialData = load(ruta) as MaterialData
		if md == null:
			continue
		if (int(md.tier) == 1 and int(md.mejora_min) == 0) or material_visto(md):
			out.append(md)
	return out

# LA FIBRA de una armadura: TELA si es de tela, CUERO si es cualquier otra. Es la que piden forjarla,
# mejorarla y lo que devuelve deshacerla: las tres tienen que decir lo mismo (ver fibra_de_forja).
func fibra_armadura_de_tier(base: Resource, tier: int, nivel: int = -1) -> MaterialData:
	if Game.forja.es_armadura_tela(base):
		return tela_de_tier(tier, nivel)
	return cuero_de_tier(tier, nivel)

func descubrir(mat: MaterialData) -> void:
	if mat == null:
		return
	var id := String(mat.id)
	if Game.materiales_vistos.has(id):
		return
	Game.materiales_vistos[id] = true
	# En sesion, lo que descubre uno se enseña a todos (ver Net.hogar._set_vistos_mundo).
	if not vistos_mundo.has(id):
		Net.hogar.apuntar_visto_en_la_sesion(id)

# LO QUE HAN DESCUBIERTO LOS DEMAS en esta sesion (id -> true). No se guarda: lo tuyo va en
# materiales_vistos; esto solo hace que el crafteo te enseñe lo que ya conoce el mundo.
var vistos_mundo: Dictionary = {}

func material_visto(mat: MaterialData) -> bool:
	if mat == null:
		return false
	var id := String(mat.id)
	if Game.materiales_vistos.has(id) or vistos_mundo.has(id):
		return true
	# En un MUNDO COMPARTIDO tambien cuenta lo que sepa cualquiera que haya jugado en el, aunque hoy no
	# este: el host entrando solo sigue viendo lo que descubrio su hermano.
	if Game.mundo_compartido:
		for ident in Game.jugadores_mundo:
			var jd = Game.jugadores_mundo[ident]
			if jd is JugadorData and (jd as JugadorData).materiales_vistos.has(id):
				return true
	return false


# Los metales que el herrero te va a ENSEÑAR. El TIER 1 (cobre) SIEMPRE se enseña, lo hayas
# visto o no: es donde el jugador aprende a forjar, y pedirle que pique primero para descubrir
# ni el crafteo base es pura friccion. El T2/T3 si se descubren (ya sabes como va la forja;
# ahora aprende el material nuevo). Un metal entra si es T1 o si has traido alguna de sus cuatro
# formas (mineral, lingote, chapa o hebillas). Los menus tiran de esta, no de metales_forja().
func metales_forja_conocidos() -> Array:
	var out: Array = []
	for fila in metales_forja():
		var min_mat: MaterialData = fila["mineral"] as MaterialData
		# Regalado solo el T1 de la BANDA BASE (el cobre en bruto). Los sub-tiers se descubren como
		# el T2 y el T3: enseñar de entrada los tres cobres seria chivar la progresion entera del
		# tier antes de que el jugador haya picado nada.
		var conocido: bool = int(min_mat.tier) == 1 and int(min_mat.mejora_min) == 0
		if not conocido:
			for clave in ["mineral", "lingote", "chapa", "hebillas"]:
				if material_visto(fila[clave] as MaterialData):
					conocido = true
					break
		if conocido:
			out.append(fila)
	return out

# Las tres formas con las que se FABRICA una pieza nueva (forjar un arma, batir una armadura,
# coser una mochila). Filtradas por lo que conoces Y por la BANDA BASE.
#
# Lo de la banda es la regla de diseño: los sub-tiers son para MEJORAR, no para fabricar. Un
# lingote de cobre profundo no hace una espada distinta — hace la misma espada T1, porque el tier
# es el mismo. Dejarlo en la lista solo servia para que el jugador quemase el material caro sin
# ganar nada. Asi que fabricar pide siempre la banda base, y el material hondo se guarda para lo
# unico que hace de verdad: llevar la pieza mas alla del +3.
#
# OJO: esto es solo la FABRICACION. Fundir, batir, aserrar y curtir siguen aceptandolos todos
# (ver metales_forja_conocidos), que si no no habria manera de refinar el material bueno.
# La math sigue usando las listas COMPLETAS: buscar el lingote de una banda no depende de si lo
# has visto. Los indices de la UI van contra ESTAS, asi que metal_de_forja tira de aqui.
func lingotes_conocidos() -> Array:
	return _formas_base("lingote")

func chapas_conocidas() -> Array:
	return _formas_base("chapa")

# Los metales CONOCIDOS con los que se hace `base`, por la forma que pide (ver Forge.coste): lingotes
# para armas, chapas para armaduras y hebillas para la armadura de cuero.
func metales_conocidos_de(base: Resource) -> Array:
	match String(Forge.coste(base)["forma"]):
		"chapa": return chapas_conocidas()
		"hebillas": return hebillas_conocidas()
		_: return lingotes_conocidos()

# Todos los de esa forma (no solo los conocidos), con sus bandas: lo que mira mejorar y deshacer.
func metales_forja_de(item: Resource) -> Array:
	# ARCO y BALLESTA (02/10, lo pidio el jefe): se mejoran con MADERA y cuerda, no con metal. El
	# TABLON ocupa el hueco del "metal" de la mejora (el material principal, con su banda), y la cuerda
	# el de la fibra (ver fibra_de_forja).
	if Forge.es_de_distancia(item):
		return tablones_forja()
	match String(Forge.coste(item)["forma"]):
		"chapa": return chapas_forja()
		"hebillas": return hebillas_forja()
		_: return lingotes_forja()

func hebillas_conocidas() -> Array:
	return _formas_base("hebillas")

# LA EXCEPCION A LA REGLA DE ARRIBA, y la unica: las HERRAMIENTAS si se forjan con la banda honda.
# El argumento de "el sub-tier no fabrica" era que no cambiaba nada (la misma espada T1); en una
# herramienta SI cambia: la banda decide desde que rareza empiezas a ahorrarte golpes
# (Upgrades.TOOL_GOLPES_MENOS). Un pico de cobre profundo no es un pico T1 mejor de tier, es un pico
# T1 que perdona mas. Asi el material hondo tiene un uso que no es solo mejorar armas.
#
# El gate de descubrimiento sigue funcionando solo: metales_forja_conocidos solo regala el T1 de la
# banda base, y el veteado o el profundo no aparecen aqui hasta que los hayas picado.
func lingotes_herramienta() -> Array:
	var out: Array = []
	for m in metales_forja_conocidos():
		var lingote: MaterialData = m["lingote"] as MaterialData
		if lingote != null:
			out.append(lingote)
	return out

# El lingote de un (tier, banda) concreto. Lo usa fundir_devuelve para que deshacer una herramienta
# devuelva el metal de su MISMA banda y no el de la base. Va contra la tabla COMPLETA (metales_forja)
# y no contra la de conocidos: el material que sale de deshacer no depende de lo que hayas visto.
func _lingote_de_banda(tier: int, banda: int) -> MaterialData:
	var respaldo: MaterialData = null
	for fila in metales_forja():
		var mineral: MaterialData = fila["mineral"] as MaterialData
		var lingote: MaterialData = fila["lingote"] as MaterialData
		if mineral == null or lingote == null or int(mineral.tier) != tier:
			continue
		if int(mineral.mejora_min) == banda:
			return lingote
		if respaldo == null or int(mineral.mejora_min) == 0:
			respaldo = lingote   # esa banda ya no existe: al menos devolvemos metal de su tier
	return respaldo

func _formas_base(clave: String) -> Array:
	var out: Array = []
	for m in metales_forja_conocidos():
		if int((m["mineral"] as MaterialData).mejora_min) == 0:   # banda base
			out.append(m[clave])
	return out


func maderas_forja() -> Array:
	var out: Array = []
	for ruta in _MADERAS:
		var m: Resource = load(ruta)
		if m != null:
			out.append(m)
	return out

func madera_de_tier(tier: int, nivel: int = -1) -> MaterialData:
	return _material_de(maderas_forja(), tier, nivel)


# Las maderas que el carpintero te ENSEÑA. Como el metal (ver metales_forja_conocidos): la T1
# (madera comun) SIEMPRE se enseña; la T2/T3 solo cuando has traido alguna (material_visto). Asi el
# menu del carpintero no canta las maderas que aun no has descubierto.
func maderas_conocidas() -> Array:
	var out: Array = []
	for m in maderas_forja():
		var md: MaterialData = m as MaterialData
		# Misma regla que el metal: regalada solo la T1 de la banda base; los sub-tiers se descubren.
		if (int(md.tier) == 1 and int(md.mejora_min) == 0) or material_visto(md):
			out.append(md)
	return out


func tablones_forja() -> Array:
	var out: Array = []
	for ruta in _TABLONES:
		var m: Resource = load(ruta)
		if m != null:
			out.append(m)
	return out

func tablon_de_tier(tier: int, nivel: int = -1) -> MaterialData:
	return _material_de(tablones_forja(), tier, nivel)

# El tablon que sale de aserrar esta madera: mismo tier Y misma banda. Lo de la banda importa
# cuando haya sub-tiers: aserrar una madera +1 tiene que dar el tablon +1, no el base. Se empareja
# por mejora_min porque es lo que define donde empieza la banda; mientras nadie tenga banda
# (mejora_min = 0 en todos), esto es exactamente el comportamiento de siempre.
func tablon_de(madera: MaterialData) -> MaterialData:
	if madera == null:
		return null
	for m in tablones_forja():
		var md: MaterialData = m as MaterialData
		if md != null and int(md.tier) == int(madera.tier) and int(md.mejora_min) == int(madera.mejora_min):
			return md
	return null


# Los INGREDIENTES de forjar `base` con `metal`: una lista [{material, uds}]. Es la fuente unica
# de la que tiran forja_valida / score_forja / forjar y la UI, asi que 2 o 3 materiales se tratan
# igual (no hay casos especiales repartidos). Siempre METAL; luego, segun la pieza:
#   - MADERA del mango (armas), del MISMO tier que el metal (una espada de acero no lleva el palo
#     que se cae de la pared del piso 1).
#   - CUERO, del MISMO tier que el metal en las TRES piezas. En la armadura es estructural y eso
#     nunca se discutio; en el arma (recubrimiento del mango) y en el escudo (las correas) iba
#     clavado a T1 "porque forrar un agarre lo hace cualquier piel", y el resultado era que una
#     espada de acero T3 se forjaba con cuero de rata. Es el mismo agujero que ya se tapo en la
#     MOCHILA (ver _CORREAS): subir de tier salia casi gratis por uno de los ingredientes.
# Un material null en la lista = no forjable (lo frenan la UI y forja_valida).
func ingredientes_forja(base: Resource, metal: MaterialData) -> Array:
	var c: Dictionary = Forge.coste(base)
	var out: Array = [{"material": metal, "uds": int(c["metal"])}]
	if int(c["madera"]) > 0:
		# El mango va de TABLON (madera aserrada en el carpintero), no de madera cruda: asi la madera
		# suelta deja de ir directa a la forja y no sobra a espuertas. Del mismo tier que el metal.
		out.append({"material": tablon_de_tier(Forge.tier_de_metal(metal)), "uds": int(c["madera"])})
	if int(c["cuero"]) > 0:
		# A la altura del metal, sea arma, escudo o armadura. null = no hay cuero a ese tier, y eso
		# es el FRENO, no un error. Tiene que decir lo mismo que fibra_de_forja.
		# El ARCO y la BALLESTA no forran el mango: llevan CUERDA (del peletero) en su lugar.
		var fibra: MaterialData = cuerda_de_tier(Forge.tier_de_metal(metal)) if Forge.es_de_distancia(base) \
			else fibra_armadura_de_tier(base, Forge.tier_de_metal(metal))
		out.append({"material": fibra, "uds": int(c["cuero"])})
	return out


# La FIBRA que acompaña al metal en esta pieza: MADERA si es un arma (el mango), CUERO si es una
# armadura (estructural) o un escudo (las correas). SIEMPRE de la ALTURA del metal: una espada de
# acero no lleva el palo que se cae de la pared del primer piso, y un escudo de acero no se ata con
# la piel de una rata (eso ultimo era lo que pasaba: las correas iban clavadas a T1).
#
# Devuelve null cuando no existe fibra a esa altura, y eso NO es un error: es el freno (ver
# Forge.cuero_vale_para). Hoy hay cuero hasta T2, asi que lo que frena es el T3.
#
# Tiene que decir LO MISMO que ingredientes_forja, que es de donde sale el coste de forjar: si no,
# mejorar una pieza te pide un material con el que no se fabrico. Es lo que pasaba con el ESCUDO:
# como no es ArmorData caia en la rama de las armas y pedia MADERA, cuando MIX_ESCUDO es metal +
# cuero y no lleva madera ninguna. No se notaba solo porque el escudo no admitia mejoras.
#
# `nivel` = mejoras que ya tiene la pieza. -1 (por defecto) = FORJAR, sin filtro de banda. Con un
# nivel >= 0 se pide ademas la fibra de la banda que cubre ese nivel: es lo que hace que subir del
# +3 al +4 exija el sub-tier siguiente y no valga el material del principio.
func fibra_de_forja(base: Resource, metal: MaterialData, nivel: int = -1) -> MaterialData:
	if base == null or metal == null:
		return null
	var tier: int = Forge.tier_de_metal(metal)
	if base is ArmorData:
		# Cuero (o TELA, la de los magos) del tier del metal; null = no hay a esa altura (freno).
		return fibra_armadura_de_tier(base, tier, nivel)
	if base is ShieldData:
		# Correas: cuero del tier del metal, igual que al forjarlo. Y con banda, como la armadura: un
		# escudo muy reforzado no se re-ata con la piel del primer piso.
		return cuero_de_tier(tier, nivel)
	# El ARCO y la BALLESTA se mejoran tensando mejor: la CUERDA de la banda (lo pidio el jefe, para que
	# las cuerdas de los cueros intermedios sirvan de algo).
	if Forge.es_de_distancia(base):
		return cuerda_de_tier(tier, nivel)
	# El MANGO del arma es un TABLON (madera aserrada), IGUAL que al forjarla: la madera cruda ya no
	# va directa a la pieza, ni al hacerla ni al reforzarla. Del mismo tier que el metal.
	return tablon_de_tier(tier, nivel)


# --- REFINAR (una sola operacion para fundir, batir y curtir) ---
# Cuantas piezas refinadas puedes sacar de ESTA calidad (hacen falta `por_uno` items de la
# MISMA calidad: juntar tres dañados NO da un normal).
func refinados_posibles(origen: MaterialData, cal: int, por_uno: int) -> int:
	return Game.mejora.items_calidad_en_hogar(origen, cal) / maxi(1, por_uno)

# Refina `veces` piezas: consume `por_uno` items de `origen` (todos de la calidad `cal`) y
# devuelve `destino` de esa MISMA calidad... salvo que la habilidad del oficio tire a tu favor
# y la suba un escalon (y con oficio de sobra, un intacto puede salir PURO). El oficio ademas
# tira por RECUPERAR una de las piezas gastadas (desperdicias menos cuanto mejor sabes).
# `oficio` dice cual de los contadores sube ("herreria", "peleteria" o "carpinteria"). Devuelve cuantas refino.
func refinar(origen: MaterialData, destino: MaterialData, cal: int, veces: int, por_uno: int, oficio: String) -> int:
	if origen == null or destino == null or veces <= 0:
		return 0
	var n: int = mini(veces, refinados_posibles(origen, cal, por_uno))
	if n <= 0:
		return 0
	var exp_oficio: float
	match oficio:
		"peleteria": exp_oficio = peleteria_activa()
		"carpinteria": exp_oficio = carpinteria_activa()   # el carpintero refina Y forja con la misma habilidad
		_: exp_oficio = herreria_activa()
	var prob: float = Forge.prob_subir_calidad(exp_oficio)
	# El oficio tambien DESPERDICIA menos: tira por devolverte una de las piezas que se comio el
	# refinado, en su misma calidad (ver Forge.prob_devolver_material).
	var prob_dev: float = Forge.prob_devolver_material(exp_oficio)
	var subidos: int = 0
	var devueltos: int = 0
	for _k in range(n):
		_consumir_items_calidad(origen, cal, por_uno)
		var cal_final: int = cal
		if randf() < prob:
			cal_final = MaterialItem.subir_calidad(cal)
			if cal_final != cal:
				subidos += 1
		# EL COMBUSTIBLE VA A LA CARBONERA, no al almacen: el carbon no es material de oficio y no
		# tiene que aparecer entre los lingotes y los tablones (ver Game.carbon). Es la misma
		# regla que aplica guardar_material a lo que recolectas, aqui a lo que fabricas.
		var salida: MaterialItem = MaterialItem.crear(destino, cal_final)
		if int(destino.tipo) == MaterialData.Tipo.COMBUSTIBLE:
			Game.carbonera.anadir(salida)
		else:
			Game.baul.anadir(salida)
		descubrir(destino)
		if randf() < prob_dev:
			Game.baul.anadir_de(origen, cal)
			devueltos += 1
		match oficio:
			"peleteria": Game.peleteria_exp += Game.desarrollos._puntos_oficio("peleteria", origen.tier)
			"carpinteria": Game.carpinteria_exp += Game.desarrollos._puntos_oficio("carpinteria", origen.tier)
			_: Game.herreria_exp += Game.desarrollos._puntos_oficio("herreria", origen.tier)
	print("[oficio] %d x %s -> %d x %s  (%d salieron mejor de lo que entraron; %d x %s recuperados)" % [
		n * por_uno, origen.nombre, n, destino.nombre, subidos, devueltos, origen.nombre])
	return n

# Atajos para los tres refinados (cada uno sabe su coste y su oficio).
func fundir(mineral: MaterialData, cal: int, veces: int) -> int:
	return refinar(mineral, lingote_de(mineral), cal, veces, Forge.MINERAL_POR_LINGOTE, "herreria")

func batir_chapa(lingote: MaterialData, cal: int, veces: int) -> int:
	return refinar(lingote, chapa_de(lingote), cal, veces, Forge.LINGOTE_POR_CHAPA, "herreria")

# `crudo` = que piel se curte. null = la base (T1), que es como se llamaba antes de que hubiera
# sub-tiers de cuero.
# HILAR: N plantas de la misma calidad -> 1 tela de esa calidad (y de su tier y banda). Lo entrena la
# Peleteria, como curtir.
func hilar(cal: int, veces: int, planta: MaterialData) -> int:
	return refinar(planta, tela_de(planta), cal, veces, Forge.PLANTA_POR_TELA, "peleteria")


func curtir(cal: int, veces: int, crudo: MaterialData = null) -> int:
	var origen: MaterialData = crudo if crudo != null else cuero_crudo()
	return refinar(origen, curtido_de(origen), cal, veces, Forge.CUERO_POR_CURTIDO, "peleteria")

# Aserrar: N maderas -> 1 tablon (mismo tier, misma calidad). Oficio del CARPINTERO.
func aserrar(madera: MaterialData, cal: int, veces: int) -> int:
	return refinar(madera, tablon_de(madera), cal, veces, Forge.MADERA_POR_TABLON, "carpinteria")

# --- LA CARBONERA: madera -> carbon vegetal. El otro destino de la madera, y el barato. ---
# Hermana de _TABLONES y en el mismo orden que _MADERAS: cada madera tiene SU carbon, emparejado
# por tier y banda igual que su tablon. El carbon MINERAL no esta en esta lista a proposito -- se
# pica, no se fabrica, y ademas comparte tier y banda con el vegetal (los emparejaria mal).
const _CARBONES: Array = [
	"res://resources/materials/carbon_vegetal.tres",        # T1 base   (madera comun)
	"res://resources/materials/carbon_veta.tres",           # T1 +1     (madera de veta)
	"res://resources/materials/carbon_anillado.tres",       # T1 +2     (madera anillada)
	"res://resources/materials/carbon_duro.tres",           # T2 base   (madera dura)
	"res://resources/materials/carbon_ferreo.tres",         # T2 +1     (madera ferrea)
	"res://resources/materials/carbon_petrificado.tres",    # T2 +2     (madera petrificada)
	"res://resources/materials/carbon_negro.tres",          # T3 base   (madera negra)
	"res://resources/materials/carbon_calcinada.tres",      # T3 +1     (madera calcinada)
	"res://resources/materials/carbon_latente.tres",        # T3 +2     (madera latente)
]

func carbones_forja() -> Array:
	var out: Array = []
	for r in _CARBONES:
		var m: MaterialData = load(r) as MaterialData
		if m != null:
			out.append(m)
	return out

# El carbon que sale de ESTA madera. Mismo emparejado que tablon_de: tier y banda.
func carbon_de(madera: MaterialData) -> MaterialData:
	if madera == null:
		return null
	for c in carbones_forja():
		var cd: MaterialData = c as MaterialData
		if cd != null and int(cd.tier) == int(madera.tier) 				and int(cd.mejora_min) == int(madera.mejora_min):
			return cd
	return null

# Carbonizar: N maderas -> 1 carbon (mismo tier, misma banda, misma calidad). Oficio del CARPINTERO,
# el mismo que el aserrado: es la misma habilidad trabajando la misma madera.
func carbonizar(madera: MaterialData, cal: int, veces: int) -> int:
	return refinar(madera, carbon_de(madera), cal, veces, Forge.MADERA_POR_CARBON, "carpinteria")

# Las dos piezas de la MOCHILA: el metal las hace el herrero, la piel el peletero.
func hacer_hebillas(lingote: MaterialData, cal: int, veces: int) -> int:
	return refinar(lingote, hebillas_de(lingote), cal, veces, Forge.LINGOTE_POR_HEBILLAS, "herreria")

# Cose correas del TIER pedido, gastando el curtido BASE de ese mismo tier. Sin correa (o sin curtido)
# a esa altura no sale nada: es lo que hace que el T2 haya que ganarselo con cuero de T2.
func hacer_correa(cal: int, veces: int, tier: int = 1) -> int:
	var origen: MaterialData = cuero_de_tier(tier)
	var destino: MaterialData = correa_de_tier(tier)
	if origen == null or destino == null:
		return 0
	return refinar(origen, destino, cal, veces, Forge.CUERO_POR_CORREA, "peleteria")

# Las flechas y virotes que existen (MunicionData).
func municiones() -> Array:
	var out: Array = []
	for ruta in _MUNICION:
		var m: Resource = load(ruta)
		if m != null:
			out.append(m)
	return out

# La flecha (arma = ARCO) o el virote (BALLESTA) que sale de ESTE lingote: mismo tier y misma banda.
func municion_de(lingote: MaterialData, arma: int) -> MunicionData:
	if lingote == null:
		return null
	for m in municiones():
		var md: MunicionData = m as MunicionData
		if md != null and md.arma == arma and int(md.tier) == int(lingote.tier) \
				and int(md.mejora_min) == int(lingote.mejora_min):
			return md
	return null

# EL TABLON DE LOS ASTILES de la municion de este lingote: el de su MISMO tier y su MISMA banda (lo pidio el jefe,
# 02/10: la flecha de cobre veteado lleva tablon de veta, no el comun). Mismo emparejamiento que tablon_de.
func tablon_para_municion(lingote: MaterialData) -> MaterialData:
	if lingote == null:
		return null
	for t in tablones_forja():
		var md: MaterialData = t as MaterialData
		if md != null and int(md.tier) == int(lingote.tier) and int(md.mejora_min) == int(lingote.mejora_min):
			return md
	return null

# Cuantos de esos tablones hay en el hogar (de cualquier calidad: el astil no necesita madera buena).
func tablones_para_municion(lingote: MaterialData) -> int:
	var md: MaterialData = tablon_para_municion(lingote)
	if md == null:
		return 0
	var n: int = 0
	for cal in [MaterialItem.Calidad.PURO, MaterialItem.Calidad.INTACTO, MaterialItem.Calidad.NORMAL,
			MaterialItem.Calidad.DANADO]:
		n += Game.mejora.items_calidad_en_hogar(md, int(cal))
	return n

# Gasta UNO de esos tablones: el de PEOR calidad que haya.
func _gastar_tablon_municion(lingote: MaterialData) -> bool:
	var md: MaterialData = tablon_para_municion(lingote)
	if md == null:
		return false
	for cal in [MaterialItem.Calidad.DANADO, MaterialItem.Calidad.NORMAL, MaterialItem.Calidad.INTACTO,
			MaterialItem.Calidad.PURO]:
		if Game.mejora.items_calidad_en_hogar(md, int(cal)) > 0:
			_consumir_items_calidad(md, int(cal), 1)
			return true
	return false

# FABRICAR MUNICION en el carpintero: cada tanda gasta 1 lingote de esta calidad y 1 tablon de su banda, y da
# Forge.MUNICION_POR_TANDA flechas (o virotes) de la calidad del lingote. La Carpinteria puede subirles un
# escalon, como en cualquier refinado. Devuelve las TANDAS hechas.
func fabricar_municion(lingote: MaterialData, cal: int, veces: int, arma: int) -> int:
	var destino: MunicionData = municion_de(lingote, arma)
	if destino == null or veces <= 0:
		return 0
	var n: int = mini(veces, mini(Game.mejora.items_calidad_en_hogar(lingote, cal), tablones_para_municion(lingote)))
	var prob: float = Forge.prob_subir_calidad(carpinteria_activa())
	var por_tanda: int = int(Forge.MUNICION_POR_TANDA.get(arma, 10))
	for _k in range(n):
		_consumir_items_calidad(lingote, cal, 1)
		_gastar_tablon_municion(lingote)
		var cal_final: int = MaterialItem.subir_calidad(cal) if randf() < prob else cal
		Game.baul.anadir_de(destino, cal_final, por_tanda)
		Game.carpinteria_exp += Game.desarrollos._puntos_oficio("carpinteria", lingote.tier)
	if n > 0:
		descubrir(destino)
	var tab: MaterialData = tablon_para_municion(lingote)
	print("[carpintero] %d x %s + %d x %s -> %d x %s" % [n, lingote.nombre, n, tab.nombre if tab else "?",
		n * por_tanda, destino.nombre])
	return n

# Trenza cuerdas de ESTE curtido (cualquier banda: de un curtido +1 sale la cuerda +1).
func hacer_cuerda(curtido: MaterialData, cal: int, veces: int) -> int:
	var destino: MaterialData = cuerda_de(curtido)
	if curtido == null or destino == null:
		return 0
	return refinar(curtido, destino, cal, veces, Forge.CUERO_POR_CUERDA, "peleteria")

func hebillas_de(lingote: MaterialData) -> MaterialData:
	return _mismo_metal(lingote, 1, 3)

# El lingote que sale de este mineral, y la chapa que sale de este lingote (mismo metal, mismo
# tier: el metal no cambia al refinarlo, solo la forma).
func lingote_de(mineral: MaterialData) -> MaterialData:
	return _mismo_metal(mineral, 0, 1)

func chapa_de(lingote: MaterialData) -> MaterialData:
	return _mismo_metal(lingote, 1, 2)

# Busca `mat` en la columna `col` de la cadena de metales y devuelve la de la columna `destino`.
func _mismo_metal(mat: MaterialData, col: int, destino: int) -> MaterialData:
	if mat == null:
		return null
	for t in _FORJA_METALES:
		var m: Resource = load(t[col])
		if m != null and (m as MaterialData).id == mat.id:
			return load(t[destino]) as MaterialData
	return null

# Quita n items de un material Y calidad concretos del hogar.
func _consumir_items_calidad(mat: MaterialData, cal: int, n: int) -> void:
	Game.baul.quitar_material(mat, cal, n)

# Todos los NUCLEOS que tienes en el hogar y sirven para mejorar esta pieza (arma o armadura).
func nucleos_para(item: Resource) -> Array:
	var vistos: Array = []
	for it in Game.baul.montones():
		if it == null or it.data == null:
			continue
		if not Forge.nucleo_vale(it.data, item, int(Game.desgaste.meta_de(item)["tier"])):
			continue
		if not vistos.has(it.data):
			vistos.append(it.data)
	return vistos


# El nucleo que TOCA para la proxima mejora de esta pieza: el unico cuya banda cubre el +N actual
# (bandas contiguas y no solapadas, ver MaterialData.cubre_mejora). Lo devuelve AUNQUE no lo
# tengas, para que la UI pueda decir cual te falta. null solo si la pieza ya esta al techo del
# sistema o no hay escalera para su tier. Sustituye a la seleccion manual de nucleos.
func nucleo_auto(item: Resource) -> MaterialData:
	if item == null:
		return null
	var tier: int = int(Game.desgaste.meta_de(item)["tier"])
	var nivel: int = Game.mejora.mejoras_actuales(item)
	for ruta in Game.mejora._NUCLEOS:
		var n: MaterialData = load(ruta) as MaterialData
		if n != null and Forge.nucleo_vale(n, item, tier) and n.cubre_mejora(nivel):
			return n
	return null

# La escalera de nucleos de ESTA pieza (arma o armadura), ordenada por la banda que cubre cada
# uno. Es lo que le pasa el fundido a Forge para reconstruir lo que costo subirla.
func escalera_nucleos(item: Resource) -> Array:
	var out: Array = []
	for ruta in Game.mejora._NUCLEOS:
		var n: MaterialData = load(ruta) as MaterialData
		if n != null and Forge.nucleo_vale(n, item, int(Game.desgaste.meta_de(item)["tier"])):
			out.append(n)
	out.sort_custom(func(a: MaterialData, b: MaterialData): return a.mejora_min < b.mejora_min)
	return out


# La escalera de METALES de esta pieza: los de SU tier ordenados por banda (cobre, veteado,
# profundo). Hermana de escalera_nucleos y para lo mismo: FUNDIR necesita saber en que banda caia
# cada escalon de mejora para reconstruir lo que costo (ver Forge.fundir_material). El de mejorar
# no la usa -- ahi basta con el material de la banda actual, que ya da materiales_mejora.
func escalera_metal(item: Resource) -> Array:
	if item == null:
		return []
	var tier: int = int(Game.desgaste.meta_de(item)["tier"])
	var out: Array = []
	for m in metales_forja_de(item):
		var md: MaterialData = m as MaterialData
		if md != null and int(md.tier) == tier:
			out.append(md)
	out.sort_custom(func(a: MaterialData, b: MaterialData): return a.mejora_min < b.mejora_min)
	return out
