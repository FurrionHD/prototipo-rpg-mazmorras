# ============================================================
#  personaje_capa_arma.py -- LA IMBUICION DEL JUEGO SOBRE EL MUÑECO NUEVO (26/12)
#  (el jefe: "necesito verlo yo como se ve la inbuicion en el arma, los tajos y golpes con ella y los mantos")
#  El juego la pinta con shaders/aura_imbue.gdshader sobre las capas del muñeco viejo: el FILO repinta la HOJA (los tonos
#  5-7 de la rampa) y el MANTO pone un aura detras de la silueta (y el arma tambien hecha del elemento). El muñeco nuevo es
#  UNA imagen, asi que se saca su capa de arma con una pasada plana (MASCARA_ARMA=1, personaje_armas_tier.py):
#    hoja (magenta) -> tonos 5/6/7 por la luz de la pasada normal; resto del arma (cian) -> 3; su contorno -> 2.
#  Uso:  python personaje_capa_arma.py arma:anim [arma:anim ...]
#    1. las dos pasadas (normal y plana) -> tools/salida/sdf/personajes/imbuido/{normal,mascara}/<arma>/hojas/<anim>.png
#    2. base.png (el muñeco con transparencia) + arma.png (la capa indexada) + meta.json en imbuido/capas/<arma>_<anim>/
#  Despues: tools/visores/imbuido_sdf.tscn (Godot) pinta cada imbuicion y gif() junta los GIF.
# ============================================================
import os, sys, json, subprocess
import numpy as np
from PIL import Image

AQUI = os.path.dirname(os.path.abspath(__file__))
RAIZ = os.path.abspath(os.path.join(AQUI, '..', '..'))
SALIDA = os.path.join(RAIZ, 'tools', 'salida', 'sdf', 'personajes', 'imbuido')
ESC, W, H = 4, 128, 128
FONDO = (46, 44, 52)
TONOS = 16


def pasadas(arma, anim):
    for tipo, extra in (('normal', {}), ('mascara', {'MASCARA_ARMA': '1'})):
        env = dict(os.environ, CARPETA='imbuido/%s/%s' % (tipo, arma), PROCESOS=os.environ.get('PROCESOS', '3'), **extra)
        subprocess.run([sys.executable, os.path.join(AQUI, 'personaje_laminas.py'), '%s:%s' % (arma, anim)], env=env,
                       stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, check=True)


def capas(arma, anim):
    lee = lambda tipo: np.asarray(Image.open(os.path.join(SALIDA, tipo, arma, 'hojas', anim + '.png')).convert('RGB'))[ESC // 2::ESC, ESC // 2::ESC].astype(int)
    N, M = lee('normal'), lee('mascara')
    vivo = np.abs(N - np.array(FONDO)).sum(2) > 0
    base = np.dstack([N, vivo * 255]).astype(np.uint8)
    hoja = (M[..., 0] == 255) & (M[..., 1] == 0) & (M[..., 2] == 255)
    resto = (M[..., 0] == 0) & (M[..., 1] == 255) & (M[..., 2] == 255)
    lum = N @ np.array([0.299, 0.587, 0.114]) / 255.0
    tono = np.zeros(N.shape[:2], dtype=int)
    if hoja.any():
        a, b = np.percentile(lum[hoja], (33, 70))
        tono[hoja] = np.where(lum[hoja] < a, 5, np.where(lum[hoja] < b, 6, 7))
    tono[resto] = 3
    arma_px = hoja | resto
    cerca = np.zeros_like(arma_px)
    for dy in (-1, 0, 1):
        for dx in (-1, 0, 1):
            cerca |= np.roll(np.roll(arma_px, dy, 0), dx, 1)
    oscuro = (M @ np.array([0.299, 0.587, 0.114]) / 255.0) < 0.14
    borde = cerca & ~arma_px & oscuro & vivo
    tono[borde] = 2
    pone = arma_px | borde
    g = (tono * 255 // (TONOS - 1)).astype(np.uint8)
    capa = np.dstack([g, g, g, pone * 255]).astype(np.uint8)
    d = os.path.join(SALIDA, 'capas', '%s_%s' % (arma, anim))
    os.makedirs(d, exist_ok=True)
    Image.fromarray(base, 'RGBA').save(os.path.join(d, 'base.png'))
    Image.fromarray(capa, 'RGBA').save(os.path.join(d, 'arma.png'))
    n = N.shape[1] // W
    sys.path.insert(0, AQUI)
    import personaje_laminas, personaje_prueba_sdf as pj
    ms = dict(personaje_laminas.MS, **pj.habilidades.MS).get(anim, 110)
    json.dump({'n': n, 'w': W, 'h': H, 'ms': ms, 'anclas': anclas(arma, anim, n)}, open(os.path.join(d, 'meta.json'), 'w'))
    return d


PIES_BAJO_NODO = 14.0   # (PoseJugador) el nodo del cuerpo va 14 px por encima de los pies


def anclas(arma, anim, n):
    """Lo que da anclas_muneco.de() en el juego, pero con los HUESOS del muñeco nuevo: por direccion y fotograma
    {cuerpo, cabeza, coronilla, radio, cuello, hombros, giro, dir, mira, d_cabeza, d_cuello, caja} en pixeles del CUERPO
    (el nodo del mapa, 14 px sobre los pies), y 'cuerpo' = donde cae ese nodo en la celda. Asi la corona, la capa, el halo
    y las alas (sujecion.gd) siguen al esqueleto nuevo."""
    import math
    import personaje_prueba_sdf as pj
    from sdf_comun import aplica, a_pantalla
    mo = pj.MODELO
    pj.elegir(arma)
    CAB, RAD = np.array((0, 0.2, 17.6)), np.array((3.75, 3.45, 3.55))

    def puntos(pose, d):
        pose['arma'] = arma
        X = pj.huesos(pose)
        pt = lambda q: np.array(a_pantalla(mo, q, d))
        c = aplica(X['cabeza'], CAB)
        return {'cabeza': pt(c), 'cuello': pt(aplica(X['cabeza'], np.array((0, 0.2, 14.3)))),
                'der': pt(aplica(X['torso'], pj.HOMBRO(pj.DERECHA))), 'izq': pt(aplica(X['torso'], pj.HOMBRO(-pj.DERECHA))),
                'frente': pt(aplica(X['raiz'], np.array((0, 3.0, 0)))) - pt(aplica(X['raiz'], np.zeros(3)))}

    # EL PLANO DE LA ESPALDA (26/12, el jefe: los dibujos de antes molaban mas, pero no parecian llevarse a la espalda).
    # Los dibujos del juego (capa, alas, corona) se pintan como vistos DE ESPALDAS y de pie (las anclas 'canon'); 'plano' es
    # la transformacion afin que lleva ese dibujo al plano de la espalda del muñeco AHORA (su torso, en esta direccion):
    # perspectiva de verdad en las 8 direcciones, y el dibujo sigue al esqueleto. 'delante': si se ve la espalda.
    ESPALDA = [np.array((0.0, -2.0, 11.5)), np.array((1.0, -2.0, 11.5)), np.array((0.0, -2.0, 12.5))]
    p0 = pj.ANIMS['guardia'][1](0.0); p0['arma'] = arma
    X0 = pj.huesos(p0)
    atras = max(range(8), key=lambda d: -float((puntos(dict(p0), d)['frente'])[1]))   # la direccion que enseña la espalda
    nodo_a = np.array(a_pantalla(mo, np.zeros(3), atras)) - (0, PIES_BAJO_NODO)
    canon_src = [np.array(a_pantalla(mo, aplica(X0['torso'], q), atras)) - nodo_a for q in ESPALDA]
    # CADA ALA en el plano de SU lado: sale de la espalda hacia fuera Y hacia atras (de perfil, el plano de la espalda se ve
    # de canto y las alas desaparecian). 'c' = el lado del dibujo (en la vista de espaldas: x de pantalla negativa o positiva).
    sgn = 1.0 if a_pantalla(mo, aplica(X0['torso'], np.array((1.0, -2.0, 11.5))), atras)[0] > a_pantalla(mo, aplica(X0['torso'], ESPALDA[0]), atras)[0] else -1.0
    ALAS = {c: [ESPALDA[0], ESPALDA[0] + np.array((sgn * c, -0.85, 0.0)) / np.hypot(1.0, 0.85), ESPALDA[2]] for c in (-1, 1)}
    canon_alas = {c: [np.array(a_pantalla(mo, aplica(X0['torso'], q), atras)) - nodo_a for q in ALAS[c]] for c in (-1, 1)}
    canon = puntos(dict(p0), atras)
    # CADA CUERNO en su plano de la cabeza (como las alas en la espalda): hacia fuera y algo hacia atras
    CAB3 = np.array((0.0, 0.2, 17.6))
    CUERNOS = {c: [CAB3, CAB3 + np.array((sgn * c, -0.5, 0.0)) / np.hypot(1.0, 0.5), CAB3 + np.array((0.0, 0.0, 1.0))] for c in (-1, 1)}
    canon_cuernos = {c: [np.array(a_pantalla(mo, aplica(X0['cabeza'], q), atras)) - nodo_a for q in CUERNOS[c]] for c in (-1, 1)}

    def cerca(pa, pb, d):
        # mas abajo en pantalla, a ras de suelo = mas cerca de la camara
        return a_pantalla(mo, np.array((pa[0], pa[1], 0.0)), d)[1] > a_pantalla(mo, np.array((pb[0], pb[1], 0.0)), d)[1]

    def afin(src, dst):
        A = np.array([[src[1][0] - src[0][0], src[2][0] - src[0][0]], [src[1][1] - src[0][1], src[2][1] - src[0][1]]])
        B = np.array([[dst[1][0] - dst[0][0], dst[2][0] - dst[0][0]], [dst[1][1] - dst[0][1], dst[2][1] - dst[0][1]]])
        Mx = B @ np.linalg.inv(A)
        t = dst[0] - Mx @ src[0]
        return [round(float(v), 4) for v in (Mx[0, 0], Mx[1, 0], Mx[0, 1], Mx[1, 1], t[0], t[1])]

    todo = []
    for d in range(8):
        nodo = np.array(a_pantalla(mo, np.zeros(3), d)) - (0, PIES_BAJO_NODO)
        q = puntos(pj.ANIMS['guardia'][1](0.0), d)
        rad = (float(RAD[0] * mo.ppu), float(RAD[2] * mo.ppu))
        arriba = float(q['cabeza'][1] - rad[1]) - nodo[1]
        w = rad[0] * 2.3
        caja = [float(q['cabeza'][0] - nodo[0] - w / 2), arriba, w, PIES_BAJO_NODO - arriba]
        fila = []
        for i in range(n):
            pose_i = pj.ANIMS[anim][1](pj.instante(anim, i)); pose_i['arma'] = arma
            Xi = pj.huesos(dict(pose_i))
            dst = [np.array(a_pantalla(mo, aplica(Xi['torso'], q), d)) - nodo for q in ESPALDA]
            alas = {}
            for c in (-1, 1):
                dc = [np.array(a_pantalla(mo, aplica(Xi['torso'], q), d)) - nodo for q in ALAS[c]]
                punta = aplica(Xi['torso'], ALAS[c][0] + (ALAS[c][1] - ALAS[c][0]) * 5.0)
                alas[str(c)] = {'plano': afin(canon_alas[c], dc), 'delante': bool(cerca(punta, aplica(Xi['torso'], np.array((0.0, 0.0, 11.5))), d))}
            cuernos = {}
            for c in (-1, 1):
                dc = [np.array(a_pantalla(mo, aplica(Xi['cabeza'], q), d)) - nodo for q in CUERNOS[c]]
                base = aplica(Xi['cabeza'], CUERNOS[c][0] + (CUERNOS[c][1] - CUERNOS[c][0]) * 3.0)
                cuernos[str(c)] = {'plano': afin(canon_cuernos[c], dc), 'delante': bool(cerca(base, aplica(Xi['cabeza'], CAB3 + np.array((0.0, -0.6, 0.0))), d))}
            a = puntos(pose_i, d)
            va, vq = a['cabeza'] - a['cuello'], q['cabeza'] - q['cuello']
            giro = (math.atan2(va[1], va[0]) - math.atan2(vq[1], vq[0]) + math.pi) % (2 * math.pi) - math.pi
            giro *= min(1.0, float(np.linalg.norm(va)) / max(float(np.linalg.norm(vq)), 0.01))
            arr = np.array((math.sin(giro), -math.cos(giro)))
            mira = a['frente'] / max(float(np.linalg.norm(a['frente'])), 0.01)
            L = lambda v: [round(float(v[0]), 2), round(float(v[1]), 2)]
            fila.append({'cabeza': L(a['cabeza'] - nodo), 'coronilla': L(a['cabeza'] - nodo + arr * rad[1]), 'radio': L(rad),
                         'cuello': L(a['cuello'] - nodo), 'hombros': [L(a['izq'] - nodo), L(a['der'] - nodo)],
                         'giro': round(giro, 3), 'dir': d, 'mira': L(mira),
                         'd_cabeza': L(a['cabeza'] - q['cabeza']), 'd_cuello': L(a['cuello'] - q['cuello']), 'caja': caja,
                         'nodo': L(nodo), 'plano': afin(canon_src, dst), 'delante': bool(mira[1] < -0.25), 'atras': atras, 'alas': alas, 'cuernos': cuernos})
        todo.append(fila)
    # las anclas del dibujo de espaldas y de pie (con las que se pintan la capa y las alas antes de llevarlas a su plano)
    L2 = lambda v: [round(float(v[0]), 2), round(float(v[1]), 2)]
    rad = (float(RAD[0] * mo.ppu), float(RAD[2] * mo.ppu))
    arriba = float(canon['cabeza'][1] - rad[1]) - nodo_a[1]
    w = rad[0] * 2.3
    can = {'cabeza': L2(canon['cabeza'] - nodo_a), 'coronilla': L2(canon['cabeza'] - nodo_a + (0, -rad[1])), 'radio': L2(rad),
           'cuello': L2(canon['cuello'] - nodo_a), 'hombros': [L2(canon['izq'] - nodo_a), L2(canon['der'] - nodo_a)], 'giro': 0.0,
           'dir': atras, 'mira': [0.0, -1.0], 'd_cabeza': [0.0, 0.0], 'd_cuello': [0.0, 0.0],
           'caja': [float(canon['cabeza'][0] - nodo_a[0] - w / 2), arriba, w, PIES_BAJO_NODO - arriba]}
    return {'dirs': todo, 'canon': can}


def gif(d, nombre, destino):
    """Junta las fotos del visor (d/fotos_<nombre>/<dir>_<i>.png) en un GIF 4x2 como los de siempre."""
    meta = json.load(open(os.path.join(d, 'meta.json')))
    n, w, h = meta['n'], meta['w'] * ESC, meta['h'] * ESC
    cuadros = []
    for i in range(n):
        c = Image.new('RGBA', (w * 4, h * 2), FONDO + (255,))
        for di in range(8):
            f = Image.open(os.path.join(d, 'fotos_' + nombre, '%d_%02d.png' % (di, i))).convert('RGBA')
            f = f.resize((f.width * ESC, f.height * ESC), Image.NEAREST)   # con lo puesto, el lienzo lleva margen (alas)
            if c.width != f.width * 4:
                c = Image.new('RGBA', (f.width * 4, f.height * 2), FONDO + (255,))
            c.alpha_composite(f, ((di % 4) * f.width, (di // 4) * f.height))
        cuadros.append(c)
    os.makedirs(os.path.dirname(destino), exist_ok=True)
    cuadros[0].save(destino, save_all=True, append_images=cuadros[1:], duration=meta['ms'], loop=0, disposal=2)


if __name__ == '__main__':
    for x in sys.argv[1:]:
        arma, anim = x.split(':')
        pasadas(arma, anim)
        print(capas(arma, anim))
