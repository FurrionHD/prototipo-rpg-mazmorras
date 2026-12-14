# ============================================================
#  muros_sdf.py -- EL HORNO DE LOS MUROS DE LA PELEA (14/12/2026, el Señor del laberinto; memoria minotauro-mutante)
#  Las piezas de la lamina APROBADA (minotauro_muros_lamina.py: "asi se ve bien"), horneadas para el juego con el horno del
#  Minotauro (misma camara de 45 grados, mismo pixel):
#    alto_<estado>_<v>_<a>  un TRAMO de muro (sillares, almenas y la runa) de TRAMO_PX px del mapa; estado 0 entero,
#                           1 agrietado, 2 roto; v = variante; a = 8 giros (cada 22,5 grados, de 0 a 157,5: es simetrico)
#    losa_<a>               una losa baja del Pisoton de piedra, inclinada hacia fuera: 16 giros (no es simetrica)
#    para_<fase>_<a>        el Muro que para: 0 brota, 1 entero, 2 roto; 16 giros (mira a quien le tira)
#    pinchos                los pinchos de piedra del nucleo del Pisoton
#  EL SUELO, EL DEL MAPA: 1 px de la textura = SpriteLienzo.UNIDADES_POR_CELDA (1,15) px del mapa, como los bichos, y el
#  mapa no encoge en vertical: un tramo de TRAMO_PX px en el mapa en un giro cualquiera se hornea con el largo y el giro
#  que le corresponden en el modelo (y/cos45). Asi lo que pisa el dibujo es lo que tapa el muro de verdad (muros.gd).
#  Salida: assets/sprites/muros/muros.png (atlas) + muros.json {nombre: [x, y, w, h, ancla_x, ancla_y]}: el ancla es el punto
#  del suelo del centro de la pieza (donde el juego la coloca).
#     python tools/sprites_sdf/muros_sdf.py
# ============================================================
import os, sys, math, json
from multiprocessing import Pool
import numpy as np
from PIL import Image
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import minotauro_sdf as B
import minotauro_muros_lamina as LAM   # las piezas aprobadas (trae sus materiales)
from minotauro_sdf import sd_caja, sd_cono, ESTIRA

SALIDA = 'assets/sprites/muros/'
CELDA = 1.15                     # SpriteLienzo.UNIDADES_POR_CELDA
MUNDO_POR_UNIDAD = B.PPU * CELDA  # px del mapa por unidad del modelo (3,1)
TRAMO_PX = 32.0                  # el largo de un tramo de muro alto, en px del mapa (muros_vista.gd lo sabe)
LOSA_PX = 14.0
PARA_PX = 40.0
VARIANTES = 3


def a_modelo(theta: float, largo_px: float):
    """El giro y el largo en el modelo de un trozo de 'largo_px' px del mapa en la direccion 'theta' (del mapa)."""
    dx = math.cos(theta) / MUNDO_POR_UNIDAD
    dy = math.sin(theta) / (MUNDO_POR_UNIDAD * B.C)
    return math.atan2(dy, dx), largo_px * math.hypot(dx, dy)


def girar(L, phi):
    """Gira una escena hecha a lo largo del eje x: cada pieza se evalua con el punto girado al reves."""
    c, s = math.cos(phi), math.sin(phi)
    R = np.array([[c, -s, 0.0], [s, c, 0.0], [0.0, 0.0, 1.0]])   # P @ R = girar P por -phi
    return [(lambda P, fn=fn: fn(P @ R), m, g, k, Xh, nh) for fn, m, g, k, Xh, nh in L]


def losa(largo):
    L = []
    add = lambda fn, m, g='losa': L.append((fn, m, g, 0.0, LAM.MUNDO, 'mundo'))
    add(LAM._caja_rot(LAM.V3(0, 0, 1.7), [largo / 2 - 0.15, 0.9, 2.2 * ESTIRA], 0.0, -0.35, 0.35), 'muro')
    add(LAM._caja_rot(LAM.V3(0, -1.8, 0.45), [largo / 2, 1.3, 0.45 * ESTIRA], 0.0, 0.0, 0.3), 'tierra', 'escombro')
    return L


def pinchos():
    L = []
    for k, (x, y, h) in enumerate(((0, 0, 6.0), (-3.2, 1.5, 4.2), (2.8, 1.8, 4.8), (1.0, -2.6, 3.8), (-2.0, -2.0, 4.4))):
        base = LAM.V3(x, y, 0.0)
        punta = base + np.array([0.3 * x / 3, 0.3 * y / 3, h * ESTIRA])
        L.append((lambda P, b=base, p=punta: sd_cono(P, b, p, 1.3, 0.1), 'muro' if k % 2 else 'muro2', 'pincho', 0.0,
                  LAM.MUNDO, 'mundo'))
    return L


def trabajos():
    t = []
    for estado in range(3):
        for v in range(VARIANTES):
            for a in range(8):
                t.append(('alto_%d_%d_%d' % (estado, v, a), 'alto', estado, v, a * math.pi / 8))
    for a in range(16):
        t.append(('losa_%d' % a, 'losa', 0, 0, a * math.pi / 8))
    for fase in range(3):
        for a in range(16):
            t.append(('para_%d_%d' % (fase, a), 'para', fase, 0, a * math.pi / 8))
    t.append(('pinchos', 'pinchos', 0, 0, 0.0))
    return t


def _una(tr):
    nombre, tipo, estado, v, theta = tr
    if tipo == 'alto':
        phi, largo = a_modelo(theta, TRAMO_PX)
        L = girar(LAM.trozo(0, 0, 0, estado, 100 + v * 7 + estado, largo), phi)
    elif tipo == 'losa':
        phi, largo = a_modelo(theta, LOSA_PX)
        L = girar(losa(largo), phi)
    elif tipo == 'para':
        phi, _l = a_modelo(theta, PARA_PX)
        L = girar(LAM.muro_que_para(estado), phi)
    else:
        L = pinchos()
    B.escena = lambda pose, L=L: L
    im = B.render(0, B.anim_idle(0.0))   # dir 0: la escena ya va girada
    bb = im.getbbox()
    return nombre, im.crop(bb), (B.OX - bb[0], B.OY - bb[1])


def main():
    with Pool(6) as pool:
        hechos = pool.map(_una, trabajos())
    # ESTANTES: de mas alta a mas baja, filas de hasta 1024 px
    hechos.sort(key=lambda h: -h[1].size[1])
    ANCHO = 1024
    x = y = alto_fila = 0
    sitios = []
    for nombre, im, ancla in hechos:
        w, h = im.size
        if x + w > ANCHO:
            x = 0; y += alto_fila + 1; alto_fila = 0
        sitios.append((nombre, im, ancla, x, y))
        x += w + 1; alto_fila = max(alto_fila, h)
    atlas = Image.new('RGBA', (ANCHO, y + alto_fila), (0, 0, 0, 0))
    datos = {}
    for nombre, im, ancla, x, y in sitios:
        atlas.paste(im, (x, y))
        datos[nombre] = [x, y, im.size[0], im.size[1], round(ancla[0], 2), round(ancla[1], 2)]
    os.makedirs(SALIDA, exist_ok=True)
    atlas.save(SALIDA + 'muros.png')
    with open(SALIDA + 'muros.json', 'w', encoding='utf-8', newline='\n') as f:
        json.dump({"tramo_px": TRAMO_PX, "losa_px": LOSA_PX, "para_px": PARA_PX, "variantes": VARIANTES, "piezas": datos},
                  f, indent=0)
    print(SALIDA + 'muros.png', atlas.size, len(datos), 'piezas')


if __name__ == '__main__':
    main()
