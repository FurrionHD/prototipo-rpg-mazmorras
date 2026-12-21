# ============================================================
#  personaje_cabeza.py -- LA CABEZA REDONDA POR DELANTE (21/12, el jefe: "la cara no es redonda como por los lados, sino
#  que parece un plano, entonces cuando la pones de lado tiene una forma rara"). La cabeza es LA MISMA (el huevo y su
#  pelo); solo se ABOMBA la mitad de delante: todo lo que cuelga del hueso de la cabeza (piel, pelo, flequillo, casco) se
#  estira a la vez hacia +Y desde el eje, y asi cada peinado y cada casco siguen encajando sin tocarlos.
#  La cara iba 0,6 por dentro de lo que sobresale el pelo por los lados: de 3/4 el contorno caia recto.
#  superficie(x, z) dice donde cae la piel (la usa personaje_cara_torcida.py para poner los ojos y la boca).
# ============================================================
import os
import numpy as np
from sdf_comun import sd_elipsoide, SONDA

V = np.array
CENTRO, RADIOS = V((0.0, 0.2, 17.6)), V((3.75, 3.45, 3.55))
ABOMBA = float(os.environ.get('ABOMBA', '1.18'))   # 1 = la plana de antes
EJE = 0.2
COTA = float(os.environ.get('COTA_CABEZA', 8.5))


def _sonda(fn):
    # (21/12) para la grafica (sdf_gpu_personaje): la pieza de dentro con su marca de abombada
    import sdf_gpu_personaje
    r = fn(SONDA)
    return r + (sdf_gpu_personaje.MARCA,) if isinstance(r, tuple) else r


def _llevar(P):
    y = P[:, 1] - EJE
    return np.stack([P[:, 0], EJE + np.where(y > 0, y / ABOMBA, y), P[:, 2]], 1)


def abombar(L, clave=None):
    """Las piezas de la escena que cuelgan de la cabeza, con el frente abombado (en su sitio). Al ser un estiron, la
    distancia sale algo corta, nunca larga: el rayo no se salta nada."""
    for i, (fn, mat, grupo, k, X, hueso) in enumerate(L):
        if hueso == 'cabeza':
            g = lambda P, fn=fn: _sonda(fn) if P is SONDA else fn(_llevar(P))
            # (21/12, para la grafica: sdf_gpu_personaje.raros) cota = donde puede estar (el pelo largo llega a 7,3); clave = la
            # misma cabeza es la misma pieza en todos los fotogramas, y se cuenta de una vez
            g.cota, g.clave = (CENTRO, COTA), clave
            L[i] = (g, mat, grupo, k, X, hueso)


def superficie(x, z):
    """El punto de la piel delante de (x, z), y su normal (en el reposo de la cabeza)."""
    ry = RADIOS[1] * ABOMBA
    q = max(0.0, 1.0 - (x / RADIOS[0]) ** 2 - ((z - CENTRO[2]) / RADIOS[2]) ** 2)
    y = ry * np.sqrt(q)
    n = V((x / RADIOS[0] ** 2, y / ry ** 2, (z - CENTRO[2]) / RADIOS[2] ** 2))
    return V((x, CENTRO[1] + y, z)), n / max(np.linalg.norm(n), 1e-6)
