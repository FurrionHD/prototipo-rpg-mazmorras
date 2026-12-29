# ============================================================
#  personaje_cara_torcida.py -- LOS OJOS Y LA BOCA SIGUEN LA CARA AL GIRAR (21/12, el jefe: "sigues haciendo la boca
#  recta y por la perspectiva deberia ser diagonal, no recta horizontal"). Los dibujos son los mismos sellos de
#  personaje_cara.py, pero cada COLUMNA se coloca en su punto de la piel (personaje_cabeza.superficie) y de ahi a la
#  pantalla: de lado el dibujo se estrecha y SUBE hacia el lado que se aleja, en escalones de un pixel limpios. Lo que
#  da la espalda a la camara no se pinta, y tampoco lo que tapa el pelo (solo se pinta sobre piel).
# ============================================================
import numpy as np
from PIL import Image
from sdf_comun import a_pantalla, aplica, giro_de, F_
import personaje_cabeza as cabeza
import personaje_cara as cara

OJO = (1.2, 18.0)     # x (a cada lado) y z en la cabeza
OJO_CERCA, OJO_LEJOS, OJO_PERFIL = 1.75, 0.75, 2.2
BOCA = (0.0, 16.4)
BOCA_LADO = (0.3, 16.3)   # de 3/4, un poco hacia el lado que se ve: en el centro justo quedaba en el canto
ESPALDAS = (3, 4, 5)


def _piel(px, mo):
    tonos = np.array([[int(c * 255) for c in t] for t in mo.mat['piel']])
    dif = np.abs(px[:, :, None, :3].astype(int) - tonos[None, None]).max(3).min(2)
    return (px[:, :, 3] > 0) & (dif <= 3)


# Lo que sube cada columna hacia el lado que se aleja, de 3/4 (la camara a 45 grados: 0,7 por pixel)
SUBE_OJO = 0.7
# Los largos y finos, con la diagonal entera parecian una cicatriz: UN SOLO escalon, a la mitad.
SUAVES = ('serios', 'cansados')


# LOS QUE SE DESHACEN AL TORCERLOS (formas de 3 x 3): su dibujo de 3/4, a mano, mirando a SE: (el de cerca, el del fondo).
DE_LADO = {
    'felices': ([".II", "I..", "I.."], [".I", "I."]),
    'enfadados': (["L..", "ILL", "II."], [".L", "LI", "II"]),
    'tristes': (["..L", ".LI", "LII"], ["L.", "IL", "II"]),
    'fieros': (["LL..", ".LLL", ".IH."], [".L", "LL", "HI"]),
    'estrellas': ([".H.", "HIH", ".H."], [".H", "HI", ".H"]),
    'corazones': (["T.T", "TTT", ".T."], [".T", "TT", "T."]),
}
# DE PERFIL (el jefe: "de lado del todo no se deberian ver los ojos enteros"): el ojo se ve DE CANTO, una sola columna,
# pestaña y color. Los que son una raya (cerrados, sonrientes) quedan en una rayita.
PERFIL = {'linea': ["LI"], 'dormidos': ["LL"], 'felices': ["II"], 'corazones': ["T", "T"]}


def _canto(ojos):
    if ojos in PERFIL:
        return PERFIL[ojos]
    d = cara.OJOS[ojos]
    todo = ''.join(d)
    if 'I' not in todo:
        return ["L", "L"]
    # la pestaña SIEMPRE arriba y el color debajo; los grandes (4 de ancho y 3 de alto), un pixel mas altos
    return (["L"] if 'L' in todo else ["H"]) + ["I"] * (2 if len(d[0]) > 3 and len(d) > 2 else 1)


def _ventana(dibujo, n):
    """Las n columnas seguidas que mejor cuentan el ojo cuando se estrecha: las que mas color llevan (si se cogian las de
    los extremos quedaba solo la raya negra, sin iris)."""
    w = len(dibujo[0])
    vale = lambda i: sum({'I': 3, 'P': 3, 'T': 3, 'H': 2, 'W': 1, 'L': 1}.get(f[i], 0) for f in dibujo)
    return max(range(w - n + 1), key=lambda a: (sum(vale(i) for i in range(a, a + n)), -abs(a - (w - n) / 2.0)))


def _rasgo(px, piel, mo, Xc, dir_i, dibujo, x0, z0, col, ojo=False, a_mano=False, suave=False, ve_desde=0.12, sitio=None):
    ca, sa = giro_de(dir_i)
    ancho, alto = len(dibujo[0]), len(dibujo)
    pts = []
    for i in range(ancho):
        p, n = cabeza.superficie(x0 + (i - (ancho - 1) / 2.0) / mo.ppu, z0)
        m = Xc[0] @ n
        m = np.array((m[0] * ca + m[1] * sa, -m[0] * sa + m[1] * ca, m[2]))   # la normal, vista desde la camara
        sx, sy = a_pantalla(mo, aplica(Xc, p), dir_i)
        pts.append((sx, sy, -float(m @ F_)))
    ve = [i for i in range(ancho) if pts[i][2] > ve_desde]
    if not ve:
        return
    xs = np.array([pts[i][0] for i in ve]); ys = np.array([pts[i][1] for i in ve])
    o = np.argsort(xs); xs, ys, ve = xs[o], ys[o], np.array(ve)[o]
    # de pantalla a dibujo: tantas columnas como ocupa de verdad, cada una con la del dibujo que le toca
    medio = (xs[0] + xs[-1]) / 2.0
    n = max(1, int(round(xs[-1] - xs[0] + 1)))
    if ojo:
        n = ancho if a_mano else min(ancho, max(n, 2))   # un ojo nunca queda en una sola columna
        desde = _ventana(dibujo, n)
    izq = int(round(medio - n / 2.0))
    # los OJOS nunca pegados al borde: por el lado que se va queda al menos un pixel de piel
    fuera = {1: 1, 2: 1, 6: -1, 7: -1}.get(dir_i, 0)
    fila = int(round(ys.mean()))
    if ojo and fuera and 0 <= fila < px.shape[0] and piel[fila].any():
        cols = np.where(piel[fila])[0]
        izq = min(izq, int(cols.max()) - n) if fuera > 0 else max(izq, int(cols.min()) + 1)
    if sitio is not None:
        izq = sitio[0]
    for k in range(n):
        x = izq + k
        u = xs[0] + (xs[-1] - xs[0]) * (k / (n - 1.0) if n > 1 else 0.5)
        if ojo:
            # EL OJO: entero y en DIAGONAL (el jefe: "los ojos tambien en perspectiva"), en escalones parejos desde su centro.
            i = desde + k
            sube = 0
            if dir_i == 1 and not a_mano:
                # el del fondo, estrechado a dos columnas, tambien con su escalon; los que YA son de dos (chibi) van rectos
                sube = int(k >= n / 2.0) if suave else k if n == 2 and ancho > 2 else int(round(SUBE_OJO * (k - (n - 1) / 2.0)))
            y0 = (int(round(ys.mean() - alto / 2.0)) if sitio is None else sitio[1]) - sube
        else:
            i = int(ve[np.argmin(np.abs(xs - u))])
            y0 = int(round(np.interp(u, xs, ys) - alto / 2.0))
        for j in range(alto):
            ch, y = dibujo[j][i], y0 + j
            if ch in col and 0 <= x < px.shape[1] and 0 <= y < px.shape[0] and piel[y, x]:
                px[y, x, :3] = [int(c * 255) for c in col[ch]]


def _pareja(mo, Xc, ancho, alto):
    """DE FRENTE los dos ojos van en PAREJA: a la distancia de siempre y a la misma altura (el jefe: "le da una embolia en el ojo y
    se le desplaza"): redondeados cada uno por su lado, con la cabeza un pelo ladeada uno se iba y el otro bajaba."""
    c = [a_pantalla(mo, aplica(Xc, cabeza.superficie(s * OJO[0], OJO[1])[0]), 0) for s in (-1, 1)]
    sep = int(round(2 * OJO[0] * mo.ppu))
    izq = int(round((c[0][0] + c[1][0]) / 2.0 - (sep + ancho) / 2.0 - 0.01))
    y = int(round((c[0][1] + c[1][1]) / 2.0 - alto / 2.0))
    cae = int(round((c[1][1] - c[0][1]) / 2.0))   # solo si la cabeza se ladea de verdad
    return {-1: (izq, y - cae), 1: (izq + sep, y + cae)}


def estampar(img, mo, X, dir_i, ojos='chibi', boca='recta', iris=(0.28, 0.48, 0.80)):
    if dir_i in ESPALDAS:
        return img
    if dir_i in (6, 7):
        # EL OTRO LADO es el ESPEJO de este (el jefe: "que diferencia hay entre un lado y el otro"): colocado por su cuenta,
        # el redondeo dejaba los ojos a otra distancia. Se refleja la cabeza, se pinta como SE / E y se vuelve a reflejar.
        F = np.diag((-1.0, 1.0, 1.0))
        Xe = dict(X, cabeza=(F @ X['cabeza'][0] @ F, F @ X['cabeza'][1]))
        vuelta = img.transpose(Image.FLIP_LEFT_RIGHT)   # el lienzo esta centrado en el personaje
        return estampar(vuelta, mo, Xe, 8 - dir_i, ojos, boca, iris).transpose(Image.FLIP_LEFT_RIGHT)
    px = np.array(img); piel = _piel(px, mo)
    col = dict(cara.COLORES); col['I'] = iris; col['P'] = tuple(c * 0.48 for c in iris)
    # los ojos: enteros, estrechos por el lado que se va y en diagonal de 3/4 (ver _rasgo)
    # el dibujo es el del ojo de la DERECHA de la pantalla (el izquierdo del personaje, +x); el otro se refleja
    d = cara.OJOS[ojos]
    # los ojos, algo METIDOS hacia dentro al girar: el que se aleja no pisa el borde, y de perfil no cae en la punta
    lejos = {1: 1, 7: -1}.get(dir_i, 0)
    for lado, dib in ((1, d), (-1, [f[::-1] for f in d])):
        x = OJO_PERFIL if dir_i in (2, 6) else (OJO_LEJOS if lado == lejos else (OJO_CERCA if lejos else OJO[0]))
        if dir_i in (2, 6) and lado != (-1 if dir_i == 2 else 1):
            continue   # de perfil, uno solo
        mano = dir_i == 2 or (dir_i == 1 and ojos in DE_LADO)
        if mano:
            dib = _canto(ojos) if dir_i == 2 else DE_LADO[ojos][1 if lado == lejos else 0]
        _rasgo(px, piel, mo, X['cabeza'], dir_i, dib, lado * x, OJO[1], col, True, mano, ojos in SUAVES,
               sitio=_pareja(mo, X['cabeza'], len(dib[0]), len(dib))[lado] if dir_i == 0 else None)
    if boca and dir_i in (2, 6):
        # DE PERFIL solo se ve la comisura de este lado: un pixel (la boca entera caia encima de la nariz)
        _rasgo(px, piel, mo, X['cabeza'], dir_i, ['B'], -0.75 if dir_i == 2 else 0.75, BOCA[1] - 0.2, col, ve_desde=-1.0)
    elif boca:
        x, z = {1: (-BOCA_LADO[0], BOCA_LADO[1]), 7: BOCA_LADO}.get(dir_i, BOCA)
        _rasgo(px, piel, mo, X['cabeza'], dir_i, cara.BOCAS[boca], x, z, col, ve_desde=-0.35)
    return Image.fromarray(px, 'RGBA')
