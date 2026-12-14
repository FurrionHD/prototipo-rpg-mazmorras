# ============================================================
#  minotauro_mut_sdf.py -- EL HORNO DE LOS MUTANTES DEL MINOTAURO (14/12/2026, memoria minotauro-mutante), en HIBRIDO (sdf_comun).
#    MINO_VAR=laberinto         SEÑOR DEL LABERINTO: el cuerpo «Muralla» (minotauro_mutantes_versiones.laberinto)
#    MINO_VAR=laberinto_roto    el mismo en RABIA: el cuerno partido y las cicatrices (y los ojos con el color del normal, que
#                               es el que el shader rabia_minotauro reconoce para encenderlos en rojo)
#  Las animaciones son las del minotauro de siempre (minotauro_sdf.ANIMS, con el derribo) y la suya, 'mino_alzar' (ALZAR LOS
#  MUROS, aprobada el 14/12: en el 5o de 8 brotan). Ya sale a SU tamaño: el juego no estira a un mutante con dibujo propio.
#  Uso: MINO_VAR=laberinto python tools/sprites_sdf/minotauro_mut_sdf.py [anim ...] -> assets/sprites/enemigos/minotauro_sdf_<var>/
# ============================================================
import os, sys, math
import numpy as np
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import sdf_comun as sc
import minotauro_sdf as B
# LAS PIEZAS, con las primitivas comunes (mismas cuentas, pero la grafica las sabe leer). ANTES de importar las versiones, que
# se traen las del minotauro por su nombre.
for _n in ('sd_esfera', 'sd_elipsoide', 'sd_cono', 'sd_caja'):
    setattr(B, _n, getattr(sc, _n))
import minotauro_mutantes_versiones as V
from minotauro_alzar_lamina import anim_alzar

VAR = os.environ.get('MINO_VAR', 'laberinto')
assert VAR in ('laberinto', 'laberinto_roto'), VAR
ROTO = VAR.endswith('_roto')
SALIDA = 'assets/sprites/enemigos/minotauro_sdf_%s/' % VAR
VISTAS = 'tools/salida/sdf/'

ESCALA_MUTANTE = 1.1        # EnemyData.MUT_JEFE_ESCALA
ESCALA = 3.1 * ESCALA_MUTANTE


def _par(x):
    n = int(math.ceil(x))
    return n + n % 2


# EL LIENZO del normal, crecido lo mismo: el centro y los pies caen en el mismo sitio relativo.
LIENZO = (_par(B.W * ESCALA_MUTANTE), _par(B.H * ESCALA_MUTANTE))
PIES = (LIENZO[0] / 2.0, LIENZO[1] / 2.0 + (B.OY - B.H / 2.0) * ESCALA_MUTANTE)
MODELO = sc.Modelo(ESCALA, LIENZO, PIES, B.MAT, B.BORDE, suaves=B.SUAVES, estira=B.ESTIRA, salto_grupos=B.SALTO_ENTRE_GRUPOS)


def escena(pose):
    L = V.laberinto(pose, True)
    if pose.get('roto'):
        # sin la punta de piedra del cuerno partido (el izquierdo), y los ojos con su color de siempre
        L = [x for x in L if not (x[1] == 'piedra' and x[2] == 'cuerno' and _es_punta_izquierda(x[0]))]
        L = [(x[0], 'ojo' if x[2] == 'ojo' else x[1]) + tuple(x[2:]) for x in L]
    return L


# La punta que añade laberinto() arranca en Z(7.6, 2.0, 44.6).
def _es_punta_izquierda(fn):
    r = fn(sc.SONDA)
    return isinstance(r, tuple) and r[0] == 'cono' and np.allclose(r[1], B.Z(7.6, 2.0, 44.6))


# La pose de cada instante, con lo que le añadia el horno viejo (minotauro_sdf._trabajo): la rabia y hacia donde va el filo.
def _con_filo(fn):
    def otra(t):
        pose = fn(t)
        pose['roto'] = ROTO
        if pose['hacha'] in ('alto', 'lado'):
            def cabeza(tt):
                pp = fn(min(max(tt, 0.0), 1.0))
                puno, abajo, largo = B.agarre_hacha(pp)
                Xp = B.huesos(pp)
                return B.aplica(Xp['hacha'] if pp.get('mango') is not None else Xp['antebrazo_d'], puno + abajo * (largo - 1.0))
            v = cabeza(t + 0.04) - cabeza(t - 0.04)
            if np.linalg.norm(v) > 0.05:
                pose['filo'] = v
        return pose
    return otra


ANIMS = {k: v[:4] + (_con_filo(v[4]),) for k, v in B.ANIMS.items()}
ANIMS['mino_alzar'] = (8, 10.0, False, 8, _con_filo(anim_alzar))
# (el Señor no brama: no lleva esa habilidad)
del ANIMS['mino_bramido']


if __name__ == '__main__':
    sc.hornear('minotauro_mut_sdf', sys.argv[1:] or list(ANIMS.keys()), SALIDA, VISTAS)
