# ============================================================
# EL GOLPE Y LA ESQUIVA en el mapa, y la defensa de frente
# (tema de combat_tactico.gd: combat.turno_mapa.impactos; llega a el por _tm)
# ============================================================
extends RefCounted

const Pantalla = preload("res://scripts/ui/combat.gd")
const Mod = preload("res://scripts/ui/combat_tactico.gd")

var _pantalla: Pantalla
var _tm:
	get: return _pantalla.turno_mapa


func _init(pantalla: Pantalla) -> void:
	_pantalla = pantalla


func _on_golpe_encajado(b: Dictionary, _dur: float) -> void:
	for tr in _tm._tirones.duplicate():
		if float(tr["t"]) < 0.0 and is_same(_pantalla._bloque_de(tr.get("espera_a", tr["c"])), b):
			if int(tr.get("saltar", 0)) > 0:   # (13/12) el vendaval: con SU golpe, no con las gotas de antes
				tr["saltar"] = int(tr["saltar"]) - 1
				continue
			_tm.tirones._arrancar_tiron(tr)
	# El empujon a un personaje de otro humano: sale con SU golpe, en todas las maquinas (lo mueve la suya).
	for d in _tm.crias._deslices:
		if int(d["modo"]) == Mod.Desliz.EMPUJON and not bool(d["armado"]) and is_same(_pantalla._bloque_de(d["c"]), b):
			d["armado"] = true
			d["espera"] = 0.0
			d["tope"] = 0.0


# LA SANGRE DEL HACHA (24/09): cada golpe de hacha que ENTRA salpica desde el cuerpo que lo encaja, hacia
# donde va el tajo: los barridos de lado (el Brutal hacia su giro, la Carniceria alternando), la Hendedura
# hacia fuera y el Desgarro hacia quien tira, dejando ademas el surco del arrastre. En todas las maquinas.
const _SANGRA := [CombatFX.Estilo.HACHA_TAJO, CombatFX.Estilo.HENDEDURA, CombatFX.Estilo.HACHAZO_BRUTAL,
	CombatFX.Estilo.CARNICERIA, CombatFX.Estilo.DESGARRO,
	# La DAGA (24/09): poca, de los tajos; la Puñalada, un chorro por detras (por donde asoma la punta).
	CombatFX.Estilo.DAGA_CORTE, CombatFX.Estilo.DAGA_RAFAGA, CombatFX.Estilo.PUNALADA,
	# La ESPADA CORTA (25/09): entre la daga y el hacha.
	CombatFX.Estilo.ESPADA_TAJO, CombatFX.Estilo.TAJO_QUEBRANTADOR, CombatFX.Estilo.DOBLE_TAJO,
	CombatFX.Estilo.CAMBIO_RITMO, CombatFX.Estilo.SENALAR_HUECO, CombatFX.Estilo.CORTE_TENDONES,
	# La ESPADA LARGA (25/09): como la corta, algo mas en el Tajo pesado. El escudazo no corta.
	CombatFX.Estilo.ESPADA_LARGA_TAJO, CombatFX.Estilo.TAJO_PESADO, CombatFX.Estilo.TAJO_DESARMANTE,
	CombatFX.Estilo.GUARDIA_ROTA, CombatFX.Estilo.ESTOCADA_MARCIAL,
	# La RATA (28/09): el Mordisco sangrante y el Frenesi (el basico, no: muerde, pero no es el que sangra).
	CombatFX.Estilo.BESTIA_MORDISCO_SANGRA, CombatFX.Estilo.BESTIA_FRENESI,
	# los mutantes de la rata (30/10): sus mordiscos, sus frenesies y el corte de cristal.
	CombatFX.Estilo.RATA_MORDISCO_SOMBRA, CombatFX.Estilo.RATA_FRENESI_SOMBRA, CombatFX.Estilo.RATA_MORDISCO_CRISTAL,
	CombatFX.Estilo.RATA_FRENESI_CRISTAL, CombatFX.Estilo.RATA_CORTE_CRISTAL,
	# El REY RATA (29/09): cada tarascada de la Dentellada, y la Yugular con un chorro gordo desde el cuello.
	CombatFX.Estilo.BESTIA_DENTELLADA, CombatFX.Estilo.BESTIA_YUGULAR,
	# La SEGADORA (30/09): sus tajos, y el Ensarte con un chorro por detras (por donde asoma la hoja).
	CombatFX.Estilo.INSECTO_TAJO, CombatFX.Estilo.INSECTO_GUADANA, CombatFX.Estilo.INSECTO_ESTOCADA,
	# El ACECHADOR (30/09): la Yugular, un chorro gordo desde el cuello; cada mordisco de la Dentellada, hacia el.
	CombatFX.Estilo.FIERA_YUGULAR, CombatFX.Estilo.FIERA_DENTELLADA,
	# El MINOTAURO (02/10): su hachazo (de arriba abajo, gordo), lo que pilla el Barrido (hacia donde barre) y la Cornada
	# (hacia donde empuja).
	CombatFX.Estilo.MINO_HACHAZO, CombatFX.Estilo.MINO_BARRIDO, CombatFX.Estilo.MINO_CORNADA]

func _on_impacto(ev: Dictionary) -> void:
	# LA GOTA DEL BROTE cae sobre su cria: se levanta. De enemigo a enemigo no pega nadie mas.
	var va: Combatant = _tm.dibujos._de_bloque(ev["bv"])
	var aa: Combatant = _tm.dibujos._de_bloque(ev["ba"])
	if va != null and aa != null and va != aa and _pantalla._enemies.has(va) and _pantalla._enemies.has(aa):
		if _tm.caidos._por_nacer.has(va) or _pantalla._espejo:
			_tm.crias._nacer_cria(va)
			return
	var estilo: int = int(ev.get("estilo", 0))
	# EL CAPARAZON DE LA ACORAZADA (30/09): el golpe de ARMA de los tuyos que le entra de frente se para en sus placas
	# (Pantalla._mult_pasivas le quita la mitad): se ve el destello. En todas las maquinas con la misma regla. La magia no
	# la para: se reconoce por el elemento (sin elemento, o el de la imbuicion de quien pega, es el arma).
	_tm.pasivas_vista._placa_si_para(ev)
	_tm.pasivas_vista._chispas_si_para(ev)
	_tm.pasivas_vista._estatua_si_posada(ev)
	# EL VENENO DE LA ARAÑA (29/09): solo si entra, gotitas verdes y la mancha donde se ha clavado. Y el de las forcipulas
	# del ciempies (el de la Oleada va en sus propias patitas: InsectoAire._patitas).
	if estilo in [CombatFX.Estilo.INSECTO_PONZONA, CombatFX.Estilo.INSECTO_FORCIPULAS]:
		var vv: Combatant = _tm.dibujos._de_bloque(ev["bv"])
		var av: Combatant = _tm.dibujos._de_bloque(ev["ba"])
		var arena_v: ArenaCombate = _tm._arena()
		if vv != null and _tm.cuerpo_de(vv) != null and arena_v != null:
			var desde_v: Vector2 = _tm.bulto_de(av).get_center() if av != null and _tm.cuerpo_de(av) != null \
				else _tm.bulto_de(vv).get_center() - Vector2(30.0, 0.0)
			InsectoAire.sobre_cuerpo(arena_v, InsectoAire.Modo.VENENO, desde_v, _tm.bulto_de(vv),
				(int(ev.get("semilla", 1)) ^ (int(ev.get("pos_tanda", 0)) * 7919)) | 1, 0.0,
				_pantalla._fx.escala_tiempo if _pantalla._fx != null else 1.0)
		return
	# LOS PEGOTES DEL GOLEM (30/09): si su golpe le ha dejado lento, barro en los pies.
	if estilo in [CombatFX.Estilo.CONSTRUCTO_PUNO, CombatFX.Estilo.CONSTRUCTO_MACHACA]:
		var vg: Combatant = _tm.dibujos._de_bloque(ev["bv"])
		var ag: Combatant = _tm.dibujos._de_bloque(ev["ba"])
		var arena_g: ArenaCombate = _tm._arena()
		if vg != null and _tm.cuerpo_de(vg) != null and arena_g != null and vg.has_status(StatusEffects.Id.LENTO) \
				and not bool(ev.get("evadido", false)):
			ConstructoAire.sobre_cuerpo(arena_g, ConstructoAire.Modo.PEGOTES, Vector2.ZERO, _tm.bulto_de(vg), _tm.pies_de(vg),
				ag.color_visual if ag != null else ConstructoAire.ARCILLA,
				(int(ev.get("semilla", 1)) ^ (int(ev.get("pos_tanda", 0)) * 7919)) | 1, 0.0,
				_pantalla._fx.escala_tiempo if _pantalla._fx != null else 1.0)
		return
	# EL POLVO DE LA GARGOLA (30/09): si su zarpazo le ha dejado lento, polvo de piedra en los pies.
	if estilo == CombatFX.Estilo.GARGOLA_ZARPA:
		var vz: Combatant = _tm.dibujos._de_bloque(ev["bv"])
		var az: Combatant = _tm.dibujos._de_bloque(ev["ba"])
		var arena_z: ArenaCombate = _tm._arena()
		if vz != null and _tm.cuerpo_de(vz) != null and arena_z != null and vz.has_status(StatusEffects.Id.LENTO) \
				and not bool(ev.get("evadido", false)):
			ConstructoAire.sobre_cuerpo(arena_z, ConstructoAire.Modo.POLVO, Vector2.ZERO, _tm.bulto_de(vz), _tm.pies_de(vz),
				az.color_visual if az != null else ConstructoAire.BASALTO,
				(int(ev.get("semilla", 1)) ^ (int(ev.get("pos_tanda", 0)) * 7919)) | 1, 0.0,
				_pantalla._fx.escala_tiempo if _pantalla._fx != null else 1.0)
		return
	# EL VELO DE LA POLILLA (30/09): si el polvo le ha cegado, un velo sobre los ojos. (12/11) En pixel, y los jirones del
	# Miedo si le ha asustado (el Aleteo sombrio, el Parpado negro).
	if estilo == CombatFX.Estilo.SIMA_POLVO:
		var vp: Combatant = _tm.dibujos._de_bloque(ev["bv"])
		var ap: Combatant = _tm.dibujos._de_bloque(ev["ba"])
		var arena_p: ArenaCombate = _tm._arena()
		if vp != null and _tm.cuerpo_de(vp) != null and arena_p != null and ap != null and _tm.pixel_bichos._de_las_polillas(_tm.cuerpo_de(ap)):
			var ritmo_p: float = _pantalla._fx.escala_tiempo if _pantalla._fx != null else 1.0
			if vp.has_status(StatusEffects.Id.CEGUERA):
				EfectoPixel.lanzar(arena_p, "polilla", "velo", _tm.pies_de(vp), 0, _tm.cuerpo_de(vp), 0.0, -1.0, ritmo_p)
			if vp.has_status(StatusEffects.Id.MIEDO):
				EfectoPixel.lanzar(arena_p, "polilla", "miedo", _tm.pies_de(vp), 0, _tm.cuerpo_de(vp), 0.0, -1.0, ritmo_p)
			return
		if vp != null and _tm.cuerpo_de(vp) != null and arena_p != null and vp.has_status(StatusEffects.Id.CEGUERA):
			SimaAire.sobre_cuerpo(arena_p, SimaAire.Modo.VELO, Rect2(), _tm.bulto_de(vp), _tm.pies_de(vp), Color.WHITE,
				(int(ev.get("semilla", 1)) ^ (int(ev.get("pos_tanda", 0)) * 7919)) | 1, 0.0,
				_pantalla._fx.escala_tiempo if _pantalla._fx != null else 1.0)
		return
	if estilo not in _SANGRA:
		return
	var v: Combatant = _tm.dibujos._de_bloque(ev["bv"])
	var cuerpo: Node2D = _tm.cuerpo_de(v)
	var arena: ArenaCombate = _tm._arena()
	if cuerpo == null or arena == null:
		return
	var a: Combatant = _tm.dibujos._de_bloque(ev["ba"])
	# (20/11) el acechador en pixel ya trae su sangre en la hoja (CombatTactico._acechador_pixel)
	if a != null and _tm.pixel_bichos._de_los_acechadores(_tm.cuerpo_de(a)) and estilo in Mod._TDibujos._ESTILOS_ACECHADOR:
		return
	var r: Rect2 = _tm.bulto_de(v)
	var pies_v: Vector2 = _tm.pies_de(v)
	var desde: Vector2 = r.get_center() if r.has_area() else pies_v + Vector2(0.0, -12.0)
	var radial: Vector2 = (pies_v - _tm.pies_de(a)).normalized() if a != null and _tm.cuerpo_de(a) != null else Vector2.RIGHT
	var dir: Vector2 = radial.rotated(PI * 0.5) * 0.85 + radial * 0.45
	var fuerza: float = clampf(float(ev.get("peso", 1.0)), 0.3, 1.5) * (1.35 if bool(ev.get("crit", false)) else 1.0)
	match estilo:
		CombatFX.Estilo.HACHAZO_BRUTAL:
			fuerza *= 1.4
		CombatFX.Estilo.CARNICERIA:
			var lado: float = 1.0 if int(ev.get("pos_tanda", 0)) % 2 == 0 else -1.0
			dir = radial.rotated(PI * 0.5 * lado) * 0.85 + radial * 0.45
			fuerza *= 0.8
		CombatFX.Estilo.HENDEDURA:
			dir = radial
		CombatFX.Estilo.DESGARRO:
			dir = -radial
			SangreMapa.surco(arena, cuerpo, pies_v - cuerpo.global_position)
		CombatFX.Estilo.HACHA_TAJO:
			fuerza *= 0.6
		CombatFX.Estilo.BESTIA_MORDISCO_SANGRA, CombatFX.Estilo.RATA_MORDISCO_SOMBRA, CombatFX.Estilo.RATA_MORDISCO_CRISTAL:
			fuerza *= 0.7
		CombatFX.Estilo.BESTIA_FRENESI, CombatFX.Estilo.RATA_FRENESI_SOMBRA, CombatFX.Estilo.RATA_FRENESI_CRISTAL:
			fuerza *= 0.4
		CombatFX.Estilo.RATA_CORTE_CRISTAL:
			fuerza *= 0.5
		CombatFX.Estilo.BESTIA_DENTELLADA:
			fuerza *= 0.6
		CombatFX.Estilo.BESTIA_YUGULAR, CombatFX.Estilo.FIERA_YUGULAR:
			desde = Vector2(desde.x, r.position.y + r.size.y * 0.28) if r.has_area() else desde   # del cuello
			fuerza *= 1.4
		CombatFX.Estilo.FIERA_DENTELLADA:
			dir = -radial   # hacia el que tira
			fuerza *= 0.7
		CombatFX.Estilo.DAGA_CORTE, CombatFX.Estilo.DAGA_RAFAGA:
			fuerza *= 0.35
		CombatFX.Estilo.PUNALADA:
			dir = radial
			fuerza *= 0.8
		CombatFX.Estilo.CORTE_TENDONES:
			desde = Vector2(desde.x, lerpf(desde.y, pies_v.y, 0.6))   # sale de las piernas
			fuerza *= 0.7
		CombatFX.Estilo.ESPADA_TAJO, CombatFX.Estilo.DOBLE_TAJO, CombatFX.Estilo.CAMBIO_RITMO, \
				CombatFX.Estilo.SENALAR_HUECO, CombatFX.Estilo.TAJO_QUEBRANTADOR, \
				CombatFX.Estilo.ESPADA_LARGA_TAJO, CombatFX.Estilo.TAJO_DESARMANTE, CombatFX.Estilo.GUARDIA_ROTA:
			fuerza *= 0.55
		CombatFX.Estilo.TAJO_PESADO:
			dir = radial   # de arriba abajo: sale hacia delante, como la Hendedura
			fuerza *= 0.9
		CombatFX.Estilo.ESTOCADA_MARCIAL:
			dir = radial
			fuerza *= 0.6
		CombatFX.Estilo.INSECTO_TAJO, CombatFX.Estilo.INSECTO_GUADANA:
			fuerza *= 0.5
		CombatFX.Estilo.INSECTO_ESTOCADA:
			dir = radial
			fuerza *= 1.1
		CombatFX.Estilo.MINO_HACHAZO:
			dir = radial   # de arriba abajo: sale hacia delante, como la Hendedura
			fuerza *= 1.2
		CombatFX.Estilo.MINO_BARRIDO:
			fuerza *= 1.3   # hacia donde barre, como el Hachazo brutal (el dir de siempre)
		CombatFX.Estilo.MINO_CORNADA:
			dir = radial
			fuerza *= 1.2
	SangreMapa.salpicar(arena, desde, pies_v, dir, fuerza, int(ev.get("semilla", 1)))


# LA ESQUIVA SE VE (24/09, para TODOS, lo pidio el): quien esquiva un golpe se aparta de lado y vuelve,
# dejando su eco (EstoqueAire.Modo.ESQUIVA). Se mueve solo el DIBUJO (el muñeco de los tuyos, el sprite de
# un enemigo), no su sitio en la pelea. Si esquivaba En guardia, ademas la parada en la hoja. En todas las
# maquinas: el espejo recibe los mismos golpes (y la marca de guardia, ver efectos._fx_golpe).
# SE APARTA DE UN SALTO (30/10, la rata sombria: Combatant.salto_esquiva): al esquivar un golpe cuerpo a cuerpo, 'px'
# hacia atras, lejos de 'de' (la pared o el borde lo paran). Sale en el instante en que se ve la esquiva, como el
# empujon (Desliz.EMPUJON: lo arma _on_golpe_encajado, que _on_esquiva tambien llama), aqui y en el espejo.
const T_SALTO_ESQUIVA := 0.22
const ALTO_SALTO_ESQUIVA := 9.0

# PEGA Y SE VA (04/11, el escarabajo saeta): acabados sus golpes se aleja 'px' de 'de', de un salto (el Picado del chillon: Desliz.TRAS).
func pedir_retirada(c: Combatant, de: Combatant, px: float) -> void:
	if _pantalla._espejo or c == null or de == null or _tm.cuerpo_de(c) == null or _tm.cuerpo_de(de) == null:
		return
	# DESDE DONDE VA A ACABAR su golpe (el Picado salta antes de pegar: el desliz esta pedido pero aun no se ha hecho).
	# Desde donde esta ahora, tras el Picado volvia volando casi a su sitio de salida (04/11).
	var desde: Vector2 = _tm.pos_de(c)
	for d in _tm.crias._deslices:
		if d["c"] == c and d.has("hasta"):
			desde = d["hasta"]
	var pies: Vector2 = desde + _tm.deslices._bajo_de(c)
	var dir: Vector2 = pies - _tm.pies_de(de)
	dir = dir.normalized() if dir.length_squared() > 0.01 else Vector2.RIGHT
	var hasta: Vector2 = _tm.deslices._sitio_libre_desde(c, desde, pies + dir * px)
	if hasta.distance_to(desde) >= 2.0:
		_tm.deslices.pedir_desliz(c, hasta, Mod.Desliz.TRAS, 1, T_SALTO_ESQUIVA, ALTO_SALTO_ESQUIVA)


func pedir_salto_atras(c: Combatant, de: Combatant, px: float) -> void:
	if _pantalla._espejo or c == null or de == null or _tm.cuerpo_de(c) == null \
			or _tm.cuerpo_de(de) == null or c.imparable:
		return
	var dir: Vector2 = _tm.pies_de(c) - _tm.pies_de(de)
	dir = dir.normalized() if dir.length_squared() > 0.01 else Vector2.RIGHT
	var hasta: Vector2 = _tm.deslices._sitio_libre_hacia(c, _tm.pies_de(c) + dir * px)
	if hasta.distance_to(_tm.pos_de(c)) < 2.0:
		return   # contra la pared: no hay a donde
	print("[esquiva] %s se aparta de un salto (%.0f px)" % [c.nombre, hasta.distance_to(_tm.pos_de(c))])
	_tm.deslices.pedir_desliz(c, hasta, Mod.Desliz.EMPUJON, 1, T_SALTO_ESQUIVA, ALTO_SALTO_ESQUIVA)


func _on_esquiva(ev: Dictionary) -> void:
	# EL QUE ESQUIVA UNA EMBESTIDA se aparta de un salto en ese instante (pedir_apartar), como el que la encaja.
	_on_golpe_encajado(ev["bv"], 0.0)
	var arena: ArenaCombate = _tm._arena()
	if arena == null:
		return
	var v: Combatant = _tm.dibujos._de_bloque(ev["bv"])
	var a: Combatant = _tm.dibujos._de_bloque(ev["ba"])
	var cuerpo: Node2D = _tm.cuerpo_de(v)
	if v == null or cuerpo == null or v == a:
		return
	var dibujo: Node2D = cuerpo.get("_muneco") if cuerpo.get("_muneco") is Node2D else cuerpo.get("_sprite")
	var hacia: Vector2 = _tm.pies_de(a) - _tm.pies_de(v) if a != null and _tm.cuerpo_de(a) != null else Vector2.RIGHT
	var ritmo: float = _pantalla._fx.escala_tiempo if _pantalla._fx != null else 1.0
	EstoqueAire.postura(arena, EstoqueAire.Modo.ESQUIVA, dibujo, _tm.pies_de(v), hacia,
		int(ev.get("semilla", 1)) | 1, 0.0, ritmo, Vector2.INF, bool(ev.get("guardia", false)), _tm.bulto_de(v))

func fijar_frente_defensa(c: Combatant) -> void:
	var cuerpo: Node2D = _tm.cuerpo_de(c)
	if cuerpo != null:
		_tm._frente_defensa[c] = _tm.gestos._mirada_de(cuerpo)


# ¿'atacante' esta DELANTE de 'c', dentro de su cono de 'angulo' grados (hacia donde mira)? (31/10, el frente blindado
# del Rey del desguace: 120 grados; cubre_de_frente es la media vuelta entera.)
func de_frente(c: Combatant, atacante: Combatant, angulo: float) -> bool:
	if c == null or atacante == null:
		return false
	if c.has_status(StatusEffects.Id.DERRIBADO):
		return false   # (01/12) derribado no cubre nada por delante
	var cuerpo: Node2D = _tm.cuerpo_de(c)
	if cuerpo == null or _tm.cuerpo_de(atacante) == null:
		return false
	var mira: Vector2 = _tm.gestos._mirada_de(cuerpo)
	var hacia: Vector2 = _tm.pies_de(atacante) - _tm.pies_de(c)
	if hacia.length_squared() < 0.01 or mira.length_squared() < 0.01:
		return false
	return mira.normalized().dot(hacia.normalized()) >= cos(deg_to_rad(angulo * 0.5))


func cubre_de_frente(c: Combatant, atacante: Combatant) -> bool:
	if c == null or atacante == null:
		return true
	# (25/11) OJOS EN LA ESPALDA (En guardia): en guardia te cubre de todos lados.
	if c.en_guardia and c.guardia_todos_lados:
		return true
	var cuerpo: Node2D = _tm.cuerpo_de(c)
	if cuerpo == null or _tm.cuerpo_de(atacante) == null:
		return true
	var mira: Vector2 = _tm._frente_defensa.get(c, _tm.gestos._mirada_de(cuerpo))
	var hacia: Vector2 = _tm.pies_de(atacante) - _tm.pies_de(c)
	if hacia.length_squared() < 0.01 or mira.length_squared() < 0.01:
		return true
	return mira.normalized().dot(hacia.normalized()) >= 0.0
