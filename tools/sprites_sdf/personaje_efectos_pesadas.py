# ============================================================
#  personaje_efectos_pesadas.py -- (24/12) LOS CORTES DEL HACHA, LA GRAN ESPADA Y EL MARTILLO COMO LOS DE UNA MANO. El jefe:
#  "les pusimos el efecto ese guapo para lo del alcance y en las armas pesadas el efecto ya sale mas adelantado de base".
#  Antes su estela salia de las claves y la punta se alargaba hasta un radio fijo (personaje_efectos.camino); ahora, como la
#  espada corta: de la pose de verdad (efectos_daga.hoja) y acabando en la punta o en la cabeza de verdad. Y la onda que vuela
#  hasta el borde del alcance (alcance_sdf.gd) en los tajos que no lo cubre ya su suelo (la Hendedura, el Devastador y los
#  del martillo llevan el suyo, que gusto). Medidas de la ficha. (Probado aparte en prueba_pesadas/ y aprobado.)
# ============================================================
import os
import personaje_armas as armas
import personaje_pesadas as pesadas

EN_PRUEBA = True   # (24/12) se probo en <arma>/prueba_pesadas/ y al jefe le gusto: ya va siempre
ARMAS = ('dos', 'hacha', 'martillo')
_SEGAR = ('cono', 74, 140)
_CARNE = ('cono', 64, 120)
# (24/12, el jefe: el molinete "se ve raro, sale el viento como dentro"): era el giro de personaje_efectos._molinete, que daba
# una vuelta entera de golpe entre dos fotogramas; arreglado alli (por el camino corto)
ALCANCE = {('dos', 'segar'): _SEGAR, ('dos', 'segar_3'): _SEGAR,
           ('dos', 'molinete'): ('cono', 69, 360), ('dos', 'molinete_3'): ('cono', 69, 360),
           ('hacha', 'hachazo'): ('cono', 69, 160), ('hacha', 'hachazo_arco'): ('cono', 69, 160),
           ('hacha', 'carniceria'): _CARNE, ('hacha', 'carniceria_4'): _CARNE,
           ('hacha', 'carniceria_ultimo'): _CARNE, ('hacha', 'carniceria_4_ultimo'): _CARNE}


def va(arma):
    return EN_PRUEBA and arma in ARMAS


def punta(arma, p, h, esc):
    """El final de la estela: la punta del mandoble o la cabeza del hacha / martillo, de verdad."""
    pz = pesadas.de(arma)
    largo = pz.CABEZA if pz else 1.35 + armas.largo(arma) - 0.4
    return p + h * largo * esc


def anadir(arma, anim, g, ms, esc, alto):
    if not va(arma) or (arma, anim) not in ALCANCE:
        return
    modo, r1, med = ALCANCE[(arma, anim)]
    g['alcance'] = [dict(modo=modo, t=c['t'], f=c['f'], r1=r1, med=med) for c in g['cortes']]
