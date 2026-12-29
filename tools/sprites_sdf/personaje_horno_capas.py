# ============================================================
#  personaje_horno_capas.py -- LOS PERSONAJES NUEVOS PARTIDOS EN LAS CAPAS DEL JUEGO (26/12/2026, prueba pequeña)
#  El juego apila capas (cuerpo, ropa, pelo, arma...) horneadas por separado: el cuerpo con su color, la ropa y el pelo
#  en GRIS (los tiñe el juego) y el equipo con la RAMPA de indices (el color lo pone PaletaEquipo por tier y mejora).
#  Cada capa se pinta SOLA encima del cuerpo desnudo (que la tapa donde va delante, como la mano en el puño) y se queda
#  con sus pixeles mirando el material de cada pixel (sdf_comun.CAPTURA). Sale en el formato de assets/sprites/player:
#  <clave>_1.00.png + .json ({anims:[{n:'<anim>_<dir>', fps, loop, f:[[x,y,w,h,mx,my]]}], w, h, compacta, gris}).
#  Uso: python personaje_horno_capas.py [anim ...]   (salida en tools/salida/sdf/horno_capas_prueba/)
# ============================================================
import os, sys, json, time, warnings
warnings.filterwarnings('ignore')
import numpy as np
from PIL import Image
import sdf_comun as sc
import sdf_gpu

SAL = os.path.join(os.path.dirname(__file__), '..', 'salida', 'sdf', 'horno_capas_prueba')
CUERPO = ('piel', 'calzado')
GRIS = [(0.42,) * 3, (0.62,) * 3, (0.80,) * 3, (0.94,) * 3]          # CapaJugador.grises
def _rampa(*i):
    return [(k / 15.0,) * 3 for k in i]
# clave -> (materiales, como se pinta: 'color' | 'gris' | {material: tonos de la rampa}, quitar grupos de...)
CAPAS = {
    'cuerpo':  (CUERPO, 'color'),
    'ropa':    (('ropa', 'ropa_b'), 'gris'),
    'pelo':    (('pelo', 'pelo_o'), 'gris'),
    'arma_espada_corta_mano_der': (('acero', 'laton', 'cuero'),
                                   {'acero': _rampa(5, 6, 7, 7), 'laton': _rampa(5, 6, 7, 7), 'cuero': _rampa(3, 4, 4, 4)}),
    'arma_espada_corta_cadera_der': (('brocal', 'funda', 'correa'),
                                     {'brocal': _rampa(5, 6, 7, 7), 'funda': _rampa(3, 4, 4, 4), 'correa': _rampa(3, 4, 4, 4)}),
}
DIRS = 8


def _poses(pj, anim):
    n, fn = pj.ANIMS[anim]
    return [fn(pj.instante(anim, i)) for i in range(n)]


def _escena_de(L, mats, con_cuerpo):
    """Solo las piezas de la capa (+ el cuerpo si con_cuerpo). Las correas (sdf_gpu_personaje.cintas) leen otras piezas
    POR SU INDICE: esas se quedan tambien (si son del cuerpo, tapan, que es lo que harian) y el indice se recalcula."""
    quiero = [k for k, x in enumerate(L) if x[1] in mats or (con_cuerpo and x[1] in CUERPO)]
    for k in list(quiero):
        r = sdf_gpu.leer_pieza(L[k][0])
        if r and r[0] == 'cinta':
            quiero += [b for b in r[5] if b not in quiero]
    quiero.sort()
    nuevo = {k: n for n, k in enumerate(quiero)}
    sub = type(L)(); sub.sombras = []
    for k in quiero:
        x = L[k]
        r = sdf_gpu.leer_pieza(x[0])
        if r and r[0] == 'cinta':
            fn, idx = x[0], tuple(nuevo[b] for b in r[5])
            g = lambda P, fn=fn, idx=idx: (fn(P)[:5] + (idx,)) if P is sc.SONDA else fn(P)
            x = (g,) + x[1:]
        sub.append(x)
    return sub


def _render(pj, clave, trabajos, solo_capa):
    mats, modo = CAPAS[clave]
    mo = pj.MODELO
    guarda = {m: mo.mat[m] for m in mats}; borde = mo.borde
    if modo == 'gris':
        for m in mats: mo.mat[m] = GRIS[:len(mo.mat[m])]
        mo.borde = (0.20,) * 3
    elif isinstance(modo, dict):
        for m in mats: mo.mat[m] = modo[m][:max(len(mo.mat[m]), 3)]
        mo.borde = (2 / 15.0,) * 3
    try:
        tareas = [(mo, _escena_de(pj.escena(pose), mats, not solo_capa), pj.direccion(pose, d)) for pose, d in trabajos]
        sc.CAPTURA = []
        imgs = sdf_gpu.render_lote(tareas)
        cap = sc.CAPTURA[-len(imgs):]
    finally:
        sc.CAPTURA = None
        mo.mat.update(guarda); mo.borde = borde
    return imgs, cap


def _pinta(pj, clave, trabajos, prof_cuerpo=None):
    """[(pose, d)] -> ([RGBA con solo los pixeles de la capa], [profundidad]). Con prof_cuerpo (la del cuerpo de cada
    fotograma), la capa se pinta SOLA (sus pocas piezas) y lo que el cuerpo tapa se quita mirando las profundidades."""
    mats = CAPAS[clave][0]
    solo = prof_cuerpo is not None and os.environ.get('HORNO_SOLO', '1') != '0'
    imgs, cap = _render(pj, clave, trabajos, solo)
    idx = [pj.MODELO.nombres.index(m) for m in mats]
    sal, profs = [], []
    for k, (im, (mm, pr)) in enumerate(zip(imgs, cap)):
        if clave == 'cuerpo':
            pose, d = trabajos[k]
            im = pj.cara(im, pose, pj.direccion(pose, d))
        a = np.asarray(im).copy()
        if clave != 'cuerpo':
            fuera = ~np.isin(mm, idx)
            if solo:
                fuera |= prof_cuerpo[k] < pr - 1e-4
            a[fuera] = 0
        sal.append(Image.fromarray(a, 'RGBA')); profs.append(pr)
    return sal, profs


def _empaquetar(celdas, W, H, gris):
    """{nombre: (fps, loop, [Image])} -> (atlas, json) con el formato de SpriteLienzo."""
    trozos = []
    for nom, (fps, loop, ims) in celdas.items():
        for i, im in enumerate(ims):
            caja = im.getbbox()
            trozos.append((nom, i, im.crop(caja) if caja else None, caja))
    ancho = 2048; x = y = fila = 0; pos = {}
    for t in sorted(trozos, key=lambda t: -(t[2].height if t[2] else 0)):
        nom, i, rec, caja = t
        if rec is None:
            pos[(nom, i)] = [0, 0, 0, 0, 0, 0]; continue
        if x + rec.width > ancho:
            x = 0; y += fila; fila = 0
        pos[(nom, i)] = [x, y, rec.width, rec.height, caja[0], caja[1]]
        x += rec.width + 1; fila = max(fila, rec.height + 1)
    atlas = Image.new('RGBA', (ancho, max(1, y + fila)), (0, 0, 0, 0))
    for nom, i, rec, caja in trozos:
        if rec is not None:
            atlas.paste(rec, tuple(pos[(nom, i)][:2]))
    if gris:
        atlas = atlas.convert('LA')
    js = {'anims': [{'n': nom, 'fps': fps, 'loop': loop, 'f': [pos[(nom, i)] for i in range(len(ims))]}
                    for nom, (fps, loop, ims) in celdas.items()], 'w': W, 'h': H, 'compacta': True, 'gris': gris}
    return atlas, js


def hornear(anims):
    import personaje_prueba_sdf as pj, personaje_laminas as lam
    pj.elegir('una')
    os.makedirs(SAL, exist_ok=True)
    W, H = pj.MODELO.W, pj.MODELO.H
    trabajos = []; trozos = []
    for anim in anims:   # TODOS los fotogramas en UNA tanda de la grafica (de a poco era 6 veces mas lento)
        poses = _poses(pj, anim)
        ms = lam.MS.get('una:' + anim, lam.MS.get(anim, 100))
        loop = anim in ('guardia', 'andar', 'quieto', 'correr', 'pasear', 'correr_arma', 'sigilo')
        for d in range(DIRS):
            trozos.append(('%s_%d' % (anim, d), round(1000.0 / ms, 2), loop, len(trabajos), len(poses)))
            trabajos += [(p, d) for p in poses]
    informe = []; prof = None
    for clave, (mats, modo) in CAPAS.items():   # el CUERPO primero: su profundidad recorta a las demas
        quiere = not os.environ.get('CAPA') or clave in os.environ['CAPA'].split(',')
        if not quiere and clave != 'cuerpo':
            continue
        t0 = time.time()
        hechas, profs = _pinta(pj, clave, trabajos, prof)
        if clave == 'cuerpo':
            prof = profs
        if not quiere:
            continue
        celdas = {nom: (fps, loop, hechas[k:k + n]) for nom, fps, loop, k, n in trozos}
        atlas, js = _empaquetar(celdas, W, H, modo == 'gris')
        base = os.path.join(SAL, clave + '_1.00')
        atlas.save(base + '.png', optimize=True)
        with open(base + '.json', 'w') as f:
            json.dump(js, f, separators=(',', ':'))
        informe.append((clave, len(hechas), round(time.time() - t0, 1), atlas.size, os.path.getsize(base + '.png')))
        print('capa', clave, 'fotogramas', len(hechas), 'segundos', informe[-1][2], 'atlas', atlas.size, 'bytes', informe[-1][4], flush=True)
    return informe


if __name__ == '__main__':
    hornear(sys.argv[1:] or ['guardia', 'andar', 'atacar', 'doble'])
