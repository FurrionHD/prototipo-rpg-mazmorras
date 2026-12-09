# ============================================================
# LA MAZMORRA EN PIXEL GORDO (07/12, el jefe: "la mazmorra en pixeles mas gordos, x2, que no se le nota lo suficiente").
# Las baldosas ya se PINTAN a 16 por celda y se amplian x2 (TerrenoSprites.LD); aqui solo queda el GRANO de lo que se
# dibuja por tarjeta, como la roca suave (roca_suave.gdshader corta a pixeles de GRANO px del mundo).
# PIXEL_TERRENO=1 en el entorno lo deja a 1 (para comparar). Sin class_name: se usa por preload.
# ============================================================
extends RefCounted


static func grano() -> int:
	var e: String = OS.get_environment("PIXEL_TERRENO")
	return maxi(1, int(e)) if e != "" else TerrenoSprites.LADO / TerrenoSprites.LADO_DIBUJO
