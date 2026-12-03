# TROZO 1 de slime_sdf.py (03/12): lo ejecuta slime_sdf.py en SU espacio de nombres (no se importa solo).
def hexc(h):
    return tuple(int(h[i:i + 2], 16) / 255.0 for i in (0, 2, 4))

def osc(c, k):
    return tuple(x * (1.0 - k) for x in c)

def cla(c, k):
    return tuple(x + (1.0 - x) * k for x in c)

# LAS VARIANTES: tamaño, forma y el color con el que se pintan las hojas (el BASE del cargador, que tiñe al del piso).
VARIANTES = {
    's100': (1.00, 'normal', 'ff2b2b'),
    's115': (1.15, 'normal', '47d552'),
    's150': (1.50, 'normal', '556a80'),
    's170': (1.70, 'normal', '556faa'),
    'lava160': (1.60, 'lava', 'ff862b'),
    'rey280': (2.80, 'rey', '55b8ff'),
    'mut120': (1.20, 'brotado', 'ff2b2b'),
    # LA 2a EVOLUCION (05/10, idea suya): el brotado con los cristales ya POR FUERA como puas. Un poco mas grande que el
    # brotado (x1.1, aprobado el 06/10: "quiero que sea un poco mas grande que el brotado").
    'evo2': (1.32, 'puas', 'ff2b2b'),
    # EL SLIME PUNZANTE (06/10, la version C de slime_versiones: "es justo lo que queria"): el OTRO mutante de 1a categoria
    # del slime normal. Puas de cristal por fuera con su costra, sin yemas; pasiva de espinas y su ataque, EXPANDIR PUAS.
    'pun120': (1.20, 'punzante', 'ff2b2b'),
    # LOS MUTANTES DEL SLIME VENENOSO (06/10, lo eligio el jefe de slime_veneno_versiones.py 'elegido'): UNA LINEA.
    # SLIME DE MIASMA (1a, x1,2 del venenoso): poros abiertos por donde le sale el humo A RATOS (el humo lo pone el juego,
    # en sitios al azar). SLIME PESTILENTE (2a, x1,1 del miasma): ademas, burbujitas por toda la piel (las que revientan
    # al azar las pone el juego). Solo con las anims del VENENOSO (+ comer, evolucion, aspirar/exhalar, soltar_burbujas).
    'mia138': (1.38, 'miasma', '47d552'),
    'pes152': (1.518, 'pestilente', '47d552'),
    # LOS MUTANTES DEL SLIME DE FUEGO (06/10, lo eligio el jefe de slime_fuego_versiones.py): UNA LINEA, el fuego se va
    # ENFRIANDO. CENIZA Y BRASA (1a, x1,2 del de fuego): costra de ceniza gris con las grietas en brasa y lascas a medio
    # caer. OBSIDIANA (2a, x1,1 de la ceniza): cristal volcanico negro y brillante, lava entre las placas y AGUJAS.
    'cen192': (1.92, 'ceniza', 'ff862b'),
    'obs211': (2.112, 'obsidiana', 'ff862b'),
    # LOS MUTANTES DEL SLIME ABISAL (06/10, lo eligio el jefe de slime_abisal_versiones.py 'elegido'): UNA LINEA.
    # SLIME DE CIELO NOCTURNO (1a, x1,2 del abisal): un trozo de cielo, azul noche translucido con las ESTRELLAS dentro.
    # SLIME DE MIL OJOS (2a, x1,1 del cielo): el mismo cielo con sus estrellas y OJOS al azar por toda la cupula
    # (torcidos, de tamaños y colores mezclados); cada grupo de ojos parpadea por su cuenta (GRUPOS_PARPADO).
    'cie204': (2.04, 'cielo', '556faa'),
    'ojo224': (2.244, 'milojos', '556faa'),
    # LOS MUTANTES DEL SLIME PROFUNDO (07/10, lo eligio el jefe de slime_profundo_versiones.py): UNA LINEA, cuanto mas
    # hondo mas frio. SLIME DE ARRECIFE (1a, x1,2 del profundo): gel azul mar con un trozo de arrecife encima (coral
    # cerebro, tubos, anemona y una ramita). SLIME DE ESCARCHA (2a, x1,1 del arrecife): gel azul hielo con escarcha a
    # parches y carambanos (la cara libre).
    'arr180': (1.80, 'arrecife', '556a80'),
    'esc198': (1.98, 'escarcha', '556a80'),
    # LOS MUTANTES DEL REY SLIME (07/10, lo eligio el jefe de slime_rey_versiones.py: "dios"): UNA LINEA, x1,1 (la tabla
    # de jefe). TIRANO (1a): corona de CRISTAL (los que se ha comido) y MANTO real con armiño, cejas fruncidas.
    # DESTRONADO (2a, del mismo tamaño): la corona ROTA y ladeada, el manto ROTO (rajas, agujeros), los ojos caidos.
    'tir308': (3.08, 'tirano', '55b8ff'),
    'des308': (3.08, 'destronado', '55b8ff'),
}
VAR = os.environ.get('SLIME_VAR', 's170')
ESCALA, FORMA, COLOR = VARIANTES[VAR]
SALIDA = os.environ.get('SLIME_SALIDA') or 'assets/sprites/enemigos/slime_sdf_%s/' % VAR
# El nucleo (y su cristal) dentro del gel: TODOS los de gel (07/10, su aviso: "todos menos el normal estan mal, no se les
# ve el nucleo ni el cristal"). Los de ROCA (fuego, ceniza, obsidiana) no: no se transparentan. El Rey, con sus versiones.
CON_NUCLEO = VAR in ('s100', 'mut120', 'evo2', 'pun120', 's115', 'mia138', 'pes152', 's150', 's170', 'cie204', 'ojo224',
                     'arr180', 'esc198', 'rey280', 'tir308', 'des308')
# Las dos evoluciones del slime normal comparten cuerpo (yemas, tercer cuerno, ojos de mas).
BROTADO = FORMA in ('brotado', 'puas')
# Las dos del venenoso comparten piel (poros; la 2a, burbujas).
TOXICO = FORMA in ('miasma', 'pestilente')
# Los de ROCA Y LAVA (el de fuego y sus mutantes): placas con las juntas encendidas, sin gel translucido.
ROCA = FORMA in ('lava', 'ceniza', 'obsidiana')
# Los dos del abisal comparten cuerpo de noche con estrellas.
NOCHE = FORMA in ('cielo', 'milojos')
# Los dos del profundo: el gel de antes se les cae a placas al transformarse (como el cielo).
MAR = FORMA in ('arrecife', 'escarcha')
# EL REY Y SUS MUTANTES (07/10): cuerpo de PUDIN (asienta por su peso; en el aire se hace bola) y corona.
REY = FORMA in ('rey', 'tirano', 'destronado')


def _lienzo(escala):
    u = 34.0 * escala / 1.15
    w = int(math.ceil(u * 1.66)); h = int(math.ceil(u * 1.52))
    w += w % 2; h += h % 2
    return (w, h), (w * 0.5, h * 1.12 / 1.52)


def _materiales(forma, color):
    c = hexc(color)
    # EL GEL: sombra, base, luz y el BRILLO especular (casi blanco), que pone el motor donde la cupula mira a la luz.
    gel = [osc(c, 0.30), c, cla(c, 0.28), cla(c, 0.62)]
    if forma == 'lava':
        return {
            'gel':    [(0.32, 0.06, 0.10), (0.44, 0.10, 0.12), (0.62, 0.20, 0.16), (0.80, 0.42, 0.30)],
            'lava':   [c, c, (1.0, 0.86, 0.34)],
            'ojo':    [(1.0, 0.99, 0.92)] * 3,
            'gema':   [(1.0, 0.95, 0.72)] * 3,
            # (07/10: TODOS los slimes parpadean; el parpado, de su roca)
            'parpado': [(0.32, 0.06, 0.10), (0.44, 0.10, 0.12), (0.62, 0.20, 0.16)],
            'pestana': [(0.12, 0.02, 0.04)] * 3,
        }
    if forma == 'ceniza':
        # LA CENIZA: costra gris; la BRASA de las grietas, mas roja y apagada que la lava.
        brasa = [(0.62, 0.12, 0.05), (0.86, 0.28, 0.08), (1.0, 0.52, 0.18)]
        return {
            'gel':    [(0.26, 0.24, 0.24), (0.40, 0.38, 0.37), (0.55, 0.53, 0.51), (0.62, 0.60, 0.58)],
            'lava':   brasa,
            'chispa': [brasa[1], brasa[2], brasa[2]],
            'ojo':    [(1.0, 0.99, 0.92)] * 3,
            'gema':   [(1.0, 0.95, 0.72)] * 3,
            'parpado': [(0.26, 0.24, 0.24), (0.40, 0.38, 0.37), (0.55, 0.53, 0.51)],
            'pestana': [(0.12, 0.10, 0.10)] * 3,
            # (transformandose: la roca ROJA del de fuego que se le cae a placas)
            'antes':  [(0.32, 0.06, 0.10), (0.44, 0.10, 0.12), (0.62, 0.20, 0.16), (0.80, 0.42, 0.30)],
        }
    if forma == 'obsidiana':
        # LA OBSIDIANA: negra con reflejo violaceo y su BRILLO especular; la lava entre las placas, la de siempre.
        # (su referencia, 06/10: cristal negro TALLADO, las caras que dan a la luz grises y el reflejo casi blanco)
        obs = [(0.03, 0.02, 0.04), (0.09, 0.08, 0.11), (0.30, 0.28, 0.34), (0.86, 0.84, 0.92)]
        return {
            'gel':    obs,
            'obsidiana': [(0.04, 0.03, 0.06), (0.10, 0.08, 0.13), (0.26, 0.22, 0.32), (0.75, 0.70, 0.85)],
            'lava':   [c, c, (1.0, 0.86, 0.34)],
            'chispa': [(1.0, 1.0, 1.0)] * 3,
            # LAS CARAS: cada una de un tono (negra, gris humo, violacea), y LA ARISTA clara entre ellas.
            # (el reflejo, gris claro y no blanco: una cara entera de blanco era demasiado)
            # (06/10, su diagnostico: en Expandir, mirando a una direccion, una cara salia GRIS y parpadeaba al estirarse el
            # cuerpo: la luz de las caras, solo un poco mas clara que su base, y SIN reflejo; el brillo, en aristas y chispas)
            'cara1':  [(0.02, 0.02, 0.03), (0.06, 0.05, 0.08), (0.11, 0.10, 0.14)],
            'cara2':  [(0.07, 0.06, 0.09), (0.14, 0.13, 0.17), (0.20, 0.19, 0.24)],
            'cara3':  [(0.05, 0.03, 0.08), (0.10, 0.08, 0.15), (0.16, 0.13, 0.22)],
            # (las aristas en sombra casi no se ven; solo brillan las que dan a la luz)
            'arista': [(0.10, 0.09, 0.13), (0.26, 0.25, 0.31), (0.88, 0.86, 0.96)],
            'ojo':    [(1.0, 0.99, 0.92)] * 3,
            'gema':   [(1.0, 0.95, 0.72)] * 3,
            'parpado': obs[:3],
            'pestana': [(0.02, 0.01, 0.03)] * 3,
            # (transformandose: la CENIZA gris que se le cae a placas)
            'antes':  [(0.26, 0.24, 0.24), (0.40, 0.38, 0.37), (0.55, 0.53, 0.51), (0.62, 0.60, 0.58)],
        }
    if forma in ('arrecife', 'escarcha'):
        # EL ARRECIFE: el gel azul mar y sus corales, cada uno de su color. LA ESCARCHA: el gel azul hielo, la escarcha
        # casi blanca y los carambanos. 'antes' = el gel de lo que era (transformandose): el gris del profundo o el mar.
        mar = (0.12, 0.38, 0.55)
        hielo = (0.45, 0.68, 0.86)
        g = mar if forma == 'arrecife' else hielo
        gel_m = [osc(g, 0.35), g, cla(g, 0.28 if forma == 'arrecife' else 0.35),
                 cla(g, 0.60) if forma == 'arrecife' else (0.97, 1.0, 1.0)]
        antes = gel if forma == 'arrecife' else [osc(mar, 0.35), mar, cla(mar, 0.28), cla(mar, 0.60)]
        return {'gel': gel_m, 'cuerno': gel_m, 'lava': gel_m, 'ojo': [(1.0, 0.97, 0.72)] * 3,
                'gema': [(1.0, 0.95, 0.72)] * 3,
                'nucleo': [osc(g, 0.62), osc(g, 0.48), osc(g, 0.30)],
                'cristal': [(0.30, 0.72, 0.85), (0.55, 0.95, 1.0), (0.85, 1.0, 1.0), (1.0, 1.0, 1.0)],
                'parpado': [osc(g, 0.12), g, cla(g, 0.12)], 'pestana': [osc(g, 0.62)] * 3,
                'coral_r': [(0.62, 0.20, 0.24), (0.92, 0.42, 0.40), (1.0, 0.66, 0.58)],
                'coral_m': [(0.40, 0.20, 0.52), (0.62, 0.38, 0.78), (0.82, 0.62, 0.95)],
                'coral_a': [(0.60, 0.52, 0.20), (0.86, 0.78, 0.38), (0.98, 0.94, 0.62)],
                'anemona': [(0.20, 0.55, 0.40), (0.38, 0.85, 0.58), (0.70, 1.0, 0.78)],
                'punta_a': [(0.95, 0.55, 0.80)] * 3,
                'escarcha': [(0.62, 0.76, 0.88), (0.80, 0.90, 0.98), (0.94, 0.98, 1.0)],
                'carambano': [(0.55, 0.75, 0.90), (0.78, 0.90, 1.0), (0.95, 1.0, 1.0)],
                'antes': antes}
    if forma in ('cielo', 'milojos'):
        # EL CIELO DE NOCHE: el gel azul noche (translucido); LAS ESTRELLAS, blancas y azuladas (siempre en su luz); los
        # OJOS de la 2a: el blanco encendido, los iris de siete colores y la pupila negra.
        noche = (0.08, 0.09, 0.24)
        gel_n = [osc(noche, 0.4), noche, cla(noche, 0.18), cla(noche, 0.55)]
        return {'gel': gel_n, 'cuerno': gel_n, 'lava': gel_n, 'ojo': [(1.0, 0.97, 0.72)] * 3,
                'gema': [(1.0, 0.95, 0.72)] * 3,
                'estrella': [(0.80, 0.88, 1.0), (0.92, 0.96, 1.0), (1.0, 1.0, 1.0)],
                'blanco': [(1.0, 1.0, 0.97)] * 3,
                'iris_v': [(0.45, 1.0, 0.45)] * 3, 'iris_m': [(1.0, 0.35, 0.95)] * 3,
                'iris_c': [(0.30, 0.95, 1.0)] * 3, 'iris_a': [(1.0, 0.92, 0.25)] * 3,
                'iris_n': [(1.0, 0.55, 0.15)] * 3, 'iris_r': [(1.0, 0.25, 0.30)] * 3,
                'iris_p': [(0.65, 0.45, 1.0)] * 3,
                'pupila': [(0.02, 0.02, 0.04)] * 3,
                'parpado': gel_n[:3], 'pestana': [(0.02, 0.02, 0.06)] * 3,
                # (07/10) EL NUCLEO, algo mas oscuro que la noche, y EL CRISTAL de siempre
                'nucleo': [osc(noche, 0.75), osc(noche, 0.6), osc(noche, 0.4)],
                'cristal': [(0.30, 0.72, 0.85), (0.55, 0.95, 1.0), (0.85, 1.0, 1.0), (1.0, 1.0, 1.0)],
                # (transformandose: el gel azul del ABISAL, que se le abre a placas)
                'antes': gel}
    # La corona del Rey, de su gel mas claro.
    orn = [cla(c, 0.05), cla(c, 0.28), cla(c, 0.5), cla(c, 0.85)]
    return {'gel': gel, 'cuerno': orn, 'lava': gel, 'ojo': [(1.0, 0.97, 0.72)] * 3, 'gema': [(1.0, 0.95, 0.72)] * 3,
            # EL NUCLEO (oscuro y denso) y EL CRISTAL (el cian de los del juego), que se ven a traves del gel.
            # SUTILES (05/10: "se ven muy cargados, que sean mucho mas sutiles"): el nucleo, solo algo mas oscuro que el gel.
            'nucleo': [osc(c, 0.62), osc(c, 0.48), osc(c, 0.30)],
            'cristal': [(0.30, 0.72, 0.85), (0.55, 0.95, 1.0), (0.85, 1.0, 1.0), (1.0, 1.0, 1.0)],
            # EL PARPADO (el gel que tapa el ojo al parpadear, opaco) y LA RAYA del ojo cerrado.
            'parpado': [osc(c, 0.12), c, cla(c, 0.12)],
            'pestana': [osc(c, 0.62)] * 3,
            # LA COSTRA (2a evolucion): gel cuajado y opaco alrededor de donde le sale una pua.
            'costra': [osc(c, 0.55), osc(c, 0.38), osc(c, 0.18)],
            # LA AMPOLLA (mutantes del venenoso): el borde de los poros y las burbujas, verde amarillento claro y opaco.
            'ampolla': [osc((0.74, 0.95, 0.36), 0.22), (0.74, 0.95, 0.36), cla((0.74, 0.95, 0.36), 0.35),
                        cla((0.74, 0.95, 0.36), 0.75)],
            # EL REY (07/10): la gema roja del aro; la corona de CRISTAL del tirano (opaca, va por fuera); EL MANTO
            # (terciopelo morado; el del destronado, desvaido), EL ARMIÑO con sus motas y LAS CEJAS del tirano.
            'gema_r': [(1.0, 0.25, 0.32)] * 3,
            'cristal_f': [(0.22, 0.55, 0.72), (0.45, 0.88, 1.0), (0.80, 1.0, 1.0), (1.0, 1.0, 1.0)],
            'manto': [(0.16, 0.05, 0.22), (0.32, 0.10, 0.42), (0.50, 0.22, 0.62)],
            'manto_d': [(0.20, 0.10, 0.24), (0.34, 0.18, 0.40), (0.46, 0.30, 0.52)],
            'armino': [(0.72, 0.74, 0.80), (0.92, 0.93, 0.96), (1.0, 1.0, 1.0)],
            'mota': [(0.05, 0.05, 0.08)] * 3,
            'ceja': [osc(c, 0.70)] * 3}


LIENZO, PIES = _lienzo(ESCALA)
BORDE = (0.16, 0.03, 0.05) if ROCA else ((0.02, 0.02, 0.06) if NOCHE else osc(hexc(COLOR), 0.58))
IRIS = ['iris_v', 'iris_m', 'iris_c', 'iris_a', 'iris_n', 'iris_r', 'iris_p']
MODELO = Modelo(ESCALA, LIENZO, PIES, _materiales(FORMA, COLOR), BORDE, suaves=('cuerpo',),
                brillan=('ojo', 'gema', 'punta_a', 'gema_r') + (('lava', 'chispa') if ROCA else ())
                + (('estrella', 'blanco', 'pupila') + tuple(IRIS) if NOCHE else ()), corta_suelo=True,
                especular=('gel', 'cuerno', 'cristal', 'ampolla', 'cristal_f'), umbral_especular=0.955,
                # EL GEL SE TRANSPARENTA (05/10): todo menos los ojos y las gemas, que son solidos. El de LAVA no: es roca.
                translucidos=() if ROCA else (('gel', 'cuerno', 'antes') if NOCHE or MAR else ('gel', 'cuerno')), alfa=0.72)
MODELO.alfa_dentro = 0.42
# Lo que brilla dentro (el cristal, el nucleo): el gel casi no lo tapa. Mezclados al 42 % salian GRISES (cian + rojo).
MODELO.claros_dentro = ('cristal', 'nucleo', 'estrella')
# PARPADEAN (05/10): el horno saca ademas <anim>_parpado.png, solo los ojos cerrados (el juego los pone a ratos).
# TODOS menos el Rey (07/10: el Rey, con sus versiones).
PARPADOS = VAR in ('s100', 'mut120', 'evo2', 'pun120', 's115', 'mia138', 'pes152', 's150', 'lava160', 'cen192', 'obs211',
                   's170', 'cie204', 'ojo224', 'arr180', 'esc198', 'rey280', 'tir308', 'des308')
# LOS MIL OJOS PARPADEAN CADA UNO POR SU CUENTA (06/10, lo pidio el jefe): sus ojos van en GRUPOS repartidos al azar y el
# horno saca una hoja de parpados por grupo (<anim>_parpado.png, <anim>_parpado2.png...); el juego pone cada una a su aire.
GRUPOS_PARPADO = 6 if FORMA == 'milojos' else 1
if FORMA == 'obsidiana':
    MODELO.especular = MODELO.especular + ('obsidiana',)
MODELO.alfa_claro = 0.25 if NOCHE else 0.45

# EL CUERPO (05/10, su referencia: una GOMINOLA de gel): una BOLA REDONDITA, solo un poco aplastada, posada. Ni disco (la primera vuelta, con los ojos en la coronilla) ni campana (la segunda llevaba
# una falda ancha fundida abajo: "porque es tan ancho abajo").
# Hundida: el suelo la corta a un tercio, asi apoya con una base ANCHA y blanda (al rozar el suelo con la panza
# redonda se leia como una bola sobre un plato).
CUERPO = np.array([0.0, 0.0, 9.0])
CUERPO_R = np.array([16.5, 16.5, 14.0])


def POSE(**k):
    # Los parametros del viejo (slime_sprites.gd), con sus mismas unidades:
    #   squash     alto del cuerpo (1 = reposo; < 1 aplastado y mas ancho, > 1 estirado y mas fino)
    #   derretido  0..1: se deshace en un charco (morir) o se rehace de el (nacer)
    #   bote       cuanto se despega del suelo (en BOTEs)      avance  hacia delante, en unidades
    #   encoge     tamaño entero (1 = el suyo): el brotado al morir se queda en menos (le salen las crias)
    #   yemas      0..1: cuanto asoman las yemas del brotado (al morir se le van)
    #   evo        0..1: la TRANSFORMACION de normal a brotado (0 = aun es el normal, de su tamaño; 1 = brotado entero)
    #   cerrados   los ojos CERRADOS (solo para sacar la hoja de los parpados, ver PARPADOS)
    #   evo2       0..1: la TRANSFORMACION de brotado a 2a evolucion (0 = aun es el brotado; 1 = con todas las puas)
    #   puas       largo de las puas de la 2a (1 = las suyas; al LANZARLAS se le van y le vuelven a crecer)
    #   poros      tamaño de los poros del miasma/pestilente (aspirando se le cierran; exhalando se le abren de golpe)
    #   burb       tamaño de las burbujas del pestilente (al SOLTARLAS se le hinchan, se le van y le vuelven a salir)
    #   (en el MIASMA, 'evo' = le salen los poros viniendo del venenoso; en el PESTILENTE, las burbujas viniendo del miasma)
    #   (en el BROTADO PUNZANTE, 'evo' = le brotan las yemas viniendo del punzante; en el PUNZANTE, sus puas viniendo del normal)
    #   brillo     tamaño de las estrellas del cielo nocturno y el de mil ojos (0 = apagadas: el Eclipse; > 1 = encendidas)
    #   ojos       lo abiertos que van los ojos del de mil ojos (> 1 = de par en par: el Parpadeo cegador, la Mirada)
    #   coral      tamaño de los corales del arrecife (las Esquirlas: se le encogen al soltarlas y le vuelven a crecer)
    #   sacude     -1..1: cuanto se le ladean los corales (las Esquirlas: los agita de un lado a otro)
    #   carambanos largo de los carambanos de la escarcha (al SOLTARLOS se le van y le vuelven a crecer)
    #   alza       cuanto se le levanta la corona al Rey tirano (el Decreto: la alza sobre la cabeza); en el destronado,
    #              'sacude' le zarandea la corona rota (las Esquirlas: se arranca los trozos)
    #   (en el ARRECIFE, 'evo' = el gris del profundo se le cae a placas y le salen los corales uno a uno; en la
    #   ESCARCHA, el mar se le cae a placas, los corales se le van y le sale la escarcha a parches)
    #   (en el CIELO, 'evo' = el gel del abisal se le abre a placas y le salen las estrellas; en el de MIL OJOS, se le abren
    #   los ojos uno a uno viniendo del cielo; y 'cerrados' = el GRUPO de ojos que cierra, 1..GRUPOS_PARPADO, o True = todos)
    p = dict(squash=1.0, derretido=0.0, bote=0.0, avance=0.0, encoge=1.0, yemas=1.0, evo=1.0, cerrados=False, evo2=1.0,
             puas=1.0, poros=1.0, burb=1.0, brillo=1.0, ojos=1.0, coral=1.0, carambanos=1.0, sacude=0.0, alza=0.0)
    p.update(k)
    return p


BOTE = 3.1
LUNGE = 5.5          # (el viejo, 8: mi slime es algo mayor y al sur se salia del lienzo por abajo)
ENCAJE_RETRO = 3.4


def _paso(x, a, b):
    """0 antes de 'a', 1 despues de 'b', suave entre medias."""
    u = min(1.0, max(0.0, (x - a) / max(b - a, 1e-6)))
    return u * u * (3 - 2 * u)


def _en(p):
    """El tamaño entero de esta pose: el 'encoge' y, transformandose, el del normal (1/1,2) creciendo al del brotado."""
    en = p.get('encoge', 1.0)
    if FORMA in ('brotado', 'punzante'):
        en *= 1.0 / 1.2 + (1.0 - 1.0 / 1.2) * _paso(p.get('evo', 1.0), 0.2, 0.6)
    elif FORMA in ('miasma', 'ceniza', 'cielo', 'arrecife'):
        en *= 1.0 / 1.2 + (1.0 - 1.0 / 1.2) * _paso(p.get('evo', 1.0), 0.2, 0.6)
    elif FORMA == 'obsidiana':
        en *= 1.0 / 1.1 + (1.0 - 1.0 / 1.1) * _paso(p.get('evo', 1.0), 0.15, 0.55)
    elif FORMA in ('pestilente', 'milojos', 'escarcha', 'tirano'):
        en *= 1.0 / 1.1 + (1.0 - 1.0 / 1.1) * _paso(p.get('evo', 1.0), 0.15, 0.55)
    elif FORMA == 'puas':
        # (transformandose desde el brotado o desde el punzante, empieza del tamaño de ellos: el brotado punzante es x1,1)
        g = min(p.get('evo', 1.0), p.get('evo2', 1.0))
        en *= 1.0 / 1.1 + (1.0 - 1.0 / 1.1) * _paso(g, 0.15, 0.55)
    return en


def huesos(p):
    # Solo se MUEVE (bote y avance): la forma -- aplastarse, estirarse, derretirse -- se hace cambiando la bola en
    # escena(), no escalando el hueso: aplastada al 15 % con una escala, el trazado de rayos atravesaba la figura.
    # (07/10, el Rey y sus mutantes) su base de pudin le da mas fondo: avanzando hacia la camara (embestida, comer,
    # encaje) se salia un pixel del lienzo por abajo. Avanza un poco menos.
    # Y al ENCAJAR (avance hacia atras) retrocede mucho menos: pesa (y el manto de sus mutantes se salia por delante).
    avance = p['avance'] * ((0.72 if p['avance'] >= 0.0 else 0.35) if REY else 1.0)
    return {'raiz': (np.eye(3), np.array([0.0, avance, p['bote'] * BOTE]))}


def _forma(p):
    """El centro y los radios de la bola en esta pose (conservando mas o menos el volumen)."""
    sq = p['squash']; de = p['derretido']
    sz = sq * (1.0 - 0.82 * de)
    # Mas ancho al aplastarse, con tope: derretido del todo se quedaba un charco que llenaba el lienzo entero.
    # (el lienzo del viejo deja poco sitio bajo el suelo: mirando al sur, un charco mas ancho se salia por abajo)
    sxy = min(1.0 / math.sqrt(max(sq, 0.2)) * (1.0 + 0.1 * de), 1.1)
    en = _en(p)
    R = CUERPO_R * np.array([sxy, sxy, sz]) * en
    C = np.array([CUERPO[0], CUERPO[1], CUERPO[2] * sz * en])
    return C, R, sz


def _superficie(d, C=CUERPO, R=CUERPO_R):
    """El punto del cuerpo en la direccion 'd' desde su centro."""
    d = np.array(d, dtype=float); d /= np.linalg.norm(d)
    k = 1.0 / math.sqrt(((d / R) ** 2).sum())
    return C + d * k, d


# LAS JUNTAS DE LAVA: un mosaico de placas sobre la bola (celdas de Voronoi en la esfera unidad); 'junta' es lo que
# falta para el borde entre dos placas.
_rng = np.random.default_rng(7)
_SEMILLAS = _rng.normal(size=(26, 3)); _SEMILLAS /= np.linalg.norm(_SEMILLAS, axis=1, keepdims=True)

def _junta(P, C, R):
    q = (P - C) / R
    q /= np.maximum(np.linalg.norm(q, axis=1, keepdims=True), 1e-6)
    d = np.linalg.norm(q[:, None, :] - _SEMILLAS[None, :, :], axis=2)
    d.sort(axis=1)
    return (d[:, 1] - d[:, 0]) * 0.5


# ---- EL REY SLIME Y SUS MUTANTES (07/10) ----
# EL CUERPO DE PUDIN (su diagnostico de slime_rey_versiones.py: el de hoy era "demasiado redondo"): la cupula algo mas
# baja, fundida con una BASE ancha y aplastada; asienta por su PESO. EN EL AIRE SE HACE BOLA (lo dijo el jefe: "cuando
# salte al aire para caer encima se hara bola, no tendra plano abajo"): la base se le recoge segun se despega.
# Devuelve la cupula (C, R): ahi van los ojos, la corona, el manto y el nucleo.
_CUP = np.array([1.0, 1.0, 13.2 / 14.0])


def _cuerpo_rey(e, C, R, pose):
    Cc = C * (8.0 / 9.0); Rc = R * _CUP
    # (07/10, su aviso: "la muerte se sale del lienzo") DERRITIENDOSE tambien se le recoge: el charco ya es ancho de por
    # si y con la base encima se salia por los lados.
    peso = (1.0 - _paso(pose['bote'], 0.02, 0.35)) * (1.0 - _paso(pose['derretido'], 0.0, 0.5))
    k = Rc[2] / 13.2
    Cb = np.array([0.0, 0.0, 2.4 * k])
    # (aplastado, la cupula ya se ensancha: la base no pasa de su ancho en reposo, o se salia del lienzo al encajar)
    ancho_b = min(Rc[0], CUERPO_R[0] * _en(pose)) * 17.2 / 16.5 * (0.55 + 0.45 * peso)
    Rb = np.array([ancho_b, ancho_b, 4.0 * k * (0.3 + 0.7 * peso)])
    e.add(lambda P: sd_elipsoide(P, Cc, Rc), 'gel', 0)
    e.add(lambda P: sd_elipsoide(P, Cb, Rb), 'gel', 0.5 + 2.5 * peso)
    return Cc, Rc


def _ladeo_rey(ang, centro):
    ca, sa = math.cos(ang), math.sin(ang)
    def g(P):
        Q = P - centro
        return np.stack([Q[:, 0] * ca + Q[:, 2] * sa, Q[:, 1], -Q[:, 0] * sa + Q[:, 2] * ca], axis=1) + centro
    return g


def _corona_rey(e, C, R, pose):
    """LA CORONA: un ARO VERTICAL sobre la coronilla, rigido (va montado en la cupula: sube y baja con ella, no se
    estira). El Rey, de su gel claro con cinco puntas, una gema en cada una y la roja delante (R1). El tirano, de
    CRISTAL: siete esquirlas irregulares, la de delante la mayor (transformandose, el gel se le va y le crecen las
    esquirlas). El destronado, la misma de cristal ROTA: ladeada, las puntas partidas y un hueco donde faltan dos."""
    en = _en(pose) * (1.0 - 0.85 * pose['derretido'])
    if en < 0.1:
        return
    top = C[2] + R[2] + pose['alza'] * 5.0 * en
    rr = (8.6 if FORMA == 'rey' else 8.0) * R[0] / 16.5
    z0, z1 = top - 3.2 * en, top + (0.8 if FORMA == 'rey' else 0.2) * en
    evo = pose['evo']
    gel = 1.0 if FORMA == 'rey' else (1.0 - _paso(evo, 0.15, 0.45) if FORMA == 'tirano' else 0.0)
    cris = 0.0 if FORMA == 'rey' else (_paso(evo, 0.30, 0.50) if FORMA == 'tirano' else 1.0)
    rota = _paso(evo, 0.20, 0.60) if FORMA == 'destronado' else 0.0
    giro = 0.42 * rota + 0.22 * pose['sacude']
    G = _ladeo_rey(giro, np.array([0.0, 0.0, top - 2.2 * en])) if abs(giro) > 0.01 else (lambda P: P)
    def aro(P, rr=rr, z0=z0, z1=z1, gros=1.0 * en, hueco=rota > 0.5):
        Q = G(P)
        d = np.abs(np.linalg.norm(Q[:, :2], axis=1) - rr) - gros
        d = np.maximum(d, np.maximum(z0 - Q[:, 2], Q[:, 2] - z1))
        if hueco:
            ang = np.mod(np.arctan2(Q[:, 1], Q[:, 0]), 2 * math.pi)
            d = np.maximum(d, np.minimum(ang - 0.95, 2.0 - ang) * 8.0)
        return d
    if gel > 0.05:
        if gel > 0.5:
            e.add(aro, 'cuerno', 0, 'corona')
        for k in range(5):
            a = k / 5.0 * 2 * math.pi + math.pi * 0.5
            u = np.array([math.cos(a), math.sin(a), 0.0]); t = np.array([-math.sin(a), math.cos(a), 0.0])
            bc = np.array([0.0, 0.0, z1 - 0.4 * en]) + u * rr
            bl, br = bc - t * 2.6 * en * gel, bc + t * 2.6 * en * gel
            tip = bc + u * 0.9 * en + np.array([0.0, 0.0, 5.5 * en * gel])
            e.add(lambda P, a=bl, b=br, c=tip: sd_triangulo(P, a, b, c, 0.7 * en), 'cuerno', 0, 'corona')
            e.add(lambda P, c=tip + np.array([0, 0, 0.6 * en]), r=1.2 * en * gel: sd_esfera(P, c, r), 'gema', 0, 'gema')
        pf = np.array([0.0, rr + 1.0 * en, (z0 + z1) / 2])
        e.add(lambda P, c=pf, r=1.1 * en * gel: sd_esfera(P, c, r), 'gema_r', 0, 'gema')
    if cris > 0.05:
        e.add(aro, 'cristal_f', 0, 'corona')
        rng = np.random.default_rng(4)
        for k in range(7):
            a = k / 7.0 * 2 * math.pi + math.pi * 0.5 + rng.uniform(-0.12, 0.12)
            alto = rng.uniform(5.0, 8.0) * (1.4 if k == 0 else 1.0)
            ancho = rng.uniform(1.2, 1.7); abre = rng.uniform(0.15, 0.4)
            parte = rng.uniform(0.35, 0.55)
            if FORMA == 'tirano':
                crece = _paso(evo, 0.30 + k * 0.05, 0.55 + k * 0.05)
            elif k in (2, 3):
                crece = 1.0 - _paso(rota, 0.3, 0.7)     # (las que se le caen)
            elif k != 0:
                crece = 1.0 - (1.0 - parte) * _paso(rota, 0.2, 0.6)
            else:
                crece = 1.0
            if crece < 0.08:
                continue
            partida = FORMA == 'destronado' and k != 0 and rota > 0.4
            u = np.array([math.cos(a), math.sin(a), 0.0])
            base = np.array([0.0, 0.0, z0 + (z1 - z0) * 0.45]) + u * rr
            dirc = u * abre + np.array([0.0, 0.0, 1.0]); dirc /= np.linalg.norm(dirc)
            h = alto * crece * en
            m = base + dirc * h * 0.65; b = base + dirc * h
            ra = ancho * en * min(1.0, 0.4 + crece); rb = ra * 0.8 if partida else 0.15
            e.add(lambda P, a=base, m=m, b=b, ra=ra, rb=rb: np.minimum(sd_cono(G(P), a, m, ra, ra * 0.9),
                  sd_cono(G(P), m, b, ra * 0.9, rb)), 'cristal_f', 0, 'corona')


def _manto_rey(e, C, R, pose):
    """EL MANTO, solo por detras: cae de la espalda al suelo, con el bajo y el cuello de armiño. El tirano,
    transformandose, le cae desde la espalda hasta el suelo; el destronado se le RASGA: bajo deshilachado, agujeros,
    rajas y el armiño arrancado a trozos."""
    en = _en(pose)
    k = R[2] / 13.2
    MC = C + np.array([0.0, -0.6 * en, 0.0]); MR = R * np.array([17.6 / 16.5, 17.6 / 16.5, 14.4 / 13.2])
    # (07/10) NO MAS ANCHO QUE EL CUERPO EN REPOSO: aplastado o derretido, el cuerpo se ensancha y el manto con el se salia
    # del lienzo por delante; asi se queda recogido detras (lo tapa el gel).
    tope = CUERPO_R[0] * 17.6 / 16.5 * en
    MR = np.array([min(MR[0], tope), min(MR[1], tope), MR[2]])
    top = C[2] + R[2]
    evo = pose['evo']
    cae = _paso(evo, 0.50, 0.85) if FORMA == 'tirano' else 1.0
    if cae < 0.05:
        return
    roto = _paso(evo, 0.35, 0.80) if FORMA == 'destronado' else 0.0
    # hasta donde sube (la espalda); al DERRETIRSE se le hunde en el charco con el (si no, se salia del lienzo)
    alto = (top - 7.4 * k) * (1.0 - _paso(pose['derretido'], 0.0, 0.7))
    if alto < 0.6:
        return
    bajo0 = alto * (1.0 - cae)                # hasta donde llega (cayendo)
    rng = np.random.default_rng(9)
    agujeros = [(np.array([rng.uniform(-11, 11), -17.0, rng.uniform(5, 13)]) * np.array([en, en, k]),
                 rng.uniform(1.5, 2.3) * en * roto) for _ in range(4)]
    rajas = [rng.uniform(-2.6, -0.5) for _ in range(5)]
    def concha(P, extra=0.0, gros=0.7):
        d = np.abs(sd_elipsoide(P, MC, MR + extra)) - gros * en
        d = np.maximum(d, P[:, 1] + 1.5 * en - P[:, 2] * 0.12)
        return np.maximum(d, P[:, 2] - alto)
    def tela(P):
        d = np.maximum(concha(P), bajo0 - P[:, 2])
        if roto > 0.02:
            ang = np.arctan2(P[:, 1], P[:, 0])
            bajo = roto * (1.0 + 2.6 * np.abs(np.sin(ang * 7.0)) + 1.6 * np.abs(np.sin(ang * 17.0 + 1.0))) * k
            d = np.maximum(d, bajo - P[:, 2])
            for c, r in agujeros:
                if r > 0.2:
                    d = np.maximum(d, r - np.linalg.norm(P - c, axis=1))
            if roto > 0.3:
                for a0 in rajas:
                    cuna = np.abs(ang - a0) * 16.0 - (10.0 * k - P[:, 2]) * 0.16 * roto
                    d = np.maximum(d, -np.maximum(cuna, P[:, 2] - 10.0 * k * roto))
        return d
    e.add(tela, 'manto_d' if roto > 0.5 else 'manto', 0, 'manto')
    def armino(P):
        d = concha(P, 0.4, 1.1)
        franja_baja = np.maximum(bajo0 - P[:, 2], P[:, 2] - (bajo0 + 2.4 * k))
        cuello = np.maximum(alto - 1.4 * k - P[:, 2], P[:, 2] - (alto + 0.6 * k))
        if roto > 0.02:
            ang = np.arctan2(P[:, 1], P[:, 0])
            franja_baja = np.maximum(franja_baja, -np.sin(ang * 4.0 + 0.7) * 3.0 * roto)
            cuello = np.maximum(cuello, -np.sin(ang * 3.0 + 2.1) * 3.0 * roto)
        return np.maximum(d, np.minimum(franja_baja, cuello))
    e.add(armino, 'armino', 0, 'armino')
    for i in range(9):
        ang = -math.pi * (0.1 + 0.8 * i / 8.0)
        if roto > 0.5 and math.sin(ang * 4.0 + 0.7) < 0:
            continue
        for z in (bajo0 + 1.2 * k, alto - 0.4 * k):
            rz = math.sqrt(max(0.0, 1.0 - ((z - MC[2]) / (MR[2] + 0.4)) ** 2))
            p = MC + np.array([math.cos(ang) * (MR[0] + 1.9 * en) * rz, math.sin(ang) * (MR[1] + 1.9 * en) * rz,
                               z - MC[2]])
            e.add(lambda P, c=p, r=0.6 * en: sd_esfera(P, c, r), 'mota', 0, 'armino')


def _cara_rey(e, C, R, c, rad, x, pose):
    """La cara de los mutantes del Rey: el TIRANO, cejas fruncidas (bajas por dentro); el DESTRONADO, los ojos CAIDOS
    (la mitad de arriba tapada de gel). Transformandose, el destronado pierde las cejas y se le caen los parpados."""
    s = 1.0 if x > 0 else -1.0
    evo = pose['evo']
    ceja = _paso(evo, 0.80, 0.95) if FORMA == 'tirano' else 1.0 - _paso(evo, 0.25, 0.45)
    if ceja > 0.05:
        a, _ = _superficie((0.12 * s, 0.86, 0.58), C, R)
        b, _ = _superficie((0.50 * s, 0.80, 0.70), C, R)
        g = 0.9 * ceja * _en(pose)
        e.add(lambda P, a=a, b=b, g=g: sd_cono(P, a, b, g, g * 0.78), 'ceja', 0, 'ceja')
    caido = _paso(evo, 0.55, 0.85) if FORMA == 'destronado' else 0.0
    if caido > 0.05 and not pose['cerrados']:
        zc = c[2] + rad[2] * (1.0 - 0.92 * caido)
        def lid(P, c=c, r=rad * 1.06, zc=zc):
            return np.maximum(np.maximum(sd_elipsoide(P, c, r), sd_elipsoide(P, C, R) - 0.45), zc - P[:, 2])
        e.add(lid, 'parpado', 0, 'parpado')
        raya = np.array([rad[0] * 1.1, rad[1] * 1.1, 0.55])
        cz = np.array([c[0], c[1], zc])
        e.add(lambda P, cz=cz, raya=raya: np.maximum(sd_elipsoide(P, cz, raya), sd_elipsoide(P, C, R) - 0.55),
              'pestana', 0, 'pestana')


_CRISTALES_REY = [((6.0, -1.0, 2.5), (0.5, 0.2, 1.0), 6.5, 1.8), ((-7.0, -3.0, -2.0), (-0.3, 0.6, 0.8), 6.0, 1.7),
                  ((2.0, -6.0, 4.0), (0.8, -0.2, 0.5), 5.5, 1.6), ((-4.0, -5.0, 5.5), (-0.6, -0.3, 0.7), 6.0, 1.7),
                  ((8.0, -5.0, -3.5), (0.2, 0.9, 0.4), 5.0, 1.5)]


def escena(pose):
    e = Escena(huesos(pose))
    add = e.add
    C, R, sz = _forma(pose)
    if FORMA == 'obsidiana':
        # TALLADA (su referencia, 06/10: "full de obsidiana", sin lava): un poliedro de caras planas recortado por un
        # elipsoide algo mayor (que no salgan picos). Cada cara sale de un tono.
        for k in range(3):
            add(lambda P, k=k: _sd_cara(P, C, R, k), 'cara%d' % (k + 1), 0)
        add(lambda P: _sd_arista(P, C, R), 'arista', 0, 'arista')
    elif REY:
        C, R = _cuerpo_rey(e, C, R, pose)
    else:
        add(lambda P: sd_elipsoide(P, C, R), 'gel', 0)
    # SIN CHARCO NI GOTAS (05/10, lo dijo el jefe): la baba del suelo la deja el juego por donde pasa
    # (Enemy._actualizar_rastro); pintada en el sprite iria pegada al slime. (Al MORIR si: el charco es el.)
    if ROCA and FORMA == 'obsidiana':
        if pose['evo'] < 0.99:
            _costra_de_antes(e, C, R, pose)
        _agujas(e, C, R, pose)
        _destellos(e, C, R, pose)
    elif ROCA:
        # LA JUNTA: una capa un pelo por fuera del cuerpo, solo donde la placa se acaba: por ahi asoma la lava. La ceniza,
        # con grietas mas anchas (la brasa asoma mas; transformandose, del fuego a la ceniza, se le van cerrando).
        ancho, sobra = (22.0, 0.75) if FORMA == 'lava' else ((20.0, 0.8) if FORMA == 'obsidiana' else (17.0, 0.75))
        if FORMA == 'ceniza':
            ancho = 13.0 + 4.0 * _paso(pose['evo'], 0.3, 0.8)
        def junta(P, ancho=ancho, sobra=sobra):
            cuerpo = sd_elipsoide(P, C, R + 0.18)
            return np.maximum(cuerpo, _junta(P, C, R) * ancho - sobra)
        add(junta, 'lava', 0, 'junta')
        if FORMA in ('ceniza', 'obsidiana') and pose['evo'] < 0.99:
            _costra_de_antes(e, C, R, pose)
        if FORMA == 'ceniza':
            _ceniza(e, C, R, pose)
        if FORMA == 'obsidiana':
            _agujas(e, C, R, pose)
    if REY:
        _corona_rey(e, C, R, pose)
        if FORMA != 'rey':
            _manto_rey(e, C, R, pose)
    else:
        if BROTADO:
            _brotes(e, C, R, sz, pose)
        if FORMA in ('puas', 'punzante'):
            _puas(e, C, R, pose)
        if TOXICO:
            _piel_toxica(e, C, R, sz, pose)
        if MAR:
            if pose['evo'] < 0.99:
                _costra_de_antes(e, C, R, pose)
            if FORMA == 'arrecife':
                _arrecife(e, C, R, pose)
            else:
                if pose['evo'] < 0.99:
                    _arrecife(e, C, R, pose, se_va=True)
                _escarcha(e, C, R, pose)
        if NOCHE:
            _estrellas(e, C, R, pose)
            if FORMA == 'cielo' and pose['evo'] < 0.99:
                _costra_de_antes(e, C, R, pose)
            if FORMA == 'milojos':
                _mil_ojos(e, C, R, sz, pose)
        # LOS CUERNOS: cortos y PUNTIAGUDOS, arriba a los lados, del MISMO gel y fundidos con la cupula (la referencia).
        for s in (-1, 1):
            base, n = _superficie((0.70 * s, 0.05, 0.72), C, R)
            raiz = base - n * 2.0
            en = _en(pose)
            medio = base + n * 2.6 * en + np.array([0.6 * s * en, 0.0, 3.0 * sz * en])
            punta = medio + np.array([-0.6 * s * en, 0.0, 3.6 * sz * en])
            # (derritiendose, los cuernos se funden con el charco)
            fu = (1.0 - 0.85 * pose['derretido']) * en
            # (los de roca, transformandose: el cuerno es aun del aspecto de antes hasta media transformacion)
            mc = 'antes' if FORMA in ('ceniza', 'obsidiana') and pose['evo'] < 0.55 else 'gel'
            add(lambda P, a=raiz, b=medio, fu=fu: sd_cono(P, a, b, 4.4 * fu, 2.4 * fu), mc, 1.8)
            add(lambda P, a=medio, b=punta, fu=fu: sd_cono(P, a, b, 2.4 * fu, 0.9 * fu), mc, 1.0)
    # LOS OJOS: dos OVALOS VERTICALES amarillo palido EN EL FRENTE, a media altura, que asoman de la cara. El brotado
    # lleva dos mas, pequeños y descolocados.
    en = _en(pose)
    ojos = [(-0.33, 0.88, 0.34, 1.0), (0.33, 0.88, 0.34, 1.0)]
    if FORMA == 'milojos':
        # (no lleva el par de siempre: transformandose, el del cielo se le cierra mientras se le abren los demas)
        k0 = 1.0 - _paso(pose['evo'], 0.15, 0.45)
        ojos = [(x, y, z, k * k0) for x, y, z, k in ojos]
    if BROTADO:
        # (transformandose, se le abren al final)
        ab = _paso(pose['evo'], 0.70, 0.85)
        ojos += [(-0.55, 0.75, 0.55, 0.62 * ab), (0.08, 0.93, 0.62, 0.5 * ab)]
    for x, y, z, k in ojos:
        if k < 0.05:
            continue
        base, n = _superficie_tallada((x, y, z), C, R) if FORMA == 'obsidiana' else _superficie((x, y, z), C, R)
        c = base + n * 0.05
        # RECORTADO CONTRA LA BOLA: alto como es, su punta de arriba asomaba por la coronilla al mirar de espaldas. Y
        # aplastado con ella (derretido, se hunde en el charco).
        rad = np.array([2.3 * k * en, 3.0 * k * en, 5.0 * min(1.0, sz * 1.1) * k * en])
        if pose['cerrados']:
            # CERRADO: el gel tapa el ojo (el parpado) y queda una RAYA oscura de lado a lado, por encima.
            add(lambda P, c=c, rad=rad: np.maximum(sd_elipsoide(P, c, rad), sd_elipsoide(P, C, R) - 0.3), 'parpado', 0,
                'ojo')
            raya = np.array([rad[0] * 1.05, rad[1] * 1.05, max(0.45, rad[2] * 0.14)])
            add(lambda P, c=c, raya=raya: np.maximum(sd_elipsoide(P, c, raya), sd_elipsoide(P, C, R) - 0.42), 'pestana',
                0, 'pestana')
        else:
            # (la obsidiana tallada sobresale de la bola: sus ojos asoman un poco mas)
            if FORMA == 'obsidiana':
                add(lambda P, c=c, rad=rad: np.maximum(sd_elipsoide(P, c, rad), _sd_tallado(P, C, R) - 0.3), 'ojo', 0, 'ojo')
            else:
                add(lambda P, c=c, rad=rad: np.maximum(sd_elipsoide(P, c, rad), sd_elipsoide(P, C, R) - 0.3), 'ojo', 0,
                    'ojo')
            if FORMA in ('tirano', 'destronado'):
                _cara_rey(e, C, R, c, rad, x, pose)
    if CON_NUCLEO:
        # EL NUCLEO, algo bajo y atras (que no tape los ojos de frente).
        rn = 3.4 * en
        if rn > 0.2:
            add(lambda P, c=C + np.array([0.0, -2.5, -1.5]) * en, r=rn: sd_esfera(P, c, r), 'nucleo', 0, 'nucleo')
        # Y LOS CRISTALES: uno en el normal; en el brotado, los que se ha comido (transformandose, el primero ya estaba y
        # los demas aparecen); en la 2a evolucion ninguno dentro: le han salido por fuera.
        if FORMA == 'brotado':
            cris = [(c, eje, l, r * (1.0 if i == 0 else _paso(pose['evo'], 0.25, 0.6)))
                    for i, (c, eje, l, r) in enumerate(_CRISTALES_BROTADO)]
        elif FORMA == 'puas':
            # Transformandose, los que llevaba DENTRO se le van (le salen por fuera como puas, ver _puas).
            se_van = 1.0 - _paso(pose['evo2'], 0.30, 0.75)
            cris = [(c, eje, l, r * se_van) for (c, eje, l, r) in _CRISTALES_BROTADO]
        elif REY and FORMA != 'rey':
            # LOS QUE SE HA COMIDO (el tirano y el destronado): cinco, sueltos (transformandose del Rey, aparecen).
            cris = [(c, eje, l, r * (1.0 if i == 0 or FORMA == 'destronado' else _paso(pose['evo'], 0.2 + i * 0.08,
                     0.45 + i * 0.08))) for i, (c, eje, l, r) in enumerate(_CRISTALES_REY)]
        elif FORMA == 'normal' or TOXICO or NOCHE or FORMA == 'rey':
            # UN SOLO CRISTAL en todos (07/10, su decision: "todos 1"; solo el brotado lleva muchos, que los USA para
            # atacar). El venenoso, el profundo y el abisal ya lo traen, asi que sus mutantes no lo estrenan al mutar.
            cris = [((5.0, -1.0, 2.5), (0.5, 0.2, 1.0), 6.0, 1.7)]
        elif FORMA == 'punzante':
            # El cristal que llevaba el normal se le va al transformarse (le sale por fuera, como sus puas).
            cris = [((5.0, -1.0, 2.5), (0.5, 0.2, 1.0), 6.0, 1.7 * (1.0 - _paso(pose['evo'], 0.30, 0.60)))]
        else:
            cris = []
        for c, eje, largo, radio in cris:
            if radio > 0.05:
                _cristal(e, C + np.array(c) * en, eje, largo * en * 0.75, radio * en * 0.65)
    return e.L


# ---- LOS MUTANTES DEL SLIME PROFUNDO (07/10) ----
# EL ARRECIFE (su eleccion, la C2 de slime_profundo_versiones.py): un trozo de arrecife encima: un CORAL CEREBRO
# (amarillo), un racimo de TUBOS (morado), una ANEMONA (verde con las puntas rosas) y una RAMITA roja. Salen de la bola de
# esta pose (se aplastan y botan con ella). Transformandose desde el profundo, le salen uno a uno; en la escarcha
# (se_va), se le van uno a uno. 'coral' los agranda o los recoge; 'sacude' los ladea.
_ARRECIFE = [('cerebro', (-0.30, -0.20, 0.92)), ('tubos', (0.55, -0.35, 0.70)), ('anemona', (0.20, 0.25, 0.94)),
             ('rama', (-0.80, 0.10, 0.45))]


def _arrecife(e, C, R, pose, se_va=False):
    en = _en(pose)
    fu = (1.0 - pose['derretido']) * en * pose['coral']
    lado = np.array([pose['sacude'] * 0.9, 0.0, 0.0])
    for i, (tipo, d) in enumerate(_ARRECIFE):
        if se_va:
            sale = 1.0 - _paso(pose['evo'], 0.15 + i * 0.08, 0.30 + i * 0.08)
        elif FORMA == 'arrecife':
            sale = _paso(pose['evo'], 0.35 + i * 0.10, 0.50 + i * 0.10)
        else:
            sale = 1.0
        k = fu * sale
        if k < 0.12:
            continue
        rng = np.random.default_rng(9 + i)
        base, n = _superficie(d, C, R)
        if tipo == 'cerebro':
            rad = 5.8 * k
            c = base - n * rad * 0.35
            def f(P, c=c, rad=rad):
                q = (P - c) / rad
                surco = np.sin(q[:, 0] * 9.0 + np.sin(q[:, 1] * 7.0) * 1.6) * np.sin(q[:, 1] * 8.0 + q[:, 2] * 3.0)
                return sd_esfera(P, c, rad) + 0.35 * np.clip(surco, 0.0, 1.0)
            e.add(f, 'coral_a', 0, 'coral')
        elif tipo == 'tubos':
            for j in range(5):
                off = rng.normal(size=3) * 2.2 * k; off -= n * (off @ n)
                a = base + off - n * 0.8
                b = a + (n + rng.normal(size=3) * 0.2 + lado * 0.5) * rng.uniform(4.0, 6.5) * k
                r = rng.uniform(1.2, 1.6) * min(1.0, k)
                def f(P, a=a, b=b, r=r):
                    return np.maximum(sd_cono(P, a, b, r, r), -sd_cono(P, a + (b - a) * 0.5, b + (b - a) * 0.3,
                                                                      r * 0.55, r * 0.55))
                e.add(f, 'coral_m', 0, 'coral')
        elif tipo == 'anemona':
            pie = base + n * 2.4 * k
            e.add(lambda P, a=base - n * 0.5, b=pie, r=min(1.0, k): sd_cono(P, a, b, 2.4 * r, 2.0 * r), 'anemona', 0.4,
                  'coral')
            for j in range(11):
                ld = rng.normal(size=3); ld -= n * (ld @ n); ld /= np.linalg.norm(ld)
                dd = n * 0.9 + ld * 0.6 + np.array([0.0, 0.0, 0.3]) + lado
                dd /= np.linalg.norm(dd)
                punta = pie + dd * rng.uniform(3.6, 5.2) * k
                e.add(lambda P, a=pie, b=punta, r=min(1.0, k): sd_cono(P, a, b, 0.75 * r, 0.5 * r), 'anemona', 0, 'coral')
                e.add(lambda P, c=punta, r=min(1.0, k): sd_esfera(P, c, 0.75 * r), 'punta_a', 0, 'coral')
        else:
            _rama_coral(e, base - n * 0.8, n + np.array([0.0, 0.0, 0.7]) + lado, 4.4 * k, 1.7 * min(1.0, k), 'coral_r',
                        1, rng, lado)


def _rama_coral(e, a, d, largo, r, mat, nivel, rng, lado):
    d = d / np.linalg.norm(d)
    b = a + d * largo
    e.add(lambda P, a=a, b=b, ra=r, rb=r * 0.8: sd_cono(P, a, b, ra, rb), mat, 0.5, 'coral')
    if nivel == 0:
        e.add(lambda P, c=b, rr=r * 0.95: sd_esfera(P, c, rr), mat, 0, 'coral')
        return
    for k in range(2 if rng.random() < 0.6 else 3):
        ld = rng.normal(size=3); ld[2] = 0.0
        _rama_coral(e, b, d + ld * 0.7 + np.array([0.0, 0.0, 0.35]) + lado, largo * rng.uniform(0.65, 0.8), r * 0.75,
                    mat, nivel - 1, rng, lado)


# LA ESCARCHA (su eleccion, la B1): una costra un pelo por fuera del cuerpo, A PARCHES (un ruido sobre la direccion), solo
# por encima de su filo ondulado y con la CARA libre; y CARAMBANOS cortos colgando del filo. Transformandose desde el
# arrecife, los parches le salen poco a poco y los carambanos le crecen al final. 'carambanos' los alarga o se los quita.
def _escarcha(e, C, R, pose):
    en = _en(pose)
    g = pose['evo']
    hay = _paso(g, 0.30, 0.85)
    if hay < 0.02:
        return
    z0 = 0.45
    zc = C[2] + R[2] * z0
    umbral = 0.2 + 3.4 * (1.0 - hay)   # (sin escarcha, el umbral queda por encima de todo el ruido: ningun parche)
    def costra(P, C=C, R=R, zc=zc, umbral=umbral):
        ang = np.arctan2(P[:, 1] - C[1], P[:, 0] - C[0])
        filo = zc + R[2] * 0.08 * np.sin(ang * 7.0) + R[2] * 0.05 * np.sin(ang * 13.0 + 1.0)
        D = (P - C) / R
        ruido = (np.sin(D[:, 0] * 7.0 + D[:, 2] * 3.0) + np.sin(D[:, 1] * 6.0 - D[:, 0] * 4.0 + 1.3) +
                 np.sin(D[:, 2] * 9.0 + D[:, 1] * 2.0 + 0.7))
        parche = (umbral - ruido) * 3.0
        cara = (0.40 - np.sqrt((D[:, 0] / 1.0) ** 2 + ((D[:, 2] - 0.32) / 0.6) ** 2)) * 8.0
        cara = np.where(D[:, 1] > 0.3, cara, -9.0)
        return np.maximum(np.maximum(np.maximum(sd_elipsoide(P, C, R + 0.45), (filo - P[:, 2]) * 0.8), parche), cara)
    e.add(costra, 'escarcha', 0, 'escarcha')
    largo_k = pose['carambanos'] * _paso(g, 0.70, 0.95) * en * (1.0 - pose['derretido'])
    if largo_k < 0.05:
        return
    rng = np.random.default_rng(5)
    n_car = 9
    for k in range(n_car):
        a = k / n_car * 2 * math.pi + rng.uniform(-0.2, 0.2)
        largo = rng.uniform(2.2, 3.8)
        r = rng.uniform(0.8, 1.1)
        if math.sin(a) > 0.75:
            continue   # (delante de los ojos no)
        zz = z0 + 0.08 * math.sin(a * 7.0) + 0.05 * math.sin(a * 13.0 + 1.0) - 0.02
        rr = math.sqrt(max(0.0, 1.0 - zz * zz))
        base, n = _superficie((math.cos(a) * rr, math.sin(a) * rr, zz), C, R)
        punta = base + n * 0.6 + np.array([0.0, 0.0, -largo * largo_k])
        e.add(lambda P, a=base + n * 0.3, b=punta, r=r * min(1.0, largo_k): sd_cono(P, a, b, r, 0.1), 'carambano', 0,
              'carambano')


# LAS ESTRELLAS del cielo nocturno y el de mil ojos: puntos de luz DENTRO del gel (se ven a traves), alguna grande con su
# CRUZ de luz. Se mueven con la bola (aplastarse, botar). 'brillo' las agranda o las apaga; transformandose del abisal al
# cielo, le salen una a una.
_rng_e = np.random.default_rng(3)
_ESTRELLAS = []
for _i in range(28):
    _d = _rng_e.normal(size=3); _d /= np.linalg.norm(_d)
    _ESTRELLAS.append((_d, _rng_e.uniform(0.3, 0.85), _i >= 23))


def _estrellas(e, C, R, pose):
    fu = (1.0 - 0.7 * pose['derretido']) * _en(pose) * pose['brillo']
    for i, (d, u, grande) in enumerate(_ESTRELLAS):
        sale = _paso(pose['evo'], 0.35 + i * 0.018, 0.45 + i * 0.018) if FORMA == 'cielo' else 1.0
        k = fu * sale
        if k < 0.12:
            continue
        p = C + d * R * u
        e.add(lambda P, p=p, r=(1.1 if grande else 0.6) * min(k, 1.6): sd_esfera(P, p, r), 'estrella', 0, 'estrella')
        if grande and k > 0.4:
            l = 2.6 * min(k, 1.8)
            for ej in (np.array([1.0, 0.0, 0.0]), np.array([0.0, 0.0, 1.0])):
                e.add(lambda P, a=p - ej * l, b=p + ej * l: sd_cono(P, a, b, 0.35, 0.35), 'estrella', 0, 'estrella')


# LOS MIL OJOS (su diagnostico 06/10): repartidos PAREJO por toda la cupula (espiral de Fibonacci movida al azar: 'era calvo
# de ojos por detras'), de tamaños MEZCLADOS, TORCIDOS, con iris de siete colores y algunos entornados. Cada uno va en un
# GRUPO de parpadeo (al azar). Transformandose desde el cielo, se le abren uno a uno.
def _lista_ojos(n=18, semilla=21):
    rng = np.random.default_rng(semilla)
    ojos = []
    m = int(n / 0.78)
    for i in range(m):
        z = 1.0 - 2.0 * (i + 0.5) / m
        if z < -0.15:
            continue   # por debajo no se ve
        rr = math.sqrt(max(0.0, 1.0 - z * z))
        ang = 2.399963 * i
        d = np.array([rr * math.cos(ang), rr * math.sin(ang), z]) + rng.normal(0.0, 0.12, 3)
        d /= np.linalg.norm(d)
        tam = rng.uniform(1.8, 4.2)
        ojos.append((tuple(d), tam, IRIS[rng.integers(len(IRIS))], rng.uniform(-0.7, 0.7),
                     1.0 if rng.random() > 0.25 else rng.uniform(0.45, 0.7)))
    return ojos


OJOS_MIL = _lista_ojos()
_GRUPO_OJO = [int(g) for g in np.random.default_rng(13).permutation(len(OJOS_MIL)) % GRUPOS_PARPADO + 1]
_ORDEN_OJOS = np.random.default_rng(17).permutation(len(OJOS_MIL)) / float(len(OJOS_MIL))


def _mil_ojos(e, C, R, sz, pose):
    fu = (1.0 - 0.85 * pose['derretido']) * _en(pose)
    if fu < 0.2:
        return
    cerr = pose['cerrados']
    for i, (d, tam, iris, giro, ab) in enumerate(OJOS_MIL):
        sale = _paso(pose['evo'], 0.30 + 0.5 * _ORDEN_OJOS[i], 0.40 + 0.5 * _ORDEN_OJOS[i])
        if sale < 0.05:
            continue
        cerrado = cerr is True or (not isinstance(cerr, bool) and cerr == _GRUPO_OJO[i])
        abierto = 0.08 if cerrado else max(0.08, min(1.0, ab * pose['ojos']) * sale)
        tam_k = fu * (0.5 + 0.5 * sale) * (1.0 + 0.15 * max(0.0, pose['ojos'] - 1.0))
        _ojo_almendra(e, C, R, d, tam * tam_k, iris, abierto, giro)


# UN OJO DE VERDAD (sus referencias): una LENTE (dos esferas cruzadas, la almendra) aplanada contra la piel, con su iris
# y su pupila encima. 'abierto' 0..1 lo entorna; 'giro' (radianes) lo tuerce sobre la piel.
def _ojo_almendra(e, C, R, d, tam, iris='iris_v', abierto=1.0, giro=0.0):
    base, n = _superficie(d, C, R)
    up = np.array([0.0, 0.0, 1.0]) - n * n[2]
    up = up / max(np.linalg.norm(up), 1e-6)
    up = up * math.cos(giro) + np.cross(n, up) * math.sin(giro)
    c = base + n * 0.25
    sep = tam * (0.55 + 0.4 * (1.0 - abierto))
    rr = tam * 1.05
    def lente(P, c=c, up=up, n=n, sep=sep, rr=rr):
        d1 = np.maximum(sd_esfera(P, c + up * sep, rr), sd_esfera(P, c - up * sep, rr))
        return np.maximum(d1, np.abs((P - c) @ n) - 0.55)
    e.add(lente, 'blanco', 0, 'ojo_blanco')
    if abierto > 0.2:
        ci = c + n * 0.5
        ri = min(tam * 0.48, (rr - sep) * 0.95)
        e.add(lambda P, ci=ci, n=n, r=ri: np.maximum(sd_esfera(P, ci, r), np.abs((P - ci) @ n) - 0.35), iris, 0, 'iris')
        cp = c + n * 0.85
        e.add(lambda P, cp=cp, n=n, r=ri * 0.45: np.maximum(sd_esfera(P, cp, r), np.abs((P - cp) @ n) - 0.3),
              'pupila', 0, 'pupila')


# LAS PUAS de la 2a evolucion: los cristales que llevaba dentro le atraviesan la piel por donde no hay yemas (lomo,
# entre los cuernos, costados de atras), cada una con una COSTRA de gel cuajado donde sale.
_PUAS = [((0.0, -0.20, 0.98), 11.0, 2.6), ((0.45, -0.62, 0.62), 9.0, 2.2), ((-0.20, -0.75, 0.60), 9.0, 2.2),
         ((-0.88, 0.05, 0.40), 6.5, 1.8), ((0.55, 0.20, 0.80), 7.0, 1.9), ((-0.30, -0.95, 0.05), 7.0, 1.9)]

def _puas(e, C, R, pose):
    en = _en(pose)
    for i, (d, largo, radio) in enumerate(_PUAS):
        # Transformandose, le salen UNA A UNA (el punzante viniendo del normal, el brotado punzante viniendo del brotado);
        # lanzandolas, se le van (y le vuelven a crecer); EXPANDIENDOLAS, se le alargan.
        g = pose['evo'] if FORMA == 'punzante' else pose['evo2']
        sale = _paso(g, 0.35 + i * 0.07, 0.50 + i * 0.07) * pose['puas']
        if sale < 0.05:
            continue
        base, n = _superficie(d, C, R)
        l = largo * 1.25 * en * sale
        c = base + n * (l * 0.26)
        _cristal(e, c, tuple(n), l, radio * en * min(1.0, 0.4 + sale) * (1.0 if sale <= 1.0 else 1.0 / sale ** 0.3))
        # La costra sale con su pua (y se queda aunque la lance: es por donde le sale).
        cs = _paso(g, 0.35 + i * 0.07, 0.45 + i * 0.07)
        if cs > 0.05:
            e.add(lambda P, b=base, r=radio * 1.25 * en * cs: sd_esfera(P, b, r), 'costra', 0, 'costra')
