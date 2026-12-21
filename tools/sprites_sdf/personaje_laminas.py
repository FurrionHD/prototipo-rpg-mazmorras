# ============================================================
#  personaje_laminas.py -- LAS LAMINAS de la prueba de personaje (personaje_prueba_sdf.py, 18/12): una fila por direccion
#  (las 8 del motor), una columna por fotograma. Ademas un GIF por animacion con las 8 direcciones a la vez, para verla
#  moverse. Solo para MIRAR: no hornea nada para el juego.
#  Uso: python tools/sprites_sdf/personaje_laminas.py [arma:anim ...]  -> tools/salida/sdf/personajes/<arma>/<anim>.gif y /hojas/<anim>.png
#  (arma = una | dos | dual; sin argumentos, guardia y atacar de las tres)
#  PROCESOS=n para usar menos nucleos (por defecto 3: suele ir a la vez que el banco).
# ============================================================
import sys, os
from concurrent.futures import ProcessPoolExecutor
from PIL import Image
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

ESC = 4
SALIDA = 'tools/salida/sdf/personajes/'
FONDO = (46, 44, 52, 255)
MS = {'cadena': 60, 'rafaga': 55, 'enemigos': 60, 'atacar': 95, 'defender': 220, 'guardia': 220, 'quieto': 250, 'pasear': 125, 'andar': 125, 'correr': 90, 'correr_arma': 90, 'sigilo': 200,
      'encaje': 60, 'desenvainar': 70, 'leer': 220, 'elevarse': 160, 'horizontal': 70, 'reves': 70, 'estocada': 60, 'honda': 65, 'pinchazo': 55, 'finta': 60}
DIRS = ['S', 'SE', 'E', 'NE', 'N', 'NO', 'O', 'SO']   # el orden de DIR_VECS del motor (0 = sur, a camara)


def _uno(args):
    anim, d, i = args
    import personaje_prueba_sdf as pj
    fn = pj.ANIMS[anim][1]
    return d, i, pj.fotograma(fn(pj.instante(anim, i)), d)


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
    nom = '%s_%s' % (os.environ.get('ARMA', 'una') or 'nada', anim)
    arma = nom[:-len(anim) - 1]   # una carpeta por arma: los GIF fuera y las hojas de fotogramas dentro de 'hojas'
    os.makedirs(SALIDA + arma + '/hojas', exist_ok=True)
    hoja.save(SALIDA + arma + '/hojas/%s.png' % anim)
    ms = MS.get(anim, 110)   # las que no son un bucle se paran un momento al final
    cuadros[0].save(SALIDA + arma + '/%s.gif' % anim, save_all=True, append_images=cuadros[1:],
                    duration=[ms] * (n - 1) + [700 if anim in pj.SE_QUEDAN else ms], loop=0, disposal=2)
    print(nom)


if __name__ == '__main__':
    pedidas = sys.argv[1:] or ['%s:%s' % (a, n) for a in ('una', 'dos', 'dual') for n in ('guardia', 'atacar')]
    for arma in dict.fromkeys(x.split(':')[0] for x in pedidas):
        os.environ['ARMA'] = '' if arma == 'nada' else arma   # lo leen los procesos al importar el modelo
        with ProcessPoolExecutor(int(os.environ.get('PROCESOS', 3))) as pool:
            for x in pedidas:
                if x.split(':')[0] == arma:
                    lamina(x.split(':')[1], pool)
