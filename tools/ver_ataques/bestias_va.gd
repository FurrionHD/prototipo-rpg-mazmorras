# ============================================================
# LAS HOJAS DE BESTIAS, AURA FRIA Y EL REY
# (tema de ver_ataques_dirs.gd; llega a la capa por _va)
# ============================================================
extends RefCounted

const _TACTICO := preload("res://scripts/ui/combat_tactico.gd")
const Mod = preload("res://tools/ver_ataques_dirs.gd")

var _va   # la capa que pinta (un Node: no cuenta referencias, no hay circulo)


func _init(capa) -> void:
	_va = capa


const AZUL := Color(0.35, 0.6, 1.0)


# LAS BESTIAS DE LOS PISOS BAJOS (28/09): rata, rey rata, jabali y trent. ATAQUES_BESTIA=rata (el .tres) ->
# enemigos/<bestia>/<habilidad>.png. Como las de los slimes, con BestiaAire y la sangre de los que la echan.
const MOMENTOS_BESTIA := {
	"basico": [-0.1, -0.04, 0.0, 0.1, 0.3],
	"rata_mordisco_sangrante": [-0.08, 0.0, 0.1, 0.22, 0.4],
	"rata_frenesi_dentelladas": [0.05, 0.15, 0.35, 0.6, 0.9],
	"rey_rata_dentellada_real": [-0.06, 0.04, 0.26, 0.5, 0.85],
	"rey_rata_chillido": [0.06, 0.14, 0.26, 0.4, 0.62],
	"rey_rata_yugular": [0.08, 0.16, 0.22, 0.32, 0.55],
	"jabali_cornada": [-0.1, 0.0, 0.1, 0.22, 0.4],
	"jabali_embestida": [0.08, 0.16, 0.22, 0.35, 0.6],
	"jabali_pisoton": [0.03, 0.12, 0.23, 0.35, 0.8],
	"trent_savia_corrosiva": [0.1, 0.28, 0.45, 0.9, 1.8],
	"trent_raices_atenazantes": [0.12, 0.3, 0.5, 0.75, 1.2],
	"trent_ramazo": [-0.2, -0.05, 0.08, 0.2, 0.42],
	"arana_mordisco_ponzonoso": [-0.08, 0.0, 0.1, 0.3, 0.55],
	"arana_telarana": [0.1, 0.25, 0.38, 0.5, 1.4],
	# El escarabajo (29/09): la bola cruzando la linea (llega al final en InsectoAire.T_RODADA) y desenroscandose; el
	# Caparazon desde que empieza a cerrarse (-0,44) hasta el reflejo y el polvo.
	"escarabajo_rodar": [0.0, 0.11, 0.22, 0.33, 0.44, 0.55, 0.7, 1.2],
	"escarabajo_caparazon": [-0.44, -0.2, 0.0, 0.08, 0.16, 0.3, 0.6],
	# El ciempies: los picotazos de la Oleada van cada 0,22 s (el reparto: uno a cada uno).
	"ciempies_oleada": [0.0, 0.1, 0.2, 0.3, 0.4, 0.5, 0.7, 0.9],
	"ciempies_enrosque": [0.0, 0.05, 0.1, 0.18, 0.3],
	# La segadora: las hojas cruzando, el corte (la izquierda) y la derecha 0,075 s despues, y la X que se queda.
	"segadora_guadanas": [-0.08, -0.03, 0.0, 0.05, 0.09, 0.16, 0.3],
	# El Ensarte: se lanza, la hoja entra, asoma por detras y queda el agujero.
	"segadora_ensarte": [0.1, 0.18, 0.23, 0.27, 0.32, 0.45, 0.7],
	# El miconido: el latigo saliendo de la mano, llegando, enroscado y el atado; la nube saliendo y quedandose.
	"miconido_micelio": [-0.15, -0.08, 0.0, 0.08, 0.2, 0.45, 0.8],
	"miconido_esporas": [0.0, 0.1, 0.2, 0.35, 0.6, 1.0, 1.6],
	# La acorazada (30/09): los dos zarpazos (0 y 0,22), la carga cruzando (llega en T_RODADA) y el pisoton, y el
	# destello del caparazon.
	"bestia_zarpazo": [-0.06, 0.0, 0.06, 0.16, 0.22, 0.28, 0.45],
	"bestia_carga": [0.0, 0.11, 0.22, 0.33, 0.44, 0.55, 0.8, 1.3],
	"caparazon": [-0.02, 0.0, 0.04, 0.1, 0.2, 0.32],
	# El acechador (30/09): el salto entero con su estela (despega a -0,4) y la caida al cuello; los dos mordiscos de la
	# Dentellada (0 y 0,22) tirando; y el vaho del Olor a sangre subiendo (y secandose en la ultima).
	"acechador_salto": [-0.3, -0.2, -0.1, 0.0, 0.08, 0.2, 0.4],
	"acechador_dentellada": [-0.06, 0.0, 0.08, 0.16, 0.22, 0.3, 0.4, 0.6],
	"olor_sangre": [0.15, 0.5, 0.9, 1.4, 1.9, 2.3],
	# La aberracion (30/09): los tres tentaculos del Latigazo (0; 0,22; 0,44) brotando, restallando y recogiendose; la
	# Mirada recorriendo el cono y el ojo abriendose; el Alarido abriendose; y su pasiva (pustulas, y grietas de luz).
	"aberracion_latigazo": [-0.12, -0.04, 0.0, 0.1, 0.22, 0.3, 0.44, 0.6],
	"aberracion_mirada": [0.0, 0.1, 0.2, 0.3, 0.45, 0.6],
	"aberracion_alarido": [0.0, 0.1, 0.2, 0.3, 0.45, 0.7],
	"carne_cierra": [0.0, 0.1, 0.2, 0.3, 0.45],
	"carne_quemada": [0.1, 0.4, 0.8, 1.2, 1.6],
	# Los mutantes de la rata (30/10, RataAire): mordiscos con sus jirones o esquirlas, el salto y la caida del frenesi,
	# la traicion (el remolino donde se va y donde aparece), la embestida que atraviesa y el destello en abanico.
	"rata_mordisco_sombrio": [-0.08, 0.0, 0.1, 0.22, 0.4, 0.6],
	"rata_mordisco_cristal": [-0.08, 0.0, 0.08, 0.18, 0.3, 0.45],
	"rata_frenesi_sombra": [0.0, 0.1, 0.22, 0.35, 0.6, 0.9],
	"rata_frenesi_esquirlas": [0.12, 0.22, 0.3, 0.4, 0.55, 0.9],
	"rata_mordisco_traicion": [0.0, 0.08, 0.16, 0.24, 0.35, 0.5],
	"rata_embestida_cristal": [0.05, 0.12, 0.25, 0.45, 0.75, 1.05],
	"rata_destello": [0.03, 0.08, 0.16, 0.3, 0.5, 0.75],
}
# Y los MUTANTES DE LA RATA (30/10): [la mandibula de BestiaAire (-1 = ninguna), lo de RataAire encima].
const ESTILO_A_RATA := {CombatFX.Estilo.RATA_MORDISCO_SOMBRA: [BestiaAire.Modo.MORDISCO_SANGRA, RataAire.Modo.JIRONES],
	CombatFX.Estilo.RATA_FRENESI_SOMBRA: [BestiaAire.Modo.FRENESI, RataAire.Modo.JIRONES],
	CombatFX.Estilo.RATA_MORDISCO_CRISTAL: [BestiaAire.Modo.MORDISCO_SANGRA, RataAire.Modo.ESQUIRLAS],
	CombatFX.Estilo.RATA_FRENESI_CRISTAL: [BestiaAire.Modo.FRENESI, RataAire.Modo.ESQUIRLAS],
	CombatFX.Estilo.RATA_CORTE_CRISTAL: [-1, RataAire.Modo.CORTE],
	CombatFX.Estilo.RATA_VELO: [-1, RataAire.Modo.VELO]}
# Y los INSECTOIDES (29/09, InsectoAire), por la misma tuberia.
const ESTILO_A_INSECTO := {CombatFX.Estilo.INSECTO_QUELICEROS: InsectoAire.Modo.QUELICEROS,
	CombatFX.Estilo.INSECTO_PONZONA: InsectoAire.Modo.PONZONA, CombatFX.Estilo.INSECTO_HEBRAS: InsectoAire.Modo.HEBRAS,
	CombatFX.Estilo.INSECTO_PALA: InsectoAire.Modo.PALA, CombatFX.Estilo.INSECTO_ARROLLA: InsectoAire.Modo.ARROLLA,
	CombatFX.Estilo.INSECTO_CAPARAZON: InsectoAire.Modo.CAPARAZON,
	CombatFX.Estilo.INSECTO_FORCIPULAS: InsectoAire.Modo.FORCIPULAS, CombatFX.Estilo.INSECTO_PATITAS: InsectoAire.Modo.PATITAS,
	CombatFX.Estilo.INSECTO_APRETON: InsectoAire.Modo.APRETON,
	CombatFX.Estilo.INSECTO_TAJO: InsectoAire.Modo.TAJO, CombatFX.Estilo.INSECTO_GUADANA: InsectoAire.Modo.GUADANA,
	CombatFX.Estilo.INSECTO_ESTOCADA: InsectoAire.Modo.ESTOCADA}
# Y las SIMAS (30/09, SimaAire).
const ESTILO_A_SIMA := {CombatFX.Estilo.SIMA_PORRAZO: SimaAire.Modo.PORRAZO, CombatFX.Estilo.SIMA_TOS: SimaAire.Modo.TOS,
	CombatFX.Estilo.SIMA_LATIGO: SimaAire.Modo.LATIGO, CombatFX.Estilo.SIMA_VENTOSA: SimaAire.Modo.VENTOSA,
	CombatFX.Estilo.SIMA_CHUPADA: SimaAire.Modo.CHUPADA, CombatFX.Estilo.SIMA_OIDOS: SimaAire.Modo.OIDOS,
	CombatFX.Estilo.SIMA_PALETOS: SimaAire.Modo.PALETOS, CombatFX.Estilo.SIMA_ALA: SimaAire.Modo.ALA,
	CombatFX.Estilo.SIMA_POLVO: SimaAire.Modo.POLVO, CombatFX.Estilo.SIMA_VELO: SimaAire.Modo.VELO}
# Y las BESTIAS DE LAS SIMAS (30/09, FieraAire).
const ESTILO_A_FIERA := {CombatFX.Estilo.FIERA_TESTARAZO: FieraAire.Modo.TESTARAZO,
	CombatFX.Estilo.FIERA_ZARPA: FieraAire.Modo.ZARPA, CombatFX.Estilo.FIERA_PLACA: FieraAire.Modo.PLACA,
	CombatFX.Estilo.FIERA_FAUCES: FieraAire.Modo.FAUCES, CombatFX.Estilo.FIERA_YUGULAR: FieraAire.Modo.YUGULAR,
	CombatFX.Estilo.FIERA_DENTELLADA: FieraAire.Modo.DENTELLADA,
	CombatFX.Estilo.FIERA_TENTACULO: FieraAire.Modo.TENTACULO, CombatFX.Estilo.FIERA_MIRADA: FieraAire.Modo.MIRADA}
const ESTILO_A_BESTIA := {CombatFX.Estilo.BESTIA_MORDISCO: BestiaAire.Modo.MORDISCO,
	CombatFX.Estilo.BESTIA_MORDISCO_SANGRA: BestiaAire.Modo.MORDISCO_SANGRA, CombatFX.Estilo.BESTIA_FRENESI: BestiaAire.Modo.FRENESI,
	CombatFX.Estilo.BESTIA_DENTELLADA: BestiaAire.Modo.DENTELLADA, CombatFX.Estilo.BESTIA_YUGULAR: BestiaAire.Modo.YUGULAR,
	CombatFX.Estilo.BESTIA_TEMBLOR: BestiaAire.Modo.TEMBLOR, CombatFX.Estilo.BESTIA_COLMILLO: BestiaAire.Modo.COLMILLO,
	CombatFX.Estilo.BESTIA_CORNADA: BestiaAire.Modo.CORNADA, CombatFX.Estilo.BESTIA_CHOQUE: BestiaAire.Modo.CHOQUE,
	CombatFX.Estilo.BESTIA_RAMALAZO: BestiaAire.Modo.RAMALAZO, CombatFX.Estilo.BESTIA_PEGOTE: BestiaAire.Modo.PEGOTE}

func _hojas_bestias(salida: String, pedidas: String, bestia: String) -> void:
	BarridoAire.ritmo = 1.0
	var yo := Vector2.ZERO
	_va._yo_fig.visible = false
	_va._color_huella = Color(1.0, 0.3, 0.25)
	for fg in _va._figs:
		if fg is ColorRect:   # (07/12: ahora son slimes de verdad; los de apoyo ya no se tiñen)
			(fg as ColorRect).color = AZUL
	var ed: EnemyData = load("res://scenes/actors/enemy/%s.tres" % bestia)
	var cuerpo := Node2D.new()
	cuerpo.z_index = Game.Z_PERSONAJES   # como en el juego (enemy.gd): lo de detras de los cuerpos se tapa
	cuerpo.z_as_relative = false
	_va.add_child(cuerpo)
	var spr := AnimatedSprite2D.new()
	spr.sprite_frames = SpritesEnemigo._generador(ed).generar_de(ed, 0.5)   # GENERADO, no el horneado: salen las animaciones nuevas antes de hornear
	spr.scale = Vector2.ONE * SpritesEnemigo.escala_de(ed)
	spr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	cuerpo.add_child(spr)
	spr.play(&"idle_0")
	spr.pause()
	var rd: Rect2 = load("res://scripts/ui/combat_tactico.gd")._TFormasGolpe.rect_dibujo(cuerpo)
	spr.position = yo - Vector2(rd.get_center().x, rd.position.y + rd.size.y * ed.centro_suelo_real())
	var pisa: float = maxf(rd.size.x * 0.33, 4.0)
	var bulto0: Rect2 = Rect2(rd.position + spr.position, rd.size)
	var alcance: float = ed.alcance_real()
	var habs: Array = ["basico"]
	for h in ed.habilidades:
		habs.append((h as AbilityData).resource_path.get_file().get_basename())
	# (30/10) Y LOS PEDIDOS POR NOMBRE que no lleva su ficha (los de sus mutantes, antes de meterlos en el juego).
	for pedida in pedidas.split(",", false):
		if not habs.has(pedida) and ResourceLoader.exists("res://resources/abilities/%s.tres" % pedida):
			habs.append(pedida)
	# LA PASIVA DEL CAPARAZON (la acorazada, 30/09): uno de los tuyos le pega de frente y se ve el destello en sus placas.
	if ed.caparazon_frente < 1.0:
		habs.append("caparazon")
	# LA PASIVA DEL OLOR A SANGRE (el acechador, 30/09): el vaho sobre uno de los tuyos que sangra.
	if ed.olor_sangre_mult != 1.0:
		habs.append("olor_sangre")
	# LA CARNE QUE SE CIERRA (la aberracion, 30/09): las pustulas al curarse y las grietas de luz cuando no puede.
	if ed.regen_turno > 0.0:
		habs.append("carne_cierra")
		habs.append("carne_quemada")
	for nom in habs:
		if pedidas != "" and not (String(nom) in pedidas.split(",")):
			continue
		var ab: AbilityData
		if nom == "caparazon":
			ab = AbilityData.new()
			ab.nombre = "Caparazon (pasiva)"
			ab.fx_estilo_mapa = CombatFX.Estilo.FIERA_PLACA
		elif nom == "olor_sangre":
			ab = AbilityData.new()
			ab.nombre = "Olor a sangre (pasiva)"
			ab.fx_estilo_mapa = CombatFX.Estilo.FIERA_FAUCES   # (para que pase; el modo es VAHO, abajo)
		elif nom in ["carne_cierra", "carne_quemada"]:
			ab = AbilityData.new()
			ab.nombre = "Carne que se cierra (pasiva)" if nom == "carne_cierra" else "Carne que se cierra (cortada por la luz)"
			ab.fx_estilo_mapa = CombatFX.Estilo.FIERA_FAUCES   # (para que pase; el modo, abajo)
		elif nom == "basico":
			ab = AbilityData.new()
			ab.nombre = "Basico"
			ab.forma = CombatFormas.Tipo.CIRCULO
			ab.forma_apunte = CombatFormas.Apunte.DELANTE
			ab.forma_radio = 8.0
			# El de su bicho (CombatEfectos._estilo_de_habilidad): la rata muerde, el jabali mete el colmillo.
			ab.fx_estilo_mapa = ed.fx_basico_mapa if ed.fx_basico_mapa >= 0 else (CombatFX.Estilo.BESTIA_COLMILLO
				if ed.fx_basico == CombatFX.Estilo.CORNADA else CombatFX.Estilo.BESTIA_MORDISCO)
		else:
			ab = load("res://resources/abilities/%s.tres" % nom)
		# Las que solo pintan el SUELO (el Pisoton) valen igual: modo -1, nada en los cuerpos.
		if not ESTILO_A_BESTIA.has(int(ab.fx_estilo_mapa)) and not ESTILO_A_INSECTO.has(int(ab.fx_estilo_mapa)) \
				and not ESTILO_A_RATA.has(int(ab.fx_estilo_mapa)) \
				and not ESTILO_A_SIMA.has(int(ab.fx_estilo_mapa)) and not ESTILO_A_FIERA.has(int(ab.fx_estilo_mapa)) 				and ab.suelo_roto < 0:
			continue   # aun sin efecto propio
		var modo_b: int = ESTILO_A_BESTIA.get(int(ab.fx_estilo_mapa), -1)
		var modo_r: int = -1
		if ESTILO_A_RATA.has(int(ab.fx_estilo_mapa)):
			modo_b = int(ESTILO_A_RATA[int(ab.fx_estilo_mapa)][0])
			modo_r = int(ESTILO_A_RATA[int(ab.fx_estilo_mapa)][1])
		var modo_i: int = ESTILO_A_INSECTO.get(int(ab.fx_estilo_mapa), -1)
		var modo_s: int = ESTILO_A_SIMA.get(int(ab.fx_estilo_mapa), -1)
		var modo_f: int = ESTILO_A_FIERA.get(int(ab.fx_estilo_mapa), -1)
		if nom == "olor_sangre":
			modo_f = FieraAire.Modo.VAHO
		elif nom == "carne_cierra":
			modo_f = FieraAire.Modo.PUSTULAS
		elif nom == "carne_quemada":
			modo_f = FieraAire.Modo.GRIETAS
		var sin_huella: bool = int(ab.forma) < 0
		if sin_huella:
			ab = ab.duplicate()
			ab.forma = CombatFormas.Tipo.CIRCULO
			ab.forma_apunte = CombatFormas.Apunte.DELANTE
			ab.forma_radio = 8.0
		var tiempos: Array = MOMENTOS_BESTIA.get(nom, [0.05, 0.15, 0.3, 0.5, 0.9])
		# El ramalazo del trent brota antes: se ve crecer, caer y hundirse.
		if nom == "basico" and ed.fx_basico_mapa == CombatFX.Estilo.BESTIA_RAMALAZO:
			tiempos = [-0.24, -0.1, 0.0, 0.15, 0.32]
		# El palazo del escarabajo: se ve llegar la pala, aplastarse y saltar las chispas.
		if nom == "basico" and ed.fx_basico_mapa in [CombatFX.Estilo.INSECTO_PALA, CombatFX.Estilo.INSECTO_FORCIPULAS,
				CombatFX.Estilo.INSECTO_TAJO]:
			tiempos = [-0.08, 0.0, 0.05, 0.12, 0.25]
		# Las fauces del acechador: se ven llegar abiertas, cerrar y tirar.
		if nom == "basico" and ed.fx_basico_mapa == CombatFX.Estilo.FIERA_FAUCES:
			tiempos = [-0.1, -0.04, 0.0, 0.06, 0.15, 0.3]
		# El tentaculo de la aberracion: brota, restalla y se recoge.
		if nom == "basico" and ed.fx_basico_mapa == CombatFX.Estilo.FIERA_TENTACULO:
			tiempos = [-0.12, -0.05, 0.0, 0.06, 0.15, 0.3]
		# LO QUE HACE SU CUERPO (29/09, el escarabajo: "la embestida es mas visual del sprite que de efectos"): la
		# animacion de la habilidad, en el fotograma que toca en cada momento (arranca IMPACTO_ANIM_MAPA antes del
		# golpe, como en el juego). Apuntando, la ultima de su pose de carga. Solo si el bicho la tiene.
		var anim_hab: String = String(ab.fx_anim).split(">")[0] if ab.fx_anim != &"" else ""
		# El basico, con su 'basico' si la tiene (como CombatTactico.gesto_bicho_en_mapa).
		if nom == "basico" and anim_hab == "":
			anim_hab = "basico"
			# Sin 'basico' propio, su embestida (como CombatTactico._poner_anim_bicho: el sombrero del miconido).
			if not spr.sprite_frames.has_animation(&"basico_0"):
				anim_hab = "embestida"
		var partes_carga: PackedStringArray = String(ab.fx_anim_carga).split(">", false)
		var anim_carga: String = partes_carga[partes_carga.size() - 1] if not partes_carga.is_empty() else ""
		var f0 = CombatFormas.de_habilidad_mapa(ab, yo, pisa, alcance, yo + Vector2(70, 0))
		var medida: float = maxf(maxf(f0.radio, f0.largo), 40.0)
		if int(ab.forma_apunte) == CombatFormas.Apunte.LIBRE:
			medida = maxf(medida, f0.radio + 70.0 * 0.7)
		# Los mordiscos sueltos, de cerca: si no, las mandibulas no se ven.
		# Y las huellas cortas (Dentellada real, Yugular), mas de cerca que las grandes.
		# (Los grandes, como el trent, necesitan sitio: su presa esta a su alcance mas medio cuerpo.)
		medida = maxf(32.0, alcance + rd.size.y * 0.4) if (nom == "basico" or sin_huella) \
			else maxf(medida, 90.0 if medida > 60.0 else 55.0)
		# El pisoton de la Carga acorazada cae DELANTE del final de la linea: que quepa.
		if ab.pisoton_final > 0.0:
			medida += ab.pisoton_final * 1.5
		var zoom: float = float(_va.LADO) / (2.0 * (medida + 30.0))
		_va._cam.zoom = Vector2(zoom, zoom) if not _va._vivo else Vector2.ONE * Mod.ZOOM_JUEGO
		var hoja := Image.create(_va.LADO * (1 + tiempos.size()), _va.LADO * Mod.DIRS.size(), false, Image.FORMAT_RGBA8)
		for fila in Mod.DIRS.size():
			if _va._vivo and fila != Mod.DIR_VIVO:
				continue
			var dvec: Vector2 = (Mod.DIRS[fila][1] as Vector2).normalized()
			var dir_n: String = Mod.DIRS[fila][0]
			var hacia: Vector2 = yo + dvec * 70.0
			# EL SALTO A LA YUGULAR va a por su presa LEJOS (hasta 110): con la del anillo, casi no saltaba.
			if modo_f == FieraAire.Modo.YUGULAR:
				hacia = yo + dvec * 100.0
			var d8: int = SpriteLienzo.dir8(dvec)
			spr.animation = StringName("idle_%d" % d8)
			spr.frame = 0
			if anim_carga != "" and spr.sprite_frames.has_animation(StringName("%s_%d" % [anim_carga, d8])):
				spr.animation = StringName("%s_%d" % [anim_carga, d8])
				spr.frame = 0
			cuerpo.position = Vector2.ZERO
			# EL FRENTE de su cuerpo hacia alli, como en el juego (CombatTactico.forma_de): de ahi salen conos y lineas
			# y de ahi se cuenta el alcance.
			var frente: float = load("res://scripts/ui/combat_tactico.gd")._TFormasGolpe.frente_dibujo(cuerpo, yo, dvec)
			var pisa_d: float = maxf(pisa, frente)
			# La figura que recibe el mordisco suelto (en el juego, uno de los tuyos).
			var fig_presa: Node2D = null
			var sobre_si: bool = modo_i == InsectoAire.Modo.CAPARAZON
			if (nom == "basico" or sin_huella) and not sobre_si:
				fig_presa = _va._figura(yo + dvec * (pisa_d + alcance * 0.7 + 7.0) + Vector2(0, 13), AZUL)
				fig_presa.z_index = Game.Z_PERSONAJES
			var f = CombatFormas.de_habilidad_mapa(ab, yo, pisa_d, alcance, hacia, frente * 0.85)
			_va._cam.global_position = yo + dvec * medida * (0.0 if int(ab.forma_apunte) == CombatFormas.Apunte.ALREDEDOR else 0.3)
			_va._forma_huella = f if nom != "basico" and not sin_huella else null
			# EL PISOTON del final de la Carga acorazada, pintado con la linea (como CombatTactico.pisoton_de).
			_va._forma_huella2 = FieraAire.circulo_pisoton(f, ab.pisoton_final) 				if ab.pisoton_final > 0.0 and f.tipo == CombatFormas.Tipo.LINEA else null
			_va._huella.queue_redraw()
			await _va.magia_va._viñeta(hoja, 0, fila, "%s · %s · %s · apuntando" % [ed.enemy_name, ab.nombre, dir_n])
			_va._forma_huella = null
			_va._forma_huella2 = null
			_va._huella.queue_redraw()
			var cajas: Array = []
			var presas_extra: Array = []
			if sobre_si:
				cajas = []   # el reflejo va sobre el (mas abajo, con su caja)
			elif nom == "basico" or sin_huella:
				cajas = [Rect2(yo + dvec * (pisa_d + alcance * 0.7 + 7.0) - Vector2(7, 13), Vector2(14, 26))]
			else:
				for q in _va._enemigos:
					var r := Rect2((q as Vector2) - Vector2(7, 26), Vector2(14, 26))
					if f.toca(r):
						cajas.append(r)
				var cu: Vector2 = f.centro_util()
				# SOLO AL PRIMERO (la Yugular): el mas cercano a quien se lanza, como en el juego.
				if ab.forma_solo_primero:
					cu = yo
				cajas.sort_custom(func(x, y): return (x as Rect2).get_center().distance_squared_to(cu) < (y as Rect2).get_center().distance_squared_to(cu))
				if ab.forma_solo_primero and cajas.size() > 1:
					cajas = cajas.slice(0, 1)
				# LAS HUELLAS CORTAS (la Dentellada real, cono r30): el anillo de figuras queda fuera. Dos presas dentro,
				# a los lados del cono, para que se vea a quien muerde.
				if cajas.is_empty():
					# La linea de la Yugular: una al final. El cono: dos, a los lados.
					var sitios: Array = [f.origen + dvec.rotated(-0.35) * f.radio * 0.8, f.origen + dvec.rotated(0.35) * f.radio * 0.8]
					if f.tipo == CombatFormas.Tipo.LINEA:
						sitios = [f.origen + f.dir * f.largo * 0.85]
					elif f.tipo == CombatFormas.Tipo.CIRCULO:
						sitios = [f.centro + Vector2(-f.radio * 0.4, 0.0), f.centro + Vector2(f.radio * 0.4, 0.0)]
					for sitio in sitios:
						var pies_p: Vector2 = (sitio as Vector2) + Vector2(0, 13)
						var fp: Node2D = _va._figura(pies_p, AZUL)
						fp.z_index = Game.Z_PERSONAJES
						presas_extra.append(fp)
						cajas.append(Rect2(pies_p - Vector2(7, 26), Vector2(14, 26)))
			# EL SALTO (Frenesi): la bestia ya esta en el centro de su circulo cuando empiezan los mordiscos.
			if ab.salta:
				cuerpo.position = f.centro - yo
			# EL SALTO A LA YUGULAR (el acechador): se le ve volar por su arco hasta pegarse a su presa (en el juego,
			# _sitio_libre_hacia), a lo que dura el salto (_TACTICO.T_SALTO_BICHO), con la estela detras.
			var fin_salto: Vector2 = Vector2.INF
			var arco_salto: float = 0.0
			if ab.salta and modo_f == FieraAire.Modo.YUGULAR and not cajas.is_empty():
				fin_salto = _va.magia_va._pies_caja(cajas[0]) - dvec * (pisa_d + 6.0)
				arco_salto = _TACTICO._TDibujos.ALTO_SALTO_BICHO * clampf(pisa / 10.0, 1.0, 2.5)
				cuerpo.position = Vector2.ZERO
			# LA CARGA (Yugular): se lanza por la linea y se queda pegada al primero (CombatTactico.mover_enemigo).
			var fin_carga: Vector2 = Vector2.INF
			if (ab.carga or ab.recorre) and f.tipo == CombatFormas.Tipo.LINEA:
				fin_carga = f.origen + f.dir * f.largo
				# La que ATRAVIESA rueda hasta el final; las demas se paran pegadas al primero.
				if not cajas.is_empty() and not ab.atraviesa and not ab.recorre:
					# El Ensarte, con la cabeza delante de su presa (como CombatTactico.mover_enemigo).
					var delante_c: float = pisa
					if ab.carga_persigue:
						delante_c = maxf(pisa, frente)
					fin_carga = _va.magia_va._pies_caja(cajas[0]) - f.dir * (8.0 + delante_c)
				cuerpo.position = fin_carga - yo
			var bulto: Rect2 = Rect2(bulto0.position + cuerpo.position, bulto0.size)
			var semilla: int = 700 + fila * 31
			var piezas: Array = []   # {n, t0, sim}
			var antes: int = _va.get_child_count()
			if ab.suelo_roto >= 0:
				# Lo que vuela desde el (la Telaraña): lo lejos que esta, como en el juego (CombatTactico.desde_quien_lanza).
				if ab.suelo_roto >= SueloRoto.Tipo.INSECTO_TELARANA and f.tipo == CombatFormas.Tipo.CIRCULO:
					f.ancho = yo.distance_to(f.centro)
				SueloRoto.lanzar(_va, f, ab.suelo_roto, semilla, ab.pisoton_final if ab.pisoton_final > 0.0 else ab.forma_nucleo)
				for i in range(antes, _va.get_child_count()):
					piezas.append({"n": _va.get_child(i), "t0": 0.0, "sim": false})
			# EL TEMBLOR DEL CHILLIDO: en CADA uno de los alcanzados, cuando le pasa la onda (sobre su figura, que tiembla).
			if modo_b == BestiaAire.Modo.TEMBLOR:
				for i in cajas.size():
					var rt: Rect2 = cajas[i]
					var fig_t: Node2D = null
					for q in _va._enemigos.size():
						if rt.has_point((_va._enemigos[q] as Vector2) - Vector2(0, 13)):
							fig_t = _va._figs[q]
					piezas.append({"n": BestiaAire.temblor(_va, fig_t, rt, semilla + i, 0.0, 1.0),
						"t0": SueloRoto.retraso(f, _va.magia_va._pies_caja(rt), ab.suelo_roto), "sim": false})
				cajas = []
			# EL CHOQUE DE LA EMBESTIDA: en TODOS los que arrolla, cuando les llega (y nunca antes de que el llegue).
			if modo_b == BestiaAire.Modo.CHOQUE:
				for i in cajas.size():
					var rc: Rect2 = cajas[i]
					piezas.append({"n": BestiaAire.sobre_cuerpo(_va, modo_b, bulto.get_center(), rc, semilla + i, 0.0, 1.0,
						bulto.size.x), "t0": maxf(SueloRoto.retraso(f, _va.magia_va._pies_caja(rc), ab.suelo_roto), BestiaAire.T_ESTELA),
						"sim": false})
				cajas = []
			# LA BOLA DEL ESCARABAJO: en todos los que atraviesa, cuando les pasa por encima (el primero entero, los demas a
			# area_secundario, como el peso del juego).
			if modo_i == InsectoAire.Modo.ARROLLA:
				for i in cajas.size():
					var ra2: Rect2 = cajas[i]
					piezas.append({"n": InsectoAire.sobre_cuerpo(_va, modo_i, bulto.get_center(), ra2, semilla + i, 0.0, 1.0,
						bulto.size.x, 1.0 if i == 0 else ab.area_secundario),
						"t0": SueloRoto.retraso(f, _va.magia_va._pies_caja(ra2), ab.suelo_roto), "sim": false})
				cajas = []
			# LA DOBLE GUADAÑA: a cada uno, una hoja por cada mitad del cono en la que este (como
			# CombatTactico.mitades_que_toca), la izquierda primero y la derecha 0,075 s despues (dos tandas de magia).
			if modo_i == InsectoAire.Modo.GUADANA:
				for i in cajas.size():
					var rm: Rect2 = cajas[i]
					for k in 2:
						var giro: float = deg_to_rad(f.apertura * 0.25) * (-1.0 if k == 0 else 1.0)
						if not CombatFormas.cono(f.origen, f.dir.rotated(giro), f.radio, f.apertura * 0.5).toca(rm):
							continue
						piezas.append({"n": InsectoAire.sobre_cuerpo(_va, modo_i, bulto.get_center(), rm, semilla + i * 5 + k,
							0.12, 1.0, bulto.size.x, 1.0, -1.0 if k == 0 else 1.0), "t0": 0.075 * float(k), "sim": false})
				cajas = []
			# EL CAPARAZON: el reflejo sobre el, con SU caja.
			if sobre_si:
				piezas.append({"n": InsectoAire.sobre_cuerpo(_va, modo_i, bulto.get_center(), bulto, semilla, 0.0, 1.0,
					bulto.size.x), "t0": 0.0, "sim": false})
			# EL CHARCO que se queda (la Savia): aparece cuando cae el goteron.
			if ab.charco_turnos > 0 and ab.charco_estilo == 1:
				piezas.append({"n": InsectoAire.red(_va, f, semilla, 0.0), "t0": InsectoAire.T_TELA_CAE, "sim": false})
			elif ab.charco_turnos > 0 and ab.charco_estilo == 2:
				piezas.append({"n": SimaAire.nube(_va, f, semilla, 0.0), "t0": 0.0, "sim": false})
			elif ab.charco_turnos > 0:
				piezas.append({"n": BestiaAire.charco(_va, f, semilla, 0.0), "t0": BestiaAire.T_SAVIA_CAE, "sim": false})
			# LAS HEBRAS de la Telaraña: en todos los que pilla, al caer.
			if modo_i == InsectoAire.Modo.HEBRAS:
				for i in cajas.size():
					piezas.append({"n": InsectoAire.sobre_cuerpo(_va, modo_i, bulto.get_center(), cajas[i], semilla + i, 0.0,
						1.0, bulto.size.x), "t0": SueloRoto.retraso(f, _va.magia_va._pies_caja(cajas[i]), ab.suelo_roto), "sim": false})
				cajas = []
			# LAS RAICES QUE ATAN, en cada uno de los que pillan, cuando salen del todo.
			if ab.suelo_roto == SueloRoto.Tipo.BESTIA_RAICES:
				for i in cajas.size():
					var ra: Rect2 = cajas[i]
					piezas.append({"n": BestiaAire.atado(_va, ra, _va.magia_va._pies_caja(ra), semilla + i), "t0": BestiaAire.T_RAICES,
						"sim": false})
			# LOS PEGOTES del Ramazo: en todos los que pilla, en cada pasada.
			if modo_b == BestiaAire.Modo.PEGOTE:
				for g2 in maxi(ab.golpes_max, 1):
					for i in cajas.size():
						piezas.append({"n": BestiaAire.sobre_cuerpo(_va, modo_b, bulto.get_center(), cajas[i], semilla + i * 7 + g2,
							0.0, 1.0, bulto.size.x), "t0": float(g2) * BestiaAire.T_RAMA_ENTRE, "sim": false})
				cajas = []
			# LA TOS de la Bocanada: en todos los de dentro a la vez.
			if modo_s in [SimaAire.Modo.TOS, SimaAire.Modo.POLVO]:
				for i in cajas.size():
					piezas.append({"n": SimaAire.sobre_cuerpo(_va, modo_s, bulto, cajas[i], _va.magia_va._pies_caja(cajas[i]),
						ed.color_visual(0.5), semilla + i, 0.0, 1.0), "t0": 0.0, "sim": false})
				cajas = []
			# LA MIRADA: el ojo en TODOS los que pilla el cono, cuando les llega.
			if modo_f == FieraAire.Modo.MIRADA:
				for i in cajas.size():
					var rmi: Rect2 = cajas[i]
					var fig_m: Node2D = null
					for fg in _va._figs + presas_extra:
						if rmi.has_point((fg as Node2D).position):
							fig_m = fg
					piezas.append({"n": FieraAire.sobre_cuerpo(_va, modo_f, bulto.get_center(), rmi, semilla + i, 0.0, 1.0,
						bulto.size.x, ed.color_visual(0.5), 0.0, fig_m), "t0": SueloRoto.retraso(f, _va.magia_va._pies_caja(rmi), ab.suelo_roto),
						"sim": false})
				cajas = []
			# EL CORTE DE CRISTAL y EL VELO (la rata, 30/10): en TODOS los que pilla, cuando les llega.
			if modo_r in [RataAire.Modo.CORTE, RataAire.Modo.VELO]:
				for i in cajas.size():
					var rr: Rect2 = cajas[i]
					piezas.append({"n": RataAire.sobre_cuerpo(_va, modo_r, bulto.get_center(), rr, ed.color_visual(0.5),
						semilla + i, 0.0, 1.0), "t0": SueloRoto.retraso(f, _va.magia_va._pies_caja(rr), ab.suelo_roto), "sim": false})
				cajas = []
			# Solo suelo (el Pisoton): nada en los cuerpos.
			if modo_b < 0 and modo_i < 0 and modo_s < 0 and modo_f < 0:
				cajas = []
			var vuelo: float = 0.08 if modo_b == BestiaAire.Modo.FRENESI else (0.18 if modo_b in [BestiaAire.Modo.DENTELLADA,
				BestiaAire.Modo.CORNADA] else (0.12 if modo_b == BestiaAire.Modo.COLMILLO else 0.14))
			if modo_b == BestiaAire.Modo.RAMALAZO:
				vuelo = 0.3
			var golpes: int = maxi(ab.golpes_max, 1)
			for g in golpes:
				if cajas.is_empty():
					break
				var rg: Rect2 = cajas[g % cajas.size()]
				var t0: float = (0.12 * float(g) + 0.08) if modo_b == BestiaAire.Modo.FRENESI \
					else (0.26 if modo_b == BestiaAire.Modo.DENTELLADA else 0.22) * float(g)
				# La Yugular muerde al llegar (lo que tarda la estela hasta el).
				if ab.suelo_roto >= 0 and not ab.salta:
					t0 += SueloRoto.retraso(f, _va.magia_va._pies_caja(rg), ab.suelo_roto)
				# Y nunca antes de llegar: en el juego se lanza primero (Desliz.ANTES) y muerde despues.
				if fin_carga != Vector2.INF and not ab.recorre:
					t0 = maxf(t0, BestiaAire.T_ESTELA)
				# La Cornada levanta a su figura (la del anillo, o la presa puesta dentro del cono).
				var fig_g: Node2D = null
				if modo_b == BestiaAire.Modo.CORNADA:
					for fg in _va._figs + presas_extra:
						if rg.has_point((fg as Node2D).position):
							fig_g = fg
				if modo_f == FieraAire.Modo.PLACA:
					# El caparazon: el destello va SOBRE ELLA, desde la figura que le pega de frente.
					piezas.append({"n": FieraAire.sobre_cuerpo(_va, modo_f, rg.get_center(), bulto, semilla, 0.0, 1.0, -1.0,
						ed.color_visual(0.5)), "t0": 0.0, "sim": false})
					break
				if modo_f == FieraAire.Modo.PUSTULAS:
					piezas.append({"n": FieraAire.sobre_cuerpo(_va, modo_f, bulto.get_center(), bulto, semilla, 0.0, 1.0, -1.0,
						ed.color_visual(0.5)), "t0": 0.0, "sim": false})
					break
				if modo_f == FieraAire.Modo.GRIETAS:
					piezas.append({"n": FieraAire.grietas(_va, bulto, semilla), "t0": 0.0, "sim": false})
					break
				if modo_f == FieraAire.Modo.VAHO:
					# El olor a sangre: el vaho sobre la figura que sangra.
					piezas.append({"n": FieraAire.vaho(_va, rg, semilla), "t0": 0.0, "sim": false})
					break
				if modo_f >= 0:
					# La acorazada: el testarazo, y la garra (el primer golpe por un lado y el segundo por el otro).
					# El acechador: las fauces; la Yugular sale al despegar (desde donde salta, con el arco) y la
					# Dentellada arrastra a su figura.
					var espera_f: float = 0.0
					match modo_f:
						FieraAire.Modo.ZARPA: espera_f = 0.1
						FieraAire.Modo.FAUCES: espera_f = 0.14
						FieraAire.Modo.DENTELLADA: espera_f = 0.18
						FieraAire.Modo.YUGULAR: espera_f = _TACTICO._TAtaqueEnemigo.T_SALTO_BICHO
						FieraAire.Modo.TENTACULO: espera_f = 0.16
					var desde_f: Vector2 = bulto0.get_center() if modo_f == FieraAire.Modo.YUGULAR else bulto.get_center()
					var fig_f: Node2D = null
					if modo_f == FieraAire.Modo.DENTELLADA:
						for fg in _va._figs + presas_extra + ([fig_presa] if fig_presa != null else []):
							if rg.has_point((fg as Node2D).position):
								fig_f = fg
					piezas.append({"n": FieraAire.sobre_cuerpo(_va, modo_f, desde_f, rg, semilla + g,
						espera_f, 1.0, bulto.size.x, ed.color_visual(0.5),
						(-1.0 if g % 2 == 0 else 1.0) if modo_f == FieraAire.Modo.ZARPA
							else ([-1.0, 1.0, 0.01][g % 3] if modo_f == FieraAire.Modo.TENTACULO else 0.0), fig_f, arco_salto),
						"t0": t0, "sim": false})
					# LA SANGRE del acechador (en el juego, solo si entra): el chorro del cuello y el jiron hacia el.
					if modo_f in [FieraAire.Modo.YUGULAR, FieraAire.Modo.DENTELLADA]:
						var antes_f: int = _va.get_child_count()
						var desde_sf: Vector2 = rg.get_center()
						var hacia_sf: Vector2 = rg.get_center() - bulto.get_center()
						var fuerza_f: float = 0.7
						if modo_f == FieraAire.Modo.YUGULAR:
							desde_sf = Vector2(rg.get_center().x, rg.position.y + rg.size.y * 0.28)
							fuerza_f = 1.4
						else:
							hacia_sf = -hacia_sf
						SangreMapa.salpicar(_va, desde_sf, _va.magia_va._pies_caja(rg), hacia_sf, fuerza_f, semilla + g)
						for i in range(antes_f, _va.get_child_count()):
							piezas.append({"n": _va.get_child(i), "t0": t0, "sim": true})
					continue
				if modo_s >= 0:
					# El porrazo del miconido, y su latigo (que sale de su mano y, si enraiza, se queda atado).
					var vuelo_s: float = SimaAire.T_LATIGO_VA if modo_s == SimaAire.Modo.LATIGO else 0.0
					piezas.append({"n": SimaAire.sobre_cuerpo(_va, modo_s, bulto, rg, _va.magia_va._pies_caja(rg), ed.color_visual(0.5),
						semilla + g, vuelo_s, 1.0, yo + cuerpo.position), "t0": t0, "sim": false})
					if modo_s == SimaAire.Modo.LATIGO:
						piezas.append({"n": SimaAire.atado(_va, rg, _va.magia_va._pies_caja(rg), ed.color_visual(0.5), semilla + g),
							"t0": t0 + 0.1, "sim": false})
					continue
				if modo_i >= 0:
					# Los colmillos de la araña, y el veneno que salta (en el juego, solo si entra).
					# El tajo de la segadora sale del brazo de 'basico' (el izquierdo; 'basico_der' es el otro).
					piezas.append({"n": InsectoAire.sobre_cuerpo(_va, modo_i, bulto.get_center(), rg, semilla + g, 0.14, 1.0,
						bulto.size.x, 1.0, -1.0 if modo_i == InsectoAire.Modo.TAJO else 1.0), "t0": t0, "sim": false})
					if modo_i in [InsectoAire.Modo.PONZONA, InsectoAire.Modo.FORCIPULAS]:
						piezas.append({"n": InsectoAire.sobre_cuerpo(_va, InsectoAire.Modo.VENENO, bulto.get_center(), rg,
							semilla + g * 3, 0.0, 1.0), "t0": t0, "sim": false})
					continue
				piezas.append({"n": BestiaAire.sobre_cuerpo(_va, modo_b, bulto.get_center(), rg, semilla + g, vuelo, 1.0, bulto.size.x,
					fig_g), "t0": t0, "sim": false})
				# LO DEL MUTANTE DE LA RATA encima (los jirones o las esquirlas), con el mismo bocado.
				if modo_r >= 0:
					piezas.append({"n": RataAire.sobre_cuerpo(_va, modo_r, bulto.get_center(), rg, ed.color_visual(0.5),
						semilla + g * 3 + 1, vuelo, 1.0), "t0": t0, "sim": false})
				# LA SANGRE (solo las que la echan): como en el juego, desde el cuerpo hacia donde tira quien muerde.
				if modo_b in [BestiaAire.Modo.MORDISCO_SANGRA, BestiaAire.Modo.FRENESI, BestiaAire.Modo.DENTELLADA,
						BestiaAire.Modo.YUGULAR]:
					var antes_s: int = _va.get_child_count()
					var desde_s: Vector2 = rg.get_center()
					var fuerza_s: float = 0.4
					match modo_b:
						BestiaAire.Modo.MORDISCO_SANGRA: fuerza_s = 0.7
						BestiaAire.Modo.DENTELLADA: fuerza_s = 0.6
						BestiaAire.Modo.YUGULAR:
							fuerza_s = 1.4
							desde_s = Vector2(rg.get_center().x, rg.position.y + rg.size.y * 0.28)
					SangreMapa.salpicar(_va, desde_s, _va.magia_va._pies_caja(rg), rg.get_center() - bulto.get_center(),
						fuerza_s, semilla + g)
					for i in range(antes_s, _va.get_child_count()):
						piezas.append({"n": _va.get_child(i), "t0": t0, "sim": true})
			for pz in piezas:
				if pz["n"] != null:
					(pz["n"] as Node).set_process(false)
			for c in tiempos.size():
				var t: float = float(tiempos[c])
				# El salto a la yugular: por su arco, y al caer se queda pegado.
				if fin_salto != Vector2.INF:
					var us: float = clampf((t + _TACTICO._TAtaqueEnemigo.T_SALTO_BICHO) / _TACTICO._TAtaqueEnemigo.T_SALTO_BICHO, 0.0, 1.0)
					cuerpo.position = (fin_salto - yo) * us - Vector2(0.0, arco_salto * 4.0 * us * (1.0 - us))
				# La carga: el cuerpo va por la linea con la estela y llega en T_ESTELA (la bola, en T_RODADA).
				if fin_carga != Vector2.INF:
					var t_viaje: float = InsectoAire.T_RODADA if ab.atraviesa else (InsectoAire.T_OLEADA if ab.recorre else BestiaAire.T_ESTELA)
					cuerpo.position = (fin_carga - yo) * clampf(t / t_viaje, 0.0, 1.0)
				# Y su animacion, en el fotograma de este momento.
				var an_n := StringName("%s_%d" % [anim_hab, d8])
				if anim_hab != "" and spr.sprite_frames.has_animation(an_n):
					var fps_a: float = spr.sprite_frames.get_animation_speed(an_n)
					var desde_a: float = t + float(CombatFX.IMPACTO_ANIM_MAPA.get(anim_hab, CombatFX._TGestosFx.T_ANIM_ADELANTO))
					spr.animation = an_n
					spr.frame = clampi(int(floor(desde_a * fps_a)), 0, spr.sprite_frames.get_frame_count(an_n) - 1)
				for pz in piezas:
					var n: Node2D = pz["n"]
					if n == null or not is_instance_valid(n):
						continue
					if bool(pz["sim"]):
						# La sangre se simula (va por fisica): se le da cuerda hasta este momento.
						var objetivo: float = t - float(pz["t0"])
						while float(n.get("_t")) < objetivo and is_instance_valid(n):
							n._process(1.0 / 120.0)
						n.visible = objetivo >= 0.0
						continue
					n.set("_t", t - float(pz["t0"]))
					if n.has_method("aplicar_temblor"):
						n.call("aplicar_temblor")
					n.queue_redraw()
					for hijo in ["_suelo", "_delante", "_brillo"]:
						var su = n.get(hijo)
						if su is Node2D:
							(su as Node2D).queue_redraw()
				await _va.magia_va._viñeta(hoja, c + 1, fila, "%s · %s · %s · %.2f s" % [ed.enemy_name, ab.nombre, dir_n, t])
			if fig_presa != null:
				fig_presa.queue_free()
			for fp in presas_extra:
				(fp as Node).queue_free()
			for pz in piezas:
				if pz["n"] != null and is_instance_valid(pz["n"]):
					(pz["n"] as Node).queue_free()
			await _va.get_tree().process_frame
		var carpeta: String = "%s/enemigos/%s" % [salida, bestia]
		DirAccess.make_dir_recursive_absolute(carpeta)
		var ruta: String = "%s/%s.png" % [carpeta, nom]
		if not _va._vivo:
			hoja.save_png(ruta)
		print("[hoja] ", ruta)
		# LA TELARAÑA TURNO A TURNO (29/09): recien tendida, a 2/3, a 1/3 y secandose.
		if ab.charco_estilo == 1 and ab.charco_turnos > 0:
			var f_r = CombatFormas.circulo(Vector2(0, 30), ab.forma_radio)
			var zoom_r: float = float(_va.LADO) / (2.0 * (ab.forma_radio + 20.0))
			_va._cam.zoom = Vector2(zoom_r, zoom_r)
			_va._cam.global_position = f_r.centro
			cuerpo.visible = false
			var hoja_r := Image.create(_va.LADO * 4, _va.LADO, false, Image.FORMAT_RGBA8)
			var textos: Array = ["recien tendida", "le quedan 2 turnos", "le queda 1 turno", "se deshace"]
			var quedas: Array = [1.0, 2.0 / 3.0, 1.0 / 3.0, 1.0 / 3.0]
			for c2 in 4:
				# (en pixel art: la red tendida; el ultimo, ya rasgandose)
				var red_n: EfectoPixel = EfectoPixel.lanzar(_va, "arana", "red_vete" if c2 == 3 else "red_dura", f_r.centro)
				red_n.set_process(false)
				red_n.avanzar_a(0.35 if c2 == 3 else 0.0)
				await _va.magia_va._viñeta(hoja_r, c2, 0, "%s · %s · %s" % [ed.enemy_name, ab.nombre, textos[c2]])
				red_n.queue_free()
			cuerpo.visible = true
			var ruta_r: String = "%s/%s_turnos.png" % [carpeta, nom]
			hoja_r.save_png(ruta_r)
			print("[hoja] ", ruta_r)
	cuerpo.queue_free()
	await _va.get_tree().process_frame



# ------------------------------------------------------------
#  EL AURA FRIA Y LA ANEMONA (07/10): ATAQUES_AURA=1
# ------------------------------------------------------------
# Tres hojas, una fila por direccion (de donde esta tu personaje, en azul):
#   escarcha/aura_neblina.png   la neblina en cuatro momentos, y tu figura JUSTO DENTRO y JUSTO FUERA de la zona del aura
#                               (con los pies a alcance -1 y +3 del dibujo: lo que mide combat.pasivas_golpe._aura_fria).
#   escarcha/aura_destello.png  el destello helado cuando el aura te congela, de principio a fin.
#   arrecife/anemona.png        el pinchazo de la anemona al pegarle, de principio a fin.
const MOMENTOS_NEBLINA := [0.0, 1.2, 2.4, 3.6]
const MOMENTOS_HELADA := [0.03, 0.08, 0.15, 0.3, 0.6, 0.85]
const MOMENTOS_ANEMONA := [0.04, 0.09, 0.14, 0.22, 0.32, 0.5]

func _hojas_aura_fria(salida: String) -> void:
	BarridoAire.ritmo = 1.0
	var yo := Vector2.ZERO
	for fg in _va._figs:
		(fg as CanvasItem).visible = false
	_va._yo_fig.modulate = Color.WHITE
	var ed: EnemyData = load("res://scenes/actors/enemy/slime_profundo.tres")
	for cual in ["neblina", "destello", "anemona"]:
		var mut: StringName = &"arrecife" if cual == "anemona" else &"escarcha"
		var cuerpo := Node2D.new()
		cuerpo.z_index = 1000
		cuerpo.z_as_relative = false
		_va.add_child(cuerpo)
		var spr := AnimatedSprite2D.new()
		spr.sprite_frames = SpritesEnemigo.frames_de(ed, 0.5, true, mut)
		spr.scale = Vector2.ONE * SpritesEnemigo.escala_de(ed)
		spr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		cuerpo.add_child(spr)
		spr.play(&"idle_0")
		spr.pause()
		var rd: Rect2 = _TACTICO._TFormasGolpe.rect_dibujo(cuerpo)
		spr.position = yo - Vector2(rd.get_center().x, rd.position.y + rd.size.y * ed.centro_suelo_real())
		var bulto: Rect2 = Rect2(rd.position + spr.position, rd.size)
		NeblinaFria.poner(spr, mut == &"escarcha")
		var zoom: float = float(_va.LADO) / (2.0 * 120.0)
		_va._cam.zoom = Vector2(zoom, zoom) if not _va._vivo else Vector2.ONE * Mod.ZOOM_JUEGO
		_va._cam.global_position = bulto.get_center()
		var tiempos: Array = MOMENTOS_NEBLINA if cual == "neblina" else (MOMENTOS_HELADA if cual == "destello" else MOMENTOS_ANEMONA)
		var cols: int = tiempos.size() + (3 if cual == "neblina" else 1)
		var hoja := Image.create(_va.LADO * cols, _va.LADO * Mod.DIRS.size(), false, Image.FORMAT_RGBA8)
		var nombre: String = {"neblina": "Neblina del aura fria", "destello": "Destello helado (te congela)",
			"anemona": "Pinchazo de la anemona"}[cual]
		for fila in Mod.DIRS.size():
			if _va._vivo and fila != Mod.DIR_VIVO:
				continue
			var dvec: Vector2 = (Mod.DIRS[fila][1] as Vector2).normalized()
			var dir_n: String = Mod.DIRS[fila][0]
			spr.animation = StringName("idle_%d" % SpriteLienzo.dir8(dvec))
			spr.frame = 0
			# Tus pies, a 'hueco' del dibujo del slime en esa direccion (descontando lo que pisas), como mide la pelea.
			var pies_a := func(hueco: float) -> Vector2:
				var d_obj: float = hueco + PoseJugador.CAJA_CUERPO.size.x * 0.33
				var lo: float = 0.0
				var hi: float = 400.0
				for _i in 30:
					var m: float = (lo + hi) * 0.5
					var p: Vector2 = bulto.get_center() + dvec * m
					var cerca := Vector2(clampf(p.x, bulto.position.x, bulto.end.x), clampf(p.y, bulto.position.y, bulto.end.y))
					if p.distance_to(cerca) < d_obj:
						lo = m
					else:
						hi = m
				return bulto.get_center() + dvec * lo
			var pegado: Vector2 = pies_a.call(8.0)
			_va._yo_fig.visible = cual != "neblina"
			_va._yo_fig.position = pegado - Vector2(7, 26)
			var caja: Rect2 = Rect2(pegado - Vector2(7, 26), Vector2(14, 26))
			await _va.magia_va._viñeta(hoja, 0, fila, "%s · %s · %s" % ["Slime de arrecife" if cual == "anemona" else "Slime de escarcha", nombre, dir_n])
			var nodo: Node2D = null
			if cual == "destello":
				nodo = ProfundoAire.sobre_cuerpo(_va, ProfundoAire.Modo.HELADA, bulto, caja, pegado, 700 + fila * 31, 0.0, 1.0)
			elif cual == "anemona":
				nodo = ProfundoAire.sobre_cuerpo(_va, ProfundoAire.Modo.ANEMONA, bulto, caja, pegado, 700 + fila * 31,
					ProfundoAire.T_ESTIRA, 1.0)
			if nodo != null:
				nodo.set_process(false)
			for c in tiempos.size():
				var t: float = float(tiempos[c])
				if nodo != null:
					nodo.set("_t", t)
				await _va.magia_va._viñeta(hoja, c + 1, fila, "%s · %s · %.2f s" % [nombre, dir_n, t])
			if nodo != null:
				nodo.queue_free()
			if cual == "neblina":
				# Tu figura JUSTO DENTRO (le cala) y JUSTO FUERA (no) del aura.
				_va._yo_fig.visible = true
				_va._yo_fig.position = pies_a.call(29.0) - Vector2(7, 26)
				await _va.magia_va._viñeta(hoja, tiempos.size() + 1, fila, "%s · %s · tus pies a 29 px: LE CALA" % [nombre, dir_n])
				_va._yo_fig.position = pies_a.call(33.0) - Vector2(7, 26)
				await _va.magia_va._viñeta(hoja, tiempos.size() + 2, fila, "%s · %s · tus pies a 33 px: no" % [nombre, dir_n])
		var carpeta: String = "%s/enemigos/slimes/%s" % [salida, "arrecife" if cual == "anemona" else "escarcha"]
		DirAccess.make_dir_recursive_absolute(carpeta)
		var ruta: String = "%s/%s.png" % [carpeta, {"neblina": "aura_neblina", "destello": "aura_destello", "anemona": "anemona"}[cual]]
		if not _va._vivo:
			hoja.save_png(ruta)
		print("[hoja] ", ruta)
		cuerpo.queue_free()
		await _va.get_tree().process_frame


# ------------------------------------------------------------
#  LOS DEL REY SLIME (07/10): ATAQUES_REY=1
# ------------------------------------------------------------
# Cuatro hojas, una fila por direccion (donde esta tu personaje, en azul, o hacia donde caen las piezas):
#   tirano/decreto.png         la coronita de cristal que se le forma encima al señalado, de principio a fin.
#   tirano/tributo.png         el cristal del subdito caido (el cadaver de slime) volando hasta el rey.
#   destronado/clavadas.png    las esquirlas que se quedan clavadas: vuelan de su corona, se clavan, brillan y al pisarlas
#                              se rompen.
#   destronado/pedazos.png     los pedazos de su gel: caen y tiemblan; aplastado al pisarlo; y volviendo a el.
const MOMENTOS_DECRETO := [0.08, 0.18, 0.3, 0.55, 0.9, 1.1]
const MOMENTOS_TRIBUTO := [0.08, 0.2, 0.35, 0.5, 0.65, 0.8]

func _hojas_rey(salida: String) -> void:
	BarridoAire.ritmo = 1.0
	var yo := Vector2.ZERO
	for fg in _va._figs:
		(fg as CanvasItem).visible = false
	_va._yo_fig.modulate = Color.WHITE
	var ed: EnemyData = load("res://scenes/actors/enemy/rey_slime.tres")
	var ed_s: EnemyData = load("res://scenes/actors/enemy/slime.tres")
	for cual in ["decreto", "tributo", "clavadas", "pedazos"]:
		var mut: StringName = &"tirano" if cual in ["decreto", "tributo"] else &"destronado"
		var cuerpo := Node2D.new()
		cuerpo.z_index = 1000
		cuerpo.z_as_relative = false
		_va.add_child(cuerpo)
		var spr := AnimatedSprite2D.new()
		spr.sprite_frames = SpritesEnemigo.frames_de(ed, 0.5, true, mut)
		spr.scale = Vector2.ONE * SpritesEnemigo.escala_de(ed)
		spr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		cuerpo.add_child(spr)
		spr.play(&"idle_0")
		spr.pause()
		var rd: Rect2 = _TACTICO._TFormasGolpe.rect_dibujo(cuerpo)
		spr.position = yo - Vector2(rd.get_center().x, rd.position.y + rd.size.y * ed.centro_suelo_real())
		var bulto: Rect2 = Rect2(rd.position + spr.position, rd.size)
		var zoom: float = float(_va.LADO) / (2.0 * 130.0)
		_va._cam.zoom = Vector2(zoom, zoom) if not _va._vivo else Vector2.ONE * Mod.ZOOM_JUEGO
		_va._cam.global_position = bulto.get_center()
		var cols: Array = []   # [titulo, t, secando, vuelve]
		match cual:
			"decreto":
				for t in MOMENTOS_DECRETO: cols.append(["%.2f s" % t, t, -1.0, -1.0])
			"tributo":
				for t in MOMENTOS_TRIBUTO: cols.append(["%.2f s" % t, t, -1.0, -1.0])
			"clavadas":
				for t in [0.55, 0.65, 0.75, 0.9, 1.6]: cols.append(["%.2f s" % t, t, -1.0, -1.0])
				cols.append(["la pisas 0.08 s", 2.0, 0.08, -1.0])
				cols.append(["la pisas 0.2 s", 2.0, 0.2, -1.0])
			"pedazos":
				for t in [0.3, 0.4, 0.5, 0.8, 1.6]: cols.append(["%.2f s" % t, t, -1.0, -1.0])
				cols.append(["lo pisas 0.15 s", 2.0, 0.15, -1.0])
				cols.append(["vuelve a el 0.2 s", 2.0, -1.0, 0.2])
		var hoja := Image.create(_va.LADO * (cols.size() + 1), _va.LADO * Mod.DIRS.size(), false, Image.FORMAT_RGBA8)
		var nombre: String = {"decreto": "Decreto", "tributo": "Tributo", "clavadas": "Esquirlas clavadas",
			"pedazos": "Pedazos de la Escision"}[cual]
		for fila in Mod.DIRS.size():
			if _va._vivo and fila != Mod.DIR_VIVO:
				continue
			var dvec: Vector2 = (Mod.DIRS[fila][1] as Vector2).normalized()
			var dir_n: String = Mod.DIRS[fila][0]
			spr.animation = StringName("idle_%d" % SpriteLienzo.dir8(dvec))
			spr.frame = 0
			var alla: Vector2 = yo + dvec * 75.0
			_va._yo_fig.visible = cual == "decreto"
			_va._yo_fig.position = alla - Vector2(7, 26)
			var caja_yo: Rect2 = Rect2(alla - Vector2(7, 26), Vector2(14, 26))
			# (el tributo: un cadaver de slime alla)
			var cad: AnimatedSprite2D = null
			if cual == "tributo":
				cad = AnimatedSprite2D.new()
				cad.sprite_frames = SpritesEnemigo.frames_de(ed_s, 0.5, false, &"")
				cad.scale = Vector2.ONE * SpritesEnemigo.escala_de(ed_s)
				cad.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
				cad.z_index = 999
				cad.z_as_relative = false
				_va.add_child(cad)
				cad.play(&"cadaver_0")
				cad.pause()
				cad.position = alla - Vector2(0, 10)
			await _va.magia_va._viñeta(hoja, 0, fila, "%s · %s · %s" % ["Rey tirano" if mut == &"tirano" else "Rey destronado", nombre, dir_n])
			var nodos: Array = []
			var antes_rey: int = _va.get_child_count()
			match cual:
				"decreto":
					ReyAire.sobre_cuerpo(_va, ReyAire.Modo.DECRETO, bulto, caja_yo, 700 + fila * 31, 0.0, 1.0)
				"tributo":
					var caja_cad: Rect2 = Rect2(alla - Vector2(10, 20), Vector2(20, 16))
					ReyAire.sobre_cuerpo(_va, ReyAire.Modo.TRIBUTO, caja_cad, bulto, 700 + fila * 31, 0.0, 1.0)
				_:
					var col: Color = ed.color_visual(0.5)
					for k in 3:
						var p: Vector2 = yo + dvec.rotated(deg_to_rad(-22.0 + 22.0 * k)) * (60.0 + 15.0 * (k % 2))
						var f := CombatFormas.circulo(p, 11.0 if cual == "clavadas" else 12.0)
						f.origen = yo
						# (en pixel art: la hoja de lo que dura; PiezaPixel no se mueve a mano)
						EfectoPixel.lanzar(_va, "slime", "clavada_dura" if cual == "clavadas" else "pedazo_dura", p, 0, null, 0.0, -1.0, 1.0,
							PackedColorArray() if cual == "clavadas" else SlimeAire.paleta_pixel(col))
			for i_rey in range(antes_rey, _va.get_child_count()):
				nodos.append(_va.get_child(i_rey))
			for n in nodos:
				(n as Node).set_process(false)
			for c in cols.size():
				for n in nodos:
					# (lo que llega despues de volar lleva ese tiempo de espera)
					var vuela_rey: bool = n.get("_bola") != null
					n.set("_t", float(cols[c][1]) - (ReyAire.T_SUBE + ReyAire.T_ARCO if vuela_rey else 0.0))
				await _va.magia_va._viñeta(hoja, c + 1, fila, "%s · %s · %s" % [nombre, dir_n, cols[c][0]])
			for n in nodos:
				(n as Node).queue_free()
			if cad != null:
				cad.queue_free()
		var carpeta: String = "%s/enemigos/slimes/%s" % [salida, String(mut)]
		DirAccess.make_dir_recursive_absolute(carpeta)
		var ruta: String = "%s/%s.png" % [carpeta, cual]
		if not _va._vivo:
			hoja.save_png(ruta)
		print("[hoja] ", ruta)
		cuerpo.queue_free()
		await _va.get_tree().process_frame
