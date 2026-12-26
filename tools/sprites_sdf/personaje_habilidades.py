# ============================================================
#  personaje_habilidades.py -- QUE MODULO LLEVA LAS HABILIDADES DE CADA ARMA (21/12). Cada arma tiene el suyo, y aqui solo se
#  apuntan: el modulo da CLAVES/FOTOGRAMAS (cuantos), MS (ms por fotograma), SE_QUEDAN y pose(nombre, t, POSE, mano).
# ============================================================
import personaje_mandoble_hab as mandoble_hab
import personaje_hacha_hab as hacha_hab
import personaje_martillo_hab as martillo_hab
import personaje_vida as vida
import personaje_daga_hab as daga_hab
import personaje_espada_hab as espada_hab
import personaje_larga_hab as larga_hab

import personaje_baston_hab as baston_hab   # (25/12)
DE = {'dos': mandoble_hab, 'hacha': hacha_hab, 'martillo': martillo_hab, 'larga': larga_hab, 'baston': baston_hab}
MS = {}
SE_QUEDAN = ()
for _m in DE.values():
    MS.update(_m.MS)
    SE_QUEDAN += _m.SE_QUEDAN
MS.update(daga_hab.MS)
MS.update(espada_hab.MS)
import personaje_estoque_hab as estoque_hab
MS.update(estoque_hab.MS)
import personaje_maza_hab as maza_hab
MS.update(maza_hab.MS)
import personaje_arco_hab as arco_hab   # (24/12)
MS.update(arco_hab.MS)
import personaje_ballesta_hab as ballesta_hab   # (25/12)
MS.update(ballesta_hab.MS)
import personaje_cargar_untar as cargar_untar   # (25/12)
MS.update(cargar_untar.MS)
import personaje_varita_hab as varita_hab   # (25/12)
MS.update(varita_hab.MS)
import personaje_escudo_hab as escudo_hab   # (25/12)
MS.update(escudo_hab.MS)
import personaje_imbuir as imbuir   # (25/12)
MS.update(imbuir.MS)
import personaje_larga_escudo_hab as larga_escudo
MS.update(larga_escudo.MS)   # la larga con escudo (personaje_larga_escudo_hab.py)   # la daga va aparte (personaje_daga_hab.py, por IK como los golpes): aqui solo su tiempo
TODAS = {n for m in DE.values() for n in m.FOTOGRAMAS} - {'atacar'}   # el basico lo tienen todas

# De los golpes genericos (personaje_golpes.py, personaje_cortes.py), SOLO los que son de una habilidad de esa arma en el juego (el
# jefe: "las animaciones que no existan en el arma, borralas"). Los demas se quedan como piezas para montar las que falten.
GENERICOS = {'daga': ('estocada', 'rafaga'), 'dagas': ('rafaga',), 'estoque': ('estocada',)}   # (22/12) honda, pinchazo y finta, viejos: ya estan sus habilidades (personaje_estoque_hab.py)


def reales(arma, anims, genericos):
    """Quita de 'anims' los golpes genericos que esa arma no tiene."""
    for n in [n for n in anims if (n in genericos or n.startswith('corte_')) and n not in GENERICOS.get(arma, ()) and n not in TODAS]:
        anims.pop(n)


def anims(arma, POSE, mano, huesos_base):
    m = DE.get(arma)
    if m is None:
        return {}
    # posar y no apoyar: hay rodillas en tierra
    hace = lambda n: lambda t: vida.posar(m.pose(n, t, POSE, mano(-1)), huesos_base)
    return {n: (f, hace(n)) for n, f in m.FOTOGRAMAS.items()}
