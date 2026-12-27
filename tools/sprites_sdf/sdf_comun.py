# ============================================================
#  sdf_comun.py -- EL MOTOR 3D de los enemigos (02/10/2026), sacado del Minotauro (minotauro_sdf.py, aprobado: ese no
#  se toca). Lo mismo que alli -- formas que se funden (smin), huesos rigidos, raymarching ortografico desde la camara
#  del juego (45 grados), tres tonos PLANOS por material y el contorno con lineas de dentro por salto de profundidad --
#  pero con lo de cada enemigo (escala, lienzo, materiales, grupos que se funden) en un Modelo.
#
#  Ejes del modelo: X a su izquierda/derecha, Y hacia DONDE MIRA, Z arriba. Unidades del modelo; 1 celda del juego =
#  1,15 unidades del mundo (SpriteLienzo.UNIDADES_POR_CELDA), asi que PPU = escala_visual / 1,15 celdas por unidad.
# ============================================================
import math, json, os, importlib
from concurrent.futures import ProcessPoolExecutor
import numpy as np
from PIL import Image

# --- CAMARA (la del juego: pantalla_y = y*cos - z*sin) ---
CAM = math.radians(45.0)
C, S = math.cos(CAM), math.sin(CAM)
R_ = np.array([1.0, 0.0, 0.0])
U_ = np.array([0.0, -C, S])          # arriba en pantalla
F_ = np.array([0.0, -S, -C])         # hacia dentro de la pantalla
DIR_VECS = [(0, 1), (0.7, 0.7), (1, 0), (0.7, -0.7), (0, -1), (-0.7, -0.7), (-1, 0), (-0.7, 0.7)]


# LA SONDA (05/11, el horno en la GPU): una pieza es una lambda y la GPU necesita sus numeros. Si se la llama con SONDA en vez
# de con puntos, cada primitiva devuelve QUE ES y con que parametros, sin calcular nada. Lo que hace otra cosa con P (restarle,
# indexarlo...) revienta con TypeError al usar la sonda, y esa pieza se evalua con numpy tal cual (ver sdf_gpu.leer_pieza).
class _Sonda:
    __array_ufunc__ = None

SONDA = _Sonda()


# --- PRIMITIVAS (P: N x 3) ---
def sd_esfera(P, c, r):
    if P is SONDA: return ('esfera', c, r)
    return np.linalg.norm(P - c, axis=1) - r

def sd_elipsoide(P, c, rad):
    if P is SONDA: return ('elipsoide', c, rad)
    q = (P - c) / rad
    k0 = np.linalg.norm(q, axis=1)
    k1 = np.linalg.norm(q / rad, axis=1)
    return k0 * (k0 - 1.0) / np.maximum(k1, 1e-6)

def sd_cono(P, a, b, ra, rb):
    """Capsula con radio que va de ra (en a) a rb (en b)."""
    if P is SONDA: return ('cono', a, b, ra, rb)
    pa = P - a; ba = b - a
    h = np.clip((pa @ ba) / max(ba @ ba, 1e-6), 0.0, 1.0)
    return np.linalg.norm(pa - np.outer(h, ba), axis=1) - (ra + (rb - ra) * h)

def sd_caja(P, c, ejes, medio, redondeo=0.2):
    """Caja orientada: 'ejes' = 3 vectores unitarios (filas), 'medio' = semilados."""
    if P is SONDA: return ('caja', c, ejes, medio, redondeo)
    q = (P - c) @ np.array(ejes).T
    d = np.abs(q) - (np.array(medio) - redondeo)
    return np.linalg.norm(np.maximum(d, 0.0), axis=1) + np.minimum(d.max(axis=1), 0.0) - redondeo

def sd_triangulo(P, a, b, c, grosor):
    """Una lamina triangular de 'grosor' (05/10, las membranas del chillon: un ala de murcielago es ancha en dos ejes
    y finisima en el tercero, y con bolas sale un churro)."""
    if P is SONDA: return ('triangulo', a, b, c, grosor)
    ba = b - a; pa = P - a; cb = c - b; pb = P - b; ac = a - c; pc = P - c
    nor = np.cross(ba, ac)
    lado = (np.sign(pa @ np.cross(ba, nor)) + np.sign(pb @ np.cross(cb, nor)) + np.sign(pc @ np.cross(ac, nor)))
    def seg(pq, q):
        h = np.clip((pq @ q) / max(q @ q, 1e-9), 0.0, 1.0)
        return np.sum((np.outer(h, q) - pq) ** 2, axis=1)
    fuera = np.minimum(np.minimum(seg(pa, ba), seg(pb, cb)), seg(pc, ac))
    dentro = (pa @ nor) ** 2 / max(nor @ nor, 1e-9)
    return np.sqrt(np.where(lado < 2.0, fuera, dentro)) - grosor

def sd_casquete(P, o, M, c, rad, h, curva):
    """Un ELIPSOIDE CORTADO por debajo por una cuenca (09/11, el sombrero y la campana del micónido; antes eran lambdas con
    np.maximum y la grafica no las leia: todo el fotograma a la CPU). En el marco q = (P - o) @ M, queda lo de encima de
    z = h + curva * (x^2 + y^2) (curva > 0: la panza sube hacia los bordes)."""
    if P is SONDA: return ('casquete', o, M, c, rad, h, curva)
    q = (P - o) @ M
    cap = sd_elipsoide(q, c, rad)
    return np.maximum(cap, -(q[:, 2] - h - curva * (q[:, 0] ** 2 + q[:, 1] ** 2)))


def sd_elipsoide_girado(P, c, M, rad):
    """Un ELIPSOIDE en su propio marco q = (P - c) @ M (12/11, los discos de las alas de la polilla: antes eran lambdas que la
    grafica no leia y el fotograma entero iba a la CPU). Para la grafica es un casquete SIN CUENCA (el corte, infinitamente
    abajo): la misma cuenta, ya enseñada."""
    if P is SONDA: return ('casquete', c, M, np.zeros(3), rad, -1e6, 0.0)
    return sd_elipsoide((P - c) @ M, np.zeros(3), rad)


def sd_toro_y(P, c, r, grosor, kz=1.0):
    """Un TORO alrededor del eje Y (12/11, los anillos del abdomen de la polilla): el aro de radio 'r' en el plano XZ, con la
    Z dividida por 'kz' (aplastado), y 'grosor' de tubo."""
    if P is SONDA: return ('toro', c, r, grosor, kz)
    return np.sqrt((np.sqrt((P[:, 0] - c[0]) ** 2 + ((P[:, 2] - c[2]) / kz) ** 2) - r) ** 2 + (P[:, 1] - c[1]) ** 2) - grosor


def smin(a, b, k):
    if k <= 0: return np.minimum(a, b)
    h = np.clip(0.5 + 0.5 * (b - a) / k, 0.0, 1.0)
    return b + (a - b) * h - k * h * (1.0 - h)


# --- HUESOS: transformaciones rigidas (M, t): p_mundo = M p_reposo + t ---
IDENT = (np.eye(3), np.zeros(3))

def rx(a):
    """Gira en el plano Y-Z: con 'a' positivo, lo que esta ENCIMA del pivote se va hacia DELANTE (+Y)."""
    c, s = math.cos(a), math.sin(a)
    return np.array([[1, 0, 0], [0, c, s], [0, -s, c]], dtype=float)

def ry(a):
    c, s = math.cos(a), math.sin(a)
    return np.array([[c, 0, s], [0, 1, 0], [-s, 0, c]], dtype=float)

def rz(a):
    c, s = math.cos(a), math.sin(a)
    return np.array([[c, -s, 0], [s, c, 0], [0, 0, 1]], dtype=float)

def sobre(pivote, M):
    return (M, pivote - M @ pivote)

def comp(X2, X1):
    """Primero X1, luego X2."""
    return (X2[0] @ X1[0], X2[0] @ X1[1] + X2[1])

def aplica(X, p):
    return X[0] @ p + X[1]


class Modelo:
    """Lo de cada enemigo. 'lienzo' (W, H) y 'pies' (x, y) en celdas: donde el juego espera el dibujo (los del generador
    viejo, para que lo coloque igual). 'mat' = {nombre: [sombra, base, luz]}; 'suaves' = los grupos que se funden por
    dentro (los demas se unen duro); 'brillan' = materiales que van siempre en su tono de luz (los ojos)."""
    def __init__(self, escala, lienzo, pies, mat, borde, suaves=('cuerpo',), brillan=('ojo',), estira=1.0,
                 salto_linea=2.6, salto_grupos=1.6, lejos=90.0, corta_suelo=False, especular=(), umbral_especular=0.86,
                 translucidos=(), alfa=0.7):
        self.ppu = escala / 1.15
        self.W, self.H = lienzo
        self.OX, self.OY = pies
        self.mat = mat
        self.nombres = list(mat.keys())
        self.borde = borde
        self.suaves = suaves
        self.brillan = brillan
        self.estira = estira
        self.salto_linea = salto_linea
        self.salto_grupos = salto_grupos
        self.lejos = lejos
        # Nada por debajo del suelo (z < 0): lo que se hunde (el golem que se derrumba) queda cortado a ras.
        self.corta_suelo = corta_suelo
        # BRILLO ESPECULAR (05/10, el gel de los slimes): los materiales de 'especular' llevan un CUARTO tono, el del
        # reflejo, que se pone donde la superficie mira de lleno a la luz (la luz esta fija en pantalla, asi que el
        # brillo cae siempre arriba a la izquierda, como en el viejo). Los demas no cambian.
        self.especular = especular
        self.umbral_especular = umbral_especular
        # TRANSLUCIDOS (05/10, el gel de los slimes: "estan hechos de baba y se ve un poco a traves"): esos materiales se
        # pintan con opacidad 'alfa' y DEJAN VER lo opaco que tengan detras (los ojos, a traves del cuerpo, de espaldas)
        # y el suelo. El contorno se queda opaco: la silueta se tiene que seguir leyendo.
        self.translucidos = translucidos
        self.alfa = alfa


class Piezas(list):
    """La lista de piezas, y ademas las SOMBRAS del suelo: [(x, y, rx, ry, alfa)] en el modelo (z = 0)."""
    sombras = ()


class Escena:
    """Lista de piezas: add(fn, material, k, grupo, hueso). Las de un grupo de 'suaves' se FUNDEN con su k.
    sombra(x, y, rx, ry): una mancha oscura en el SUELO (05/10, los que vuelan: el chillon y la polilla). Los demas no la
    llevan; en uno que vuela, la separacion entre el cuerpo y su sombra es lo unico que se lee como altura."""
    def __init__(self, huesos):
        self.X = huesos
        self.L = Piezas()
        self.L.sombras = []

    def sombra(self, x, y, rx, ry, alfa=0.26):
        # (16/11, memoria sombras-fuera-del-sprite) LA SOMBRA YA NO SE HORNEA: la pinta el juego (SombraSuelo) en el punto
        # del suelo de la hoja ('pies' de hojas.json). Solo en las LAMINAS de diseño, para leer la altura: SDF_SOMBRA=1.
        if os.environ.get('SDF_SOMBRA') == '1':
            self.L.sombras.append((x, y, rx, ry, alfa))

    def add(self, fn, mat, k=0.0, grupo='cuerpo', hueso='raiz'):
        self.L.append((fn, mat, grupo, k, self.X.get(hueso, IDENT), hueso))


def evalua(mo, P, L, con_grupo=False):
    acc = {}; mat = {}; mat_d = {}
    dur = np.full(len(P), 1e9); dur_mat = np.zeros(len(P), dtype=int); dur_g = np.zeros(len(P), dtype=int)
    gid = {g: i for i, g in enumerate(mo.suaves)}
    cache = {}
    otros = {}
    for fn, m, g, k, Xh, nh in L:
        if nh not in cache:
            # Al reposo: p_reposo = M^-1 (p - t). Con la TRASPUESTA solo valia para giros: un hueso que ESCALA (la rata
            # que se estira, el slime que se aplasta) salia al reves (05/10).
            cache[nh] = (P - Xh[1]) @ np.linalg.inv(Xh[0]).T
        d = fn(cache[nh])
        mi = mo.nombres.index(m)
        if g in gid:
            if g not in acc:
                acc[g] = d; mat[g] = np.full(len(P), mi); mat_d[g] = d
            else:
                acc[g] = smin(acc[g], d, k)
                mejor = d < mat_d[g]
                mat[g] = np.where(mejor, mi, mat[g]); mat_d[g] = np.where(mejor, d, mat_d[g])
        else:
            if g not in otros: otros[g] = len(mo.suaves) + len(otros)
            mejor = d < dur
            dur_mat = np.where(mejor, mi, dur_mat); dur_g = np.where(mejor, otros[g], dur_g); dur = np.minimum(dur, d)
    dist = dur; mats = dur_mat; grp = dur_g
    for g, dg in acc.items():
        mejor = dg < dist
        dist = np.where(mejor, dg, dist); mats = np.where(mejor, mat[g], mats); grp = np.where(mejor, gid[g], grp)
    if mo.corta_suelo:
        dist = np.maximum(dist, -P[:, 2])
    if con_grupo:
        return dist, mats, grp
    return dist, mats


def giro_de(dir_i):
    v = DIR_VECS[dir_i]
    ang = math.atan2(v[1], v[0]) - math.atan2(1, 0)
    return math.cos(-ang), math.sin(-ang)


def origenes(mo):
    """De donde sale el rayo de cada pixel (en filas). Igual para todas las direcciones: lo que gira es el bicho."""
    jj, ii = np.mgrid[0:mo.H, 0:mo.W]
    u = (ii.ravel() + 0.5 - mo.OX) / mo.ppu
    vv = (mo.OY - (jj.ravel() + 0.5)) / mo.ppu
    return np.outer(u, R_) + np.outer(vv, U_) - F_ * mo.lejos


def _a_local(P, ca, sa):
    x = P[:, 0] * ca - P[:, 1] * sa; y = P[:, 0] * sa + P[:, 1] * ca
    return np.stack([x, y, P[:, 2]], axis=1)


def render(mo, L, dir_i):
    """Pinta la escena 'L' mirando hacia la direccion 'dir_i' (0 = S, a camara)."""
    ca, sa = giro_de(dir_i)
    O = origenes(mo)
    a_local = lambda P: _a_local(P, ca, sa)
    t = np.zeros(len(O)); vivo = np.ones(len(O), dtype=bool); toca = np.zeros(len(O), dtype=bool)
    for _ in range(160):
        idx = np.where(vivo)[0]
        if len(idx) == 0: break
        P = a_local(O[idx] + np.outer(t[idx], F_))
        d, _m = evalua(mo, P, L)
        hit = d < 0.02
        toca[idx[hit]] = True; vivo[idx[hit]] = False
        t[idx[~hit]] += np.maximum(d[~hit] * 0.8, 0.02)
        vivo &= ~(t > mo.lejos * 2.1)
    hi = np.where(toca)[0]
    if len(hi) == 0:
        return pintar(mo, L, dir_i, t, hi, None, None, None, None)
    P = a_local(O[hi] + np.outer(t[hi], F_))
    _d, mats, grupos = evalua(mo, P, L, True)
    e = 0.05
    n = np.zeros_like(P)
    for a in range(3):
        dv = np.zeros(3); dv[a] = e
        n[:, a] = evalua(mo, P + dv, L)[0] - evalua(mo, P - dv, L)[0]
    n /= np.maximum(np.linalg.norm(n, axis=1, keepdims=True), 1e-6)
    ao = np.clip(evalua(mo, P + n * 1.2, L)[0] / 1.2, 0, 1)
    return pintar(mo, L, dir_i, t, hi, mats, grupos, n, ao)


CAPTURA = None   # (26/12) si es una lista, pintar() deja en ella el material de cada pixel


def pintar(mo, L, dir_i, t, hi, mats, grupos, n, ao, sub=None):
    """De lo que han dado los rayos (t = recorrido de cada uno; hi = los que tocan, y de esos su material, grupo, normal y
    oclusion) a la imagen. Lo usan el motor en CPU y el de la GPU: el dibujo sale de AQUI en los dos. 'sub' es quien pinta
    la escena de detras del gel (por defecto render; la GPU la trae ya calculada)."""
    W, H = mo.W, mo.H
    ca, sa = giro_de(dir_i)
    sub = sub or render
    img = np.zeros((H * W, 4))
    # LA SOMBRA DEL SUELO: donde el rayo corta z = 0, si cae dentro de alguna mancha (y no hay cuerpo delante).
    sombra = np.zeros(H * W)
    for (sx, sy, srx, sry, sa_) in getattr(L, 'sombras', ()):
        O = origenes(mo)
        Ps = _a_local(O + np.outer(-O[:, 2] / F_[2], F_), ca, sa)
        dentro = ((Ps[:, 0] - sx) / srx) ** 2 + ((Ps[:, 1] - sy) / sry) ** 2 <= 1.0
        sombra = np.where(dentro, np.maximum(sombra, sa_), sombra)
    if len(hi) == 0:
        img[:, 3] = sombra
        return Image.fromarray((img.reshape(H, W, 4) * 255).astype(np.uint8), 'RGBA')
    # La luz, FIJA EN PANTALLA (arriba a la izquierda y algo de delante): se gira con el bicho al reves.
    luz_mundo = np.array([-0.75, 0.35, 0.6]); luz_mundo /= np.linalg.norm(luz_mundo)
    lx = luz_mundo[0] * ca - luz_mundo[1] * sa; ly = luz_mundo[0] * sa + luz_mundo[1] * ca
    ndl = n @ np.array([lx, ly, luz_mundo[2]])
    # PLANO, como los demas enemigos: casi todo en el tono BASE; la LUZ solo en lo que mira hacia arriba y la SOMBRA en
    # lo que da la espalda a la luz y en los huecos hondos.
    arriba = n[:, 2]
    banda = np.where(arriba > 0.72, 2, np.where(ndl < -0.12, 0, 1))
    banda = np.where(ao < 0.3, 0, banda)
    for i, nom in enumerate(mo.nombres):
        sel = mats == i
        bb = np.full(sel.sum(), 2) if nom in mo.brillan else banda[sel]
        if nom in mo.especular:
            bb = np.where(ndl[sel] > mo.umbral_especular, 3, bb)
        img[hi[sel], :3] = np.array(mo.mat[nom])[bb]
    img[hi, 3] = 1.0
    prof = np.full(H * W, np.inf); prof[hi] = t[hi]
    matmap = np.full(H * W, -1); matmap[hi] = mats
    grpmap = np.full(H * W, -1); grpmap[hi] = grupos; grpmap = grpmap.reshape(H, W)
    img = img.reshape(H, W, 4); prof = prof.reshape(H, W); matmap = matmap.reshape(H, W)
    if CAPTURA is not None: CAPTURA.append((matmap.copy(), prof.copy()))   # (26/12) el horno por capas (personaje_horno_capas.py)
    brilla = np.isin(matmap, [mo.nombres.index(b) for b in mo.brillan if b in mo.nombres])
    sal = img.copy()
    opaco = img[:, :, 3] > 0
    ns = len(mo.suaves)
    lineas = np.zeros_like(opaco)
    # HILOS DE LUZ (03/11, la araña tormentosa): un tubo de 1-2 px es todo contorno y salia negro. Estos materiales no llevan.
    sin_borde = np.isin(matmap, [mo.nombres.index(b) for b in getattr(mo, 'sin_borde', ()) if b in mo.nombres])
    # CONTORNO SIEMPRE (21/12, la espada del personaje: pegada al brazo se fundia con el): estos materiales llevan linea en
    # cuanto tienen detras otra pieza, por poco que sobresalgan; menos contra los de 'contorno_salvo' (su propio mango).
    indices = lambda que: [mo.nombres.index(b) for b in getattr(mo, que, ()) if b in mo.nombres]
    siempre, salvo = np.isin(matmap, indices('contorno_siempre')), indices('contorno_salvo')
    # CONTORNO QUE RODEA (21/12, la vaina: "tiene que tener las lineas bien marcadas siempre"): ademas, lo que tenga una de
    # estas piezas DETRAS (la pierna que la tapa) lleva linea en ese canto. Vacio en todos los demas.
    rodea = indices('contorno_rodea')
    # Lo que se ve A TRAVES del gel va sin contorno: los ojos pequeños, vistos de espaldas, eran todo linea oscura.
    for dx, dy in (() if getattr(mo, 'sin_lineas', False) else ((1, 0), (-1, 0), (0, 1), (0, -1))):
        vec_op = np.zeros_like(opaco); vec_pr = np.full_like(prof, np.inf)
        ys = slice(max(0, dy), H + min(0, dy)); yd = slice(max(0, -dy), H + min(0, -dy))
        xs = slice(max(0, dx), W + min(0, dx)); xd = slice(max(0, -dx), W + min(0, -dx))
        vec_op[yd, xd] = opaco[ys, xs]; vec_pr[yd, xd] = prof[ys, xs]
        vec_g = np.full_like(grpmap, -1); vec_g[yd, xd] = grpmap[ys, xs]
        cruza = (vec_g != grpmap) & (grpmap < ns) & (vec_g >= 0) & (vec_g < ns) & (vec_pr - prof > mo.salto_grupos)
        borde = opaco & ~sin_borde & (~vec_op | ((~brilla) & (vec_pr - prof > mo.salto_linea)) | cruza)
        if siempre.any():
            vec_m = np.full_like(matmap, -1); vec_m[yd, xd] = matmap[ys, xs]
            borde = borde | (siempre & vec_op & (vec_g != grpmap) & ~np.isin(vec_m, salvo) & (vec_pr > prof))
        if rodea:
            vec_m = np.full_like(matmap, -1); vec_m[yd, xd] = matmap[ys, xs]
            borde = borde | (opaco & np.isin(vec_m, rodea) & (vec_g != grpmap) & ~np.isin(matmap, salvo) & (vec_pr > prof))
        sal[borde, :3] = mo.borde
        lineas = lineas | borde
    if sombra.any():
        sm = sombra.reshape(H, W) * (~opaco)
        sal[:, :, 3] = np.where(opaco, sal[:, :, 3], sm)
    if mo.translucidos:
        # LO OPACO DE DETRAS: la misma escena sin las piezas translucidas, y se mezcla bajo el gel.
        idx_t = [mo.nombres.index(m) for m in mo.translucidos if m in mo.nombres]
        gel = np.isin(matmap, idx_t) & ~lineas
        L_op = [x for x in L if x[1] not in mo.translucidos]
        if L_op:
            import copy
            mo2 = copy.copy(mo); mo2.translucidos = (); mo2.sin_lineas = True
            detras = np.asarray(sub(mo2, L_op, dir_i)).astype(float) / 255.0
        else:
            detras = np.zeros((H, W, 4))
        ad = detras[:, :, 3]
        # Lo que va DENTRO del gel (los ojos) se ve mas que el suelo de detras: esta pegado a la piel, no al fondo.
        a = np.where(ad > 0, getattr(mo, 'alfa_dentro', mo.alfa), mo.alfa)
        # LO QUE BRILLA DENTRO (05/10, los cristales del slime mutante): el gel apenas lo tapa. Mezclado al 42 % con el
        # gel salia GRIS (el cian y el rojo se anulan). Solo donde ESO es lo que se ve detras: se compara con una pasada
        # de solo esas piezas, y si coincide con 'detras', es que no hay otra cosa por delante (un nucleo).
        claros = getattr(mo, 'claros_dentro', ())
        L_cl = [x for x in L_op if x[1] in claros] if L_op else []
        if L_cl:
            solo = np.asarray(sub(mo2, L_cl, dir_i)).astype(float) / 255.0
            es_claro = (solo[:, :, 3] > 0) & (np.abs(solo[:, :, :3] - detras[:, :, :3]).sum(axis=2) < 0.02)
            a = np.where(es_claro, getattr(mo, 'alfa_claro', 0.15), a)
        # (13/11, los tentaculos del Ojo de la tormenta) UNA OPACIDAD POR MATERIAL: {material: alfa} para los translucidos que
        # no van con la del modelo (menos transparentes que la carne). Sin 'alfa_mat', todo como antes.
        for m_a, al_a in getattr(mo, 'alfa_mat', {}).items():
            if m_a in mo.nombres:
                a = np.where(matmap == mo.nombres.index(m_a), al_a, a)
        fuera = a + (1.0 - a) * ad
        for ch in range(3):
            mezcla = (sal[:, :, ch] * a + detras[:, :, ch] * ad * (1.0 - a)) / np.maximum(fuera, 1e-6)
            sal[:, :, ch] = np.where(gel, mezcla, sal[:, :, ch])
        sal[:, :, 3] = np.where(gel, fuera, sal[:, :, 3])
    return Image.fromarray((np.clip(sal, 0, 1) * 255).astype(np.uint8), 'RGBA')


def a_pantalla(mo, p, dir_i):
    """Donde cae en el lienzo del sprite (pixel x, y) un punto del modelo, mirando hacia 'dir_i'. Lo inverso del render."""
    ca, sa = giro_de(dir_i)
    w = np.array([p[0] * ca + p[1] * sa, -p[0] * sa + p[1] * ca, p[2]])
    return (float(w @ R_) * mo.ppu + mo.OX - 0.5, mo.OY - float(w @ U_) * mo.ppu - 0.5)


def punta_de(mo, L, dir_i, grupo, mat):
    """LA PUNTA DE UN ARMA (05/11, el jefe: "de donde cojones has puesto el efecto del corte"): de las piezas de 'grupo' y
    'mat', el extremo mas lejano de donde empieza; en pixeles del lienzo. Los efectos siguen ESTO, no un sitio inventado."""
    pts = []
    for fn, m, g, k, X, nh in L:
        if g != grupo or m.split('>')[0] != mat:
            continue
        r = fn(SONDA)
        if not isinstance(r, tuple) or r[0] not in ('cono', 'esfera', 'elipsoide'):
            continue
        for q in ((r[1], r[2]) if r[0] == 'cono' else (r[1],)):
            pts.append(X[0] @ np.asarray(q, dtype=float) + X[1])
    if not pts:
        return None
    lejos = max(pts, key=lambda q: float(np.linalg.norm(q - pts[0])))
    return a_pantalla(mo, lejos, dir_i)


def puntas_armas(escena_fn, modelo, anims, grupos, mat, sub=4):
    """La punta de cada arma en cada direccion, cada 1/sub de fotograma (la estela de un corte sale CURVA, no a tramos):
    {'anim|dir|fotograma|grupo': (x, y)} en pixeles del lienzo; 'fotograma' con dos decimales (2.25 = entre el 2 y el 3)."""
    sal = {}
    for nm, (n, _fps, loop, dirs, fn) in anims.items():
        for d in range(min(dirs, 5)):
            for k in range((n - 1) * sub + 1 if not loop else n * sub):
                fr = k / sub
                t = fr / n if loop else (fr / (n - 1) if n > 1 else 0.0)
                L = escena_fn(fn(t))
                for g in grupos:
                    q = punta_de(modelo, L, d, g, mat)
                    if q:
                        sal['%s|%d|%.2f|%s' % (nm, d, fr, g)] = q
    return sal


def vistas_lado_a_lado(fotos_nuevas, nombre_viejo, salida, escala=4, anim='idle'):
    """Arriba el horneado VIEJO (assets/sprites/enemigos/<nombre_viejo>.json), abajo el NUEVO, las 5 direcciones."""
    d = json.load(open('assets/sprites/enemigos/%s.json' % nombre_viejo))
    im = Image.open('assets/sprites/enemigos/%s.png' % nombre_viejo).convert('RGBA')
    Wv, Hv = d['w'], d['h']
    viejas = []
    for k in range(5):
        a = [x for x in d['anims'] if x['n'] == '%s_%d' % (anim, k)][0]
        x, y, w, h, ox, oy = a['f'][0]
        c = Image.new('RGBA', (Wv, Hv), (0, 0, 0, 0)); c.paste(im.crop((x, y, x + w, y + h)), (ox, oy)); viejas.append(c)
    Wn, Hn = fotos_nuevas[0].size
    Wc, Hc = max(Wv, Wn), max(Hv, Hn)
    v = Image.new('RGB', (Wc * 5, Hc * 2), (40, 42, 50))
    for i in range(5):
        v.paste(viejas[i], (i * Wc + (Wc - Wv) // 2, (Hc - Hv) // 2), viejas[i])
        v.paste(fotos_nuevas[i], (i * Wc + (Wc - Wn) // 2, Hc + (Hc - Hn) // 2), fotos_nuevas[i])
    v = v.resize((v.width * escala, v.height * escala), Image.NEAREST)
    v.save(salida)
    return salida


# ------------------------------------------------------------
#  HORNEAR: hojas (filas = direcciones, columnas = fotogramas) + hojas.json + vistas para mirarlas
# ------------------------------------------------------------
# El modulo del enemigo tiene MODELO, escena(pose) y ANIMS = {nombre: (fotogramas, fps, loop, dirs, fn t -> pose)}.
# EL MODELO DE UNA POSE (12/11, la evolucion de la polilla: crece y cambia de color fotograma a fotograma): si el modulo
# tiene modelo_de(pose), ese; si no, su MODELO de siempre. Mismo lienzo para todos (la hoja es una).
def modelo_de(mod, pose):
    # (16/11) OJO: los hornos que hacen 'from sdf_comun import *' se traen ESTA funcion con el mismo nombre; esa no es
    # la suya (pedia la pose sola y reventaba el chillon y las polillas base). Solo vale un modelo_de(pose) PROPIO.
    f = getattr(mod, 'modelo_de', None)
    return f(pose) if f is not None and f is not modelo_de else mod.MODELO


# ¿Lleva parpados ESTA animacion? (16/11) PARPADOS los activa y ANIMS_PARPADO, si el horno la tiene, dice en cuales: la
# Polilla insomne solo en idle y walk. Sin esa lista el horno los hacia en TODAS (82 min en vez de ~15, y 54 hojas de mas).
def lleva_parpados(mod, nombre):
    if not getattr(mod, 'PARPADOS', False):
        return False
    solo = getattr(mod, 'ANIMS_PARPADO', None)
    return solo is None or nombre in solo


def _trabajo(args):
    modname, nombre, d, i = args
    mod = importlib.import_module(modname)
    n, fps, loop, dirs, fn = mod.ANIMS[nombre]
    t = i / n if loop else (i / (n - 1) if n > 1 else 0.0)
    # 'escena_dir' (05/10, el latigo del miconido): la escena que depende de hacia donde se mira (que brazo da a camara).
    pose = fn(t)
    L = mod.escena_dir(pose, d) if hasattr(mod, 'escena_dir') else mod.escena(pose)
    im = render(modelo_de(mod, pose), L, d)
    # LOS PARPADOS (05/10, los slimes: "que parpadeen y que no sea una vez por repeticion de la animacion"): la misma pose
    # con los ojos CERRADOS, y se guarda SOLO lo que cambia. El juego lo pone encima a ratos, a su aire.
    # (06/10, el de MIL OJOS: "cada ojo parpadea por su cuenta"): con GRUPOS_PARPADO > 1, una hoja por grupo de ojos.
    par = None
    if lleva_parpados(mod, nombre):
        par = []
        grupos = getattr(mod, 'GRUPOS_PARPADO', 1)
        a = np.asarray(im).astype(int)
        for g in range(1, grupos + 1):
            cerr = render(modelo_de(mod, pose), mod.escena(dict(pose, cerrados=True if grupos == 1 else g)), d)
            b = np.asarray(cerr).astype(int)
            cambia = (np.abs(a - b).max(axis=2) > 2) & (b[:, :, 3] > 0)
            o = np.zeros_like(b); o[cambia] = b[cambia]
            par.append(Image.fromarray(o.astype(np.uint8), 'RGBA'))
    return (nombre, d, i, im, par)


def _prioridad_baja():
    if os.name == 'nt':
        import ctypes
        BELOW_NORMAL_PRIORITY_CLASS = 0x4000
        # (con sus tipos: sin ellos, en 64 bits el identificador del proceso se corta y no hace nada, sin dar error)
        k32 = ctypes.WinDLL('kernel32')
        k32.GetCurrentProcess.restype = ctypes.c_void_p
        k32.SetPriorityClass.argtypes = (ctypes.c_void_p, ctypes.c_uint32)
        k32.SetPriorityClass(k32.GetCurrentProcess(), BELOW_NORMAL_PRIORITY_CLASS)
    else:
        os.nice(10)


def hornear(modname, nombres, salida, vistas):
    mod = importlib.import_module(modname)
    W, H = mod.MODELO.W, mod.MODELO.H
    os.makedirs(salida, exist_ok=True); os.makedirs(vistas, exist_ok=True)
    # PROCESOS=n: menos a la vez cuando va justa la RAM (cada uno carga el modelo entero).
    # (04/11, el jefe: "al tener la cpu completa no podia ni usar google") Por defecto deja 4 nucleos libres, y todos con la
    # prioridad baja: lo que este usando el pasa siempre por delante.
    # (05/11, el jefe: "todo siempre con grafica") EN LA GRAFICA (sdf_gpu.py): la segadora, 195 s -> 17 s.
    # (09/11, el jefe: "nos quedamos siempre con hibrido... nunca colocamos sola la cpu") SIEMPRE HIBRIDO: la grafica con sus
    # lotes y la CPU ayudando por el final (y haciendo las piezas que la grafica no sabe leer). Medido con 64 fotogramas del
    # Aventurero florecido: CPU sola 140,1 s, grafica sola 35,0, hibrido 30,7. Si un bicho futuro va lento, se ajusta el
    # hibrido (o se enseña a la grafica su pieza, como el 'casquete'); la CPU sola NO es una opcion: sin NVIDIA, se para.
    procesos = int(os.environ.get('PROCESOS', 0)) or max(1, (os.cpu_count() or 2) - 4)
    try:
        import torch
        gpu = torch.cuda.is_available()
    except ImportError:
        gpu = False
    if not gpu:
        raise SystemExit('horno: no encuentro la grafica NVIDIA (PyTorch con CUDA). El horno va siempre en hibrido: '
                         'no se hornea con la CPU sola.')
    import sdf_gpu
    print('horno: hibrido, %s + %d procesos' % (torch.cuda.get_device_name(0), procesos))
    # (05/11: con multiprocessing.Pool, si moria un proceso se quedaba esperando para siempre sin decir nada; asi da error.)
    with ProcessPoolExecutor(procesos, initializer=_prioridad_baja) as pool:
        hechos = sdf_gpu.hechos_de(modname, mod, nombres, pool, procesos, True)
    meta_path = salida + 'hojas.json'
    meta = json.load(open(meta_path)) if os.path.exists(meta_path) else {}
    meta['lienzo'] = [W, H]
    # (16/11) EL PUNTO DEL SUELO: la sombra ya no va en el dibujo, la pinta el juego (SombraSuelo) aqui.
    meta['pies'] = [mod.MODELO.OX, mod.MODELO.OY]
    meta.setdefault('anims', {})
    for nm in nombres:
        n, fps, loop, dirs, fn = mod.ANIMS[nm]
        hoja = Image.new('RGBA', (W * n, H * dirs), (0, 0, 0, 0))
        grupos = getattr(mod, 'GRUPOS_PARPADO', 1)
        hojas_p = [Image.new('RGBA', (W * n, H * dirs), (0, 0, 0, 0)) for _ in range(grupos)]
        hay_p = False
        for (a, d, i, im, par) in hechos:
            if a == nm:
                hoja.paste(im, (i * W, d * H))
                if par is not None:
                    for g, pg in enumerate(par):
                        hojas_p[g].paste(pg, (i * W, d * H))
                    hay_p = True
        hoja.save(salida + nm + '.png')
        if hay_p:
            for g, hp in enumerate(hojas_p):
                hp.save(salida + nm + ('_parpado.png' if g == 0 else '_parpado%d.png' % (g + 1)))
        meta['anims'][nm] = {'fotogramas': n, 'fps': fps, 'loop': loop, 'dirs': dirs, 'parpado': hay_p,
                             'grupos_parpado': grupos if hay_p else 0}
        filas = min(dirs, 5)
        vista = Image.new('RGB', (W * n, H * filas), (40, 42, 50))
        recorte = hoja.crop((0, 0, W * n, H * filas))
        vista.paste(recorte, (0, 0), recorte)
        vista = vista.resize((vista.width * 2, vista.height * 2), Image.NEAREST)
        vista.save(vistas + modname + '_' + nm + '.png')
        print(nm, 'ok')
    # (09/11) newline: en Windows python escribe CRLF y el json salia "cambiado" en cada horneado sin cambiar nada.
    with open(meta_path, 'w', newline='\n') as f:
        json.dump(meta, f, indent=1)


def tramos(t, claves):
    """Interpolacion suave entre claves [(t, valor), ...] ordenadas (fuera, el extremo)."""
    if t <= claves[0][0]: return claves[0][1]
    for (t0, v0), (t1, v1) in zip(claves, claves[1:]):
        if t <= t1:
            u = (t - t0) / max(t1 - t0, 1e-6)
            u = u * u * (3 - 2 * u)
            return v0 + (v1 - v0) * u
    return claves[-1][1]


def mover(v):
    return (np.eye(3), np.array(v, dtype=float))
