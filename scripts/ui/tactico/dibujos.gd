# ============================================================
# EL DIBUJO DE CADA GOLPE en el mapa
# (tema de combat_tactico.gd: combat.turno_mapa.dibujos; llega a el por _tm)
# ============================================================
extends RefCounted

const Pantalla = preload("res://scripts/ui/combat.gd")

var _pantalla: Pantalla
var _tm:
	get: return _pantalla.turno_mapa


const _TEfectosSdf = preload("res://scripts/fx/efectos_sdf.gd")   # (27/12) los efectos nuevos tapan los viejos

func _init(pantalla: Pantalla) -> void:
	_pantalla = pantalla


const ALTO_SALTO_BICHO := 26.0


# ------------------------------------------------------------
#  EL ENROSQUE, COMO SE VE (29/09, lo pidio el usuario: "se enrosca DE VERDAD alrededor")
# ------------------------------------------------------------
# Mientras un ciempies tiene a alguien enroscado, su cuerpo de siempre se esconde y en su lugar van DOS sprites a los
# pies de la presa: la mitad de la helice de detras (por debajo de los personajes) y la de delante (por encima), asi
# la abraza en vez de quedarse pegado delante (CiempiesSprites._montar_enroscado). Trepa al empezar, respira en bucle,
# aprieta en cada turno suyo (_on_dibujo_mapa, INSECTO_APRETON) y al soltarla se desenrosca y vuelve a verse su
# cuerpo, que nunca se movio de su lado. En TODAS las maquinas: en el espejo la pareja se deduce (ver _pares_enrosque).
# (05/11, los mutantes) Una pieza por presa: la segunda del Nudo con las hojas '_b' (la cabeza B). Con una sola presa, lo
# que no enrosca va en un tercer sprite (libre_idle/libre_muerde), con la cabeza B, hacia su sitio de siempre.
var _vis_enrosque: Dictionary = {}   # Combatant (el ciempies) -> {"sp", "piezas": [{presa, det, del, suf, sale}], "libre"}


# LAS RAICES QUE ATAN (29/09, decision del usuario): mientras alguien este Enraizado se le ven enroscadas en las
# piernas (BestiaAire.atado); al soltarle, se hunden. Se mira cada fotograma el estado, que ya viaja al espejo
# (Combatant.enraizado mira puertas_remotas): lo ven todos sin mandar nada.
var _raices: Dictionary = {}   # Combatant -> BestiaAire


const _TVacio = preload("res://scripts/fx/vacio/ataque_vacio.gd")
const _MODO_ESTOQUE := {
	CombatFX.Estilo.ESTOQUE_PUNZADA: EstoqueAire.Modo.PUNZADA,
	CombatFX.Estilo.PASO_LIGERO: EstoqueAire.Modo.PUNZADA,
	CombatFX.Estilo.ESTOCADA_PENETRANTE: EstoqueAire.Modo.PENETRANTE,
	CombatFX.Estilo.FINTAS: EstoqueAire.Modo.FINTA,
	CombatFX.Estilo.PUNZADA_NERVIO: EstoqueAire.Modo.NERVIO,
	CombatFX.Estilo.DANZA_ACERO: EstoqueAire.Modo.DANZA,
	# La Estocada marcial de la espada larga: la punta limpia que atraviesa, como la penetrante.
	CombatFX.Estilo.ESTOCADA_MARCIAL: EstoqueAire.Modo.PENETRANTE,
}

# LAS DE APOYO de la espada larga y el escudo (ApoyoAire), lo de cada cuerpo. -1 = nada en el cuerpo.
const _MODO_APOYO := {
	CombatFX.Estilo.VOTO_GUARDIA: -1, CombatFX.Estilo.PROVOCACION_FX: -1,
	CombatFX.Estilo.VOZ_MANDO: ApoyoAire.Modo.PRESTEZA, CombatFX.Estilo.COBERTURA: ApoyoAire.Modo.AMPARO_C,
	CombatFX.Estilo.ESCOLTA_FX: ApoyoAire.Modo.ESCOLTA, CombatFX.Estilo.MURO_GUARDIAN: ApoyoAire.Modo.MURO,
	CombatFX.Estilo.GUARDIA_CARNE_FX: ApoyoAire.Modo.CARNE, CombatFX.Estilo.POSTURA_RODELA: ApoyoAire.Modo.RODELA,
}

const _MODO_ESPADA := {
	CombatFX.Estilo.ESPADA_TAJO: EspadaAire.Modo.TAJO,
	CombatFX.Estilo.TAJO_QUEBRANTADOR: EspadaAire.Modo.QUEBRANTADOR,
	CombatFX.Estilo.DOBLE_TAJO: EspadaAire.Modo.DOBLE,
	CombatFX.Estilo.CAMBIO_RITMO: EspadaAire.Modo.RITMO,
	CombatFX.Estilo.SENALAR_HUECO: EspadaAire.Modo.SENALAR,
	CombatFX.Estilo.CORTE_TENDONES: EspadaAire.Modo.TENDONES,
	# LA ESPADA LARGA (25/09): la pincelada de siempre en el basico, casi vertical en el Tajo pesado, al brazo con
	# choque de acero en el Desarmante y la guardia en pedazos en el tajo de la Guardia rota.
	CombatFX.Estilo.ESPADA_LARGA_TAJO: EspadaAire.Modo.TAJO,
	CombatFX.Estilo.TAJO_PESADO: EspadaAire.Modo.PESADO_C,
	CombatFX.Estilo.TAJO_DESARMANTE: EspadaAire.Modo.DESARME,
	CombatFX.Estilo.GUARDIA_ROTA: EspadaAire.Modo.QUEBRANTADOR,
}

# LA MAZA PEQUEÑA (MazaAire, 25/09), lo de cada cuerpo. El Demoledor y el mazazo del Aplastamiento no pintan nada
# en los cuerpos (un solo golpe al suelo, como el Golpe sismico). Las de apoyo, en cada uno de los tuyos.
const _MODO_MAZA := {
	CombatFX.Estilo.MAZA_GOLPE: MazaAire.Modo.PORRAZO,
	CombatFX.Estilo.CULATAZO: MazaAire.Modo.CULATAZO,
	CombatFX.Estilo.ROMPEPIERNAS: MazaAire.Modo.ROMPE_C,
	CombatFX.Estilo.GRITO_ALIENTO: MazaAire.Modo.ALIENTO_C,
	CombatFX.Estilo.MURO_ALIADOS: MazaAire.Modo.MURO_C,
}

# EL BASTON Y LA VARITA (BastonAire, 26/09), lo de cada cuerpo.
const _MODO_BASTON := {
	CombatFX.Estilo.BASTON_GOLPE: BastonAire.Modo.GOLPE,
	CombatFX.Estilo.BASTONAZO: BastonAire.Modo.BASTONAZO_C,
	CombatFX.Estilo.VIENTO_LIMPIO: BastonAire.Modo.VIENTO_C,
	CombatFX.Estilo.FOCO_ARCANO: BastonAire.Modo.FOCO,
	CombatFX.Estilo.VELO_UMBRIO: BastonAire.Modo.VELO,
	CombatFX.Estilo.PURIFICAR: BastonAire.Modo.PURIFICAR,
	CombatFX.Estilo.CHISPA_VINCULADA: BastonAire.Modo.CHISPA,
	CombatFX.Estilo.EGIDA_MENOR: BastonAire.Modo.EGIDA,
}

# EL DIBUJO DE UN GOLPE DE DAGA (o de estoque), sobre el cuerpo de verdad (CombatFX.dibujo_en_mapa). En todas las
# maquinas, esquivado o no. 'vuelo' = lo que falta para el golpe, en tiempo de la pelea.
const _MODO_DISTANCIA := {CombatFX.Estilo.FLECHA: DistanciaAire.Modo.FLECHA,
	CombatFX.Estilo.FLECHA_SALTO: DistanciaAire.Modo.FLECHA, CombatFX.Estilo.ANDANADA: DistanciaAire.Modo.VIROTE,
	CombatFX.Estilo.VIROTE: DistanciaAire.Modo.VIROTE, CombatFX.Estilo.VIROTE_PASA: DistanciaAire.Modo.VIROTE_PASA,
	CombatFX.Estilo.FLECHA_CARGADA: DistanciaAire.Modo.FLECHA_GORDA,
	CombatFX.Estilo.FLECHA_PERFORA: DistanciaAire.Modo.FLECHA_PASA,
	CombatFX.Estilo.FLECHA_LLUVIA: DistanciaAire.Modo.LLUVIA,
	CombatFX.Estilo.FLECHA_CLAVA: DistanciaAire.Modo.FLECHA_PIES,
	CombatFX.Estilo.VIROTE_PESADO: DistanciaAire.Modo.VIROTE_GORDO,
	CombatFX.Estilo.VIROTE_PERNO: DistanciaAire.Modo.PERNO,
	CombatFX.Estilo.VIROTE_CLAVO: DistanciaAire.Modo.VIROTE_PIES,
	CombatFX.Estilo.RECARGA_FX: DistanciaAire.Modo.RECARGA,
	CombatFX.Estilo.TENSA_ARCO: DistanciaAire.Modo.TENSA}
const _MODO_SLIME := {CombatFX.Estilo.SLIME_GOLPE: SlimeAire.Modo.GOLPE, CombatFX.Estilo.SLIME_ESCUPE: SlimeAire.Modo.ESCUPE,
	CombatFX.Estilo.SLIME_TROMBA: SlimeAire.Modo.TROMBA, CombatFX.Estilo.SLIME_TROZO: SlimeAire.Modo.TROZO,
	CombatFX.Estilo.SLIME_IGNICION: SlimeAire.Modo.IGNICION}
# Los de los mutantes de la rata: [la mandibula de BestiaAire (-1 = ninguna), lo de RataAire encima].
const _MODO_RATA := {
	CombatFX.Estilo.RATA_MORDISCO_SOMBRA: [BestiaAire.Modo.MORDISCO_SANGRA, RataAire.Modo.JIRONES],
	CombatFX.Estilo.RATA_FRENESI_SOMBRA: [BestiaAire.Modo.FRENESI, RataAire.Modo.JIRONES],
	CombatFX.Estilo.RATA_MORDISCO_CRISTAL: [BestiaAire.Modo.MORDISCO_SANGRA, RataAire.Modo.ESQUIRLAS],
	CombatFX.Estilo.RATA_FRENESI_CRISTAL: [BestiaAire.Modo.FRENESI, RataAire.Modo.ESQUIRLAS],
	CombatFX.Estilo.RATA_CORTE_CRISTAL: [-1, RataAire.Modo.CORTE],
	CombatFX.Estilo.RATA_VELO: [-1, RataAire.Modo.VELO]}
const _MODO_BESTIA := {CombatFX.Estilo.BESTIA_MORDISCO: BestiaAire.Modo.MORDISCO,
	CombatFX.Estilo.BESTIA_MORDISCO_SANGRA: BestiaAire.Modo.MORDISCO_SANGRA, CombatFX.Estilo.BESTIA_FRENESI: BestiaAire.Modo.FRENESI,
	CombatFX.Estilo.BESTIA_DENTELLADA: BestiaAire.Modo.DENTELLADA, CombatFX.Estilo.BESTIA_YUGULAR: BestiaAire.Modo.YUGULAR,
	CombatFX.Estilo.BESTIA_COLMILLO: BestiaAire.Modo.COLMILLO, CombatFX.Estilo.BESTIA_CORNADA: BestiaAire.Modo.CORNADA,
	CombatFX.Estilo.BESTIA_CHOQUE: BestiaAire.Modo.CHOQUE, CombatFX.Estilo.BESTIA_RAMALAZO: BestiaAire.Modo.RAMALAZO,
	CombatFX.Estilo.BESTIA_PEGOTE: BestiaAire.Modo.PEGOTE}
const _MODO_INSECTO := {CombatFX.Estilo.INSECTO_QUELICEROS: InsectoAire.Modo.QUELICEROS,
	CombatFX.Estilo.INSECTO_PONZONA: InsectoAire.Modo.PONZONA, CombatFX.Estilo.INSECTO_HEBRAS: InsectoAire.Modo.HEBRAS,
	CombatFX.Estilo.INSECTO_PALA: InsectoAire.Modo.PALA, CombatFX.Estilo.INSECTO_ARROLLA: InsectoAire.Modo.ARROLLA,
	CombatFX.Estilo.INSECTO_CAPARAZON: InsectoAire.Modo.CAPARAZON,
	CombatFX.Estilo.INSECTO_FORCIPULAS: InsectoAire.Modo.FORCIPULAS, CombatFX.Estilo.INSECTO_PATITAS: InsectoAire.Modo.PATITAS,
	CombatFX.Estilo.INSECTO_APRETON: InsectoAire.Modo.APRETON,
	CombatFX.Estilo.INSECTO_TAJO: InsectoAire.Modo.TAJO, CombatFX.Estilo.INSECTO_GUADANA: InsectoAire.Modo.GUADANA,
	CombatFX.Estilo.INSECTO_ESTOCADA: InsectoAire.Modo.ESTOCADA, CombatFX.Estilo.INSECTO_VIENTO: InsectoAire.Modo.VIENTO}

const _ESTILOS_MICONIDO := [CombatFX.Estilo.SIMA_PORRAZO, CombatFX.Estilo.SIMA_TOS, CombatFX.Estilo.SIMA_LATIGO,
	CombatFX.Estilo.SIMA_ESTOCADA, CombatFX.Estilo.SIMA_DESTELLO, CombatFX.Estilo.SIMA_ATRAE]


# (12/11) LA POLILLA Y SUS MUTANTES, en pixel y sin rejilla (los de su lamina aprobada), cada uno en el color de quien
# lo lanza: lila la normal y la de luto, oro la Vigilia dorada, ceniza la Mortaja alada y rojo la Polilla insomne.
#   ALA      el basico: el roce de ala en la cara (5 dirs)
#   POLVO    el polvo en la cara (el Aleteo, las nubes, los conos, la pasiva de tocarla); el velo/miedo, al impacto
#   ATRAE    el Insomnio: las motas rojas que tiran de los de cerca, sobre ella
const _ESTILOS_POLILLA := [CombatFX.Estilo.SIMA_ALA, CombatFX.Estilo.SIMA_POLVO, CombatFX.Estilo.SIMA_VELO,
	CombatFX.Estilo.SIMA_ATRAE]


# (13/11) LA ABERRACION Y SUS MUTANTES, en pixel y sin rejilla (los de su lamina aprobada). La electricidad, violeta por
# fuera y cian por dentro (no el azul de la araña).
#   TENTACULO  el basico y el Latigazo (base y Masa): el tentaculo SALE DEL QUE AZOTA en su sprite (Aberracion3DSprites.punta)
#              hasta quien recibe, y alli el destello y el verdugon; la Masa, con su lila y las chispas. El Chispazo del Ojo
#              va por ABERRACION_CHISPAZO.
#   MIRADA     sobre quien pilla la Mirada del vacio: el ojo negro y el Miedo (el cono lo pinta su gesto)
#   CHISPAZO / RAYO / CUELGAN / CHISPAS / CONDUCTORA  lo electrico, ver CombatFX.Estilo
const _ESTILOS_ABERRACION := [CombatFX.Estilo.FIERA_TENTACULO, CombatFX.Estilo.FIERA_MIRADA,
	CombatFX.Estilo.ABERRACION_CHISPAZO, CombatFX.Estilo.ABERRACION_RAYO, CombatFX.Estilo.ABERRACION_CUELGAN,
	CombatFX.Estilo.ABERRACION_CHISPAS, CombatFX.Estilo.ABERRACION_CONDUCTORA]


# (18/11) LA CHUPASIMAS Y SUS MUTANTES, en pixel y sin rejilla (los de su lamina aprobada,
# tools/sprites_sdf/chupasimas_efectos_horno.py):
#   VENTOSA  el basico, el Adherirse y el Sorbo: la ventosa llega abierta y se cierra en la cara (de dientes; en azul la de
#            quien bebe mana: la Vidriada y lo magico de la Madre), y si bebe, gotas AZULES de la victima a su boca
#   CHUPADA  cada chupada del Drenaje: gotas de sangre (la normal y el Coagulo), de mana (la Vidriada) o de las dos (la
#            Madre); a quien tiene la Costra de sangre, ademas, la costra SE LE CUAJA por el lomo
#   ABERRACION_RAYO (el estilo del Rayo del ojo, que es el suyo de mapa): el RAYO DE MANA, un haz recto de la boca al final
#            de su linea con el GROSOR DE LA CARGA, que viaja en el peso del golpe (CombatEnemigos._peso_rayo)
# Lo de la costra que no sale de un golpe suyo (romperse, chorrear con el agua) va en _tick_costra y en _chupasimas_recibe.
const _ESTILOS_CHUPASIMAS := [CombatFX.Estilo.SIMA_VENTOSA, CombatFX.Estilo.SIMA_CHUPADA, CombatFX.Estilo.ABERRACION_RAYO]


# (18/11) EL CHILLON Y SUS MUTANTES, en pixel y sin rejilla (los de su lamina aprobada,
# tools/sprites_sdf/chillon_efectos_horno.py). Por cada uno que recibe:
#   SIMA_PALETOS  el basico y cada mordisco del Picado: los dos paletos, por la linea del mordisco (y el eco al que va en
#                 sigilo, como antes)
#   SIMA_OIDOS    el Chillido: los oidos en blanco y tiembla. El CHILLIDO DE OSCURIDAD (su gesto 'chillido_oscuro', que viaja)
#                 usa el mismo estilo: a quien se queda A oscuras se le apaga la luz y, si quien chilla Bebe la luz, unas
#                 motas de luz vuelan de el al bicho.
# Lo del suelo (la sombra del Chillido de oscuridad y las ondas del normal) lo pinta SueloRoto (CHILLON_SOMBRA/CONO).
# (20/11) EL ACECHADOR Y SUS MUTANTES (la Sombra sin rostro pega con su mismo kit; el Cazador, su basico y su Salto), en
# pixel y sin rejilla (los de su lamina aprobada, tools/sprites_sdf/acechador_efectos_horno.py). Por cada uno que recibe:
#   FIERA_FAUCES      el basico: las fauces se cierran y destello
#   FIERA_ZARPA       cada golpe del Zarpazo doble: tres zarpazos, el primero con una mano y el segundo con la otra
#   FIERA_YUGULAR     el Salto: la estela oscura en arco desde donde despega y, al caer, el bocado con la sangre
#   FIERA_DENTELLADA  cada mordisco: el bocado con la sangre (la sangre va en la hoja: no se suma la de SangreMapa)
const _ESTILOS_ACECHADOR := [CombatFX.Estilo.FIERA_FAUCES, CombatFX.Estilo.FIERA_ZARPA, CombatFX.Estilo.FIERA_YUGULAR,
	CombatFX.Estilo.FIERA_DENTELLADA]


const _ESTILOS_CHILLON := [CombatFX.Estilo.SIMA_PALETOS, CombatFX.Estilo.SIMA_OIDOS]


const _MODO_SIMA := {CombatFX.Estilo.SIMA_PORRAZO: SimaAire.Modo.PORRAZO, CombatFX.Estilo.SIMA_TOS: SimaAire.Modo.TOS,
	CombatFX.Estilo.SIMA_LATIGO: SimaAire.Modo.LATIGO, CombatFX.Estilo.SIMA_VENTOSA: SimaAire.Modo.VENTOSA,
	CombatFX.Estilo.SIMA_CHUPADA: SimaAire.Modo.CHUPADA, CombatFX.Estilo.SIMA_OIDOS: SimaAire.Modo.OIDOS,
	CombatFX.Estilo.SIMA_PALETOS: SimaAire.Modo.PALETOS, CombatFX.Estilo.SIMA_ALA: SimaAire.Modo.ALA,
	CombatFX.Estilo.SIMA_POLVO: SimaAire.Modo.POLVO, CombatFX.Estilo.SIMA_VELO: SimaAire.Modo.VELO}

# ------------------------------------------------------------
#  LAS PASIVAS DEL REPASO Y LOS AVISOS (30/09, PasivaAire; ver la memoria pasivas-de-enemigos)
# ------------------------------------------------------------
const EMBOSCADA_BOCA := 1.5    # el mordisco de la araña a quien esta en su tela, mas grande
const REVELADO_ECO := 0.8      # lo que se le ve entero al que pilla el eco, desde que le llega
const AVISO_INMUNE_C := Color(0.8, 0.85, 0.95)


const _MODO_GARGOLA := {CombatFX.Estilo.GARGOLA_ZARPA: ConstructoAire.Modo.SURCOS,
	CombatFX.Estilo.GARGOLA_PICADO: ConstructoAire.Modo.PICADO, CombatFX.Estilo.GARGOLA_PETREA: ConstructoAire.Modo.PETREA,
	CombatFX.Estilo.COLOSO_MAZO: ConstructoAire.Modo.MAZO, CombatFX.Estilo.COLOSO_SISMO: ConstructoAire.Modo.SISMO}

const _MODO_FIERA := {CombatFX.Estilo.FIERA_TESTARAZO: FieraAire.Modo.TESTARAZO,
	CombatFX.Estilo.FIERA_ZARPA: FieraAire.Modo.ZARPA, CombatFX.Estilo.FIERA_PLACA: FieraAire.Modo.PLACA,
	CombatFX.Estilo.FIERA_FAUCES: FieraAire.Modo.FAUCES, CombatFX.Estilo.FIERA_YUGULAR: FieraAire.Modo.YUGULAR,
	CombatFX.Estilo.FIERA_DENTELLADA: FieraAire.Modo.DENTELLADA,
	CombatFX.Estilo.FIERA_TENTACULO: FieraAire.Modo.TENTACULO, CombatFX.Estilo.FIERA_MIRADA: FieraAire.Modo.MIRADA}

# EL FILO DE AIRE (05/11): un golpe de VIENTO de los tuyos con el estilo de su arma es el corte del set; se pinta el mismo
# golpe del arma, tenido de viento (CapaPixel.tinte). Llega igual al espejo: el elemento viaja con el golpe.
func _on_dibujo_mapa(ev: Dictionary, vuelo: float) -> void:
	var a_t: Combatant = _de_bloque(ev["ba"]) if ev.has("ba") else null
	var de_viento: bool = int(ev.get("elem", -1)) == Elementos.Elemento.VIENTO and a_t != null 		and _pantalla._aliados.has(a_t) and int(ev.get("estilo", 0)) != CombatFX.Estilo.INSECTO_VIENTO
	if de_viento:
		CapaPixel.tinte = CapaPixel.TINTE_VIENTO
	_dibujo_mapa(ev, vuelo)
	CapaPixel.tinte = Color.WHITE


func _dibujo_mapa(ev: Dictionary, vuelo: float) -> void:
	if int(ev.get("estilo", 0)) >= CombatFX.Estilo.PASIVA_LLAMADA and int(ev.get("estilo", 0)) <= CombatFX.Estilo.AVISO_INMUNE 			or int(ev.get("estilo", 0)) == CombatFX.Estilo.AVISO_REACCION or int(ev.get("estilo", 0)) >= CombatFX.Estilo.ARBOL_EXPLOSION:
		_tm.pasivas_vista._dibujo_pasiva(ev, vuelo)
		return
	var arena: ArenaCombate = _tm._arena()
	if arena == null:
		return
	var v: Combatant = _de_bloque(ev["bv"])
	var a: Combatant = _de_bloque(ev["ba"])
	var estilo: int = int(ev.get("estilo", 0))
	# LA CRIA, AUNQUE AUN NO TENGA CUERPO (13/10, C3): en el espejo el escupitajo llega antes que su cuerpo (lo crea
	# el dueño del piso, otro proceso). Su vuelo ya esta apuntado y espera al cuerpo (_tick_deslices); si aqui se
	# exigia el cuerpo, el escupitajo se perdia y la cria se quedaba escondida esperandolo.
	# LA LLAMADA DEL REY RATA (31/10): la grieta se abre junto al rey (a) y la rata (v), que esperaba escondida en ella,
	# salta fuera al abrirse. Como la cria, aunque aun no tenga cuerpo.
	if v != null and estilo == CombatFX.Estilo.REY_LLAMADA:
		_tm.crias._salir_de_grieta(v, int(ev.get("semilla", 1)))
		return
	# LOS DEL JABALI (31/10): las ESPORAS del ancestral (en el, v) y el REFLEJO de sus drusas (de el, a, al lanzador, v).
	if v != null and estilo == CombatFX.Estilo.JABALI_ESPORAS and _tm.cuerpo_de(v) != null:
		JabaliAire.esporas(arena, _tm.pies_de(v), v.esporas_radio, (int(ev.get("semilla", 1)) | 1), vuelo)
		return
	# (12/11) LA MIRADA QUE DEVUELVE de la Polilla insomne: el destello en sus ojos y la bola roja que vuelve.
	if v != null and estilo == CombatFX.Estilo.JABALI_REFLEJO and _tm.cuerpo_de(v) != null and a != null \
			and _tm.pixel_bichos._de_las_polillas(_tm.cuerpo_de(a)):
		var ritmo_m: float = _pantalla._fx.escala_tiempo if _pantalla._fx != null else 1.0
		var ojos: Vector2 = EfectoPixel.centro_sprite(_tm.cuerpo_de(a), _tm.pies_de(a))
		var esp_m: float = maxf(vuelo - JabaliAire.T_DESTELLO - JabaliAire.T_VUELO, 0.0)
		EfectoPixel.lanzar(arena, "polilla", "mirada", ojos, 0, null, esp_m, -1.0, ritmo_m)
		var llega: EfectoPixel = EfectoPixel.lanzar(arena, "polilla", "mirada_llega", _tm.pies_de(v), 0, null,
			esp_m + JabaliAire.T_DESTELLO + JabaliAire.T_VUELO, -1.0, ritmo_m)
		if llega != null:
			llega.poner_vuelo("polilla", "mirada_bola", ojos, _tm.bulto_de(v).get_center(), JabaliAire.ALTO_BOLA, JabaliAire.T_VUELO)
		return
	if v != null and estilo == CombatFX.Estilo.JABALI_REFLEJO and _tm.cuerpo_de(v) != null and a != null and _tm.cuerpo_de(a) != null:
		var caja_j: Rect2 = _tm.bulto_de(a)
		var mira_j: Vector2 = _tm.pasivas_vista._mira_de(_tm.cuerpo_de(a))
		JabaliAire.reflejo(arena, caja_j.get_center() + Vector2(mira_j.x * caja_j.size.x * 0.45, mira_j.y * caja_j.size.y * 0.3),
			_tm.bulto_de(v).get_center(), (int(ev.get("semilla", 1)) | 1), maxf(vuelo - JabaliAire.T_DESTELLO - JabaliAire.T_VUELO, 0.0))
		return
	# LOS DEL TRENT (03/11): el Espantajo (a) CHUPA a un enraizado (v): los hilos violeta de el hasta sus pies; y la
	# garrapata hinchada (v) REVIENTA al morir.
	if v != null and estilo == CombatFX.Estilo.TRENT_CHUPAR and _tm.cuerpo_de(v) != null and a != null and _tm.cuerpo_de(a) != null:
		TrentAire.chupar(arena, _tm.pies_de(v), _tm.pies_de(a), 0, (int(ev.get("semilla", 1)) ^ (int(ev.get("pos_tanda", 0)) * 7919)) | 1)
		return
	if v != null and estilo == CombatFX.Estilo.AMBAR_REVIENTA and _tm.cuerpo_de(v) != null:
		AmbarAire.revienta(arena, _tm.pies_de(v), v.revienta_radio, (int(ev.get("semilla", 1)) | 1), vuelo)
		return
	# EL TAPAZO (31/10): en quien lo recibe (v), el campanazo de la tapa y la chatarra que salta hacia donde le empuja.
	if v != null and estilo == CombatFX.Estilo.REY_CAMPANAZO and _tm.cuerpo_de(v) != null:
		var caja_t: Rect2 = _tm.bulto_de(v)
		var empuja: Vector2 = _tm.pies_de(v) - _tm.pies_de(a) if a != null and _tm.cuerpo_de(a) != null else Vector2.RIGHT
		var sem_t: int = (int(ev.get("semilla", 1)) ^ (int(ev.get("pos_tanda", 0)) * 7919)) | 1
		ReyRataAire.golpe(arena, ReyRataAire.Modo.CAMPANAZO, caja_t.get_center(), empuja,
			maxf(caja_t.size.x, caja_t.size.y) * 0.5, sem_t, vuelo)
		ReyRataAire.golpe(arena, ReyRataAire.Modo.CHATARRA, _tm.pies_de(v), empuja, 10.0, sem_t + 1, vuelo)
		return
	if v != null and estilo == CombatFX.Estilo.CRIA_LANZADA:
		# La cria sale AHORA, cuando la escupe: vuela una bola de baba del color del Rey, desde su cuerpo (lanzar_cria,
		# _tick_deslices). Aqui y en el espejo, que tambien recibe el escupitajo.
		if a != null and _tm.cuerpo_de(a) != null:
			_tm.crias._soltar_cria(v, vuelo, _tm.bulto_de(a).get_center(), a.color_visual)
		else:
			_tm.crias._soltar_cria(v, vuelo)
		return
	if v == null or _tm.cuerpo_de(v) == null:
		return
	var ritmo: float = _pantalla._fx.escala_tiempo if _pantalla._fx != null else 1.0
	# (18/11) LA COSTRA DE SANGRE CHORREA con el agua (el Coagulo y la Madre de las simas), pegue quien pegue.
	_tm.pixel_bichos._chupasimas_recibe(arena, ev, v, vuelo, ritmo)
	var semilla: int = (int(ev.get("semilla", 1)) ^ (int(ev.get("pos_tanda", 0)) * 7919)) | 1
	# (27/12) LOS PERSONAJES NUEVOS: si sus efectos nuevos ya pintan este golpe (efectos_sdf.gd, los lanza su gesto), el viejo no.
	if a != null and _pantalla._aliados.has(a) and _TEfectosSdf.tapa_golpes(_tm.cuerpo_de(a)) and estilo < CombatFX.Estilo.CURACION_LUZ:
		return
	if _TVacio.en_cuerpo(arena, _tm, ev, a, v, vuelo, ritmo):   # (13/12) un arma con el Vacío puesto
		return
	# LOS DEL SLIME PROFUNDO (07/10): el pinchazo de la anemona, del slime (a) a quien le pega (v); el destello helado,
	# en los pies de quien se queda congelado (v).
	if estilo == CombatFX.Estilo.PROFUNDO_ANEMONA or estilo == CombatFX.Estilo.PROFUNDO_HELADA:
		var caja_p: Rect2 = _tm.bulto_de(a) if a != null and _tm.cuerpo_de(a) != null else Rect2()
		ProfundoAire.sobre_cuerpo(arena, ProfundoAire.Modo.ANEMONA if estilo == CombatFX.Estilo.PROFUNDO_ANEMONA 			else ProfundoAire.Modo.HELADA, caja_p, _tm.bulto_de(v), _tm.pies_de(v), semilla, vuelo, ritmo)
		return
	# LOS DEL REY SLIME (07/10): la coronita del Decreto sobre el señalado (v); el Tributo, del subdito caido (a) al rey (v).
	if estilo == CombatFX.Estilo.REY_DECRETO or estilo == CombatFX.Estilo.REY_TRIBUTO:
		var caja_a: Rect2 = _tm.bulto_de(a) if a != null and _tm.cuerpo_de(a) != null else Rect2()
		ReyAire.sobre_cuerpo(arena, ReyAire.Modo.DECRETO if estilo == CombatFX.Estilo.REY_DECRETO else ReyAire.Modo.TRIBUTO,
			caja_a, _tm.bulto_de(v), semilla, vuelo, ritmo)
		return
	# EL ARCO Y LA BALLESTA (DistanciaAire, 02/10): del pecho del que tira al cuerpo que recibe; se queda clavada.
	if estilo in _MODO_DISTANCIA:
		var desde_d: Vector2 = _tm.bulto_de(a).get_center() if a != null and _tm.cuerpo_de(a) != null \
			else _tm.bulto_de(v).get_center() - Vector2(60.0, 0.0)
		DistanciaAire.disparo(arena, int(_MODO_DISTANCIA[estilo]), desde_d, _tm.bulto_de(v), _tm.cuerpo_de(v),
			bool(ev.get("evadido", false)), bool(ev.get("crit", false)), semilla, vuelo, ritmo,
			DistanciaAire.punta_de_semilla(int(ev.get("semilla", 0))))
		return
	if estilo == CombatFX.Estilo.IMBUIR_FILO:
		DagaAire.ponzona(arena, _tm.cuerpo_de(v).get("_muneco"), semilla, vuelo, ritmo)
		return
	# LOS SLIMES (SlimeAire, 28/09): del cuerpo del slime (un poco por encima de su centro: la boca) al que recibe.
	if estilo in _MODO_SLIME:
		var desde_s: Vector2 = _tm.bulto_de(a).get_center() - Vector2(0.0, _tm.bulto_de(a).size.y * 0.15) 			if a != null and _tm.cuerpo_de(a) != null else _tm.bulto_de(v).get_center() - Vector2(30.0, 0.0)
		# (al Rey destronado no le vuelve el trozo: se queda en el suelo, es su pedazo)
		SlimeAire.sobre_cuerpo(arena, int(_MODO_SLIME[estilo]), desde_s, _tm.bulto_de(v), ev.get("color", Color.WHITE),
			semilla, vuelo, ritmo, a == null or a.mutacion != &"destronado")
		return
	# LOS MUTANTES DE LA RATA (30/10): las mandibulas de la rata (BestiaAire) y, encima, lo suyo (RataAire): jirones de
	# sombra, esquirlas de cristal (ahumado si es la de cuarzo: lo dice su color), el corte de cristal y el velo.
	if estilo in _MODO_RATA:
		var desde_r: Vector2 = _tm.bulto_de(a).get_center() if a != null and _tm.cuerpo_de(a) != null else _tm.bulto_de(v).get_center() - Vector2(30.0, 0.0)
		var par: Array = _MODO_RATA[estilo]
		if int(par[0]) >= 0:
			BestiaAire.sobre_cuerpo(arena, int(par[0]), desde_r, _tm.bulto_de(v), semilla, vuelo, ritmo,
				_tm.bulto_de(a).size.x if a != null and _tm.cuerpo_de(a) != null else -1.0)
		RataAire.sobre_cuerpo(arena, int(par[1]), desde_r, _tm.bulto_de(v), a.color_visual if a != null else Color.WHITE,
			semilla + 1, vuelo, ritmo)
		return
	# LAS BESTIAS (BestiaAire, 28/09): las mandibulas de la rata, de quien muerde al que recibe.
	if estilo in _MODO_BESTIA:
		var desde_b: Vector2 = _tm.bulto_de(a).get_center() if a != null and _tm.cuerpo_de(a) != null else _tm.bulto_de(v).get_center() - Vector2(30.0, 0.0)
		# La Cornada levanta al que engancha: se le pasa su dibujo (el muñeco o el sprite, como la esquiva).
		var cu_b: Node2D = _tm.cuerpo_de(v)
		var dib_b = null
		if estilo == CombatFX.Estilo.BESTIA_CORNADA:
			dib_b = cu_b.get("_muneco") if cu_b.get("_muneco") is Node2D else cu_b.get("_sprite")
		BestiaAire.sobre_cuerpo(arena, int(_MODO_BESTIA[estilo]), desde_b, _tm.bulto_de(v), semilla, vuelo, ritmo,
			_tm.bulto_de(a).size.x if a != null and _tm.cuerpo_de(a) != null else -1.0, dib_b as CanvasItem)
		return
	# LOS INSECTOIDES (InsectoAire, 29/09): los colmillos de la araña, a SU escala, de quien muerde al que recibe.
	if estilo in _MODO_INSECTO:
		var desde_i: Vector2 = _tm.bulto_de(a).get_center() if a != null and _tm.cuerpo_de(a) != null \
			else _tm.bulto_de(v).get_center() - Vector2(30.0, 0.0)
		# LA EMBOSCADA (la araña, 30/09): al que esta en su tela, la tela late bajo el y el mordisco sale mas grande.
		var boca_i: float = _tm.bulto_de(a).size.x if a != null and _tm.cuerpo_de(a) != null else -1.0
		# EL CORTE DE VIENTO (05/11, Filo de aire y la Segadora): la media luna vuela hasta el y llega con su impacto.
		if estilo == CombatFX.Estilo.INSECTO_VIENTO:
			CorteVientoAire.lanzar(arena, desde_i, _tm.bulto_de(v), vuelo, ritmo)
		if estilo in [CombatFX.Estilo.INSECTO_QUELICEROS, CombatFX.Estilo.INSECTO_PONZONA] and _tm.pasivas_vista.emboscada(a, v):
			boca_i *= EMBOSCADA_BOCA
			PasivaAire.sobre_cuerpo(arena, PasivaAire.Modo.LATIDO, _tm.bulto_de(a), _tm.bulto_de(v), _tm.pies_de(v), semilla, vuelo, ritmo)
		# LA DOBLE GUADAÑA: cada golpe cae desde el lado de SU mitad (tanda 0 = la izquierda, 1 = la derecha; ver
		# mitades_que_toca). El tajo del basico, del brazo que acaba de desplegar su sprite (gesto_bicho_en_mapa).
		var lado_i: float = 1.0
		if estilo == CombatFX.Estilo.INSECTO_TAJO:
			lado_i = float(_tm.cuerpo_de(a).get_meta("lado_basico", -1.0)) if a != null and _tm.cuerpo_de(a) != null else -1.0
		elif estilo == CombatFX.Estilo.INSECTO_GUADANA:
			lado_i = -1.0 if int(ev.get("tanda", 0)) % 2 == 0 else 1.0
		if estilo == CombatFX.Estilo.INSECTO_CAPARAZON:
			for quien in [v, a]:
				if quien != null and _tm.cuerpo_de(quien) != null and _tm.cuerpo_de(quien).get("_sprite") is AnimatedSprite2D:
					GrietaPixel.reflejo(_tm.cuerpo_de(quien).get("_sprite"), vuelo, 0.4 / maxf(ritmo, 0.05))
					break
		# LA SEGADORA (05/11): ahi 'boca' dice si su hoja es de METAL (sus mutantes: los que tienen Siega).
		if estilo in [CombatFX.Estilo.INSECTO_TAJO, CombatFX.Estilo.INSECTO_GUADANA, CombatFX.Estilo.INSECTO_ESTOCADA]:
			boca_i = 1.0 if a != null and _tm.cuerpo_de(a) != null and _tm.gestos._tiene_anim_bicho(_tm.cuerpo_de(a), "siega") else -1.0
		InsectoAire.sobre_cuerpo(arena, int(_MODO_INSECTO[estilo]), desde_i, _tm.bulto_de(v), semilla, vuelo, ritmo,
			boca_i, float(ev.get("peso", 1.0)), lado_i)
		if estilo == CombatFX.Estilo.INSECTO_FORCIPULAS or estilo == CombatFX.Estilo.INSECTO_APRETON:
			lado_i = 0.0
		# EL COLOR DE CADA CABEZA (05/11): el basico en U y la Pinza, un golpe de cada una; la libre es la B.
		if estilo == CombatFX.Estilo.INSECTO_FORCIPULAS and a != null and _tm.gestos._tiene_anim_bicho(_tm.cuerpo_de(a), "libre_idle"):
			lado_i = 1.0 if _vis_enrosque.has(a) or int(ev.get("tanda", 0)) % 2 == 1 else -1.0
		elif estilo == CombatFX.Estilo.INSECTO_APRETON and a != null and _tm.gestos._tiene_anim_bicho(_tm.cuerpo_de(a), "libre_idle"):
			lado_i = -1.0
			if _vis_enrosque.has(a):
				for p_e in _vis_enrosque[a]["piezas"]:
					if p_e["presa"] == v and String(p_e["suf"]) == "_b":
						lado_i = 1.0
		# LA CABEZA LIBRE (el Bicefalo): el que esta enroscado y muerde a otro, lo muerde con ella. Por aqui para que se vea
		# igual en todas las pantallas.
		if estilo == CombatFX.Estilo.INSECTO_FORCIPULAS and a != null and _vis_enrosque.has(a):
			_tm.agarres.morder_vis_libre(a, v)
		# EL APRETON del Enrosque: el sprite enroscado aprieta y la presa tiembla.
		if estilo == CombatFX.Estilo.INSECTO_APRETON:
			if a != null:
				_tm.agarres._apretar_vis_enrosque(a)
			_tm.agarres._temblar_presa(v, vuelo)
		return
	# LA CHUPASIMAS Y SUS MUTANTES EN PIXEL (18/11, tools/sprites_sdf/chupasimas_efectos_horno.py).
	if estilo in _ESTILOS_CHUPASIMAS and a != null and _tm.pixel_bichos._de_las_chupasimas(_tm.cuerpo_de(a)):
		_tm.pixel_bichos._chupasimas_pixel(arena, ev, estilo, a, v, vuelo, ritmo)
		return
	# LA ABERRACION Y SUS MUTANTES EN PIXEL (13/11, tools/sprites_sdf/aberracion_efectos_horno.py).
	if estilo in _ESTILOS_ABERRACION and a != null and _tm.pixel_bichos._de_las_aberraciones(_tm.cuerpo_de(a)):
		_tm.pixel_bichos._aberracion_pixel(arena, estilo, a, v, vuelo, ritmo)
		return
	# LA POLILLA Y SUS MUTANTES EN PIXEL (12/11, tools/sprites_sdf/polilla_efectos_horno.py).
	if estilo in _ESTILOS_POLILLA and a != null and _tm.pixel_bichos._de_las_polillas(_tm.cuerpo_de(a)):
		_tm.pixel_bichos._polilla_pixel(arena, estilo, a, v, vuelo, ritmo)
		return
	# EL ACECHADOR Y SUS MUTANTES EN PIXEL (20/11, tools/sprites_sdf/acechador_efectos_horno.py). Antes que FieraAire:
	# el Zarpazo lo comparte con la bestia acorazada, que sigue con lo suyo.
	if estilo in _ESTILOS_ACECHADOR and a != null and _tm.pixel_bichos._de_los_acechadores(_tm.cuerpo_de(a)):
		_tm.pixel_bichos._acechador_pixel(arena, ev, estilo, a, v, vuelo, ritmo)
		return
	# Y LAS DEL CAZADOR LUNAR por su gesto (llevan un estilo generico): la MEDIA LUNA, su hoja de luna una vez por accion;
	# la MARCA (la creciente la pone _tick_marcas mientras dure) y la CAIDA (la luna del cielo) no pintan nada sobre cada uno.
	# (20/11) por SU ESTILO (CombatFX.Estilo.LUNA_*): con el del chillido no llegaban nunca aqui.
	if estilo == CombatFX.Estilo.LUNA_MEDIA and a != null:
		_tm.pixel_bichos._media_luna_pixel(arena, ev, a, v, vuelo, ritmo)
		return
	if estilo == CombatFX.Estilo.LUNA_CAIDA and a != null:
		_tm.pixel_bichos._caida_luna(ev, a, v, vuelo)
		return
	if estilo == CombatFX.Estilo.LUNA_MARCA:
		return
	# EL CHILLON Y SUS MUTANTES EN PIXEL (18/11, tools/sprites_sdf/chillon_efectos_horno.py).
	if estilo in _ESTILOS_CHILLON and a != null and _tm.pixel_bichos._de_los_chillones(_tm.cuerpo_de(a)):
		_tm.pixel_bichos._chillon_pixel(arena, ev, estilo, a, v, vuelo, ritmo, semilla)
		return
	# EL MICONIDO Y SUS MUTANTES EN PIXEL (10/11, tools/sprites_sdf/miconido_efectos_horno.py).
	if estilo in _ESTILOS_MICONIDO and a != null and _tm.pixel_bichos._de_los_miconidos(_tm.cuerpo_de(a)):
		_tm.pixel_bichos._miconido_pixel(arena, estilo, a, v, vuelo, ritmo)
		return
	# LAS SIMAS (SimaAire, 30/09): del cuerpo de quien lo lanza (su mano, su tamaño, sus colores) al que recibe.
	if estilo in _MODO_SIMA:
		var caja_a: Rect2 = _tm.bulto_de(a) if a != null and _tm.cuerpo_de(a) != null else Rect2()
		# LA ECOLOCALIZACION (el chillon, 30/09): al que va en sigilo le llega su eco y se le ve entero un momento.
		if estilo == CombatFX.Estilo.SIMA_PALETOS and a != null and a.ecolocaliza and v.en_sigilo():
			var eco: PasivaAire = PasivaAire.sobre_cuerpo(arena, PasivaAire.Modo.ECO, caja_a, _tm.bulto_de(v), _tm.pies_de(v), semilla,
				vuelo, ritmo)
			if eco != null:
				_tm.cuerpo_de(v).set_meta(&"revelado_hasta", _pantalla.reloj_ms
					+ int((eco._viaje - vuelo + REVELADO_ECO) * 1000.0 / maxf(ritmo, 0.05)))
		var col_s: Color = a.color_visual if a != null else Color(0.52, 0.46, 0.3)
		SimaAire.sobre_cuerpo(arena, int(_MODO_SIMA[estilo]), caja_a, _tm.bulto_de(v), _tm.pies_de(v), col_s, semilla, vuelo, ritmo,
			_tm.pies_de(a) if a != null and _tm.cuerpo_de(a) != null else Vector2.INF)
		# LOS OIDOS EN BLANCO: la figura tiembla, como con el Chillido del rey rata.
		if estilo == CombatFX.Estilo.SIMA_OIDOS:
			_tm.agarres._temblar_presa(v, vuelo)
		# EL LATIGO ATA CON SU CARNE: si le enraiza, el atado es el de cordones de micelio y no las raices del trent.
		if estilo == CombatFX.Estilo.SIMA_LATIGO:
			_tm.cuerpo_de(v).set_meta("atado_micelio", col_s)
			var viejo = _raices.get(v)
			if viejo is BestiaAire:
				_raices.erase(v)
				if is_instance_valid(viejo):
					(viejo as BestiaAire).secar()
		return
	# LA GARGOLA (ConstructoAire, 30/09): los surcos del zarpazo, la losa del Picado y la piedra de la Mirada, en su
	# basalto.
	# EL COLOSO NO SE MUEVE (Imparable, 01/10): se clava en el suelo y lo dice.
	if estilo == CombatFX.Estilo.COLOSO_CLAVADO:
		ConstructoAire.sobre_cuerpo(arena, ConstructoAire.Modo.CLAVADO, Vector2.ZERO, _tm.bulto_de(v), _tm.pies_de(v), v.color_visual,
			semilla, vuelo, ritmo)
		if _pantalla._fx != null:
			_pantalla._fx.numeros_fx.texto_sobre(ev["bv"], _tm.agarres._texto_aviso_inmune(ev), AVISO_INMUNE_C, 14)
		return
	# EL MINOTAURO (MinotauroAire, 02/10): el hachazo que cae (o se clava en el suelo si lo esquiva), el enganche de la
	# Cornada y el polvo del Pisoton; a los dos ultimos les tiembla la figura. Lo del Barrido va por el suelo (el filo) y la
	# sangre: aqui no pinta nada mas.
	if estilo in [CombatFX.Estilo.MINO_HACHAZO, CombatFX.Estilo.MINO_BARRIDO, CombatFX.Estilo.MINO_CORNADA,
			CombatFX.Estilo.MINO_SISMO]:
		if estilo == CombatFX.Estilo.MINO_BARRIDO:
			return
		var desde_m: Vector2 = _tm.bulto_de(a).get_center() if a != null and _tm.cuerpo_de(a) != null 			else _tm.bulto_de(v).get_center() - Vector2(30.0, 0.0)
		var modo_m: int = {CombatFX.Estilo.MINO_HACHAZO: MinotauroAire.Modo.HACHAZO,
			CombatFX.Estilo.MINO_CORNADA: MinotauroAire.Modo.CORNADA, CombatFX.Estilo.MINO_SISMO: MinotauroAire.Modo.SISMO}[estilo]
		MinotauroAire.sobre_cuerpo(arena, modo_m, desde_m, _tm.bulto_de(v), _tm.pies_de(v), semilla, vuelo, ritmo,
			bool(ev.get("evadido", false)))
		if estilo != CombatFX.Estilo.MINO_HACHAZO and not bool(ev.get("evadido", false)):
			var cu_m: Node2D = _tm.cuerpo_de(v)
			var dib_m = cu_m.get("_muneco") if cu_m.get("_muneco") is Node2D else cu_m.get("_sprite")
			BestiaAire.temblor(arena, dib_m as CanvasItem, _tm.bulto_de(v), semilla, vuelo, ritmo)
		return
	# Al que le pilla el Pisoton le tiembla la figura (como el Chillido).
	if estilo == CombatFX.Estilo.COLOSO_SISMO:
		var cu_s: Node2D = _tm.cuerpo_de(v)
		var dib_s = cu_s.get("_muneco") if cu_s.get("_muneco") is Node2D else cu_s.get("_sprite")
		BestiaAire.temblor(arena, dib_s as CanvasItem, _tm.bulto_de(v), semilla, vuelo, ritmo)
	if estilo in _MODO_GARGOLA:
		var desde_g: Vector2 = _tm.bulto_de(a).get_center() if a != null and _tm.cuerpo_de(a) != null \
			else _tm.bulto_de(v).get_center() - Vector2(30.0, 0.0)
		ConstructoAire.sobre_cuerpo(arena, int(_MODO_GARGOLA[estilo]), desde_g, _tm.bulto_de(v), _tm.pies_de(v),
			a.color_visual if a != null else ConstructoAire.BASALTO, semilla, vuelo, ritmo,
			1.3 if estilo == CombatFX.Estilo.GARGOLA_PICADO else (1.5 if estilo == CombatFX.Estilo.COLOSO_MAZO else 1.0))
		return
	# LOS CONSTRUCTOS (ConstructoAire, 30/09): el aplaston de barro del golem sobre el que recibe, con su arcilla.
	if estilo in [CombatFX.Estilo.CONSTRUCTO_PUNO, CombatFX.Estilo.CONSTRUCTO_MACHACA]:
		var desde_c: Vector2 = _tm.bulto_de(a).get_center() if a != null and _tm.cuerpo_de(a) != null \
			else _tm.bulto_de(v).get_center() - Vector2(30.0, 0.0)
		ConstructoAire.sobre_cuerpo(arena, ConstructoAire.Modo.APLASTON, desde_c, _tm.bulto_de(v), _tm.pies_de(v),
			a.color_visual if a != null else ConstructoAire.ARCILLA, semilla, vuelo, ritmo,
			1.5 if estilo == CombatFX.Estilo.CONSTRUCTO_MACHACA else 1.0)
		return
	# LAS BESTIAS DE LAS SIMAS (FieraAire, 30/09): de quien pega al que recibe, a la escala de quien pega y con el color de
	# su ficha (las placas de la acorazada). El Zarpazo: el primer golpe por un lado y el segundo por el otro.
	if estilo in _MODO_FIERA:
		var desde_f: Vector2 = _tm.bulto_de(a).get_center() if a != null and _tm.cuerpo_de(a) != null 			else _tm.bulto_de(v).get_center() - Vector2(30.0, 0.0)
		var lado_f: float = (-1.0 if int(ev.get("tanda", 0)) % 2 == 0 else 1.0) if estilo == CombatFX.Estilo.FIERA_ZARPA else 0.0
		# El tentaculo de la aberracion: cada golpe del Latigazo brota de un sitio de su masa.
		if estilo == CombatFX.Estilo.FIERA_TENTACULO:
			lado_f = [-1.0, 1.0, 0.01][int(ev.get("tanda", 0)) % 3]
		# La Dentellada arrastra a su victima (su dibujo, como la Cornada); la Yugular sale al despegar, y su estela
		# sigue el arco del salto (el de mover_enemigo).
		var dib_f = null
		if estilo in [CombatFX.Estilo.FIERA_DENTELLADA, CombatFX.Estilo.FIERA_MIRADA]:
			dib_f = _tm.cuerpo_de(v).get("_muneco") if _tm.cuerpo_de(v).get("_muneco") is Node2D else _tm.cuerpo_de(v).get("_sprite")
		var arco_f: float = ALTO_SALTO_BICHO * clampf(_tm.radio_pisa(a) / 10.0, 1.0, 2.5) \
			if estilo == CombatFX.Estilo.FIERA_YUGULAR and a != null and _tm.cuerpo_de(a) != null else 0.0
		FieraAire.sobre_cuerpo(arena, int(_MODO_FIERA[estilo]), desde_f, _tm.bulto_de(v), semilla, vuelo, ritmo,
			_tm.bulto_de(a).size.x if a != null and _tm.cuerpo_de(a) != null else -1.0,
			a.color_visual if a != null else FieraAire.PLACA_C, lado_f, dib_f, arco_f)
		return
	# EL CHILLIDO DEL REY RATA (29/09): al que le pasa la onda le tiembla el dibujo (el muñeco o el sprite, como la
	# esquiva) y le vibra el sonido junto a la cabeza.
	if estilo == CombatFX.Estilo.BESTIA_TEMBLOR:
		var cu_t: Node2D = _tm.cuerpo_de(v)
		var dib_t = cu_t.get("_muneco") if cu_t.get("_muneco") is Node2D else cu_t.get("_sprite")
		BestiaAire.temblor(arena, dib_t as CanvasItem, _tm.bulto_de(v), semilla, vuelo, ritmo)
		return
	# LO DE LAS ARAÑAS MUTANTES (AranaAire): el rebote con el arco de siempre, en SU azul; y lo que sueltan al llenarse.
	if estilo == CombatFX.Estilo.ARANA_ARCO:
		var caja_ar: Rect2 = _tm.bulto_de(v)
		var desde_ar: Vector2 = _tm.bulto_de(a).get_center() if a != null and _tm.cuerpo_de(a) != null else caja_ar.get_center()
		AranaAire.arco(arena, desde_ar, caja_ar.get_center(), false, vuelo, ritmo)
		return
	if estilo == CombatFX.Estilo.ARANA_HILO:
		var caja_hi: Rect2 = _tm.bulto_de(v)
		var desde_hi: Vector2 = _tm.bulto_de(a).get_center() if a != null and _tm.cuerpo_de(a) != null else caja_hi.get_center()
		AranaAire.arco(arena, desde_hi, caja_hi.get_center(), true, vuelo, ritmo)
		return
	if estilo == CombatFX.Estilo.ARANA_DESCARGA:
		AranaAire.rayos(arena, _tm.pies_de(v), 80.0, semilla)
		return
	if estilo == CombatFX.Estilo.ARANA_EXPLOSION:
		AranaAire.fogonazo(arena, _tm.pies_de(v), 60.0, semilla)
		return
	# EL ARCO de una cadena (MagiaAire): del pecho del ultimo tocado (o de quien lo lanza) al pecho de este.
	if estilo == CombatFX.Estilo.ARCO:
		var caja_v: Rect2 = _tm.bulto_de(v)
		var desde_a: Vector2 = _tm.bulto_de(a).get_center() if a != null and _tm.cuerpo_de(a) != null 			else caja_v.get_center() - Vector2(30.0, 0.0)
		var elem_a: int = int(ev.get("elem", Elementos.Elemento.RAYO))
		var col_a: Color = Elementos.color(elem_a) if Elementos.tiene_color(elem_a) else MagiaAire.RAYO
		MagiaAire.arco(arena, desde_a, caja_v.get_center(), col_a, semilla, vuelo, ritmo)
		return
	# LAS MAGIAS SIN GOLPE (MagiaAire): la maldicion sobre el enemigo, la fortaleza sobre el tuyo y el filo que
	# viaja del pecho de quien lo lanza al de quien lo recibe (con el color de su elemento).
	if estilo == CombatFX.Estilo.MALDICION or estilo == CombatFX.Estilo.FORTALECER:
		MagiaAire.sobre_cuerpo(arena, MagiaAire.Modo.MALDICION if estilo == CombatFX.Estilo.MALDICION
			else MagiaAire.Modo.FORTALECER, _tm.bulto_de(v), Color.WHITE, semilla, vuelo, ritmo)
		return
	if estilo == CombatFX.Estilo.IMBUIR_ELEM or estilo == CombatFX.Estilo.IMBUIR_CUERPO:
		var el_i: int = int(ev.get("elem", 0))
		var col_i: Color = Elementos.color(el_i) if Elementos.tiene_color(el_i) else MagiaAire._TAndanadaOla.ARCANO
		var desde_i: Vector2 = _tm.bulto_de(a).get_center() if a != null and _tm.cuerpo_de(a) != null else _tm.bulto_de(v).get_center()
		if el_i == Elementos.Elemento.VACIO:   # (13/12) Heraldo del Vacío: la grieta que corre y las esquirlas que suben a la corona
			preload("res://scripts/fx/vacio/llamada.gd").llegar(arena, _tm.pies_de(a) if a != null and _tm.cuerpo_de(a) != null else _tm.pies_de(v),
				_tm.pies_de(v), _tm.bulto_de(v), semilla, vuelo, ritmo)
			return
		MagiaAire.filo(arena, desde_i, _tm.bulto_de(v), col_i, semilla, vuelo, ritmo, el_i,
			estilo == CombatFX.Estilo.IMBUIR_CUERPO)
		return
	# EL CHORRO DE PETALOS del Manto prismatico (MagiaMayor): del pecho de quien lo lanza al que lo recibe.
	if estilo == CombatFX.Estilo.IMBUIR_PRISMA:
		var desde_p: Vector2 = _tm.bulto_de(a).get_center() if a != null and _tm.cuerpo_de(a) != null else _tm.bulto_de(v).get_center()
		MagiaMayor._TPrisma.petalos_prisma(arena, desde_p, _tm.bulto_de(v), semilla, vuelo, ritmo)
		return
	# EL RAYO DE LA TORMENTA (MagiaMayor): del borde del ojo a sus pies.
	if estilo == CombatFX.Estilo.TORMENTA_RAYO:
		if int(ev.get("elem", 0)) == Elementos.Elemento.VIENTO:   # (13/12) el vendaval de la Tormenta perfecta
			MagiaMayor._TTormentaArbol.vendaval(arena, _tm.pies_de(v), semilla, vuelo, ritmo)
			return
		MagiaMayor._TTormenta.rayo_tormenta(arena, _tm.bulto_de(v), semilla, vuelo, ritmo,
			MagiaMayor._TTormentaArbol.es_mayor(float(ev.get("peso", 1.0))))
		return
	# LA COLUMNA DE LUZ de la cura de grupo (MagiaMayor) sobre cada uno de los tuyos.
	if estilo == CombatFX.Estilo.CURA_GRUPO:
		MagiaMayor._TLuzMayor.columna_luz(arena, _tm.bulto_de(v), semilla, vuelo, ritmo)
		return
	# EL VENDAJE DE LUZ sobre el aliado (MagiaAire.cura).
	if estilo == CombatFX.Estilo.CURACION_LUZ:
		MagiaAire.cura(arena, _tm.bulto_de(v), semilla, vuelo, ritmo)
		return
	# EL DEFENDER no pinta nada: lo que se ve es su postura (el gesto, ver gesto_en_mapa).
	if estilo == CombatFX.Estilo.DEFENSA:
		return
	# EN GUARDIA (sobre ti): el destello por la hoja y la postura en el suelo, mirando al enemigo mas cercano.
	if estilo == CombatFX.Estilo.EN_GUARDIA:
		var mas_cerca: Combatant = null
		var d_min: float = INF
		for e in _pantalla._vivos():
			if e.no_elegible():
				continue
			var d_e: float = _tm.pies_de(e).distance_squared_to(_tm.pies_de(v))
			if d_e < d_min:
				d_min = d_e
				mas_cerca = e
		var hacia_g: Vector2 = (_tm.pies_de(mas_cerca) - _tm.pies_de(v)) if mas_cerca != null else Vector2.RIGHT
		EstoqueAire.postura(arena, EstoqueAire.Modo.GUARDIA, _tm.cuerpo_de(v).get("_muneco"), _tm.pies_de(v), hacia_g,
			semilla, vuelo, ritmo)
		return
	# EL ESTOQUE: todo de punta (EstoqueAire), desde la altura del pecho del que pega.
	if estilo in _MODO_ESTOQUE:
		var caja_e: Rect2 = _tm.bulto_de(v)
		var desde_e: Vector2 = _tm.pies_de(a) + Vector2(0.0, -EstoqueAire.ALTO_TORSO) \
			if a != null and _tm.cuerpo_de(a) != null else caja_e.get_center() - Vector2(20.0, 0.0)
		var modo_e: int = int(_MODO_ESTOQUE[estilo])
		# LAS FINTAS: el amago solo en la primera; las demas son estocadas a secas.
		if modo_e == EstoqueAire.Modo.FINTA and int(ev.get("pos_tanda", 0)) > 0:
			modo_e = EstoqueAire.Modo.PUNZADA
		EstoqueAire.golpe(arena, modo_e, desde_e, caja_e, bool(ev.get("evadido", false)),
			bool(ev.get("crit", false)), int(ev.get("pos_tanda", 0)), semilla, vuelo, ritmo)
		return
	# LAS DE APOYO (ApoyoAire): lo de la huella ya ha salido por el suelo; aqui lo de cada cuerpo.
	if estilo in _MODO_APOYO:
		var m_ap: int = int(_MODO_APOYO[estilo])
		if m_ap < 0:
			return   # el Voto y la Provocacion: todo lo suyo esta en el suelo
		var desde_ap: Vector2 = _tm.pies_de(a) + Vector2(0.0, -ApoyoAire.ALTO_TORSO) \
			if a != null and _tm.cuerpo_de(a) != null else _tm.bulto_de(v).get_center()
		var hacia_ap := Vector2.ZERO
		if m_ap == ApoyoAire.Modo.MURO or m_ap == ApoyoAire.Modo.RODELA:
			var mas_cerca_ap: Combatant = null
			var d_ap: float = INF
			for e in _pantalla._vivos():
				var de: float = _tm.pies_de(e).distance_squared_to(_tm.pies_de(v))
				if de < d_ap:
					d_ap = de
					mas_cerca_ap = e
			hacia_ap = (_tm.pies_de(mas_cerca_ap) - _tm.pies_de(v)) if mas_cerca_ap != null else Vector2.RIGHT
		ApoyoAire.cuerpo(arena, m_ap, desde_ap, _tm.bulto_de(v), semilla, vuelo, ritmo, hacia_ap)
		return
	# EL ESCUDAZO (EscudoAire): el impacto en el cuerpo. La CHAPA sale una vez: en el Golpe de escudo la pinta su
	# onda (el golpe 0 con suelo); en el escudazo suelto (Guardia rota, que va detras del tajo, y el contraataque
	# de la rodela, sin suelo) la pinta este, delante de quien pega.
	if estilo == CombatFX.Estilo.ESCUDAZO or estilo == CombatFX.Estilo.EMBESTIDA_ESCUDO:
		var caja_z: Rect2 = _tm.bulto_de(v)
		var desde_z: Vector2 = _tm.pies_de(a) + Vector2(0.0, -EscudoAire.ALTO_TORSO) \
			if a != null and _tm.cuerpo_de(a) != null else caja_z.get_center() - Vector2(20.0, 0.0)
		var suelta: bool = float(ev.get("retraso_suelo", -1.0)) < 0.0 or int(ev.get("pos_tanda", 0)) > 0
		var modo_z: int = EscudoAire.Modo.EMBESTIDA if estilo == CombatFX.Estilo.EMBESTIDA_ESCUDO \
			else EscudoAire.Modo.ESCUDAZO
		EscudoAire.golpe(arena, modo_z, desde_z, caja_z, bool(ev.get("evadido", false)),
			bool(ev.get("crit", false)), int(ev.get("pos_tanda", 0)), semilla, vuelo, ritmo, suelta)
		return
	# EL BASTON Y LA VARITA (BastonAire): desde el pecho del que la lanza. La Egida mira a su enemigo mas cercano;
	# el Foco de la varita, mas pequeño que el del baston.
	if estilo in _MODO_BASTON:
		var m_b: int = int(_MODO_BASTON[estilo])
		var caja_b: Rect2 = _tm.bulto_de(v)
		var desde_b: Vector2 = _tm.pies_de(a) + Vector2(0.0, -BastonAire.ALTO_TORSO) 			if a != null and _tm.cuerpo_de(a) != null else caja_b.get_center() - Vector2(20.0, 0.0)
		var hacia_b := Vector2.ZERO
		if m_b == BastonAire.Modo.EGIDA:
			var mas_cerca_b: Combatant = null
			var d_b: float = INF
			for e in _pantalla._vivos():
				var de_b: float = _tm.pies_de(e).distance_squared_to(_tm.pies_de(v))
				if de_b < d_b:
					d_b = de_b
					mas_cerca_b = e
			hacia_b = (_tm.pies_de(mas_cerca_b) - _tm.pies_de(v)) if mas_cerca_b != null else Vector2.RIGHT
		var esc_b: float = 1.0
		if m_b == BastonAire.Modo.FOCO:
			var pj_b: PersonajeData = Game.estados_mapa.pj_de_combatant(v)
			if pj_b != null and not (pj_b.equipped_main is WeaponData and int(pj_b.equipped_main.tipo) == WeaponData.Tipo.BASTON):
				esc_b = 0.7
		BastonAire.golpe(arena, m_b, desde_b, caja_b, bool(ev.get("evadido", false)), bool(ev.get("crit", false)),
			int(ev.get("pos_tanda", 0)), semilla, vuelo, ritmo, hacia_b, esc_b)
		return
	# LA MAZA: porrazos (MazaAire), desde la altura del pecho del que pega (o del que la lanza, en las de apoyo).
	if estilo in _MODO_MAZA:
		var caja_m: Rect2 = _tm.bulto_de(v)
		var desde_m: Vector2 = _tm.pies_de(a) + Vector2(0.0, -MazaAire.ALTO_TORSO) 			if a != null and _tm.cuerpo_de(a) != null else caja_m.get_center() - Vector2(20.0, 0.0)
		MazaAire.golpe(arena, int(_MODO_MAZA[estilo]), desde_m, caja_m, bool(ev.get("evadido", false)),
			bool(ev.get("crit", false)), int(ev.get("pos_tanda", 0)), semilla, vuelo, ritmo)
		return
	# LA ESPADA CORTA: tajos con cuerpo (EspadaAire), desde la altura del pecho del que pega.
	if estilo in _MODO_ESPADA:
		var caja_s: Rect2 = _tm.bulto_de(v)
		var desde_s: Vector2 = _tm.pies_de(a) + Vector2(0.0, -EspadaAire.ALTO_TORSO) \
			if a != null and _tm.cuerpo_de(a) != null else caja_s.get_center() - Vector2(20.0, 0.0)
		EspadaAire.golpe(arena, int(_MODO_ESPADA[estilo]), desde_s, caja_s, bool(ev.get("evadido", false)),
			bool(ev.get("crit", false)), int(ev.get("pos_tanda", 0)), semilla, vuelo, ritmo)
		return
	var modo: int = DagaAire.Modo.TAJO
	if estilo == CombatFX.Estilo.DAGA_RAFAGA:
		modo = DagaAire.Modo.RAFAGA
	elif estilo == CombatFX.Estilo.PUNALADA:
		modo = DagaAire.Modo.PUNALADA
	var caja: Rect2 = _tm.bulto_de(v)
	# De donde viene: la altura del pecho del que pega (sin el, desde su lado del cuerpo).
	var desde: Vector2 = _tm.pies_de(a) + Vector2(0.0, -DagaAire.ALTO_TORSO) if a != null and _tm.cuerpo_de(a) != null \
		else caja.get_center() - Vector2(20.0, 0.0)
	DagaAire.golpe(arena, modo, desde, caja, bool(ev.get("evadido", false)), bool(ev.get("crit", false)),
		int(ev.get("pos_tanda", 0)), semilla, vuelo, ritmo)


# El combatiente de un bloque de la pelea (aliado o enemigo). null si no es de nadie.
func _de_bloque(b) -> Combatant:
	if not b is Dictionary:
		return null
	for c in _pantalla._enemies:
		if is_same(_pantalla._bloque_de(c), b):
			return c
	for c in _pantalla._aliados:
		if is_same(_pantalla._bloque_de(c), b):
			return c
	return null
