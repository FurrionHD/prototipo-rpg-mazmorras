# ============================================================
#  minotauro_sprites.gd  (class_name MinotauroSprites)
#  El MINOTAURO, jefe del piso 12 (scenes/actors/enemy/guardian_rango.tres).
#
#  YA NO SE DIBUJA AQUI (01/10). Con bolas en 2D no habia forma de que pareciera un cuerpo, asi que se modela en 3D con
#  formas que se funden y huesos (tools/sprites_sdf/minotauro_sdf.py) y se pinta desde la camara del juego a unas HOJAS
#  (assets/sprites/enemigos/minotauro_sdf/<anim>.png: filas = direcciones, columnas = fotogramas). Este generador solo
#  las CARGA y las pasa al formato del motor (plantillas de tonos + paleta, SpriteLienzo.montar_frames), asi que para el
#  resto del juego es un generador mas: mismas animaciones, mismo lienzo y los pies en el mismo sitio que el de antes.
#
#  Para cambiar el dibujo: tocar el script de python y volver a sacar las hojas (herramientas: ver su cabecera).
# ============================================================

extends RefCounted
class_name MinotauroSprites

const CARPETA := "res://assets/sprites/enemigos/minotauro_sdf/"

# EL LIENZO, el mismo que salia del generador viejo (y el que usa el script de python): 40 unidades de alto a escala
# 3,1 son 107,8 celdas; de ancho 1,46 de eso, de alto 1,62 y los pies a 1,28 desde arriba.
# EL ANCHO crece a 2,2 (238): con el brazo estirado y el hacha (el barrido) se salia. Crece igual a los dos lados, asi
# que el centro (donde el juego pone el nodo) y los pies siguen en el mismo sitio. Y el alto, 58 mas por arriba y por
# abajo (el hachazo se salia), por lo mismo.
const LIENZO := Vector2i(238, 292)

# Las animaciones que pide el juego -> la hoja de donde salen, cuantas direcciones y fotogramas tienen, fps y si repiten.
# Todas hechas (01/10). 'desde' = la primera columna de la hoja que se usa (el cadaver es el ultimo de la muerte).
const ANIMS := {
	"idle": {"hoja": "idle", "dirs": 8, "marcos": 8, "fps": 3.0, "loop": true},
	"walk": {"hoja": "walk", "dirs": 8, "marcos": 8, "fps": 6.0, "loop": true},
	"embestida": {"hoja": "idle", "dirs": 8, "marcos": 8, "fps": 10.0, "loop": false},
	# EL HACHAZO, su basico: toca en el 6o de 8 a 10 fps (0,5 s; CombatFX.IMPACTO_ANIM_MAPA "mino_hachazo").
	"basico": {"hoja": "basico", "dirs": 8, "marcos": 8, "fps": 10.0, "loop": false},
	# EL BARRIDO (el cono): el hacha pasa por delante en el 5o de 8 a 10 fps (0,4 s; IMPACTO_ANIM_MAPA "mino_barrido").
	"barrido": {"hoja": "barrido", "dirs": 8, "marcos": 8, "fps": 10.0, "loop": false},
	# Y con el nombre de su tiempo de golpe (el fx_anim de minotauro_barrido): "barrido" a secas podria pisarlo otro.
	"mino_barrido": {"hoja": "barrido", "dirs": 8, "marcos": 8, "fps": 10.0, "loop": false},
	"cornada": {"hoja": "mino_cornada", "dirs": 8, "marcos": 8, "fps": 12.0, "loop": false},
	# LA CORNADA (01/10): mientras avisa se pone A CUATRO PATAS echandose el hacha a la espalda y se queda AGAZAPADO
	# escarbando (fx_anim_carga "mino_agacharse>mino_agazapado"); al soltar, el juego le desliza por la linea y ENGANCHA
	# en el 3o de 8 a 12 fps (0,17 s: IMPACTO_ANIM_MAPA "mino_cornada"). Nombres propios: "cornada" es la del jabali.
	"mino_agacharse": {"hoja": "mino_agacharse", "dirs": 8, "marcos": 6, "fps": 10.0, "loop": false},
	"mino_agazapado": {"hoja": "mino_agazapado", "dirs": 8, "marcos": 4, "fps": 6.0, "loop": true},
	"mino_cornada": {"hoja": "mino_cornada", "dirs": 8, "marcos": 8, "fps": 12.0, "loop": false},
	"pisoton": {"hoja": "mino_pisoton", "dirs": 8, "marcos": 8, "fps": 12.0, "loop": false},
	# EL PISOTON (01/10): levanta la derecha con los brazos abiertos y la deja caer con todo el peso en el 5o de 8 a
	# 12 fps (0,33 s: IMPACTO_ANIM_MAPA "mino_pisoton"). Nombre propio: "pisoton" lo usan otros.
	"mino_pisoton": {"hoja": "mino_pisoton", "dirs": 8, "marcos": 8, "fps": 12.0, "loop": false},
	"bramido": {"hoja": "mino_bramido", "dirs": 8, "marcos": 8, "fps": 8.0, "loop": false},
	# EL BRAMIDO (01/10): coge aire y brama en el 4o de 8 a 8 fps (0,375 s: IMPACTO_ANIM_MAPA "mino_bramido"), la cabeza
	# atras, el hacha en alto y el otro brazo abierto.
	"mino_bramido": {"hoja": "mino_bramido", "dirs": 8, "marcos": 8, "fps": 8.0, "loop": false},
	# ENCAJAR (01/10): ya golpeado se echa atras y se rehace; 4 marcos a 18 fps como todos (CombatFX._TGestosFx.T_ENCAJE).
	"encaje": {"hoja": "mino_encaje", "dirs": 8, "marcos": 4, "fps": 18.0, "loop": false},
	# MORIR (01/10): de rodillas soltando el hacha y se vence boca abajo. El CADAVER es su ultimo fotograma ('desde').
	"muerte": {"hoja": "mino_muerte", "dirs": 8, "marcos": 8, "fps": 9.0, "loop": false},
	"cadaver": {"hoja": "mino_muerte", "dirs": 8, "marcos": 1, "desde": 7, "fps": 1.0, "loop": false},
}

static var _cache: Dictionary = {}


# --- Contrato de SpritesEnemigo ---
static func generar_de(_ed: EnemyData, _t: float) -> SpriteFrames:
	return generar(false)


# 'minotauro3d' y no 'minotauro': con la clave vieja, SpritesEnemigo cargaria el horneado VIEJO de disco.
static func clave_de(_ed: EnemyData, _t: float) -> String:
	return "minotauro3d"


# LA RABIA (el cuerno partido): la hoja '<anim>_roto' si existe; si no, la normal.
static func generar_roto_de(_ed: EnemyData, _t: float) -> SpriteFrames:
	return generar(true)


static func clave_roto_de(_ed: EnemyData, _t: float) -> String:
	return "minotauro3d_roto"


# --- LOS MUTANTES (14/12, minotauro-mutante): contrato de SpritesEnemigo, como Jabali3DSprites. MutacionData.sprite -> [carpeta,
# lienzo]. Hojas de minotauro_mut_sdf.py, ya a SU tamaño. La variante 'roto' es su RABIA (pasivas_vista._sprite_roto). La clave
# empieza por 'minotauro3d': su atlas va SIN PERDIDA, que el shader de la rabia busca el color exacto del ojo.
const MUTANTES := {
	&"laberinto": ["minotauro_sdf_laberinto", Vector2i(262, 322), {&"roto": "_roto"}],
	# EL REY INMORTAL: sus variantes son SU ALMA (alma_vista.gd), no la rabia
	&"inmortal": ["minotauro_sdf_rey", Vector2i(414, 406), {&"medio": "_medio", &"sin_alma": "_roto"}],
}
const ANIMS_LABERINTO := {
	# ALZAR LOS MUROS (aprobada el 14/12): hunde el brazo del bloque y TIRA hacia arriba; en el 5o de 8 a 10 fps brotan
	# (0,4 s: IMPACTO_ANIM_MAPA "mino_alzar"; muros_gesto.gd).
	"mino_alzar": {"hoja": "mino_alzar", "dirs": 8, "marcos": 8, "fps": 10.0, "loop": false},
}


# EL REY INMORTAL (minotauro_rey_sdf.py; animaciones aprobadas el 14/12). Las tres de desmoronarse no estan en 'sin_alma'.
const ANIMS_REY := {
	"idle": {"hoja": "idle", "dirs": 8, "marcos": 8, "fps": 4.0, "loop": true},
	"walk": {"hoja": "walk", "dirs": 8, "marcos": 8, "fps": 6.0, "loop": true},
	"embestida": {"hoja": "rey_vara", "dirs": 8, "marcos": 8, "fps": 12.0, "loop": false},
	"basico": {"hoja": "rey_vara", "dirs": 8, "marcos": 8, "fps": 12.0, "loop": false},
	"rey_vara": {"hoja": "rey_vara", "dirs": 8, "marcos": 8, "fps": 12.0, "loop": false},
	"rey_canaliza": {"hoja": "rey_canaliza", "dirs": 8, "marcos": 8, "fps": 7.0, "loop": true},
	"rey_suelta": {"hoja": "rey_suelta", "dirs": 8, "marcos": 8, "fps": 12.0, "loop": false},
	"encaje": {"hoja": "encaje", "dirs": 8, "marcos": 4, "fps": 18.0, "loop": false},
	"muerte": {"hoja": "muerte", "dirs": 8, "marcos": 8, "fps": 9.0, "loop": false},
	"cadaver": {"hoja": "muerte", "dirs": 8, "marcos": 1, "desde": 7, "fps": 1.0, "loop": false},
	"rey_desmorona": {"hoja": "rey_desmorona", "dirs": 8, "marcos": 8, "fps": 9.0, "loop": false, "opcional": true},
	"rey_monton": {"hoja": "rey_monton", "dirs": 8, "marcos": 8, "fps": 6.0, "loop": true, "opcional": true},
	"rey_recompone": {"hoja": "rey_recompone", "dirs": 8, "marcos": 8, "fps": 9.0, "loop": false, "opcional": true},
}


static func _mutante(ed: EnemyData, mutacion: StringName) -> Array:
	var m: MutacionData = ed.mutacion_de(mutacion) if ed != null else null
	return MUTANTES.get(m.sprite, []) if m != null else []


static func tiene_mutante(ed: EnemyData, mutacion: StringName = &"") -> bool:
	return not _mutante(ed, mutacion).is_empty()


static func clave_mutante_de(ed: EnemyData, _t: float, mutacion: StringName = &"") -> String:
	var v: Array = _mutante(ed, mutacion)
	return "" if v.is_empty() else "minotauro3d_%s" % String(v[0])


static func generar_mutante_de(ed: EnemyData, _t: float, mutacion: StringName = &"") -> SpriteFrames:
	return _montar_mutante(_mutante(ed, mutacion), "")


static func variantes_de_mutante(ed: EnemyData, mutacion: StringName) -> Array:
	var v: Array = _mutante(ed, mutacion)
	return [] if v.is_empty() else (v[2] as Dictionary).keys()


static func clave_variante_de(ed: EnemyData, mutacion: StringName, variante: StringName) -> String:
	return "%s_%s" % [clave_mutante_de(ed, 0.5, mutacion), String(variante)]


static func generar_variante_de(ed: EnemyData, mutacion: StringName, variante: StringName) -> SpriteFrames:
	var v: Array = _mutante(ed, mutacion)
	return _montar_mutante(v, String((v[2] as Dictionary).get(variante, ""))) if not v.is_empty() else null


static func _montar_mutante(v: Array, sufijo: String) -> SpriteFrames:
	if v.is_empty():
		return null
	if String(v[0]) == "minotauro_sdf_rey":
		return Sprites3D.montar("res://assets/sprites/enemigos/%s%s/" % [String(v[0]), sufijo], ANIMS_REY, v[1], Color.WHITE, Color.WHITE)
	var tabla: Dictionary = ANIMS.duplicate()
	for k in ["bramido", "mino_bramido"]:   # (no brama)
		tabla.erase(k)
	tabla.merge(ANIMS_LABERINTO)
	return Sprites3D.montar("res://assets/sprites/enemigos/%s%s/" % [String(v[0]), sufijo], tabla, v[1], Color.WHITE, Color.WHITE)


static func escala_base() -> float:
	return SpriteLienzo.UNIDADES_POR_CELDA


static func ancho_px(_escala: float = 1.0) -> int:
	return LIENZO.x


static func dimensiona_por_escala() -> bool:
	return true


# El cuerpo en planta para la colision: lo marcan las pezuñas (unas 17 x 9 unidades del modelo, a su escala).
static func tam_cuerpo(escala: float = 1.0) -> Vector2:
	return Vector2(17.0, 9.0) * escala


static func generar(roto: bool = false) -> SpriteFrames:
	var clave: String = "roto" if roto else "normal"
	if _cache.has(clave):
		return _cache[clave]
	var paleta: Array = [Color(0, 0, 0, 0)]       # el 0 es VACIO
	var indice: Dictionary = {}                    # color (rgba8 como entero) -> tono
	var hojas: Dictionary = {}
	var anims: Array = []
	var tabla: Dictionary = preload("res://scripts/fx/derribo_hojas.gd").con(CARPETA, ANIMS)
	for nombre in tabla:
		var a: Dictionary = tabla[nombre]
		var hoja: String = String(a["hoja"])
		if roto and ResourceLoader.exists(CARPETA + hoja + "_roto.png"):
			hoja += "_roto"
		if not hojas.has(hoja):
			var tex: Texture2D = load(CARPETA + hoja + ".png")
			var im: Image = tex.get_image() if tex != null else null
			if im != null:
				if im.is_compressed():
					im.decompress()
				im.convert(Image.FORMAT_RGBA8)
			hojas[hoja] = im
		var img: Image = hojas[hoja]
		if img == null:
			push_error("[minotauro] falta la hoja %s" % hoja)
			continue
		for dir in int(a["dirs"]):
			var plantillas: Array = []
			for i in int(a["marcos"]):
				plantillas.append(_plantilla(img, int(a.get("desde", 0)) + i, dir, paleta, indice))
			anims.append({"nombre": "%s_%d" % [nombre, dir], "loop": a["loop"], "fps": a["fps"],
				"plantillas": plantillas})
	var sf: SpriteFrames = SpriteLienzo.montar_frames(anims, SpriteLienzo.paleta(paleta), LIENZO.x, LIENZO.y)
	_cache[clave] = sf
	return sf


# Un fotograma de la hoja (columna 'col', fila 'fila') a plantilla de tonos, añadiendo a la paleta los colores nuevos.
static func _plantilla(img: Image, col: int, fila: int, paleta: Array, indice: Dictionary) -> PackedByteArray:
	var plant := PackedByteArray()
	plant.resize(LIENZO.x * LIENZO.y)
	plant.fill(0)
	var x0: int = col * LIENZO.x
	var y0: int = fila * LIENZO.y
	if x0 + LIENZO.x > img.get_width() or y0 + LIENZO.y > img.get_height():
		return plant
	for y in LIENZO.y:
		for x in LIENZO.x:
			var c: Color = img.get_pixel(x0 + x, y0 + y)
			if c.a < 0.5:
				continue
			var k: int = c.to_rgba32()
			var t: int = indice.get(k, -1)
			if t < 0:
				t = paleta.size()
				if t > 255:
					t = 1
				else:
					paleta.append(Color(c.r, c.g, c.b, 1.0))
					indice[k] = t
			plant[y * LIENZO.x + x] = t
	return plant
