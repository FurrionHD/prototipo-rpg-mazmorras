# ============================================================
#  sonidos_taller.gd -- QUE SUENA en cada taller (15/12). Por preload, sin estado.
#  Devuelve la clave y la toca TallerMenu.decir(txt, ok, suena) cuando la accion YA ESTA HECHA (la hace la sala); si falla,
#  suena el «no». Por eso los botones que acaban aqui van callados (meta sonido_menu = "").
#  Depende DE QUE ES la pieza: afilar vale para una espada, no para un arco ni una coraza (lo vio el jefe).
# ============================================================
extends RefCounted

enum Familia { FILO, METAL, MADERA, ARCO, CUERO }


static func familia(item: Resource) -> int:
	if item is BackpackData or Game.forja.es_armadura_cosida(item):
		return Familia.CUERO
	if item is WandData:
		return Familia.MADERA
	if item is WeaponData:
		match int((item as WeaponData).tipo):
			WeaponData.Tipo.BASTON: return Familia.MADERA
			WeaponData.Tipo.ARCO, WeaponData.Tipo.BALLESTA: return Familia.ARCO
			WeaponData.Tipo.MAZA_PEQ, WeaponData.Tipo.MARTILLO_GRANDE, WeaponData.Tipo.PUNOS: return Familia.METAL
			_: return Familia.FILO
	return Familia.METAL   # escudos, armadura de metal, herramientas y el farolillo


static func mejorar(item: Resource) -> String:
	match familia(item):
		Familia.FILO: return "taller_mejorar"
		Familia.MADERA: return "taller_mejorar_madera"
		Familia.ARCO: return "taller_mejorar_arco"
		Familia.CUERO: return "taller_coser"
		_: return "taller_mejorar_metal"


static func reparar(item: Resource) -> String:
	match familia(item):
		Familia.MADERA, Familia.ARCO: return "taller_reparar_madera"
		Familia.CUERO: return "taller_coser"
		_: return "taller_reparar"


static func deshacer(item: Resource) -> String:
	match familia(item):
		Familia.MADERA, Familia.ARCO: return "taller_reparar_madera"
		Familia.CUERO: return "taller_coser"
		_: return "taller_fundir"
