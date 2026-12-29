# ============================================================
#  personaje_imbuir.py -- EL GESTO DE ACTIVAR LAS IMBUICIONES (25/12)
#  (el jefe: "no tenemos animacion de ... las inbuiciones"). Los hechizos se lanzan con cualquier arma, asi que el gesto va
#  con todas. Aqui, las de UNA MANO (espada corta, dagas, estoque, maza; solas, dobles o con escudo), con el motor de la
#  espada (personaje_espada_hab.pose). Dos gestos, y mientras dura recita (la boca):
#  - 'imbuir' (los FILOS, al arma): cruza el arma delante en horizontal y pasa la palma de la otra mano a lo largo de la
#    hoja, del puño a la punta. Con dos armas: las cruza en X delante de la cara, las frota y las abre de golpe.
#    Con escudo: alza el arma delante (la izquierda lleva el escudo).
#  - 'manto' (los MANTOS, al cuerpo): baja el arma a un lado, el puño libre al pecho, y abre los brazos sacando pecho.
#  El efecto solo es un brillo corto (el hechizo pone el suyo).
# ============================================================
import personaje_espada_hab as espada_hab
import personaje_golpes as golpes
import personaje_escudo as escudos

FOTOGRAMAS = {'imbuir': 22, 'manto': 20}
MS = {n: 66 for n in FOTOGRAMAS}
HABLA = ('o', 'abierta', 'recta', 'abierta', 'o', 'recta')
A_IZQ = 1.35   # la hoja cruzada hacia su izquierda (a = 0 es al frente)


def _filo_una():
    hoja = ((-1.6, 4.6, 11.2), A_IZQ, 0.1)
    palma = lambda x, z=11.9: ((x, 5.1, z), A_IZQ, 0.0)
    return [(0.0, None, None, None), (0.2, hoja, palma(-0.5), (0.15, 0.03, 0.0, 0.0)),
            (0.3, hoja, palma(-0.4), (0.15, 0.03, 0.0, 0.0)), (0.7, hoja, palma(3.0, 11.8), (0.2, 0.03, 0.0, 0.0)),
            (0.82, hoja, ((2.4, 3.8, 10.8), 0.6, 0.3), (0.15, 0.03, 0.0, 0.0)), (1.0, None, None, None)]


def _filo_escudo():   # la izquierda lleva el escudo: el arma en alto delante, la punta al cielo
    alta = ((-1.4, 4.4, 12.6), 0.1, 3.6)
    return [(0.0, None, None, None), (0.25, alta, None, (0.0, 0.0, 0.0, 0.0)), (0.75, ((-1.4, 4.5, 12.8), 0.1, 3.8), None, None),
            (1.0, None, None, None)]


def _filo_dual():
    cruz_d, cruz_i = ((-0.7, 4.8, 12.2), 0.7, 2.2), ((0.7, 4.8, 12.2), -0.7, 2.2)
    return [(0.0, None, None, None), (0.25, cruz_d, cruz_i, None),
            (0.38, ((-0.5, 4.9, 12.5), 0.75, 2.4), ((0.5, 4.9, 11.9), -0.65, 2.0), None),
            (0.5, ((-0.7, 4.8, 12.0), 0.65, 2.0), ((0.7, 4.8, 12.4), -0.75, 2.4), None),
            (0.66, ((-3.8, 4.6, 11.2), -0.35, 1.0), ((3.8, 4.6, 11.2), 0.35, 1.0), (0.0, -0.04, 0.2, 0.0)),
            (0.84, ((-3.7, 4.6, 11.0), -0.3, 1.2), ((3.7, 4.6, 11.0), 0.3, 1.2), None), (1.0, None, None, None)]


def _manto(dual, escudo):
    abajo = ((-3.4, 3.6, 9.6), -0.5, -0.7)
    pecho = ((1.0, 3.6, 12.0), 0.0, 4.0) if dual else (None if escudo else ((0.9, 2.9, 11.6), 0.0, 0.5))
    abre_d = ((-3.8, 3.2, 12.6), -1.2, 0.7)
    abre_i = ((4.4, 3.4, 12.0), 1.0, 0.8) if dual else (None if escudo else ((4.8, 3.0, 13.0), 1.1, 0.8))
    saca = (0.0, -0.08, 0.0, 0.0)
    return [(0.0, None, None, None), (0.25, abajo, pecho, None), (0.42, abajo, pecho, None), (0.6, abre_d, abre_i, saca),
            (0.85, abre_d, abre_i, saca), (1.0, None, None, None)]


def _fam(arma):
    if escudos.es_maza(arma):
        return 'maza'
    return 'estoque' if golpes.familia(arma) == 'estoque' else 'espada'


def _dual(arma):
    return arma in ('dual', 'dagas') or escudos.base(arma) == 'dual'


def va(arma):
    """Las de una mano sin varita (la varita ya tiene v_propio)."""
    if arma.endswith('_varita'):
        return False
    return arma in ('dagas',) or golpes.familia(arma) in ('daga', 'estoque') or escudos.es_maza(arma) or escudos.base(arma) in ('una', 'dual')


def pose(nombre, arma, t, POSE, ik, X_guardia):
    dual, escudo = _dual(arma), bool(escudos.tam(arma))
    if nombre == 'manto':
        claves = _manto(dual, escudo)
    else:
        claves = _filo_dual() if dual else (_filo_escudo() if escudo else _filo_una())
    if _fam(arma) == 'estoque' and not dual and not escudo:   # la izquierda va alzada atras (esgrima): viene y vuelve por fuera
        fuera = ((5.4, 1.0, 10.6), 0.0, 1.0)
        claves = [claves[0], (0.1, None, fuera, None)] + claves[1:-1] + [(0.92, None, fuera, None), claves[-1]]
    p = espada_hab.pose(nombre, 'dual' if dual else arma, t, POSE, ik, X_guardia, claves=claves, fam=_fam(arma))
    if 0.15 < t < 0.85:   # recita
        p['boca'] = HABLA[int(t * (FOTOGRAMAS[nombre] - 1) / 1.5) % len(HABLA)]
    return p


def registrar(arma, ANIMS, hacer):
    if arma in ('arco', 'ballesta'):   # los pone personaje_imbuir_tiro.py
        return
    for n in FOTOGRAMAS:
        ANIMS.pop(n, None)
    if va(arma):
        for n, f in FOTOGRAMAS.items():
            ANIMS[n] = (f, hacer(n))


# ---------- LAS DE DOS MANOS (mandoble, hacha, martillo, espada larga) ----------
# Van por sus propias claves (personaje_habilidades.DE): se les meten 'imbuir' y 'manto' con su mismo formato.
#  - 'imbuir': alzan el arma al cielo con su pose de alzar, la aguantan mientras recitan y vuelven.
#  - 'manto': bajan a la guardia firme, sacan pecho (el tronco atras) mientras recitan y vuelven.
# (el baston ya tiene h_propio)
def _con_t(k, t):
    return (t,) + tuple(k[1:])


def _firme(k, t):
    k = list(_con_t(k, t))
    i = next(j for j, x in enumerate(k) if isinstance(x, str))   # las piernas; el tronco (inclina) va justo antes
    k[i - 1], k[i] = -0.12, 'firme'
    return tuple(k)


def _planta(g, largo):
    """El arma de punta al suelo delante, las dos manos en el puño (apoyado en ella), sacando pecho."""
    k = list(g)
    i = next(j for j, x in enumerate(k) if isinstance(x, str))
    k[1] = (-0.2, 5.4, min(largo + 0.6, 12.6))
    if i == 5:   # (t, puño, hoja, giro, inclina, piernas): la hoja abajo
        k[2] = (0.0, 0.15, -0.99)
    else:        # (t, puño, mango, filo, giro, inclina, piernas, avance): el mango abajo, el filo al frente
        k[2], k[3] = (0.0, 0.12, -0.99), (0.0, 0.99, 0.12)
    k[i - 2], k[i - 1], k[i] = 0.0, -0.12, 'firme'
    return tuple(k)


def _meter(mod, alzar, alto, largo):
    g = alzar[0]
    mod.CLAVES['imbuir'] = [_con_t(g, 0), _con_t(alzar[1], 3), _con_t(alto, 6), _con_t(alto, 16), _con_t(alzar[1], 19), _con_t(g, 21)]
    pl = _planta(g, largo)
    mod.CLAVES['manto'] = [_con_t(g, 0), _con_t(pl, 6), _con_t(pl, 15), _con_t(g, 19)]
    mod.FOTOGRAMAS['imbuir'], mod.FOTOGRAMAS['manto'] = 22, 20
    mod.MS.update(imbuir=66, manto=66)
    if getattr(mod.pose, '_recita', False):
        return
    viejo = mod.pose

    def pose(nombre, t, POSE, m, viejo=viejo):
        p = viejo(nombre, t, POSE, m)
        if nombre in FOTOGRAMAS and 0.15 < t < 0.85:
            p['boca'] = HABLA[int(t * (FOTOGRAMAS[nombre] - 1) / 1.5) % len(HABLA)]
            if nombre == 'manto':
                p['respira'] = p.get('respira', 0.0) - 0.4
        return p
    pose._recita = True
    mod.pose = pose


def _dos_manos():
    import personaje_mandoble_hab as mandoble, personaje_hacha_hab as hacha, personaje_martillo_hab as martillo, personaje_larga_hab as larga
    _meter(mandoble, mandoble.ALZAR, mandoble.ALZAR[-1], 12.0)
    _meter(martillo, martillo.GUERRA_ALZAR, martillo.GUERRA_ALZAR[-1], 10.2)
    _meter(hacha, hacha.HENDEDURA, hacha.HENDEDURA[1], 10.0)
    # la larga: la punta al cielo, el puño delante de la cara (la del buey apunta al frente)
    _meter(larga, larga.BUEY_ALZAR, (5, (-0.8, 3.8, 13.4), (-0.05, 0.12, 0.99), 0.15, -0.06, 'firme'), 10.5)


_dos_manos()
