# ============================================================
#  minotauro_capas_versiones.py -- EL REY INMORTAL CON CAPA, propuestas (14/12/2026, el jefe: "retocar un poco su aspecto, con una
#  capa como la version 1 que hiciste pero en el de ahora que tiene como oro"). Cuerpo: «El coronado» con su baston.
#    A «EL SUDARIO REAL»   la capa rota de la version 1, entera por la espalda, con cuello gordo y broche de oro
#    B «MANTO DE REY»      manto largo color sangre seca, bajo de oro viejo y cuello de piel
#    C «MEDIA CAPA»        solo el hombro libre, con hombrera de oro; el otro lado, los huesos a la vista
#    D «CAPA DE ALMAS»     el sudario que por abajo se deshace en llamas de alma
#  Uso: python tools/sprites_sdf/minotauro_capas_versiones.py -> material/enemigos/minotauro_capas_versiones.png
# ============================================================
import os, sys, math
import numpy as np
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import sdf_comun as sc
import minotauro_mut_sdf as MM     # (pone las primitivas comunes antes de traer las versiones)
B, V = MM.B, MM.V
Z, E = B.Z, B.ESTIRA

B.MAT.update({
    'sudario': [(0.09, 0.13, 0.13), (0.15, 0.21, 0.21), (0.23, 0.31, 0.30)],
    'sangre':  [(0.22, 0.05, 0.07), (0.34, 0.08, 0.10), (0.47, 0.14, 0.14)],
    'sudario2': [(0.06, 0.09, 0.09), (0.10, 0.145, 0.145), (0.17, 0.23, 0.225)],
    'sangre2': [(0.15, 0.03, 0.05), (0.24, 0.05, 0.07), (0.36, 0.10, 0.11)],
    'piel_rey': [(0.50, 0.47, 0.42), (0.70, 0.67, 0.60), (0.85, 0.82, 0.74)],
    'alma_osc': [(0.10, 0.42, 0.36), (0.16, 0.58, 0.48), (0.28, 0.76, 0.62)],
})
MODELO = sc.Modelo(MM.ESCALA, MM.LIENZO, MM.PIES, B.MAT, B.BORDE, suaves=B.SUAVES, estira=E, salto_grupos=B.SALTO_ENTRE_GRUPOS)


def _interp(z, tabla):
    zs, vs = zip(*tabla)
    return float(np.interp(z, zs, vs))


def tela(add, mat, desde, hasta, largo, n=15, bajo=None, llama=None, vuelo=1.0, mueve=None):
    """Una capa colgada de los hombros: n tiras que caen por la espalda de 'desde' a 'hasta' grados (0 = la columna, + = su izquierda
    de frente). largo(k) = hasta que altura baja la tira k. Los pliegues salen de que las tiras van mas hondas y menos."""
    paso = math.radians(hasta - desde) / (n - 1)
    for k in range(n):
        f = math.radians(desde) + paso * k
        fin = largo(k)
        pliegue = 0.55 * math.cos(k * 2.1)
        zs = [33.6, 31.6, 28.0, 24.0, 21.0, 18.5, 16.0, 13.5, 11.0, 8.5, 6.0, 3.5]
        zs = [z for z in zs if z > fin + 1.0] + [fin]
        def pt(z):
            caida = (33.6 - z) / 30.0
            rx = _interp(z, [(2, 10.5 * vuelo), (18, 9.6), (28, 9.4), (31.6, 8.6), (33.6, 5.6)])
            ry = _interp(z, [(2, 8.6 * vuelo), (18, 6.4), (28, 5.2), (31.6, 4.6), (33.6, 3.6)]) + pliegue * (0.25 + caida)
            p = Z(0, 0, z)
            q = np.array([rx * math.sin(f), -ry * math.cos(f) + 0.4, p[2]])
            return q if mueve is None else q + mueve(k, caida)     # (el Rey andando: minotauro_rey_sdf)
        ex = np.array([math.cos(f), 0.75 * math.sin(f), 0.0]); ex /= np.linalg.norm(ex)
        ps = [pt(z) for z in zs]
        for j, (a, b) in enumerate(zip(ps, ps[1:])):
            eje = (b - a) / np.linalg.norm(b - a); x2 = ex - eje * (ex @ eje); x2 /= np.linalg.norm(x2); ey = np.cross(eje, x2)
            ancho = (abs(paso) * 9.5) * 0.62
            m = mat + '2' if k % 4 == 2 or (k % 4 == 3 and j >= len(zs) - 3) else mat
            zl = None if llama is None else llama + 5.0 * math.sin(k * 1.9) + 2.5 * math.sin(k * 0.8 + 1.0)
            if zl is not None and zs[j + 1] < zl:
                m = 'alma_osc' if zs[j + 1] >= zl - 4.5 else 'alma'
                ancho *= 0.9 if m == 'alma_osc' else 0.62
            add(lambda P, a=a, b=b, x2=x2, ey=ey, eje=eje, w=ancho: sc.sd_caja(P, (a + b) / 2, [x2, ey, eje],
                np.array([w, 0.42, np.linalg.norm(b - a) / 2 + 0.25]), 0.2), m, 'capa')
        if bajo:
            a, b = ps[-2], ps[-1]; eje = (b - a) / np.linalg.norm(b - a); x2 = ex - eje * (ex @ eje); x2 /= np.linalg.norm(x2)
            add(lambda P, b=b, x2=x2, ey=np.cross(eje, x2), eje=eje, w=abs(paso) * 9.5 * 0.64: sc.sd_caja(P, b, [x2, ey, eje],
                np.array([w, 0.62, 0.95]), 0.2), bajo, 'bajo')


def cuello(add, mat, r=1.6, rx=4.5, ry=3.0, z=33.4, abierto=0.0, motas=None, dentro=None):
    add(lambda P: sc.sd_elipsoide(P, Z(0, -0.6, z - 0.1), np.array([rx, ry, 1.1 * E])), dentro or mat, 'cuello')
    n = 16
    for k in range(n):
        a = 2 * math.pi * k / n
        if math.cos(a) > 1.0 - abierto:
            continue
        c = Z(rx * math.sin(a), -0.6 + ry * math.cos(a), z - 0.9 * max(math.cos(a), 0.0))
        add(lambda P, c=c, r=r: sc.sd_elipsoide(P, c, np.array([r, r, r * 0.85 * E])), mat, 'cuello')
        if motas and k % 3 == 0:
            add(lambda P, c=c + np.array([0.75 * r * math.sin(a), 0.75 * r * math.cos(a), 0.3]): sc.sd_esfera(P, c, 0.6), motas, 'motas')


def broche(add, s):
    add(lambda P: sc.sd_elipsoide(P, Z(4.6 * s, 3.4, 32.4), np.array([1.35, 0.9, 1.3 * E])), 'oro_viejo', 'broche')
    add(lambda P: sc.sd_esfera(P, Z(4.6 * s, 4.3, 32.4), 0.62), 'alma', 'alma')


def cadena(add):
    for k in range(9):
        f = k / 8.0
        add(lambda P, c=Z(-4.2 + 8.4 * f, 4.0 + 0.7 * math.sin(math.pi * f), 32.0 - 2.2 * math.sin(math.pi * f)): sc.sd_esfera(P, c, 0.55), 'oro_viejo', 'broche')


def _roto(semilla, base, var):
    r = np.random.RandomState(semilla).rand(40)
    return lambda k: base + var * r[k]


def capa(tipo, pose):
    L = V.ancestral(pose, True)
    X = B.huesos(pose)

    def add(fn, mat, grupo='capa', hueso='torso'):
        L.append((fn, mat, grupo, 0.0, X[hueso], hueso))
    if tipo == 'A':
        tela(add, 'sudario', -82, 82, _roto(3, 5.5, 11.0), n=17)
        cuello(add, 'sudario', 1.75, dentro='sudario2')
        broche(add, 1); broche(add, -1); cadena(add)
    elif tipo == 'B':
        tela(add, 'sangre', -84, 84, lambda k: 2.4 + 0.5 * math.cos(k * 2.1), n=19, bajo='oro_viejo', vuelo=1.12)
        cuello(add, 'piel_rey', 1.95, 4.9, 3.3, 33.2, motas='pezuna', dentro='sangre2')
        broche(add, 1); broche(add, -1); cadena(add)
    elif tipo == 'C':
        # su IZQUIERDA (la mano sin baston, +x)
        tela(add, 'sangre', -18, 98, _roto(8, 7.0, 4.0), n=13, bajo='oro_viejo')
        s = -B.HACHA_LADO
        h = B.HOMBRO(s)
        for i, (r, dz) in enumerate(((3.3, 0.9), (3.0, -1.0), (2.6, -2.8))):
            add(lambda P, c=h + np.array([0.6 * s + 0.35 * i * s, 0.2, dz * E]), r=r: sc.sd_elipsoide(P, c, np.array([r, r * 1.02, 1.25 * E])),
                'oro_viejo' if i != 1 else 'hueso2', 'hombrera%d' % i)
        for k in range(11):      # la correa que cruza el pecho
            f = k / 10.0
            add(lambda P, c=Z(6.0 - 10.5 * f, 4.6 + 0.9 * math.sin(math.pi * f), 32.6 - 8.0 * f): sc.sd_esfera(P, c, 0.62), 'oro_viejo', 'broche')
    elif tipo == 'D':
        tela(add, 'sudario', -82, 82, _roto(5, 2.0, 8.0), n=17, llama=12.0, vuelo=1.1)
        cuello(add, 'sudario', 1.75, dentro='sudario2')
        broche(add, 1); broche(add, -1); cadena(add)
    return L


VERS = [('HOY (sin capa)', None), ('A  EL SUDARIO REAL', 'A'), ('B  MANTO DE REY', 'B'), ('C  MEDIA CAPA', 'C'), ('D  CAPA DE ALMAS', 'D')]
DIRS = (0, 1, 3, 4)


def main():
    import warnings; warnings.filterwarnings('ignore')
    from PIL import Image, ImageDraw, ImageFont
    import sdf_gpu
    pose = B.anim_idle(0.0); pose['hacha'] = 'ninguna'
    tr = [(MODELO, V.ancestral(pose, True) if t is None else capa(t, pose), d) for _n, t in VERS for d in DIRS]
    fotos = sdf_gpu.render_lote(tr[:4]) + sum((sdf_gpu.render_lote(tr[i:i + 4]) for i in range(4, len(tr), 4)), [])
    cajas = [f.getbbox() for f in fotos]
    c = (min(x[0] for x in cajas) - 3, min(x[1] for x in cajas) - 3, max(x[2] for x in cajas) + 3, max(x[3] for x in cajas) + 3)
    ESC = 3; cw, ch = (c[2] - c[0]) * ESC, (c[3] - c[1]) * ESC
    lam = Image.new('RGB', (cw * len(VERS) + 20, 90 + ch * len(DIRS)), (44, 42, 50)); dr = ImageDraw.Draw(lam)
    f1, f2 = ImageFont.truetype('arial.ttf', 30), ImageFont.truetype('arialbd.ttf', 24)
    dr.text((16, 8), 'REY INMORTAL: ¿QUÉ CAPA?  (El coronado, con su oro y su bastón)', fill=(240, 200, 110), font=f1)
    for i, f in enumerate(fotos):
        v, d = divmod(i, len(DIRS))
        if d == 0:
            dr.text((20 + v * cw, 52), VERS[v][0], fill=(235, 235, 240), font=f2)
        g = f.crop(c).resize((cw, ch), Image.NEAREST); lam.paste(g, (10 + v * cw, 85 + d * ch), g)
    sal = 'material/enemigos/minotauro_capas_versiones.png'; lam.save(sal); print(sal, lam.size)


if __name__ == '__main__':
    main()
