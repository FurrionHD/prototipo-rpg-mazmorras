# ============================================================
#  personaje_carpetas.py -- EL NOMBRE DE LA CARPETA DE CADA ARMA en tools/salida/sdf/personajes/ (22/12, el jefe: "nombra bien las
#  carpetas, que se entienda": no 'dual' sino espada_una_mano_dual, no 'dagas' sino daga_dual). El codigo del arma sigue igual
#  (una, dual, dagas, larga_normal...); solo cambia donde se guardan los GIF, las hojas y los videos.
# ============================================================
NOMBRES = {'una': 'espada_una_mano', 'dual': 'espada_una_mano_dual', 'daga': 'daga', 'dagas': 'daga_dual',
           'dos': 'gran_espada', 'larga': 'espada_larga_dos_manos', 'hacha': 'hacha', 'martillo': 'martillo', 'baston': 'baston', 'una_varita': 'espada_una_mano_varita', 'maza': 'maza', 'mazas': 'maza_dual',
           'estoque': 'estoque', 'arco': 'arco', 'ballesta': 'ballesta'}


def carpeta(arma):
    """'larga_normal' -> 'espada_larga_escudo_normal'; 'una_pequeno' -> 'espada_una_mano_escudo_pequeno'."""
    if arma in NOMBRES:
        return NOMBRES[arma]
    base, _, tam = arma.partition('_')
    nombre = NOMBRES.get(base, base)
    if nombre.endswith('_dos_manos'):
        nombre = nombre[:-len('_dos_manos')]
    return nombre + '_escudo_' + tam if tam else nombre
