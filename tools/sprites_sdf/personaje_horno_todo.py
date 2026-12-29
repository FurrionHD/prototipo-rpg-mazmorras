# ============================================================
#  personaje_horno_todo.py -- EL HORNO ENTERO DE LOS PERSONAJES NUEVOS POR CAPAS (26/12/2026)
#  (el jefe: "dale asi y hasta que termine haz revisiones cada media hora")
#  Lo de personaje_horno_capas.py (la prueba pequeña) para TODO el catalogo: cada configuracion de arma (33, con los
#  escudos) con sus animaciones en 8 direcciones, y en cada una todas las capas del juego:
#    cuerpo (a color) | pelo_<peinado> (10) | torso_<ropa> (3) | piernas_<ropa> (3)  (en gris, las tiñe el juego)
#    armadura_<tipo>_<pieza> (5 tipos x casco, pecho, manos_der, manos_izq, pantalones, botas)
#    arma_t1 / arma_t2 / arma_t3 (la forma de su tier) | funda | escudo | objetos (frascos, papel; a color)
#  El equipo va con la RAMPA de indices (ROLES abajo; el color lo pone PaletaEquipo con la clave de roles "sdf").
#  Cada TRABAJO es (configuracion, tier) y va en su proceso: el tier de la forma del arma se lee al importar
#  (ARMA_TIER). El tier 1 hace todas las capas; el 2 y el 3, solo el arma (y el cuerpo, que recorta).
#  Las posturas REPETIDAS (mismo fotograma en varias animaciones) se pintan una vez.
#  Uso:  python personaje_horno_todo.py todo [PROCESOS]        (lanza los 99 trabajos, PROCESOS a la vez; 3 por defecto)
#        python personaje_horno_todo.py uno <config> <tier> [anim ...]   (un trabajo; lo usa 'todo')
#  Salida: tools/salida/sdf/horno/<config>/<capa>_1.00.png/.json + progreso.txt
# ============================================================
import os, sys, json, time, warnings, subprocess
warnings.filterwarnings('ignore')
import numpy as np
from PIL import Image

SAL = os.environ.get('HORNO_SAL') or os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'salida', 'sdf', 'horno')
BASE = ['una', 'dual', 'una_varita', 'daga', 'dagas', 'estoque', 'maza', 'mazas', 'punos', 'larga', 'dos', 'hacha',
        'martillo', 'baston', 'arco', 'ballesta']
CONFIGS = BASE + [b + '_' + t for b in ('una', 'daga', 'estoque', 'maza', 'punos', 'larga') for t in ('pequeno', 'normal', 'grande')]
CON_ARMA = [c for c in CONFIGS if not c.startswith('punos')]   # los puños no tienen arma que hornear por tier
DIRS = 8
BUCLE = ('guardia', 'andar', 'quieto', 'correr', 'pasear', 'correr_arma', 'sigilo')

CUERPO = ('piel', 'calzado', 'ojo', 'boca', 'brillo')
ARMADURA = ('arm', 'arm_malla', 'arm_cuero', 'arm_oscuro', 'arm_acento', 'rendija')
OBJETOS = ('papel', 'papel_l', 'frasco_veneno', 'frasco_humo', 'frasco_cuello', 'veneno_hoja')
FUNDA = ('brocal', 'funda', 'correa')
GRIS = [(0.42,) * 3, (0.62,) * 3, (0.80,) * 3, (0.94,) * 3]          # CapaJugador.grises

# LOS PAPELES DE LA RAMPA "sdf" (el indice ES el tono, gris = i/15; CapaJugador.rampa_indices):
#  0 vacio  1 sombra  2 BORDE  3 CUERO_S 4 CUERO  5 MATERIAL_S 6 MATERIAL 7 MATERIAL_L  8 MADERA_S 9 MADERA 10 MADERA_L
#  11 CUERDA  12 PLUMA 13 PLUMA_S  14 ACENTO  15 OSCURO
ROLES = ['BORDE', 'SOMBRA', 'BORDE', 'CUERO_S', 'CUERO', 'MATERIAL_S', 'MATERIAL', 'MATERIAL_L', 'MADERA_S', 'MADERA',
         'MADERA_L', 'CUERDA', 'PLUMA', 'PLUMA_S', 'ACENTO', 'OSCURO']
_TONOS = {}
for _ms, _t in ((('cuero', 'correa', 'funda', 'arm_cuero'), (3, 4, 4, 4)),
                (('acero', 'placa', 'hierro_g', 'brocal', 'esc_metal', 'arm', 'cristal_b'), (5, 6, 7, 7)),
                (('arm_malla',), (5, 5, 6, 6)),
                (('mango', 'tablero', 'arco', 'asta', 'madera_clara', 'esc_madera'), (8, 9, 10, 10)),
                (('cuerda', 'hilo'), (11, 11, 11, 11)), (('pluma',), (13, 12, 12, 12)),
                (('laton', 'arm_acento', 'esc_junta'), (14, 14, 14, 14)), (('arm_oscuro', 'rendija'), (15, 15, 15, 15))):
    for _m in _ms:
        _TONOS[_m] = [(k / 15.0,) * 3 for k in _t]


def tonos_rampa(m):
    return _TONOS.get(m[5:] if m.startswith('arma_') else m)


# ---------- LA PIEZA DE ARMADURA de cada trozo (por su grupo y su hueso, de personaje_armaduras*) ----------
def pieza_armadura(grupo, hueso):
    g = grupo
    if hueso == 'cabeza' or g.startswith('cofia'):
        return 'casco'
    if g.startswith(('guante', 'puno', 'brazal', 'remache_m')):
        return 'manos_der' if g.endswith('d') or hueso.endswith('_d') else 'manos_izq'
    if hueso in ('pierna_d', 'pierna_i') and not g.startswith(('pernera', 'rodilla')):
        return 'botas'
    if hueso in ('muslo_d', 'muslo_i', 'raiz') or g.startswith(('pernera', 'rodilla')):
        return 'pantalones'
    return 'pecho'


def catalogo(pj, tier, arma):
    """[(clave, cambios de la pose, que trozos (mat, grupo, hueso) -> bool, modo)]. modo: 'color' | 'gris' | 'rampa'."""
    import personaje_pelo as peinados, personaje_ropa as ropa, personaje_armaduras as armaduras
    C = [('cuerpo', {}, lambda m, g, h: m in CUERPO, 'color')]
    es_arma = lambda m, g, h: m.startswith('arma_') and tonos_rampa(m) is not None   # (el frasco de Untar tambien es 'arma_')
    if tier != 1:
        return C + [('arma_t%d' % tier, {}, es_arma, 'rampa')]
    for p in peinados.PEINADOS:
        C.append(('pelo_' + p, {'pelo': p}, lambda m, g, h: m in ('pelo', 'pelo_o'), 'gris'))
    for t in ropa.TORSOS:
        C.append(('torso_' + t, {'ropa_torso': t}, lambda m, g, h: m == 'ropa', 'gris'))
    for t in ropa.PIERNAS:
        C.append(('piernas_' + t, {'ropa_piernas': t}, lambda m, g, h: m == 'ropa_b', 'gris'))
    for pieza, ropas_con in ropa.nuevas.DETALLES.items():   # (30/12) el cuero de la ropa: a color, en su capa
        for t in ropas_con:
            C.append(('detalle_%s_%s' % (pieza, t), {'ropa_' + pieza: t}, lambda m, g, h: m == 'ropa_cuero', 'color'))
    for tipo in armaduras.TIPOS:
        for pz in ('casco', 'pecho', 'manos_der', 'manos_izq', 'pantalones', 'botas'):
            C.append(('armadura_%s_%s' % (tipo, pz), {'armadura': tipo},
                      lambda m, g, h, pz=pz: m in ARMADURA and pieza_armadura(g, h) == pz, 'rampa'))
    C.append(('arma_t1', {}, es_arma, 'rampa'))
    # la funda y todo lo que sujeta el arma sin ser ella: vaina, gancho, soporte, carcaj con sus flechas
    C.append(('funda', {}, lambda m, g, h: m in FUNDA or (tonos_rampa(m) is not None and not m.startswith(('arm', 'esc_'))), 'rampa'))
    if '_' in arma and arma.split('_')[-1] in ('pequeno', 'normal', 'grande'):
        C.append(('escudo', {}, lambda m, g, h: m.startswith('esc_'), 'rampa'))
    C.append(('objetos', {}, lambda m, g, h: (m[5:] if m.startswith('arma_') else m) in OBJETOS, 'color'))
    if os.environ.get('CUERPO') == 'mujer':   # (30/12) la mujer: solo lo que cambia con su cuerpo (personaje_horno_nuevos)
        C = [x for x in C if __import__('personaje_horno_nuevos').de_mujer(x[0])]
    return C


def _escena_de(sc, sdf_gpu, L, vale):
    """Solo los trozos que 'vale' (como personaje_horno_capas._escena_de, con las correas que leen otros trozos)."""
    quiero = [k for k, x in enumerate(L) if vale(x[1], x[2], x[5])]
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
            x = ((lambda P, fn=fn, idx=idx: (fn(P)[:5] + (idx,)) if P is sc.SONDA else fn(P)),) + x[1:]
        sub.append(x)
    return sub, [L[k][1] for k in quiero if vale(L[k][1], L[k][2], L[k][5])]


def _pintar_capa(pj, sc, sdf_gpu, capa, trabajos, prof_cuerpo):
    """[(pose, d)] -> ([RGBA solo con la capa, o None si vacia], [profundidad]) de UNA capa del catalogo."""
    clave, cambia, vale, modo = capa
    mo = pj.MODELO
    escenas, mats = [], set()
    for pose, d in trabajos:
        L, ms = _escena_de(sc, sdf_gpu, pj.escena(dict(pose, **cambia) if cambia else pose), vale)
        escenas.append((mo, L, pj.direccion(pose, d))); mats.update(ms)
    if not mats:
        return None, None
    guarda = {m: mo.mat[m] for m in mats}; borde = mo.borde
    if modo == 'gris':
        for m in mats: mo.mat[m] = GRIS[:len(mo.mat[m])]
        mo.borde = (0.20,) * 3
    elif modo == 'rampa':
        for m in mats:
            t = tonos_rampa(m)
            if t is None:
                raise ValueError('material sin papel en la rampa: ' + m)
            mo.mat[m] = t[:max(len(mo.mat[m]), 3)]
        mo.borde = (2 / 15.0,) * 3
    llenas = [k for k, (mo_, L, dd) in enumerate(escenas) if len(L)]   # (27/12) sin piezas el render se las salta
    try:
        sc.CAPTURA = []
        hechas = sdf_gpu.render_lote([escenas[k] for k in llenas]) if llenas else []
        capt = sc.CAPTURA[-len(hechas):] if hechas else []
    finally:
        sc.CAPTURA = None
        mo.mat.update(guarda); mo.borde = borde
    idx = [mo.nombres.index(m) for m in mats]
    vacia = Image.new('RGBA', (mo.W, mo.H), (0, 0, 0, 0))
    imgs, cap = [None] * len(escenas), [None] * len(escenas)
    for j, k in enumerate(llenas):
        imgs[k], cap[k] = hechas[j], capt[j]
    sal, profs = [], []
    for k, (im, mp) in enumerate(zip(imgs, cap)):
        if im is None:   # el fotograma no tiene nada de esta capa
            sal.append(vacia); profs.append(None); continue
        mm, pr = mp
        if clave == 'cuerpo':
            pose, d = trabajos[k]
            im = pj.cara(im, pose, pj.direccion(pose, d))
        a = np.asarray(im).copy()
        if clave != 'cuerpo':
            fuera = ~np.isin(mm, idx)
            if prof_cuerpo is not None:
                fuera |= prof_cuerpo[k] < pr - 1e-4
            a[fuera] = 0
        sal.append(Image.fromarray(a, 'RGBA')); profs.append(pr if clave == 'cuerpo' else None)
    return sal, profs


def _empaquetar(imgs, anims, W, H, modo):
    """imgs: las celdas UNICAS; anims: [(nombre, fps, loop, [indice de celda])] -> (atlas, json de SpriteLienzo)."""
    trozos = []
    for i, im in enumerate(imgs):
        caja = im.getbbox()
        trozos.append((i, im.crop(caja) if caja else None, caja))
    ancho = 2048; x = y = fila = 0; pos = {}
    for i, rec, caja in sorted(trozos, key=lambda t: -(t[1].height if t[1] else 0)):
        if rec is None:
            pos[i] = [0, 0, 0, 0, 0, 0]; continue
        if x + rec.width > ancho:
            x = 0; y += fila; fila = 0
        pos[i] = [x, y, rec.width, rec.height, caja[0], caja[1]]
        x += rec.width + 1; fila = max(fila, rec.height + 1)
    if all(t[1] is None for t in trozos):
        return None, None
    atlas = Image.new('RGBA', (ancho, max(1, y + fila)), (0, 0, 0, 0))
    for i, rec, caja in trozos:
        if rec is not None:
            atlas.paste(rec, tuple(pos[i][:2]))
    gris = modo != 'color'
    if gris:
        atlas = atlas.convert('LA')
    js = {'anims': [{'n': n, 'fps': fps, 'loop': loop, 'f': [pos[i] for i in ids]} for n, fps, loop, ids in anims],
          'w': W, 'h': H, 'compacta': True, 'gris': gris}
    if modo == 'rampa':
        js['roles'] = 'sdf'
    return atlas, js


def uno(arma, tier, solo_anims=None):
    os.environ['ARMA_TIER'] = str(tier)
    os.environ['ARMA_CLAVE'] = {'baston': 'baston', 'arco': 'arco'}.get(arma, '')
    import sdf_comun as sc, sdf_gpu
    import personaje_prueba_sdf as pj, personaje_laminas as lam
    pj.elegir(arma)
    dest = os.path.join(SAL, arma); os.makedirs(dest, exist_ok=True)
    W, H = pj.MODELO.W, pj.MODELO.H
    t0 = time.time()
    # LAS POSTURAS UNICAS: la misma (pose, direccion) en varias animaciones se pinta una vez
    unicos, cual, anims = [], {}, []
    for anim in sorted(pj.ANIMS):
        if solo_anims and anim not in solo_anims:
            continue
        n, fn = pj.ANIMS[anim]
        poses = [fn(pj.instante(anim, i)) for i in range(n)]
        tabla = dict(lam.MS, **pj.habilidades.MS)   # (27/12) la MISMA velocidad que los GIF (personaje_laminas.py)
        ms = tabla.get(arma + ':' + anim, tabla.get(anim, 110))
        for d in range(DIRS):
            ids = []
            for p in poses:
                k = (repr(sorted(p.items())), d)
                if k not in cual:
                    cual[k] = len(unicos); unicos.append((p, d))
                ids.append(cual[k])
            anims.append(('%s_%d' % (anim, d), round(1000.0 / ms, 2), anim in BUCLE, ids))
    total = sum(len(a[3]) for a in anims)
    print('trabajo', arma, 't%d' % tier, 'fotogramas', total, 'unicos', len(unicos), 'poses', round(time.time() - t0, 1), 's', flush=True)
    prof = None
    for capa in catalogo(pj, tier, arma):
        t1 = time.time()
        base = os.path.join(dest, capa[0] + '_1.00')
        if capa[0] != 'cuerpo' and os.path.exists(base + '.json'):   # (27/12) al relanzar, lo ya hecho no se repite
            print('capa', capa[0], 'YA ESTABA', flush=True); continue
        imgs, profs = _pintar_capa(pj, sc, sdf_gpu, capa, unicos, prof)
        if capa[0] == 'cuerpo':
            prof = profs
            if tier != 1:   # en el 2 y el 3 el cuerpo solo recorta: ya lo guarda el 1
                continue
        if imgs is None:
            print('capa', capa[0], 'VACIA', flush=True); continue
        atlas, js = _empaquetar(imgs, anims, W, H, capa[3])
        if atlas is None:
            print('capa', capa[0], 'VACIA', flush=True); continue
        atlas.save(base + '.png', optimize=True)
        with open(base + '.json', 'w') as f:
            json.dump(js, f, separators=(',', ':'))
        print('capa', capa[0], 'segundos', round(time.time() - t1, 1), 'atlas', atlas.size, 'kb', os.path.getsize(base + '.png') // 1024, flush=True)
    print('HECHO', arma, 't%d' % tier, 'segundos', round(time.time() - t0, 1), flush=True)


def todo(procesos=3):
    os.makedirs(SAL, exist_ok=True)
    trabajos = [(c, 1) for c in CONFIGS] + [(c, t) for t in (2, 3) for c in CON_ARMA]
    hechos = set()
    prog = os.path.join(SAL, 'progreso.txt')
    if os.path.exists(prog):   # se puede relanzar: lo ya HECHO no se repite
        hechos = {tuple(l.split()[1:3]) for l in open(prog) if l.startswith('HECHO')}
    trabajos = [(c, t) for c, t in trabajos if (c, 't%d' % t) not in hechos]
    vivos = []
    t0 = time.time()
    while trabajos or vivos:
        while trabajos and len(vivos) < procesos:
            c, t = trabajos.pop(0)
            log = open(os.path.join(SAL, 'log_%s_t%d.txt' % (c, t)), 'w')
            vivos.append((c, t, log, subprocess.Popen([sys.executable, os.path.abspath(__file__), 'uno', c, str(t)],
                                                       stdout=log, stderr=subprocess.STDOUT, cwd=os.path.dirname(os.path.abspath(__file__)))))
        time.sleep(5)
        for v in list(vivos):
            c, t, log, pr = v
            if pr.poll() is not None:
                log.close(); vivos.remove(v)
                ok = pr.returncode == 0
                with open(prog, 'a') as f:
                    f.write('%s %s t%d codigo %d minutos %.1f\n' % ('HECHO' if ok else 'FALLO', c, t, pr.returncode, (time.time() - t0) / 60))
    with open(prog, 'a') as f:
        f.write('TODO TERMINADO minutos %.1f\n' % ((time.time() - t0) / 60))


if __name__ == '__main__':
    if sys.argv[1] == 'uno':
        uno(sys.argv[2], int(sys.argv[3]), set(sys.argv[4:]) or None)
    else:
        todo(int(sys.argv[2]) if len(sys.argv) > 2 else 3)
