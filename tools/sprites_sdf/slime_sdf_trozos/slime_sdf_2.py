# TROZO 2 de slime_sdf.py (03/12): lo ejecuta slime_sdf.py en SU espacio de nombres (no se importa solo).
# LA PIEL DE LOS MUTANTES DEL VENENOSO: POROS abiertos (un borde claro con su agujero) por donde le sale el gas, y en
# el pestilente ademas BURBUJITAS a medio salir. Todo sale de la bola de esta pose (se aplasta y bota con ella).
_POROS = [((0.80, -0.30, 0.35), 2.1), ((-0.75, -0.40, 0.30), 1.9), ((0.40, -0.75, 0.45), 1.8), ((-0.30, -0.85, 0.15), 2.0)]
_BURBUJAS = [((0.88, 0.25, -0.05), 2.4), ((-0.55, -0.15, 0.80), 2.0), ((0.15, -0.95, 0.30), 2.6),
             ((-0.90, 0.20, 0.05), 1.8), ((0.55, -0.40, 0.72), 1.7)]


def _piel_toxica(e, C, R, sz, pose):
    en = _en(pose)
    fu = (1.0 - pose['derretido']) * (0.55 + 0.45 * min(1.0, sz)) * en
    for i, (d, r) in enumerate(_POROS):
        # (transformandose en miasma, se le abren uno a uno)
        sale = _paso(pose['evo'], 0.30 + i * 0.08, 0.45 + i * 0.08) if FORMA == 'miasma' else 1.0
        r = r * fu * sale * pose['poros']
        if r < 0.25:
            continue
        base, n = _superficie(d, C, R)
        c = base + n * r * 0.2
        e.add(lambda P, c=c, r=r, n=n: np.maximum(sd_esfera(P, c, r), -sd_esfera(P, c + n * r * 0.95, r * 0.55)),
              'ampolla', 0.5)
    if FORMA != 'pestilente':
        return
    for i, (d, r) in enumerate(_BURBUJAS):
        # (transformandose en pestilente, le brotan una a una, con un pelin de rebote)
        sale = _paso(pose['evo'], 0.30 + i * 0.08, 0.42 + i * 0.08)
        r = r * fu * sale * (1.0 + 0.25 * math.sin(math.pi * sale)) * pose['burb']
        if r < 0.25:
            continue
        base, n = _superficie(d, C, R)
        e.add(lambda P, c=base + n * r * 0.35, r=r: sd_esfera(P, c, r), 'ampolla', 0.5)


# EL CUERPO TALLADO DE LA OBSIDIANA: las normales de sus caras (fijas, repartidas por la esfera) y la distancia.
_CARAS = (lambda n: np.array([[math.cos(2.399963 * i) * math.sqrt(1 - (1 - 2 * (i + 0.5) / n) ** 2),
                               math.sin(2.399963 * i) * math.sqrt(1 - (1 - 2 * (i + 0.5) / n) ** 2),
                               1 - 2 * (i + 0.5) / n] for i in range(n)]))(13)
_CARAS = _CARAS + np.random.default_rng(5).normal(0.0, 0.10, _CARAS.shape)
_CARAS /= np.linalg.norm(_CARAS, axis=1, keepdims=True)
_TONO_CARA = np.random.default_rng(9).permutation(np.arange(len(_CARAS)) % 3)
_REDONDEO = 1.22     # (con poco, el elipsoide se comia las esquinas y salia redondo)

def _tallado(P, C, R):
    q = (P - C) / R
    pr = q @ _CARAS.T
    d = np.maximum((pr.max(axis=1) - 1.0) * R.min(), sd_elipsoide(P, C, R * _REDONDEO))
    return d, pr

def _sd_tallado(P, C, R):
    return _tallado(P, C, R)[0]

# Cada cara de su tono: la pieza 'k' es el cuerpo donde manda una cara de ese tono (donde no, un poco mas lejos: gana
# la de su tono y el trazado no se salta nada).
def _sd_cara(P, C, R, k):
    d, pr = _tallado(P, C, R)
    mia = _TONO_CARA[np.argmax(pr, axis=1)] == k
    return np.where(mia, d, d + 0.4)

# LA ARISTA: donde dos caras casi empatan (el canto entre ellas), una raya clara un pelo por fuera.
def _sd_arista(P, C, R):
    d, pr = _tallado(P, C, R)
    o = np.sort(pr, axis=1)
    hueco = (o[:, -1] - o[:, -2]) * R.min()
    return np.maximum(d - 0.06, hueco - 0.32)


# Donde la superficie TALLADA corta la direccion 'd' desde el centro (los ojos van ahi, no en la bola de dentro).
def _superficie_tallada(d, C, R):
    d = np.array(d, dtype=float); d /= np.linalg.norm(d)
    a, b = 0.0, float(R.max()) * 1.5
    for _ in range(30):
        m = (a + b) * 0.5
        if _sd_tallado((C + d * m)[None, :], C, R)[0] < 0.0:
            a = m
        else:
            b = m
    return C + d * a, d


# LOS DESTELLOS de la obsidiana (su referencia: chispas de estrella sobre las caras): motas blancas en unas pocas caras.
_DESTELLOS = [((-0.55, 0.45, 0.60), 0.55), ((0.30, 0.20, 0.85), 0.45), ((0.70, 0.55, 0.15), 0.5), ((-0.20, -0.40, 0.80), 0.4)]

def _destellos(e, C, R, pose):
    fu = (1.0 - pose['derretido']) * _en(pose) * _paso(pose['evo'], 0.6, 0.9)
    for d, r in _DESTELLOS:
        if r * fu < 0.2:
            continue
        base, n = _superficie(d, C, R * 1.04)
        e.add(lambda P, c=base, r=r * fu: sd_esfera(P, c, r), 'chispa', 0, 'destello')


# LA TRANSFORMACION DE LOS DE ROCA: el material no puede cambiar a mitad de animacion, asi que el aspecto de ANTES (la
# roca roja del de fuego sobre la ceniza; la ceniza gris sobre la obsidiana) va como una COSTRA un pelo por fuera, PLACA A
# PLACA (las celdas de las juntas), y cada placa se le cae en su momento entre evo 0,25 y 0,85. Por las juntas asoma lo
# de dentro. (Donde la placa ya se cayo, la costra devuelve su distancia +0,5: gana el cuerpo de dentro y el trazado no
# se salta nada.)
_ORDEN_PLACAS = np.random.default_rng(31).permutation(len(_SEMILLAS)) / float(len(_SEMILLAS))

def _costra_de_antes(e, C, R, pose):
    g = pose['evo']
    # (con un hueco en cada ojo: la costra los tapaba)
    # (un TUNEL desde el centro hacia cada ojo: la costra de la obsidiana va bastante por fuera de la bola)
    ejes = [_superficie((x, 0.88, 0.34), C, R)[1] for x in (-0.33, 0.33)]
    r_ojo = 3.4 * _en(pose)
    def costra(P, C=C, R=R, g=g):
        d = sd_elipsoide(P, C, R * (_REDONDEO + 0.02 if FORMA == 'obsidiana' else 1.0) + 0.32)
        d = np.maximum(d, 0.75 - _junta(P, C, R) * 22.0)
        for ej in ejes:
            v = P - C
            lado = np.linalg.norm(v - np.outer(v @ ej, ej), axis=1)
            d = np.maximum(d, np.where(v @ ej > 0.0, r_ojo - lado, -1e3))
        q = (P - C) / R
        q /= np.maximum(np.linalg.norm(q, axis=1, keepdims=True), 1e-6)
        celda = np.argmin(np.linalg.norm(q[:, None, :] - _SEMILLAS[None, :, :], axis=2), axis=1)
        sigue = (0.25 + 0.6 * _ORDEN_PLACAS[celda]) > g
        return np.where(sigue, d, d + 0.5)
    e.add(costra, 'antes', 0, 'costra_antes')


# LA CENIZA Y BRASA: LASCAS de costra despegadas y ladeadas (a medio caerse) y BRASAS sueltas que asoman. Transformandose
# (del fuego a la ceniza), le salen una a una.
_LASCAS = [((0.75, -0.40, 0.50), 5.5), ((-0.70, -0.30, 0.60), 5.0), ((0.10, -0.85, 0.50), 4.8), ((0.88, 0.20, 0.05), 4.2)]
_BRASAS = [((0.45, -0.55, 0.70), 1.3), ((-0.55, -0.20, 0.80), 1.1), ((0.80, 0.10, 0.45), 1.0), ((-0.20, -0.85, 0.40), 1.2),
           ((-0.80, 0.30, 0.20), 0.9)]

def _ceniza(e, C, R, pose):
    en = _en(pose)
    fu = (1.0 - pose['derretido']) * en
    for i, (d, tam) in enumerate(_LASCAS):
        sale = _paso(pose['evo'], 0.40 + i * 0.08, 0.55 + i * 0.08)
        t = tam * fu * sale
        if t < 0.4:
            continue
        base, n = _superficie(d, C, R)
        n = n + np.array([0.35, 0.0, 0.3]); n /= np.linalg.norm(n)
        c = base + n * 2.2 * sale + np.array([0, 0, -0.6])
        e.add(lambda P, c=c, t=t, n=n: np.maximum(sd_esfera(P, c, t), np.abs((P - c) @ n) - 0.7 * en), 'gel', 0, 'lasca')
    for i, (d, r) in enumerate(_BRASAS):
        r = r * fu * _paso(pose['evo'], 0.30 + i * 0.06, 0.45 + i * 0.06)
        if r < 0.25:
            continue
        base, n = _superficie(d, C, R)
        e.add(lambda P, c=base + n * 0.2, r=r: sd_esfera(P, c, r), 'chispa', 0, 'brasa')


# LA OBSIDIANA: AGUJAS de cristal volcanico que le salen del lomo y los costados (sin tapar la cara). Transformandose
# (de la ceniza a la obsidiana), le salen una a una; 'puas' las alarga (erizar/expandir: el Estallido de agujas; afilar).
_AGUJAS = [((0.0, -0.30, 0.95), 13.0, 2.6), ((0.55, -0.55, 0.62), 10.0, 2.2), ((-0.50, -0.60, 0.62), 11.0, 2.3),
           ((0.85, -0.10, 0.35), 8.0, 1.8), ((-0.88, -0.05, 0.30), 7.5, 1.8), ((0.20, -0.90, 0.30), 8.5, 2.0),
           ((-0.30, -0.80, 0.45), 6.5, 1.6)]

def _agujas(e, C, R, pose):
    en = _en(pose)
    fu = (1.0 - pose['derretido']) * en
    for i, (d, largo, radio) in enumerate(_AGUJAS):
        sale = _paso(pose['evo'], 0.35 + i * 0.07, 0.50 + i * 0.07) * pose['puas']
        if sale < 0.05:
            continue
        base, n = _superficie(d, C, R)
        eje = n + np.array([0.0, 0.0, 0.25]); eje /= np.linalg.norm(eje)
        l = largo * fu * sale
        rr = radio * fu * min(1.0, 0.4 + sale) * (1.0 if sale <= 1.0 else 1.0 / sale ** 0.3)
        a = base - eje * l * 0.25; b = base + eje * l * 0.75; m = base + eje * l * 0.1
        e.add(lambda P, a=a, m=m, b=b, rr=rr: np.minimum(sd_cono(P, a, m, 0.3, rr), sd_cono(P, m, b, rr, 0.2)),
              'obsidiana', 0, 'aguja')


# UN CRISTAL: bipiramide alargada (dos conos punta con punta) centrada en 'c', a lo largo de 'eje'.
def _cristal(e, c, eje, largo, radio):
    eje = np.array(eje, dtype=float); eje /= np.linalg.norm(eje)
    a = c - eje * largo * 0.5; b = c + eje * largo * 0.5
    e.add(lambda P, a=a, c=c, b=b: np.minimum(sd_cono(P, a, c, 0.25, radio), sd_cono(P, c, b, radio, 0.25)),
          'cristal', 0, 'cristal')


# Los cristales que lleva dentro el brotado (centro respecto al de la bola, eje, largo, grosor): repartidos a distintas
# alturas y giros, sin tapar los ojos de frente.
_CRISTALES_BROTADO = [((5.5, 1.0, 3.5), (0.6, 0.1, 1.0), 7.0, 2.0),
                      ((-6.0, 2.0, 0.5), (-0.4, 0.3, 1.0), 6.0, 1.7),
                      ((0.5, -6.0, 5.5), (0.2, -0.6, 1.0), 7.5, 2.1),
                      ((6.5, -5.0, -3.0), (0.3, 0.5, 1.0), 5.0, 1.5)]


# EL BROTADO: las YEMAS (bolitas de slime a medio salir, unas con su ojito) y el TERCER CUERNO, torcido, detras. Todo
# sale de la bola de esta pose, asi que se aplasta, bota y se encoge con ella.
_YEMAS = [(0.85, -0.30, 0.30, 5.6, True), (-0.80, -0.45, 0.10, 4.8, True), (0.30, -0.85, 0.55, 4.2, False),
          (-0.45, 0.10, 0.85, 3.8, True), (0.70, 0.40, 0.05, 3.6, False)]


def _brotes(e, C, R, sz, pose):
    en = _en(pose); ye = pose['yemas']; fu = 1.0 - 0.85 * pose['derretido']
    if ye > 0.05:
        for i, (x, y, z, r, ojo) in enumerate(_YEMAS):
            # Transformandose, las yemas le brotan UNA A UNA (con un pelin de rebote al salir).
            sale = _paso(pose['evo'], 0.30 + i * 0.07, 0.42 + i * 0.07)
            # (y se aplastan con el cuerpo: aplastado a lo ancho, sin esto las yemas se salian del lienzo)
            r = r * en * ye * sale * (1.0 + 0.25 * math.sin(math.pi * sale)) * (0.55 + 0.45 * min(1.0, sz))
            if r < 0.3:
                continue
            base, n = _superficie((x, y, z), C, R)
            c = base + n * r * 0.35
            e.add(lambda P, c=c, r=r: sd_esfera(P, c, r), 'gel', 1.6)
            if ojo:
                m = n + np.array([0.0, 0.6, 0.0]); m /= np.linalg.norm(m)
                o = c + m * (r * 0.92)
                ro = np.array([1.1, 1.1, 1.5]) * (r / 4.5)
                if pose['cerrados']:
                    e.add(lambda P, o=o, ro=ro: sd_elipsoide(P, o, ro), 'parpado', 0, 'ojo')
                    e.add(lambda P, o=o, ro=ro: sd_elipsoide(P, o + m * 0.15, np.array([ro[0] * 1.08, ro[1] * 1.08,
                                                                                       max(0.4, ro[2] * 0.2)])),
                          'pestana', 0, 'pestana')
                else:
                    e.add(lambda P, o=o, ro=ro: sd_elipsoide(P, o, ro), 'ojo', 0, 'ojo')
    base, n = _superficie((0.10, -0.45, 0.88), C, R)
    tam = 0.85 * en * _paso(pose['evo'], 0.62, 0.80)   # el tercer cuerno, al final de la transformacion
    if tam < 0.08:
        return
    raiz = base - n * 2.0
    medio = base + n * 2.6 * tam + np.array([0.6 * tam + 1.0 * en, 0.0, 3.0 * tam * sz])
    punta = medio + np.array([-0.6 * tam + 1.6 * en, 0.0, 3.6 * tam * sz])
    e.add(lambda P, a=raiz, b=medio: sd_cono(P, a, b, 4.4 * tam * fu, 2.4 * tam * fu), 'gel', 1.8)
    e.add(lambda P, a=medio, b=punta: sd_cono(P, a, b, 2.4 * tam * fu, 0.9 * fu), 'gel', 1.0)


# ------------------------------------------------------------
#  ANIMACIONES (las claves de tiempo, las del viejo)
# ------------------------------------------------------------
TAU = 2 * math.pi
T = tramos


def anim_idle(t):
    return POSE(squash=1.0 + 0.03 * math.sin(TAU * t))


def anim_walk(t):
    return POSE(squash=1.0 - 0.17 * math.cos(TAU * t), bote=math.sin(math.pi * t))


def anim_embestida(t):
    return POSE(squash=T(t, [(0.0, 1.0), (0.25, 0.60), (0.55, 1.25), (0.75, 0.70), (1.0, 0.95)]),
                avance=T(t, [(0.0, 0.0), (0.25, 0.0), (0.55, 0.90), (0.75, 0.95), (1.0, 0.70)]) * LUNGE,
                bote=T(t, [(0.0, 0.0), (0.25, 0.0), (0.55, 1.0), (0.75, 0.15), (1.0, 0.0)]) * 1.4)


def anim_inflar(t):
    return POSE(squash=T(t, [(0.0, 1.0), (0.30, 0.68), (0.62, 1.32), (0.82, 1.16), (1.0, 1.24)]),
                bote=T(t, [(0.0, 0.0), (0.30, -0.25), (0.62, 0.35), (0.82, 0.20), (1.0, 0.55)]))


def anim_hinchado(t):
    l = math.sin(TAU * t)
    return POSE(squash=1.24 + 0.06 * l, bote=0.55 + 0.10 * l)


def anim_deshincharse(t):
    return POSE(squash=T(t, [(0.0, 1.24), (0.143, 1.02), (0.286, 0.74), (0.429, 0.90), (0.571, 0.80), (0.714, 0.94),
                             (0.857, 0.96), (1.0, 1.0)]),
                bote=T(t, [(0.0, 0.55), (0.143, 0.20), (0.286, -0.20), (0.429, 0.06), (0.571, -0.08), (0.714, 0.02),
                           (0.857, 0.0), (1.0, 0.0)]))


def anim_encogido(t):
    tiembla = 1.0 if int(round(t * 8)) % 2 == 0 else -1.0
    return POSE(squash=0.68 + 0.05 * tiembla, avance=-1.2 + 0.7 * tiembla)


def anim_aplaston(t):
    return POSE(squash=T(t, [(0.0, 0.58), (0.143, 0.66), (0.286, 1.14), (0.429, 1.10), (0.571, 0.86), (0.714, 1.06),
                             (0.857, 0.98), (1.0, 1.0)]),
                bote=T(t, [(0.0, 0.0), (0.143, 0.0), (0.286, 0.30), (0.429, 0.20), (0.571, 0.0), (0.714, 0.06),
                           (0.857, 0.0), (1.0, 0.0)]))


def anim_ignicion(t):
    return POSE(squash=T(t, [(0.0, 1.0), (0.143, 0.90), (0.286, 1.14), (0.429, 0.88), (0.571, 1.20), (0.714, 0.90),
                             (0.857, 1.16), (1.0, 1.06)]),
                bote=T(t, [(0.0, 0.0), (0.143, -0.10), (0.286, 0.16), (0.429, -0.08), (0.571, 0.22), (0.714, 0.0),
                           (0.857, 0.18), (1.0, 0.08)]))


def anim_brote(t):
    return POSE(squash=T(t, [(0.0, 1.0), (0.143, 0.90), (0.286, 1.22), (0.429, 1.32), (0.571, 0.74), (0.714, 0.90),
                             (0.857, 1.08), (1.0, 1.0)]),
                bote=T(t, [(0.0, 0.0), (0.143, -0.20), (0.286, 0.24), (0.429, 0.35), (0.571, -0.15), (0.714, 0.05),
                           (0.857, 0.12), (1.0, 0.0)]))


def anim_escupir(t):
    return POSE(squash=T(t, [(0.0, 1.0), (0.143, 0.88), (0.286, 0.76), (0.429, 1.30), (0.571, 1.16), (0.714, 0.94),
                             (0.857, 1.04), (1.0, 1.0)]),
                bote=T(t, [(0.0, 0.0), (0.143, -0.14), (0.286, -0.22), (0.429, 0.26), (0.571, 0.12), (0.714, -0.06),
                           (0.857, 0.04), (1.0, 0.0)]))


def anim_muerte(t):
    if BROTADO:
        return _muerte_brotado(t)
    if TOXICO:
        return _muerte_revienta(t)
    if FORMA == 'obsidiana':
        return _muerte_obsidiana(t)   # la 2a tambien: mantiene la pasiva (se encoge y salen las crias)
    # Se DERRITE donde esta: un ultimo respingo y se deshace en un charco.
    return POSE(squash=T(t, [(0.0, 1.0), (0.14, 1.16), (0.28, 0.92), (0.45, 0.72), (0.62, 0.58), (0.78, 0.48),
                             (0.90, 0.43), (1.0, 0.42)]),
                derretido=T(t, [(0.0, 0.0), (0.14, 0.0), (0.28, 0.12), (0.45, 0.38), (0.62, 0.64), (0.78, 0.86),
                                (0.90, 0.97), (1.0, 1.0)]),
                bote=T(t, [(0.0, 0.0), (0.14, 0.45), (0.28, 0.0), (1.0, 0.0)]))


# LA MUERTE DEL BROTADO (05/10, lo pidio el jefe): no se derrite, SE ENCOGE. Un respingo, dos convulsiones en las
# que las yemas se le recogen (son las dos crias que el juego saca a su lado) y se queda tirado, mas pequeño y algo
# aplastado: ese es su CADAVER, que se queda en el suelo con su cristal dentro.
def _muerte_brotado(t):
    return POSE(squash=T(t, [(0.0, 1.0), (0.12, 1.18), (0.26, 0.82), (0.40, 1.06), (0.54, 0.80), (0.70, 0.90),
                             (0.85, 0.74), (1.0, 0.72)]),
                encoge=T(t, [(0.0, 1.0), (0.12, 1.02), (0.40, 0.90), (0.70, 0.72), (1.0, 0.66)]),
                yemas=T(t, [(0.0, 1.0), (0.26, 1.0), (0.54, 0.35), (0.70, 0.0), (1.0, 0.0)]),
                derretido=T(t, [(0.0, 0.0), (0.70, 0.05), (1.0, 0.18)]),
                bote=T(t, [(0.0, 0.0), (0.12, 0.45), (0.26, 0.0), (0.40, 0.18), (0.54, 0.0), (1.0, 0.0)]))


# COMER UN CRISTAL (05/10): se estira hacia delante y bajo, el gel se le echa encima, lo engulle de un trago y se
# asienta. 12 marcos a 10 = 1,2 s (ComerCristales.COMER_DUR). AQUI NO SE DIBUJA NINGUN CRISTAL: el que se come es el DEL
# SUELO, el de verdad ("se tiene que comer literalmente el sprite del cristal que haya en el suelo"), y lo mueve el juego
# (ComerCristales.tragar_visual) al ritmo de estas claves: lo engulle entre 0,25 y 0,55 y se le deshace hasta 0,9.
def anim_comer(t):
    return POSE(squash=T(t, [(0.0, 1.0), (0.18, 0.84), (0.32, 0.70), (0.46, 1.16), (0.60, 0.90), (0.76, 1.05),
                             (1.0, 1.0)]),
                avance=T(t, [(0.0, 0.0), (0.18, 1.6), (0.32, 2.6), (0.46, 0.8), (0.60, 0.2), (1.0, 0.0)]),
                bote=T(t, [(0.0, 0.0), (0.40, 0.0), (0.46, 0.20), (0.60, 0.0), (1.0, 0.0)]))


# LA TRANSFORMACION de normal a brotado (05/10): tiembla, se hincha, le brotan las yemas una a una, le sale el tercer
# cuerno, se le abren los ojos de mas y se asienta. 18 marcos a 10 = 1,8 s (ComerCristales.TRANSFORMACION_DUR).
def anim_evolucion(t):
    tiembla = (1.0 if int(t * 14) % 2 == 0 else -1.0) * (1.0 - _paso(t, 0.25, 0.32))
    return POSE(squash=T(t, [(0.0, 1.0), (0.30, 1.0), (0.40, 1.24), (0.55, 1.08), (0.70, 1.18), (0.82, 0.84),
                             (0.92, 1.04), (1.0, 1.0)]) + 0.06 * tiembla * (t < 0.32),
                bote=T(t, [(0.0, 0.0), (0.38, 0.0), (0.45, 0.35), (0.55, 0.0), (0.70, 0.25), (0.82, 0.0), (1.0, 0.0)]),
                evo=T(t, [(0.0, 0.0), (0.12, 0.0), (0.88, 1.0), (1.0, 1.0)]))


# LA TRANSFORMACION de brotado a 2a evolucion (06/10): se APRIETA temblando, los cristales de dentro se le van y le
# salen por fuera como PUAS una a una (cada una con su costra), crece un poco y se sacude. 18 marcos a 10 = 1,8 s.
def anim_evolucion2(t):
    tiembla = (1.0 if int(t * 16) % 2 == 0 else -1.0) * (1.0 - _paso(t, 0.30, 0.36))
    return POSE(squash=T(t, [(0.0, 1.0), (0.12, 0.86), (0.34, 0.80), (0.45, 1.18), (0.60, 0.95), (0.74, 1.12),
                             (0.86, 0.90), (1.0, 1.0)]) + 0.05 * tiembla * (t < 0.36),
                bote=T(t, [(0.0, 0.0), (0.40, 0.0), (0.47, 0.30), (0.58, 0.0), (0.74, 0.20), (0.86, 0.0), (1.0, 0.0)]),
                evo2=T(t, [(0.0, 0.0), (0.10, 0.0), (0.90, 1.0), (1.0, 1.0)]))


# LANZAR PUAS (06/10, su pasiva: "con una probabilidad, al golpearlo lanza puas a los que tiene cerca"): se contrae, las
# puas se le alargan un instante y SALEN (las que vuelan las pone el juego como efecto) y le vuelven a crecer.
# 8 marcos a 12.
def anim_lanzar_puas(t):
    return POSE(squash=T(t, [(0.0, 1.0), (0.18, 0.80), (0.32, 1.20), (0.50, 0.94), (0.72, 1.04), (1.0, 1.0)]),
                bote=T(t, [(0.0, 0.0), (0.28, 0.0), (0.34, 0.25), (0.50, 0.0), (1.0, 0.0)]),
                puas=T(t, [(0.0, 1.0), (0.18, 1.15), (0.30, 1.25), (0.34, 0.0), (0.55, 0.15), (0.85, 0.85), (1.0, 1.0)]))


# LA TRANSFORMACION de normal a PUNZANTE (06/10): tiembla, se hincha, el cristal de dentro se le va y le salen las puas
# una a una con su costra. 18 marcos a 10 = 1,8 s, como la del brotado.
def anim_evolucion_punzante(t):
    tiembla = (1.0 if int(t * 14) % 2 == 0 else -1.0) * (1.0 - _paso(t, 0.25, 0.32))
    return POSE(squash=T(t, [(0.0, 1.0), (0.30, 1.0), (0.40, 0.82), (0.52, 1.20), (0.66, 0.92), (0.80, 1.10),
                             (0.90, 0.95), (1.0, 1.0)]) + 0.06 * tiembla * (t < 0.32),
                bote=T(t, [(0.0, 0.0), (0.46, 0.0), (0.52, 0.35), (0.64, 0.0), (0.80, 0.2), (0.90, 0.0), (1.0, 0.0)]),
                evo=T(t, [(0.0, 0.0), (0.12, 0.0), (0.88, 1.0), (1.0, 1.0)]))


# LA TRANSFORMACION de punzante a BROTADO PUNZANTE (06/10): ya tiene las puas; se hincha, le brotan las yemas una a una,
# el tercer cuerno y los ojos de mas, y crece un poco. Va en la hoja del brotado punzante, como la que viene del brotado.
def anim_evolucion_desde_punzante(t):
    return POSE(squash=T(t, [(0.0, 1.0), (0.25, 0.90), (0.40, 1.24), (0.55, 1.08), (0.70, 1.18), (0.82, 0.84),
                             (0.92, 1.04), (1.0, 1.0)]),
                bote=T(t, [(0.0, 0.0), (0.38, 0.0), (0.45, 0.35), (0.55, 0.0), (0.70, 0.25), (0.82, 0.0), (1.0, 0.0)]),
                evo=T(t, [(0.0, 0.0), (0.12, 0.0), (0.88, 1.0), (1.0, 1.0)]))


# EXPANDIR PUAS (06/10, el ataque propio del punzante y del brotado punzante): carga de un turno y golpe en circulo
# alrededor suyo. ERIZAR = la carga, en bucle: se encoge apretado y tiembla con las puas recogidas. EXPANDIR = el golpe:
# se hincha de golpe y las puas le salen LARGAS hacia fuera, y se le vuelven a recoger.
def anim_erizar(t):
    tiembla = 1.0 if int(round(t * 8)) % 2 == 0 else -1.0
    return POSE(squash=0.84 + 0.04 * tiembla, puas=0.75 + 0.06 * tiembla)


def anim_expandir(t):
    return POSE(squash=T(t, [(0.0, 0.84), (0.20, 0.78), (0.32, 1.22), (0.50, 1.10), (0.72, 0.94), (1.0, 1.0)]),
                bote=T(t, [(0.0, 0.0), (0.28, 0.0), (0.34, 0.30), (0.50, 0.10), (0.65, 0.0), (1.0, 0.0)]),
                # (hasta x1,5: mas largas se salian del lienzo de su hoja)
                puas=T(t, [(0.0, 0.75), (0.20, 0.70), (0.32, 1.50), (0.55, 1.42), (0.80, 1.05), (1.0, 1.0)]))


# ---- LOS MUTANTES DEL VENENOSO (06/10) ----
# REVIENTA AL MORIR (su pasiva: deja una nube de veneno, la pone el juego): se hincha temblando y REVIENTA de golpe en
# un charco (su cadaver, como el del venenoso).
def _muerte_revienta(t):
    tiembla = (1.0 if int(t * 20) % 2 == 0 else -1.0) * (1.0 - _paso(t, 0.40, 0.46))
    return POSE(squash=T(t, [(0.0, 1.0), (0.14, 1.12), (0.30, 1.26), (0.44, 1.34), (0.52, 0.62), (0.68, 0.50),
                             (0.84, 0.44), (1.0, 0.42)]) + 0.04 * tiembla * (t < 0.46),
                derretido=T(t, [(0.0, 0.0), (0.44, 0.0), (0.52, 0.55), (0.68, 0.85), (0.84, 0.97), (1.0, 1.0)]),
                poros=T(t, [(0.0, 1.0), (0.30, 1.35), (0.44, 1.5), (0.50, 0.0), (1.0, 0.0)]),
                burb=T(t, [(0.0, 1.0), (0.30, 1.3), (0.44, 1.45), (0.50, 0.0), (1.0, 0.0)]),
                bote=T(t, [(0.0, 0.0), (0.30, 0.2), (0.44, 0.35), (0.52, 0.0), (1.0, 0.0)]))


# LA TRANSFORMACION de venenoso a MIASMA (y de miasma a PESTILENTE): tiembla, se hincha, le salen los poros (o las
# burbujas) uno a uno y crece. 18 marcos a 10 = 1,8 s, como las del slime normal.
def anim_evolucion_toxica(t):
    tiembla = (1.0 if int(t * 14) % 2 == 0 else -1.0) * (1.0 - _paso(t, 0.25, 0.32))
    return POSE(squash=T(t, [(0.0, 1.0), (0.30, 1.0), (0.40, 1.22), (0.55, 1.06), (0.70, 1.16), (0.82, 0.86),
                             (0.92, 1.04), (1.0, 1.0)]) + 0.06 * tiembla * (t < 0.32),
                bote=T(t, [(0.0, 0.0), (0.38, 0.0), (0.45, 0.30), (0.55, 0.0), (0.70, 0.22), (0.82, 0.0), (1.0, 0.0)]),
                evo=T(t, [(0.0, 0.0), (0.12, 0.0), (0.88, 1.0), (1.0, 1.0)]))


# EXHALAR MIASMA (su ataque nuevo): ASPIRAR = la carga, en bucle: se llena de gas, hinchado y temblando, con los poros
# apretados. EXHALAR = el golpe: se vacia de golpe por los poros (que se le abren de par en par) y se asienta.
def anim_aspirar(t):
    tiembla = 1.0 if int(round(t * 8)) % 2 == 0 else -1.0
    return POSE(squash=1.18 + 0.04 * tiembla, bote=0.30 + 0.05 * tiembla, poros=0.45)


def anim_exhalar(t):
    return POSE(squash=T(t, [(0.0, 1.18), (0.15, 1.24), (0.30, 0.76), (0.50, 0.86), (0.70, 1.04), (1.0, 1.0)]),
                bote=T(t, [(0.0, 0.30), (0.15, 0.40), (0.30, -0.15), (0.50, 0.0), (1.0, 0.0)]),
                poros=T(t, [(0.0, 0.45), (0.15, 0.40), (0.28, 1.70), (0.55, 1.45), (0.80, 1.05), (1.0, 1.0)]))


# SOLTAR BURBUJAS (el pestilente, sin carga): se sacude, las burbujas de la piel se le hinchan y SE LE VAN (las que
# flotan las pone el juego) y le vuelven a salir.
def anim_soltar_burbujas(t):
    return POSE(squash=T(t, [(0.0, 1.0), (0.15, 0.86), (0.30, 1.16), (0.45, 0.92), (0.60, 1.08), (0.80, 0.97),
                             (1.0, 1.0)]),
                bote=T(t, [(0.0, 0.0), (0.25, 0.0), (0.32, 0.30), (0.45, 0.0), (0.60, 0.12), (0.75, 0.0), (1.0, 0.0)]),
                burb=T(t, [(0.0, 1.0), (0.18, 1.35), (0.30, 1.60), (0.36, 0.0), (0.60, 0.15), (0.90, 0.85), (1.0, 1.0)]))


# ---- LOS MUTANTES DEL SLIME DE FUEGO (06/10) ----
# LA MUERTE DE LA OBSIDIANA: no se derrite (es cristal: derretida salia un charco blanco). Un respingo, tiembla, se le
# PARTEN las agujas y se HUNDE, mas pequeña y algo chafada: ese es su cadaver.
def _muerte_obsidiana(t):
    tiembla = (1.0 if int(t * 22) % 2 == 0 else -1.0) * (1.0 - _paso(t, 0.40, 0.50))
    return POSE(squash=T(t, [(0.0, 1.0), (0.14, 1.10), (0.30, 0.92), (0.50, 0.86), (0.70, 0.80), (1.0, 0.78)])
                + 0.03 * tiembla * (t < 0.5),
                encoge=T(t, [(0.0, 1.0), (0.30, 1.0), (0.60, 0.88), (1.0, 0.84)]),
                puas=T(t, [(0.0, 1.0), (0.30, 1.1), (0.42, 0.35), (0.60, 0.20), (1.0, 0.18)]),
                bote=T(t, [(0.0, 0.0), (0.14, 0.40), (0.30, 0.0), (1.0, 0.0)]))

# LA TRANSFORMACION del fuego a la CENIZA (las grietas se le cierran bajo la ceniza, le salen las lascas y las brasas,
# crece) y de la ceniza a la OBSIDIANA (le salen las agujas una a una, crece): como las del slime normal.
anim_evolucion_roca = anim_evolucion_toxica


# AFILARSE (la obsidiana, sin carga): se frota las placas temblando, las agujas le entran y salen rascandose, y se
# asienta con ellas un poco mas largas.
def anim_afilar(t):
    roce = math.sin(t * math.pi * 6.0)
    return POSE(squash=T(t, [(0.0, 1.0), (0.15, 0.90), (0.75, 0.92), (0.88, 1.08), (1.0, 1.0)]) + 0.02 * roce,
                avance=0.6 * roce * (1.0 - _paso(t, 0.75, 0.85)),
                puas=T(t, [(0.0, 1.0), (0.15, 0.85), (0.75, 0.85), (0.88, 1.18), (1.0, 1.05)]) + 0.06 * roce * (t < 0.75))


# ---- LOS MUTANTES DEL SLIME ABISAL (06/10) ----
# LA TRANSFORMACION del abisal al CIELO (el gel azul se le abre a placas y debajo esta la noche; le salen las estrellas una
# a una) y del cielo a MIL OJOS (se le cierra el par de siempre y se le abren los ojos uno a uno): como las demas.
anim_evolucion_noche = anim_evolucion_toxica


# LLUVIA DE ESTRELLAS: ESTRELLAS = la carga, en bucle: flota un poco y las estrellas se le encienden y laten. LLUVIA = el
# golpe: se aprieta, se estira hacia arriba y las estrellas SE LE VAN (las fugaces las pone el juego) y le vuelven.
def anim_estrellas(t):
    l = math.sin(TAU * t)
    return POSE(squash=1.06 + 0.04 * l, bote=0.35 + 0.10 * l, brillo=1.45 + 0.2 * math.sin(TAU * 2 * t))


def anim_lluvia(t):
    return POSE(squash=T(t, [(0.0, 1.06), (0.18, 0.80), (0.34, 1.30), (0.52, 1.02), (0.74, 0.96), (1.0, 1.0)]),
                bote=T(t, [(0.0, 0.35), (0.18, 0.0), (0.34, 0.55), (0.52, 0.10), (1.0, 0.0)]),
                brillo=T(t, [(0.0, 1.45), (0.18, 1.6), (0.32, 1.8), (0.38, 0.15), (0.70, 0.4), (1.0, 1.0)]))


# CONSTELACION (sin carga): un respingo y las estrellas destellan todas a la vez (los rayos que las unen, el juego).
def anim_constelar(t):
    return POSE(squash=T(t, [(0.0, 1.0), (0.20, 0.90), (0.40, 1.12), (0.65, 0.98), (1.0, 1.0)]),
                bote=T(t, [(0.0, 0.0), (0.20, 0.0), (0.40, 0.30), (0.65, 0.0), (1.0, 0.0)]),
                brillo=T(t, [(0.0, 1.0), (0.20, 1.0), (0.38, 1.9), (0.60, 1.6), (1.0, 1.0)]))


# ECLIPSE: se HINCHA y se le APAGAN las estrellas (se queda negro), aguanta, y se le vuelven a encender.
def anim_eclipse(t):
    return POSE(squash=T(t, [(0.0, 1.0), (0.15, 0.86), (0.35, 1.30), (0.65, 1.26), (0.82, 0.92), (1.0, 1.0)]),
                bote=T(t, [(0.0, 0.0), (0.15, -0.15), (0.35, 0.45), (0.65, 0.40), (0.82, 0.0), (1.0, 0.0)]),
                brillo=T(t, [(0.0, 1.0), (0.20, 1.2), (0.36, 0.0), (0.68, 0.0), (0.90, 0.9), (1.0, 1.0)]))


# PARPADEO CEGADOR (el de mil ojos, sin carga): se aprieta y ABRE TODOS LOS OJOS de par en par de golpe.
def anim_cegar(t):
    return POSE(squash=T(t, [(0.0, 1.0), (0.20, 0.84), (0.36, 1.16), (0.60, 1.04), (1.0, 1.0)]),
                bote=T(t, [(0.0, 0.0), (0.20, 0.0), (0.36, 0.25), (0.60, 0.0), (1.0, 0.0)]),
                ojos=T(t, [(0.0, 1.0), (0.20, 0.35), (0.34, 1.45), (0.70, 1.30), (1.0, 1.0)]),
                brillo=T(t, [(0.0, 1.0), (0.34, 1.6), (1.0, 1.0)]))


# MIRADA ESTELAR (el de mil ojos): FIJAR = la carga, en bucle: los ojos muy abiertos y temblando, las estrellas latiendo.
# MIRADA = el golpe: se echa hacia delante con los ojos de par en par y todas las estrellas encendidas.
def anim_fijar(t):
    tiembla = 1.0 if int(round(t * 8)) % 2 == 0 else -1.0
    return POSE(squash=0.94 + 0.03 * tiembla, ojos=1.25 + 0.05 * tiembla, brillo=1.35 + 0.15 * tiembla)


def anim_mirada(t):
    return POSE(squash=T(t, [(0.0, 0.94), (0.20, 0.86), (0.36, 1.14), (0.62, 1.02), (1.0, 1.0)]),
                avance=T(t, [(0.0, 0.0), (0.20, -0.8), (0.36, 1.8), (0.62, 0.8), (1.0, 0.0)]),
                ojos=T(t, [(0.0, 1.25), (0.20, 1.1), (0.34, 1.5), (0.70, 1.3), (1.0, 1.0)]),
                brillo=T(t, [(0.0, 1.35), (0.34, 2.0), (0.70, 1.5), (1.0, 1.0)]))


# ---- LOS MUTANTES DEL SLIME PROFUNDO (07/10) ----
# LA TRANSFORMACION del profundo al ARRECIFE (el gris se le cae a placas y debajo esta el mar; le salen los corales uno a
# uno) y del arrecife a la ESCARCHA (el mar se le cae a placas, los corales se le van y le sale la escarcha): como las demas.
anim_evolucion_mar = anim_evolucion_toxica


# ESQUIRLAS DE CORAL (el arrecife, sin carga): se encoge, AGITA el coral de un lado a otro y, de un respingo, los corales se
# le encogen (los trozos que salen volando los pone el juego) y le vuelven a crecer.
def anim_sacudir(t):
    return POSE(squash=T(t, [(0.0, 1.0), (0.15, 0.88), (0.30, 0.92), (0.45, 0.86), (0.58, 1.18), (0.75, 0.96),
                             (1.0, 1.0)]),
                bote=T(t, [(0.0, 0.0), (0.50, 0.0), (0.58, 0.30), (0.72, 0.0), (1.0, 0.0)]),
                sacude=T(t, [(0.0, 0.0), (0.12, 1.0), (0.24, -1.0), (0.36, 1.0), (0.48, -0.6), (0.58, 0.0), (1.0, 0.0)]),
                coral=T(t, [(0.0, 1.0), (0.50, 1.10), (0.58, 0.70), (0.75, 0.80), (1.0, 1.0)]))


# ALIENTO GELIDO (la escarcha, sin carga): coge aire (se hincha), y SOPLA hacia delante de golpe: se vacia echandose un poco
# hacia delante (el vaho lo pone el juego) y se asienta.
def anim_soplar(t):
    return POSE(squash=T(t, [(0.0, 1.0), (0.25, 1.20), (0.38, 1.24), (0.50, 0.80), (0.70, 0.88), (0.86, 1.04),
                             (1.0, 1.0)]),
                bote=T(t, [(0.0, 0.0), (0.25, 0.25), (0.38, 0.30), (0.50, -0.10), (0.70, 0.0), (1.0, 0.0)]),
                avance=T(t, [(0.0, 0.0), (0.38, -0.6), (0.50, 1.6), (0.75, 0.8), (1.0, 0.0)]))


# CARAMBANOS (la escarcha, sin carga): se encoge, da un BOTE y al caer se le desprenden los carambanos (los que caen
# delante los pone el juego); le vuelven a crecer.
def anim_carambanos(t):
    return POSE(squash=T(t, [(0.0, 1.0), (0.18, 0.80), (0.34, 1.20), (0.50, 1.10), (0.62, 0.74), (0.78, 1.06),
                             (1.0, 1.0)]),
                bote=T(t, [(0.0, 0.0), (0.18, 0.0), (0.34, 0.80), (0.50, 0.70), (0.62, 0.0), (0.78, 0.10), (1.0, 0.0)]),
                carambanos=T(t, [(0.0, 1.0), (0.50, 1.15), (0.62, 0.0), (0.80, 0.15), (1.0, 1.0)]))


# LA TRANSFORMACION DEL REY (07/10): TIRANO = tiembla, se le va la corona de gel y le crecen las esquirlas de cristal
# una a una, le cae el manto por la espalda hasta el suelo y frunce el ceño. DESTRONADO = un golpe seco: la corona se
# le ladea, se le parten las puntas y se le caen dos, el manto se le rasga, y se le caen los parpados. 1,8 s.
def anim_evolucion_rey(t):
    tiembla = (1.0 if int(t * 14) % 2 == 0 else -1.0) * (1.0 - _paso(t, 0.25, 0.32))
    if FORMA == 'tirano':
        return POSE(squash=T(t, [(0.0, 1.0), (0.30, 1.0), (0.40, 1.18), (0.55, 1.04), (0.70, 1.12), (0.84, 0.88),
                                 (0.94, 1.03), (1.0, 1.0)]) + 0.05 * tiembla * (t < 0.32),
                    evo=T(t, [(0.0, 0.0), (0.10, 0.0), (0.90, 1.0), (1.0, 1.0)]))
    return POSE(squash=T(t, [(0.0, 1.0), (0.18, 1.10), (0.28, 0.78), (0.40, 0.92), (0.60, 0.86), (0.80, 0.94),
                             (1.0, 0.96)]) + 0.04 * tiembla * (t < 0.32),
                evo=T(t, [(0.0, 0.0), (0.20, 0.0), (0.30, 0.45), (0.85, 1.0), (1.0, 1.0)]))


# EL DECRETO (el Rey tirano, sin carga): se yergue, ALZA LA CORONA sobre la cabeza y la sostiene un instante (la orden),
# se echa un poco hacia delante señalando y la corona le vuelve a su sitio. 1,2 s.
def anim_decreto(t):
    return POSE(squash=T(t, [(0.0, 1.0), (0.20, 0.88), (0.38, 1.20), (0.62, 1.16), (0.78, 0.92), (1.0, 1.0)]),
                avance=T(t, [(0.0, 0.0), (0.62, 0.0), (0.74, 1.8), (1.0, 0.0)]),
                alza=T(t, [(0.0, 0.0), (0.20, 0.0), (0.40, 1.0), (0.66, 1.0), (0.84, 0.0), (1.0, 0.0)]))


# LAS ESQUIRLAS DE LA CORONA (el Rey destronado, sin carga): se zarandea la corona rota de un lado a otro (se arranca los
# trozos), se encoge y las LANZA con un respingo hacia delante (las esquirlas las pone el juego). 0,85 s.
def anim_esquirlas(t):
    return POSE(squash=T(t, [(0.0, 1.0), (0.15, 0.90), (0.45, 0.86), (0.58, 1.16), (0.75, 0.96), (1.0, 1.0)]),
                avance=T(t, [(0.0, 0.0), (0.50, -0.8), (0.60, 1.6), (1.0, 0.0)]),
                sacude=T(t, [(0.0, 0.0), (0.12, 1.0), (0.24, -1.0), (0.36, 1.0), (0.48, -0.5), (0.58, 0.0), (1.0, 0.0)]))


def anim_nacer(t):
    # Al reves: del charco se levanta y se rehace (las crias del Rey).
    return POSE(squash=T(t, [(0.0, 0.42), (0.20, 0.48), (0.40, 0.66), (0.60, 0.92), (0.76, 1.16), (0.88, 0.94), (1.0, 1.0)]),
                derretido=T(t, [(0.0, 1.0), (0.20, 0.90), (0.40, 0.62), (0.60, 0.28), (0.76, 0.0), (1.0, 0.0)]),
                bote=T(t, [(0.0, 0.0), (0.60, 0.0), (0.76, 0.40), (0.88, 0.0), (1.0, 0.0)]))


def anim_encaje(t):
    return POSE(squash=T(t, [(0.0, 0.64), (0.34, 1.18), (0.67, 0.93), (1.0, 1.0)]),
                avance=-T(t, [(0.0, 1.0), (0.34, 0.55), (0.67, 0.18), (1.0, 0.0)]) * ENCAJE_RETRO,
                bote=T(t, [(0.0, 0.0), (0.34, 0.45), (0.67, 0.0), (1.0, 0.0)]))


ANIMS = {
    'idle': (8, 4.0, True, 8, anim_idle),
    'walk': (8, 8.0, True, 8, anim_walk),
    'embestida': (8, 10.0, False, 8, anim_embestida),
    'inflar': (8, 9.0, False, 8, anim_inflar),
    'hinchado': (8, 8.0, True, 8, anim_hinchado),
    'deshincharse': (8, 10.0, False, 8, anim_deshincharse),
    'encogido': (8, 12.0, True, 8, anim_encogido),
    'aplaston': (8, 14.0, False, 8, anim_aplaston),
    'ignicion': (8, 12.0, False, 8, anim_ignicion),
    'brote': (8, 10.0, False, 8, anim_brote),
    'escupir': (8, 12.0, False, 8, anim_escupir),
    'nacer': (8, 10.0, False, 8, anim_nacer),
    'muerte': (8, 10.0, False, 8, anim_muerte),
    'encaje': (4, 18.0, False, 8, anim_encaje),
}


# Las del slime NORMAL y nada mas: quieto, andar, embestida (su basico, el Placaje y el Doble embate), inflar, hinchado,
# aplaston y deshincharse (el Reventon), encajar y morir (el cadaver es su ultimo fotograma).
ANIMS_BROTADO = ('idle', 'walk', 'embestida', 'inflar', 'hinchado', 'aplaston', 'deshincharse', 'encaje', 'muerte')
if BROTADO or FORMA == 'punzante':
    ANIMS = {k: v for k, v in ANIMS.items() if k in ANIMS_BROTADO}
# COMER: todos los enemigos comen cristales, pero de momento solo el slime NORMAL y su brotado la llevan (uno a uno).
# EVOLUCION: la transformacion de normal a brotado vive en la hoja del BROTADO (empieza del tamaño del normal).
# Las del VENENOSO y nada mas (06/10): quieto, andar, embestida (el basico y el Placaje), escupir (Rociada y
# Escupitajo), encajar y morir.
ANIMS_TOXICO = ('idle', 'walk', 'embestida', 'escupir', 'encaje', 'muerte')
if TOXICO:
    ANIMS = {k: v for k, v in ANIMS.items() if k in ANIMS_TOXICO}
    ANIMS['evolucion'] = (18, 10.0, False, 8, anim_evolucion_toxica)
    ANIMS['aspirar'] = (8, 12.0, True, 8, anim_aspirar)
    ANIMS['exhalar'] = (10, 12.0, False, 8, anim_exhalar)
if FORMA == 'pestilente':
    ANIMS['soltar_burbujas'] = (10, 12.0, False, 8, anim_soltar_burbujas)
# LOS DEL DE FUEGO (06/10): la CENIZA, con las del de fuego (Escupitajo de brasas y Sacudida = escupir; Nube de ceniza =
# ignicion de carga y aplaston; Avivar brasas = ignicion); la OBSIDIANA, sin fuego: embestida (Embestida cortante),
# escupir (Esquirlas), erizar/expandir (Estallido de agujas) y afilar (Afilarse). Las dos, comer y su evolucion.
ANIMS_CENIZA = ('idle', 'walk', 'embestida', 'escupir', 'ignicion', 'aplaston', 'encaje', 'muerte')
ANIMS_OBSIDIANA = ('idle', 'walk', 'embestida', 'escupir', 'encaje', 'muerte')
if FORMA == 'ceniza':
    ANIMS = {k: v for k, v in ANIMS.items() if k in ANIMS_CENIZA}
    ANIMS['evolucion'] = (18, 10.0, False, 8, anim_evolucion_roca)
if FORMA == 'obsidiana':
    ANIMS = {k: v for k, v in ANIMS.items() if k in ANIMS_OBSIDIANA}
    ANIMS['evolucion'] = (18, 10.0, False, 8, anim_evolucion_roca)
    ANIMS['erizar'] = (8, 12.0, True, 8, anim_erizar)
    ANIMS['expandir'] = (10, 12.0, False, 8, anim_expandir)
    ANIMS['afilar'] = (12, 12.0, False, 8, anim_afilar)
# LOS DEL ABISAL (06/10): las del abisal (Reventon y Presion: inflar, hinchado, aplaston, deshincharse, encogido; la Tromba:
# escupir) + su transformacion, comer y las de sus ataques: estrellas/lluvia (Lluvia de estrellas), constelar
# (Constelacion), eclipse (Eclipse; el Agujero negro carga encogido y suelta escupiendo); el de mil ojos, ademas, cegar
# (Parpadeo cegador) y fijar/mirada (Mirada estelar).
ANIMS_ABISAL = ('idle', 'walk', 'embestida', 'escupir', 'inflar', 'hinchado', 'aplaston', 'deshincharse', 'encogido',
                'encaje', 'muerte')
# LOS DEL PROFUNDO (07/10): las del profundo (Reventon: inflar, hinchado, aplaston, deshincharse) + su transformacion,
# comer y las de sus ataques. ARRECIFE: Reventon de marea (el Reventon), Chorro a presion (escupir), Esquirlas de coral
# (sacudir) y su Doble embate (embestida). ESCARCHA: Estallido helado (el Reventon), Aliento gelido (soplar) y
# Carambanos (carambanos).
ANIMS_PROFUNDO = ('idle', 'walk', 'embestida', 'inflar', 'hinchado', 'aplaston', 'deshincharse', 'encaje', 'muerte')
if MAR:
    ANIMS = {k: v for k, v in ANIMS.items() if k in ANIMS_PROFUNDO + (('escupir',) if FORMA == 'arrecife' else ())}
    ANIMS['evolucion'] = (18, 10.0, False, 8, anim_evolucion_mar)
    if FORMA == 'arrecife':
        ANIMS['sacudir'] = (10, 12.0, False, 8, anim_sacudir)
    else:
        ANIMS['soplar'] = (10, 12.0, False, 8, anim_soplar)
        ANIMS['carambanos'] = (10, 12.0, False, 8, anim_carambanos)
if NOCHE:
    ANIMS = {k: v for k, v in ANIMS.items() if k in ANIMS_ABISAL}
    ANIMS['evolucion'] = (18, 10.0, False, 8, anim_evolucion_noche)
    ANIMS['estrellas'] = (8, 10.0, True, 8, anim_estrellas)
    ANIMS['lluvia'] = (10, 12.0, False, 8, anim_lluvia)
    ANIMS['eclipse'] = (12, 10.0, False, 8, anim_eclipse)
    if FORMA == 'cielo':
        ANIMS['constelar'] = (10, 12.0, False, 8, anim_constelar)
    else:
        ANIMS['cegar'] = (10, 12.0, False, 8, anim_cegar)
        ANIMS['fijar'] = (8, 12.0, True, 8, anim_fijar)
        ANIMS['mirada'] = (10, 12.0, False, 8, anim_mirada)
# EL REY (07/10): SOLO LAS SUYAS (Aplastamiento = inflar>aplaston>deshincharse; Escision y Marea = escupir; el Brote =
# inflar>hinchado de carga y brote; nacer, la de sus crias) + comer. Ignicion y encogido eran del generador comun: fuera.
ANIMS_REY = ('idle', 'walk', 'embestida', 'inflar', 'hinchado', 'aplaston', 'deshincharse', 'escupir', 'brote', 'nacer',
             'encaje', 'muerte')
if REY:
    ANIMS = {k: v for k, v in ANIMS.items() if k in ANIMS_REY}
    ANIMS['comer'] = (12, 10.0, False, 8, anim_comer)
    if FORMA != 'rey':
        ANIMS['evolucion'] = (18, 10.0, False, 8, anim_evolucion_rey)
    if FORMA == 'tirano':
        ANIMS['decreto'] = (12, 10.0, False, 8, anim_decreto)
    if FORMA == 'destronado':
        # (nadie le sigue: ni Brote ni crias)
        ANIMS.pop('brote', None); ANIMS.pop('nacer', None)
        ANIMS['esquirlas'] = (10, 12.0, False, 8, anim_esquirlas)
# (el venenoso tambien come cristales: 06/10, al hacer su arbol; el abisal y los suyos, al hacer el suyo)
if VAR in ('s100', 'mut120', 'evo2', 'pun120', 's115', 'mia138', 'pes152', 'lava160', 'cen192', 'obs211', 's170',
           's150', 'arr180', 'esc198',
           'cie204', 'ojo224'):
    ANIMS['comer'] = (12, 10.0, False, 8, anim_comer)
if VAR == 'pun120':
    ANIMS['evolucion'] = (18, 10.0, False, 8, anim_evolucion_punzante)
    ANIMS['lanzar_puas'] = (8, 12.0, False, 8, anim_lanzar_puas)
if VAR in ('pun120', 'evo2'):
    ANIMS['erizar'] = (8, 12.0, True, 8, anim_erizar)
    ANIMS['expandir'] = (10, 12.0, False, 8, anim_expandir)
if VAR == 'mut120':
    ANIMS['evolucion'] = (18, 10.0, False, 8, anim_evolucion)
if VAR == 'evo2':
    # (se llama 'evolucion' igual que la del brotado: cada hoja lleva la transformacion que lleva HASTA ella)
    ANIMS['evolucion'] = (18, 10.0, False, 8, anim_evolucion2)
    ANIMS['lanzar_puas'] = (8, 12.0, False, 8, anim_lanzar_puas)
    # (y la que viene del PUNZANTE: el brotado punzante se alcanza por los dos lados)
    ANIMS['evolucion_punzante'] = (18, 10.0, False, 8, anim_evolucion_desde_punzante)


VIEJOS = {'s170': 'slime_556faa_1.70', 's115': 'slime_47d552_1.15', 's150': 'slime_556a80_1.50', 's100': 'slime_ff2b2b_1.00',
          'rey280': 'slime_55b8ff_2.80_corona', 'lava160': 'slime_ff862b_1.60_lava'}
