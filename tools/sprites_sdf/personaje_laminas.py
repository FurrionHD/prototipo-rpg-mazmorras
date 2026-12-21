# ============================================================
#  personaje_laminas.py -- LAS LAMINAS de la prueba de personaje (personaje_prueba_sdf.py, 18/12): una fila por direccion
#  (las 8 del motor), una columna por fotograma. Ademas un GIF por animacion con las 8 direcciones a la vez, para verla
#  moverse. Solo para MIRAR: no hornea nada para el juego.
#  Uso: python tools/sprites_sdf/personaje_laminas.py [arma:anim ...]  -> tools/salida/sdf/personaje_pruebas/personaje_<arma>_<anim>.png / .gif
#  (arma = una | dos | dual; sin argumentos, guardia y atacar de las tres)
#  PROCESOS=n para usar menos nucleos (por defecto 3: suele ir a la vez que el banco).
# ============================================================
import sys, os
from concurrent.futures import ProcessPoolExecutor
from PIL import Image
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

ESC = 4
FONDO = (46, 44, 52, 255)
DIRS = ['S', 'SE', 'E', 'NE', 'N', 'NO', 'O', 'SO']   # el orden de DIR_VECS del motor (0 = sur, a camara)


def _uno(args):
    anim, d, i = args
    import personaje_prueba_sdf as pj
    n, fn = pj.ANIMS[anim]
    return d, i, pj.fotograma(fn(i / float(n)), d)


def lamina(anim, pool):
    import personaje_prueba_sdf as pj
    n, _fn = pj.ANIMS[anim]
    W, H = pj.MODELO.W, pj.MODELO.H
    hechos = list(pool.map(_uno, [(anim, d, i) for d in range(8) for i in range(n)]))
    hoja = Image.new('RGBA', (W * n * ESC, H * 8 * ESC), FONDO)
    # (el jefe: "porque algunas imagenes las haces con mas pixeles?") TODO a la misma escala ESC y sin suavizar: antes el
    # GIF iba x2 y la lamina x4, y parecian dibujos distintos.
    cuadros = [Image.new('RGBA', (W * 4 * ESC, H * 2 * ESC), FONDO) for _ in range(n)]
    for d, i, im in hechos:
        g = im.resize((W * ESC, H * ESC), Image.NEAREST)
        hoja.alpha_composite(g, (i * W * ESC, d * H * ESC))
        cuadros[i].alpha_composite(g, ((d % 4) * W * ESC, (d // 4) * H * ESC))
    nom = '%s_%s' % (os.environ.get('ARMA', 'una'), anim)
    hoja.save('tools/salida/sdf/personaje_pruebas/personaje_%s.png' % nom)
    cuadros[0].save('tools/salida/sdf/personaje_pruebas/personaje_%s.gif' % nom, save_all=True, append_images=cuadros[1:],
                    duration={'atacar': 95, 'defender': 220, 'guardia': 220}.get(anim, 110), loop=0, disposal=2)
    print('personaje_%s.png y .gif' % nom)


if __name__ == '__main__':
    os.makedirs('tools/salida/sdf/personaje_pruebas', exist_ok=True)
    pedidas = sys.argv[1:] or ['%s:%s' % (a, n) for a in ('una', 'dos', 'dual') for n in ('guardia', 'atacar')]
    for arma in dict.fromkeys(x.split(':')[0] for x in pedidas):
        os.environ['ARMA'] = arma   # lo leen los procesos al importar el modelo
        with ProcessPoolExecutor(int(os.environ.get('PROCESOS', 3))) as pool:
            for x in pedidas:
                if x.split(':')[0] == arma:
                    lamina(x.split(':')[1], pool)
