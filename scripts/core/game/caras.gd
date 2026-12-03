# ============================================================
# EL ASPECTO: la imagen del cuerpo y sus materiales
# ============================================================
extends Node

const SHADER_METAL: Shader = preload("res://shaders/metal.gdshader")


# El cuerpo son 32 px en pantalla: guardar el fotardo de 4000x4000 del movil solo engordaria el
# save (el .tres es TEXTO, asi que los bytes van en base64 y abultan ~1/3 mas).
#
# CUADRADO a proposito: el cuerpo del mapa es un ColorRect de 32x32 y el shader estira la imagen
# al rect via UV. Guardando ya un cuadrado, la proporcion no se toca en ningun sitio y lo que se
# ve en el editor es literalmente lo que se ve en el mapa. Lo que se recorta lo elige el jugador.
const IMAGEN_CUERPO_MAX := 128
# La FUENTE que se edita en el creador se queda mas grande que el resultado: al ampliar (zoom) se
# recorta un trozo pequeño del original, y si la fuente fuera ya de 128 ese trozo se veria a
# bloques. Esta imagen no se guarda: solo vive mientras la pantalla del editor esta abierta.
const IMAGEN_FUENTE_MAX := 512
# Cuanto se puede alejar y acercar el encuadre de la cara. El minimo baja de 1 para que quepa una
# foto entera (con transparencia alrededor) y el maximo sube para poder quedarse con una cara suelta
# de una foto de grupo.
const ZOOM_CARA_MIN := 0.35
const ZOOM_CARA_MAX := 6.0

func set_imagen_cuerpo(png: PackedByteArray) -> void:
	Game.grupo.lider().set_imagen(png)   # invalida su cache de textura

func tiene_imagen_cuerpo() -> bool:
	return not Game.player_imagen_png.is_empty()

# Una textura a partir de unos bytes PNG. La usa tambien la MUESTRA del creador, que tiene que
# enseñar una imagen que todavia no esta guardada en ninguna partida. null si el PNG no se lee.
static func textura_de_png(png: PackedByteArray) -> Texture2D:
	if png.is_empty():
		return null
	var img := Image.new()
	if img.load_png_from_buffer(png) != OK:
		return null
	return ImageTexture.create_from_image(img)

# La textura del cuerpo, o null si no hay imagen (o si el PNG guardado esta corrupto: mejor un
# cuerpo de color plano que una partida que no arranca).
func textura_cuerpo() -> Texture2D:
	return Game.grupo.lider().textura()

# Lee una imagen del disco del jugador (PNG/JPG/WEBP) y la encoge a IMAGEN_FUENTE_MAX conservando
# la proporcion. null = no se pudo leer. NO recorta: esto es la FUENTE que el jugador encuadra en
# el editor; el recorte lo hace png_cuadrado con el zoom y el centro que él elija.
static func imagen_de_archivo(ruta: String) -> Image:
	var img: Image = Image.load_from_file(ruta)
	if img == null or img.is_empty():
		return null
	var lado: int = maxi(img.get_width(), img.get_height())
	if lado > IMAGEN_FUENTE_MAX:
		var f: float = float(IMAGEN_FUENTE_MAX) / float(lado)
		img.resize(maxi(1, int(img.get_width() * f)), maxi(1, int(img.get_height() * f)),
			Image.INTERPOLATE_LANCZOS)
	return img

# Recorta un CUADRADO de src y devuelve el PNG final de IMAGEN_CUERPO_MAX x IMAGEN_CUERPO_MAX.
# Vacio si src no vale.
#   zoom   1 = el cuadrado mas grande que quepa; 2 = la mitad de lado (el doble de cerca).
#          POR DEBAJO DE 1 se aleja: el recorte es mas grande que la foto y lo que sobra queda
#          TRANSPARENTE. Es lo que deja meter una foto vertical entera sin cortarle la cabeza ni
#          los hombros -- antes el suelo era 1 y de una foto alargada siempre se perdia la mitad.
#   centro normalizado (0..1) sobre la imagen. (0,5, 0,5) = centrada.
#   giro   cuartos de vuelta en sentido horario (0..3).
#   espejo voltea de izquierda a derecha.
#
# Ya NO se clampea el rect al interior de la foto: se recorta la parte que existe y el resto se
# queda transparente, que es lo que hace falta para poder alejar y para poder sacar la cara de la
# esquina de una foto. Lo transparente no molesta: la imagen se pinta DEBAJO del pelo, sobre la piel
# de la cabeza (ver MunecoJugador.poner_cara).
#
# Es la MISMA funcion que alimenta la muestra del editor y el guardado, y eso es a proposito: si
# el preview se pintara por otra via, cualquier dia dejarian de coincidir.
#
# Se reencoda a PNG SIEMPRE aunque entre un JPG: asi lo guardado es un unico formato y
# load_png_from_buffer no tiene sorpresas.
static func png_cuadrado(src: Image, zoom: float = 1.0, centro: Vector2 = Vector2(0.5, 0.5),
		giro: int = 0, espejo: bool = false) -> PackedByteArray:
	if src == null or src.is_empty():
		return PackedByteArray()
	var w: int = src.get_width()
	var h: int = src.get_height()
	var lado: int = maxi(1, int(float(mini(w, h)) / clampf(zoom, ZOOM_CARA_MIN, ZOOM_CARA_MAX)))
	var x: int = int(centro.x * float(w)) - lado / 2
	var y: int = int(centro.y * float(h)) - lado / 2
	var img := Image.create(lado, lado, false, Image.FORMAT_RGBA8)
	# El trozo de foto que de verdad cae dentro del recorte. Si no toca nada (te has ido del todo)
	# sale un cuadrado transparente, que es lo honesto: no hay nada ahi.
	var dentro: Rect2i = Rect2i(x, y, lado, lado).intersection(Rect2i(0, 0, w, h))
	if dentro.size.x > 0 and dentro.size.y > 0:
		var trozo: Image = src.get_region(dentro)
		trozo.convert(Image.FORMAT_RGBA8)   # un JPG entra sin canal alfa y blit_rect exige el mismo formato
		img.blit_rect(trozo, Rect2i(Vector2i.ZERO, dentro.size), dentro.position - Vector2i(x, y))
	if espejo:
		img.flip_x()
	var vueltas: int = posmod(giro, 4)
	if vueltas == 2:
		img.rotate_180()
	elif vueltas == 1:
		img.rotate_90(CLOCKWISE)
	elif vueltas == 3:
		img.rotate_90(COUNTERCLOCKWISE)
	img.resize(IMAGEN_CUERPO_MAX, IMAGEN_CUERPO_MAX, Image.INTERPOLATE_LANCZOS)
	return img.save_png_to_buffer()

# Material del CUERPO del personaje con el aspecto que toque. Lo usan el jugador del mapa
# (player.gd) y la muestra de la pantalla de creacion (main_menu.gd), asi que lo que ves al
# elegir es exactamente lo que luego te llevas. El COLOR no va aqui: lo pone el nodo.
#
# Los tres argumentos son para la MUESTRA del creador, que enseña lo que estas toqueteando y aun
# no esta guardado. Sin ellos (los defaults) usa lo de la partida.
# Mate y sin imagen -> null: ni shader ni nada, el ColorRect ya pinta el color el solo.
# Aqui el null de `imagen` SIGUE queriendo decir "la del lider" (lo usan el cuerpo del jugador y
# quien llama sin argumentos). Para pintar a UNO concreto esta material_de(), que no hereda nada.
func material_cuerpo(metalico: float = -1.0, imagen: Texture2D = null, tinte: float = -1.0) -> ShaderMaterial:
	return material_aspecto(
		Game.player_metalico if metalico < 0.0 else metalico,
		textura_cuerpo() if imagen == null else imagen,
		Game.player_color_alpha if tinte < 0.0 else tinte)


# Monta el material con los valores YA resueltos, SIN heredar nada de nadie. Aqui un `tex` null
# significa "sin imagen" de verdad, no "coge la de otro": esa era la ambiguedad de material_cuerpo()
# y la que hacia que los companeros (y la vista previa del creador) salieran con la cara del lider.
#
# Es PUBLICA a proposito: la necesita cualquiera que pinte a alguien que todavia NO es un
# PersonajeData — el ejemplo es la muestra del creador, que pinta lo que estas montando ahora.
func material_aspecto(metal: float, tex: Texture2D, alpha: float) -> ShaderMaterial:
	if metal <= 0.0 and tex == null:
		return null   # mate y sin imagen: no hace falta shader
	var mat := ShaderMaterial.new()
	mat.shader = SHADER_METAL
	mat.set_shader_parameter("metal", clampf(metal, 0.0, 1.0))
	mat.set_shader_parameter("tiene_imagen", tex != null)
	mat.set_shader_parameter("color_alpha", clampf(alpha, 0.0, 1.0))
	if tex != null:
		mat.set_shader_parameter("imagen", tex)
	return mat


# El material del cuerpo de UN personaje cualquiera del grupo (lo usa el sequito que te sigue
# por el mapa: cada companero se pinta con SU acabado y SU imagen, no con los del lider).
func material_de(pj: PersonajeData) -> ShaderMaterial:
	if pj == null:
		return material_cuerpo()
	# Su imagen TAL CUAL, sin pasar por material_cuerpo(): alli un null quiere decir "usa la del
	# lider", y por eso un companero SIN imagen propia salia con la cara del que va en cabeza.
	# Aqui null significa lo que tiene que significar: no tiene imagen, va a color plano.
	return material_aspecto(pj.metalico, pj.textura(), pj.color_alpha)
