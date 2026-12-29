# ============================================================
#  personaje_paleta.py -- EL COLOR DE LAS ARMADURAS del personaje 3D sale del MATERIAL, como en el juego (18/12, el jefe:
#  "recuerda que las armaduras van con color por material"). No hay colores escritos aqui: se LEEN de la tabla del juego
#  (scripts/fx/paleta_equipo.gd: TABLA, ACENTOS, C_OSCURO) para que no se desincronicen. La sombra, la luz y el brillo
#  salen del tono base con la misma cuenta que _derivar() alla.
#  Las piezas no llevan color, llevan ROL (como los iconos):
#    'arm'        el material de la armadura (metal / cuero / tela segun el tipo), con su brillo si es metal
#    'arm_malla'  la cota de malla (el mismo metal, apagado)
#    'arm_cuero'  el cuero del mismo tier (correas, cintos, puños)
#    'arm_oscuro' lo hondo (juntas, lo de debajo)
#    'arm_acento' laton / bronce / oro segun el tier (hebillas, remaches)
# ============================================================
import colorsys
import os
import re

GD = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', '..', 'scripts', 'fx', 'paleta_equipo.gd')
FAMILIA = {'tela': 'TELA', 'cuero': 'FIBRA', 'hierro': 'METAL', 'hierro_completo': 'METAL', 'placas': 'METAL'}
BANDAS = (3, 9)   # las de paleta_equipo.gd (BANDAS): 0..3, 3..9, 9..15
_COLOR = re.compile(r'Color\(([\d.]+),\s*([\d.]+),\s*([\d.]+)')


def _leer():
    txt = open(GD, encoding='utf-8').read()
    tabla_txt = txt[txt.index('const TABLA'):txt.index('const ACENTOS')]
    tabla = {}
    trozos = re.split(r'\n\t(METAL|FIBRA|TELA|LEÑO):', tabla_txt)
    for fam, cuerpo in zip(trozos[1::2], trozos[2::2]):
        cs = [tuple(float(v) for v in m) for m in _COLOR.findall(cuerpo)]
        tabla[fam] = [cs[i:i + 3] for i in range(0, 9, 3)]
    acentos_txt = txt[txt.index('const ACENTOS'):]
    acentos = [tuple(float(v) for v in m) for m in _COLOR.findall(acentos_txt[:acentos_txt.index(']')])]
    oscuro = tuple(float(v) for v in _COLOR.search(txt[txt.index('const C_OSCURO'):]).groups())
    return tabla, acentos, oscuro


TABLA, ACENTOS, OSCURO = _leer()


def _derivar(c, f, sat):
    h, s, v = colorsys.rgb_to_hsv(*c)
    return colorsys.hsv_to_rgb(h, min(max(s * sat, 0.0), 1.0), min(max(v * f, 0.0), 1.0))


def _tonos(c, brillo=False):
    if brillo:
        # EL METAL, como en sus iconos: se lee por CONTRASTE -> HONDO (MATERIAL_O), sombra, base y el BRILLO (MATERIAL_B).
        # Con sombra / base / luz salia casi todo en la luz y el muñeco era una mancha blanca.
        return [_derivar(c, 0.36, 1.20), _derivar(c, 0.62, 1.12), c, _derivar(c, 1.55, 0.30)]
    return [_derivar(c, 0.62, 1.12), c, _derivar(c, 1.24, 0.68)]


def banda(mejoras):
    return 0 if mejoras < BANDAS[0] else (1 if mejoras < BANDAS[1] else 2)


def pintar(modelo, tipo, tier=2, mejoras=0):
    """Pone en el modelo los colores de la armadura 'tipo' de ese tier y mejora (cambia el dict en su sitio)."""
    if not tipo:
        return
    fam = FAMILIA[tipo]
    t, b = min(max(tier - 1, 0), 2), banda(mejoras)
    metal = fam == 'METAL'
    modelo.mat['arm'] = _tonos(TABLA[fam][t][b], brillo=metal)
    # LA MALLA (las anillas del hierro): el mismo metal, mas apagado y sin brillo -- en el icono es el damero de luz y hondo
    modelo.mat['arm_malla'] = _tonos(_derivar(TABLA[fam][t][b], 0.78, 1.0))
    modelo.mat['arm_cuero'] = _tonos(TABLA['FIBRA'][t][b])
    modelo.mat['arm_oscuro'] = [OSCURO, _derivar(OSCURO, 1.5, 1.0), _derivar(OSCURO, 2.2, 1.0)]
    modelo.mat['arm_acento'] = _tonos(ACENTOS[t])
    esp = tuple(m for m in modelo.especular if m != 'arm')
    modelo.especular = esp + ('arm',) if metal else esp


# para que existan los nombres antes de pintar (el modelo coge la lista de materiales al crearse)
MAT = {k: [(0.5, 0.5, 0.5)] * 3 for k in ('arm', 'arm_malla', 'arm_cuero', 'arm_oscuro', 'arm_acento')}
