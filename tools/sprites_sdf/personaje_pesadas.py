# ============================================================
#  personaje_pesadas.py -- LAS PESADAS CON CABEZA (21/12): el hacha y el martillo. Van a dos manos como el mandoble, a la espalda
#  en su soporte, y su cabeza mira a un lado (transformada_filo). Cada una en su modulo con lo mismo: AGARRE, GUARDIA, ESPALDA,
#  SOPORTE, COGE, SACA, poner(e, m, h), puntos(m), guardia(m). Los demas preguntan aqui en vez de "arma == 'hacha'".
# ============================================================
import personaje_hacha as hacha
import personaje_martillo as martillo
import personaje_baston as baston   # (25/12) el baston del mago, tambien a dos manos y a la espalda

DE = {'hacha': hacha, 'martillo': martillo, 'baston': baston}


def de(arma):
    """El modulo de esa pesada, o None si no lo es."""
    return DE.get(arma)
