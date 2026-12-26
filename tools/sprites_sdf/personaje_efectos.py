# ============================================================
#  personaje_efectos.py -- LOS EFECTOS SOBRE LOS GESTOS (21/12, el jefe: "puedes poner los efectos visuales en los gifs... deja
#  sin efecto y con efecto"). El personaje lo pinta el SDF y los efectos los pinta EL JUEGO (tools/visores/foto_tajos.tscn, en
#  un lienzo transparente): el tajo, scripts/fx/tajo_hoja.gd por el camino real de la hoja; el suelo, los de siempre.
#    1. python personaje_efectos.py camino            -> tools/salida/sdf/efectos/camino.json
#    2. godot tools/visores/foto_tajos.tscn           -> tools/salida/sdf/efectos/<arma>_<anim>_<atras|delante>_<fot>.png
#    3. python personaje_efectos.py juntar [arma:anim]   ('limpio' en vez de 'juntar': sin los efectos del juego, a la carpeta del arma)
#    -> tools/salida/sdf/personajes/<arma>/con_efecto/<anim>.gif
# ============================================================
import json, math, os, sys
import numpy as np
from concurrent.futures import ProcessPoolExecutor
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from personaje_laminas import SALIDA, FONDO, MS as MS_LAMINA
import personaje_efectos_daga as efectos_daga   # la daga va aparte (de la pose de verdad)
import personaje_efectos_espada as efectos_espada   # y la espada corta (personaje_efectos_espada.py)
import personaje_efectos_larga as efectos_larga   # la larga a dos manos, por sus claves como el mandoble
import personaje_efectos_larga_escudo as efectos_le   # y con escudo: de la pose, y los escudazos (personaje_efectos_larga_escudo.py)
import personaje_efectos_estoque as efectos_est   # y el estoque (personaje_efectos_estoque.py)
import personaje_efectos_maza as efectos_maza   # y la maza (personaje_efectos_maza.py)
import personaje_efectos_punos as efectos_punos   # (24/12) los puños: la estocada en pequeño
import personaje_efectos_pesadas as efectos_pesadas   # (24/12) hacha, gran espada y martillo como los de una mano
import personaje_efectos_ballesta as efectos_ballesta   # (25/12) la ballesta, el pisoton y Cargar/Untar
import personaje_efectos_baston as efectos_baston   # (25/12) el baston: siguen al cristal
import personaje_efectos_varita as efectos_varita   # (25/12) la varita: siguen a su cristal
import personaje_efectos_escudo as efectos_escudo   # (25/12) las habilidades de escudo
import personaje_efectos_arco as efectos_arco   # (24/12) las flechas del arco (scripts/fx/flecha_sdf.gd)
import personaje_efectos_alcance as efectos_alcance   # (23/12) el efecto que llega al borde del alcance
import personaje_carpetas as carpetas

V = np.array
AQUI = os.path.join(os.path.dirname(os.path.dirname(SALIDA)), 'efectos', '')
CELDA = 1.15   # unidades del juego por pixel del sprite
LADO = 340     # celdas de cada direccion en la foto
PAD = 60       # y alrededor, para lo que llega mas lejos (el hacha del Desgarro)

# (fotograma de salida, de llegada, el del golpe), y hasta donde llega el tajo (unidades del juego: el radio de su ficha)
_seg = lambda n: [(7.2 + 12 * i, 12.6 + 12 * i, 10 + 12 * i) for i in range(n)]
_car = lambda n, u=False: [(6.2 + 11 * i + (4 if u and i == n - 1 else 0), 10 + 11 * i + (4 if u and i == n - 1 else 0), 9 + 11 * i + (4 if u and i == n - 1 else 0)) for i in range(n)]
TAJOS = {
    'dos': {'atacar': ([(4.2, 7.4, 6)], 50), 'devastador': ([(6.1, 9, 8.6)], 62), 'verdugo': ([], 0), 'segar': (_seg(2), 74), 'segar_3': (_seg(3), 74),
            'molinete': ([(8, 40, 24)], 69), 'molinete_3': ([(8, 56, 24)], 69), 'grito': ([], 0)},
    'hacha': {'atacar': ([(4.3, 6.8, 6)], 48), 'hendedura': ([(7, 9.8, 9.2)], 56), 'hachazo': ([(10.4, 15.4, 13.4)], 69), 'hachazo_arco': ([(10.2, 16.2, 13.4)], 69),
              'carniceria': (_car(3), 64), 'carniceria_4': (_car(4), 64), 'carniceria_ultimo': (_car(3, True), 64), 'carniceria_4_ultimo': (_car(4, True), 64),
              'sed': ([], 0), 'desgarro': ([], 0), 'desgarro_largo': ([], 0)},
    'martillo': dict({n: ([], 0) for n in ('sismico', 'onda', 'temblor', 'temblor_2', 'guerra_caida', 'guerra_sin_aviso')},
                     rompecorazas=([(7, 9.6, 9)], 46)),
}
# los del juego: (tipo de SueloRoto, fotograma en que pega, forma, [radio, ancho o apertura, ancho_fin], lo que tarda en salir: fotogramas y segundos suyos)
SUELO = {
    ('dos', 'devastador'): ('FRAGMENTOS', 8.8, 'linea', [139, 28, 0], None), ('dos', 'verdugo'): ('CORTE', 3.4, 'linea', [169, 60, 4], None), ('dos', 'grito'): ('GRITO', 4, 'cono', [159, 100, 0], None),
    ('hacha', 'hendedura'): ('HENDEDURA', 9.2, 'linea', [89, 22, 0], None), ('hacha', 'sed'): ('MIRADA', 19, 'cono', [109, 70, 0], None),
    # el Desgarro ya no lleva el gancho de antes: es el hacha que vuela con su cuerda (personaje_hacha_lanza.py)
    # EL MARTILLO (21/12): todo es suelo. En circulo, el centro donde da la cabeza (None: lo mide camino())
    # (21/12, el jefe) la Onda y el Temblor SALEN DE DONDE DA EL MARTILLO (cono: [radio, apertura, 0, None = desde el golpe]);
    # el Rompecorazas no lleva la ESTELA del juego (salia de arriba abajo): su tajo sigue el camino del martillo (TAJOS)
    ('martillo', 'sismico'): ('FRAGMENTOS', 9.8, 'circulo', [65, None, 0], None), ('martillo', 'onda'): ('FRAGMENTOS', 9, 'cono', [139, 60, 0, None], None),
    ('martillo', 'temblor'): ('GRIETAS', 5.8, 'circulo', [109, None, 0], None), ('martillo', 'temblor_2'): ('GRIETAS', 5.8, 'circulo', [109, None, 0], None), ('martillo', 'guerra_caida'): ('ESTALLIDO', 4.8, 'circulo', [45, None, 0], None),
    ('martillo', 'guerra_sin_aviso'): ('ESTALLIDO', 8.8, 'circulo', [45, None, 0], None),
}
TAJOS.update(efectos_daga.TAJOS)
SUELO.update(efectos_daga.SUELO)
TAJOS.update(efectos_espada.TAJOS)
TAJOS.update(efectos_larga.TAJOS)
TAJOS.update(efectos_le.TAJOS)
TAJOS.update(efectos_est.TAJOS)
TAJOS.update(efectos_maza.TAJOS)
TAJOS.update(efectos_punos.TAJOS)
TAJOS.update(efectos_arco.TAJOS)
TAJOS.update(efectos_baston.TAJOS)
TAJOS.update(efectos_varita.TAJOS)
for _a, _v in efectos_escudo.TAJOS.items():
    TAJOS.setdefault(_a, {}).update(_v)
for _a, _v in efectos_ballesta.TAJOS.items():   # (el arco ya esta: se le suman Cargar y Untar)
    TAJOS.setdefault(_a, {}).update(_v)
SUELO.update(efectos_maza.SUELO)


def _hoja(arma, anim, f, mano='d'):
    """(puño, hoja) en el mundo con el cuerpo mirando al sur, unidades del modelo; el molinete, ya girado."""
    if arma in efectos_daga.TAJOS or arma in efectos_espada.TAJOS or arma in efectos_le.TAJOS or arma in efectos_est.TAJOS or arma in efectos_maza.TAJOS or arma in efectos_punos.TAJOS or efectos_pesadas.va(arma):
        return efectos_daga.hoja(arma, anim, f, mano)
    import personaje_hacha_hab as hh, personaje_mandoble_hab as mh, personaje_mandoble as mm
    from sdf_comun import tramos
    if arma in ('dos', 'larga') and anim == 'atacar':
        t = f / 11.0
        c = lambda n: V([tramos(t, [(k[0], k[n][j]) for k in mm.TAJO]) for j in range(3)])
        return c(1), c(2)
    import personaje_habilidades as habilidades, personaje_pesadas as pesadas
    hab = habilidades.DE[arma]; pesada = pesadas.de(arma) is not None   # (hacha y martillo: claves con la cara/filo y el avance en [7])
    k = hab.CLAVES[anim]
    q = hab.en(k, f)[:2] if pesada else mh._en(k, f, anim.startswith(('molinete', 'segar')))[:2]
    av = np.interp(f, [c[0] for c in k], [c[7] if pesada else (c[6] if len(c) > 6 else 0.0) for c in k])
    return q[0] + V((0.0, av, 0.0)), q[1]


def _molinete(f, vueltas):
    """La hoja girando sin escalones: el angulo dentro de cada direccion, mas las direcciones que lleva."""
    import personaje_mandoble_hab as mh
    fin = mh.ARRANQUE + 16 * vueltas
    pts = []
    for i in (int(f), min(int(f) + 1, fin)):
        p, h = _hoja('dos', 'molinete' if vueltas == 2 else 'molinete_3', i)
        v = min(max(i - mh.ARRANQUE + mh.POR_DIR, 0), 16 * vueltas) // mh.POR_DIR
        pts.append((p, math.atan2(h[0], h[1]), h[2]))   # (26/12, el jefe: 'gira 10 veces mientras el gira 3') la hoja YA viene girada con el cuerpo: no se le resta otra vez
    (p, a, z), (p2, a2, z2) = pts; u = f - int(f)
    a2 = a + (a2 - a + math.pi) % (2 * math.pi) - math.pi   # (24/12) por el camino corto: si no, daba una vuelta entera de golpe (rayas por dentro)
    a, z, p = a + (a2 - a) * u, z + (z2 - z) * u, p + (p2 - p) * u
    r = math.hypot(p[0], p[1]); b = a
    return V((r * math.sin(b), r * math.cos(b), p[2])), V((math.sin(a), math.cos(a), z))


def camino():
    import personaje_prueba_sdf as pj
    from sdf_comun import U_
    esc = pj.MODELO.ppu * CELDA; alto = float(U_[2])
    os.makedirs(AQUI, exist_ok=True)
    solo = [a for a in os.environ.get('SOLO', '').split(',') if a]   # (22/12, el jefe: solo el arma que toca; las demas se quedan)
    out = [g for g in json.load(open(AQUI + 'camino.json')) if not any(g['nombre'].startswith(a + '_') for a in solo)] if solo and os.path.exists(AQUI + 'camino.json') else []
    for arma, anims in TAJOS.items():
        if solo and arma not in solo:
            continue
        pj.elegir(arma)
        for anim, (cortes, radio) in anims.items():
            ms = dict(MS_LAMINA, **pj.habilidades.MS).get(arma + ':' + anim, dict(MS_LAMINA, **pj.habilidades.MS).get(anim, 110))
            n = pj.ANIMS[anim][0]; cc = []
            for f0, f1, fg, *mano in cortes:
                m = max(16, int((f1 - f0) * 6)); T, F, D = [], [], []
                for j in range(m + 1):
                    f = f0 + (f1 - f0) * j / m
                    p, h = _molinete(f, 3 if anim.endswith('3') else 2) if anim.startswith('molinete') else _hoja(arma, anim, f, *mano)
                    h = h / np.linalg.norm(h); p = p * esc
                    q = efectos_pesadas.punta(arma, p, h, esc) if efectos_pesadas.va(arma) else efectos_punos.punta(p, h, esc) if arma in efectos_punos.TAJOS else efectos_maza.punta(p, h, esc, anim, len(cc)) if arma in efectos_maza.TAJOS else efectos_est.punta(p, h, esc) if arma in efectos_est.TAJOS else efectos_espada.punta(p, h, esc) if arma in efectos_espada.TAJOS else efectos_le.punta(p, h, esc) if arma in efectos_le.TAJOS else p + h * (radio - 0.6 * math.hypot(p[0], p[1]))
                    if anim.startswith(('segar', 'carniceria')):   # que se lea la diagonal
                        q[2] = p[2] + (q[2] - p[2]) * 1.45
                    T.append(round(f * ms / 1000, 4))
                    F.append([round(float(v), 2) for v in (q[0], q[1], q[2] * alto)]); D.append([round(float(v), 2) for v in (p[0], p[1], p[2] * alto)])
                giro = anim.startswith('molinete')
                golpes = [f * ms / 1000 for f in ((16, 32, 48)[:3 if anim.endswith('3') else 2] if giro else (fg,))]
                dura = (f1 - f0) * ms / 1000
                cc.append(dict(t=T, f=F, d=D, hacha=pj.pesadas.de(arma) is not None, golpes=golpes, cola=16 * ms / 1000 * 0.62 if giro else dura * (0.62 if arma == 'hacha' else 1.0)))
            s = SUELO.get((arma, anim))
            if s and None in s[3]:   # donde da la cabeza del martillo: el centro del circulo, o de donde sale el cono
                p, h = _hoja(arma, anim, s[1])
                c = (p + h / np.linalg.norm(h) * (pj.pesadas.de(arma).CABEZA if pj.pesadas.de(arma) else efectos_maza.CABEZA)) * esc
                s = s[:3] + ([round(float(math.hypot(c[0], c[1])), 1) if v is None else v for v in s[3]],) + s[4:]
            suelo = dict(tipo=s[0], t=s[1] * ms / 1000, forma=s[2], med=s[3], estira=(s[4][0] * ms / 1000 / s[4][1]) if s[4] else 1.0) if s else None
            out.append(dict(nombre='%s_%s' % (arma, anim), n=n, ms=ms, cortes=cc, suelo=suelo, ponzona=efectos_daga.extra(arma, anim, esc, alto, ms),
                            salto=efectos_daga.salto(arma, anim, ms)))
            efectos_espada.anadir(arma, anim, out[-1], ms, esc, alto)   # (señalar: la X que se queda y la marca)
            efectos_le.anadir(arma, anim, out[-1], ms, esc, alto)   # (los escudazos de la larga con escudo)
            efectos_est.anadir(arma, anim, out[-1], ms, esc, alto)
            efectos_maza.anadir(arma, anim, out[-1], ms, esc, alto)   # (el estoque: achatado, y el escudazo del avance)
            efectos_punos.anadir(arma, anim, out[-1], ms, esc, alto)
            efectos_pesadas.anadir(arma, anim, out[-1], ms, esc, alto)
            efectos_arco.anadir(arma, anim, out[-1], ms, esc, alto)
            efectos_ballesta.anadir(arma, anim, out[-1], ms, esc, alto)
            efectos_baston.anadir(arma, anim, out[-1], ms, esc, alto)
            efectos_varita.anadir(arma, anim, out[-1], ms, esc, alto)
            efectos_escudo.anadir(arma, anim, out[-1], ms, esc, alto)
            efectos_alcance.anadir(arma, anim, out[-1], ms, esc, alto)
    json.dump(out, open(AQUI + 'camino.json', 'w'))
    print('camino:', len(out), 'gestos')


def _muneco(a):
    arma, anim, d, i = a
    import personaje_prueba_sdf as pj
    if pj.ARMA != arma:
        pj.elegir(arma)
    return pj.fotograma(pj.ANIMS[anim][1](pj.instante(anim, i)), d)


def _munecos_dir(a):
    # (21/12) en la grafica, una direccion entera por proceso (personaje_gpu.py)
    arma, anim, d = a
    import personaje_prueba_sdf as pj, personaje_gpu
    if pj.ARMA != arma:
        pj.elegir(arma)
    n, fn = pj.ANIMS[anim]
    return personaje_gpu.fotogramas([(fn(pj.instante(anim, i)), d) for i in range(n)])


def juntar(x, pool, efectos=True):
    from PIL import Image
    arma, anim = x.split(':')
    datos = [c for c in json.load(open(AQUI + 'camino.json')) if c['nombre'] == '%s_%s' % (arma, anim)][0]
    n = datos['n']
    LADO = int(datos.get('lado', 340))   # (24/12) el arco lo pide mas grande (sus flechas llegan lejos)
    N = n + int(datos.get('extra', 0))   # (24/12, el jefe) el GIF dura hasta que acaba el efecto: el muñeco se queda en su ultimo fotograma
    import personaje_prueba_sdf as pj
    if os.environ.get('GRAFICA', '1') != '0':
        por_dir = list(pool.map(_munecos_dir, [(arma, anim, d) for d in range(8)]))
        mu = [por_dir[d][i] for i in range(n) for d in range(8)]
    else:
        mu = list(pool.map(_muneco, [(arma, anim, d, i) for i in range(n) for d in range(8)], chunksize=4))
    import personaje_hacha_lanza as lanza
    L2 = LADO + 2 * PAD
    ex = list(pool.map(lanza.capa, [(arma, anim, d, i, L2) for i in range(n) for d in range(8)], chunksize=4)) if anim in lanza.ANIMS else None
    capas = []
    for i in range(N):
        fila = []
        for c in ('atras', 'delante'):
            im = Image.open('%s%s_%s_%02d.png' % (AQUI, datos['nombre'], c, i)).convert('RGBA')
            fila.append(im)
        capas.append(fila)
    medio = LADO // 2
    # cada direccion, en su cuadro; y se recorta a lo que ocupa de verdad (lo mismo para todas)
    cuad, caja = [], [PAD + medio - 40, PAD + medio - 60, PAD + medio + 40, PAD + medio + 20]
    for i in range(N):
        j = min(i, n - 1)
        for d in range(8):
            r = ((d % 4) * LADO, (d // 4) * LADO); r = (*r, r[0] + LADO, r[1] + LADO)
            o = Image.new('RGBA', (L2, L2), (0, 0, 0, 0))
            if efectos:
                o.alpha_composite(capas[i][0].crop(r), (PAD, PAD))
            vuela = ex[j * 8 + d] if ex else None
            if vuela is not None and d in lanza.DETRAS:
                o.alpha_composite(vuela)
            dm, dx, dy = efectos_daga.donde(arma, anim, j, d, CELDA)   # (el Oportunista: ya al otro lado del enemigo)
            o.alpha_composite(mu[j * 8 + dm], (PAD + medio - pj.MODELO.OX + dx, PAD + medio - pj.MODELO.OY + dy))
            if vuela is not None and d not in lanza.DETRAS:
                o.alpha_composite(vuela)
            if efectos:
                o.alpha_composite(capas[i][1].crop(r), (PAD, PAD))
            b = o.getbbox()
            if b:
                caja = [min(caja[0], b[0]), min(caja[1], b[1]), max(caja[2], b[2]), max(caja[3], b[3])]
            cuad.append(o)
    W, H = caja[2] - caja[0] + 4, caja[3] - caja[1] + 4
    ESC = 3 if W < 230 else 2
    out = []
    for i in range(N):
        f = Image.new('RGBA', (W * 4, H * 2), FONDO)
        for d in range(8):
            f.alpha_composite(cuad[i * 8 + d].crop((caja[0] - 2, caja[1] - 2, caja[0] - 2 + W, caja[1] - 2 + H)), ((d % 4) * W, (d // 4) * H))
        out.append(f.resize((f.width * ESC, f.height * ESC), Image.NEAREST).convert('RGB'))
    import personaje_laminas
    dest = SALIDA + carpetas.carpeta(arma) + '/' + (os.environ.get('SUB_EFECTO', 'con_efecto') if efectos else personaje_laminas.carpeta(anim)) + '/'
    os.makedirs(dest, exist_ok=True)
    out[0].save(dest + anim + '.gif', save_all=True, append_images=out[1:], duration=[datos['ms']] * (N - 1) + [700], loop=0)
    print(arma, anim, 'recuadro', W, H, flush=True)


if __name__ == '__main__':
    if sys.argv[1] == 'camino':
        camino()
    else:
        pedidas = sys.argv[2:] or ['%s:%s' % (a, n) for a, d in TAJOS.items() for n in d]
        os.environ.setdefault('HORNO_GB', '1.5'); os.environ.setdefault('HORNO_TOPE_GB', '2.5')   # (con la grafica, como en personaje_laminas)
        with ProcessPoolExecutor(int(os.environ.get('PROCESOS', 8 if os.environ.get('GRAFICA') == '0' else 4))) as pool:
            for x in pedidas:
                juntar(x, pool, sys.argv[1] != 'limpio')
