# ============================================================
#  personaje_andar.py -- ANDAR del personaje 3D (21/12, el jefe: "el andar, aun con el arma sacada, debe andar normal").
#  Con cualquier arma es EL MISMO paso: los dos brazos caidos y balanceandose al contrario que las piernas. El arma va
#  colgando de la mano, con la hoja hacia delante y abajo; el mandoble, en la derecha sola (la izquierda va libre).
#  El escudo cuelga del antebrazo izquierdo y ese brazo se balancea menos (pesa y si no, pegaria en la pierna).
# ============================================================
import math

BAJA = {'una': 0.5, 'dual': 0.5, 'dos': 0.36, 'punos': 0.0}   # cuanto apunta la hoja hacia el suelo (el mandoble menos: es mas largo)


def pose(arma, t, escudo=''):
    f = 2 * math.pi * t
    L = math.sin(f)
    vaiven = 0.5
    d = dict(sube=0.32 * abs(math.cos(f)) - 0.1, muslo_i=-0.55 * L, muslo_d=0.55 * L,
             rodilla_i=0.85 * max(0.0, math.cos(f)), rodilla_d=0.85 * max(0.0, -math.cos(f)),
             brazo_i=vaiven * L, brazo_d=-vaiven * L, codo_i=-0.3 - 0.12 * max(0.0, -L), codo_d=-0.3 - 0.12 * max(0.0, L),
             abre_i=0.14, abre_d=0.14, giro=0.03 * L)   # (casi sin girar: girado, de frente parecia de lado)
    if escudo:
        d.update(brazo_i=0.2 * L, codo_i=-0.25, abre_i=0.2)
    # LA HOJA: la muñeca quita casi todo el vaiven del brazo, para que la punta no de latigazos ni toque el suelo
    for n, m in (('d', 'muneca'), ('i', 'muneca_i')):
        d[m] = BAJA[arma] - 0.75 * d['brazo_' + n] - d['codo_' + n]
    if arma == 'dos':
        d['_ik'] = True   # las dos manos NO van al puño: solo la derecha
        d['abre_d'] = 0.24
    return d
