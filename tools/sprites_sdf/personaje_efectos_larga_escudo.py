# ============================================================
#  personaje_efectos_larga_escudo.py -- LOS EFECTOS DE LA ESPADA LARGA CON ESCUDO en los GIF (22/12). Lo llama personaje_efectos.py,
#  como la espada corta: las estelas van a la PUNTA de verdad de la hoja (sacada de la pose, efectos_daga.hoja), y los ESCUDAZOS
#  siguen al escudo de verdad: de la carga al golpe, su centro y su cara (lo ancho y lo alto) en cada instante, para
#  scripts/fx/escudazo_sdf.gd. Cortes: (fotograma de salida, de llegada, el del golpe), de las claves de personaje_larga_escudo_hab.py.
# ============================================================
import numpy as np
import personaje_larga_escudo_hab as hab

PUNTA = 1.35 + 10.5 - 0.4   # del puño a la punta (la hoja de la larga mide 10,5; personaje_larga.py)
R = 30
_TAJO = (6.1, 9.3, 9.3)     # el tajo pesado, de arriba abajo (igual con y sin el escudazo detras)
_ABRE = (3.1, 7.3, 7.3)     # la guardia rota: el tajo que abre de lado
_LN = {'tajo_pesado': ([_TAJO], R), 'tajo_pesado_escudo': ([_TAJO], R), 'desarmante': ([(2.8, 6.6, 6.2)], R),
                          'estocada': ([(8.0, 11.2, 11.2)], R), 'guardia_rota': ([_ABRE], R), 'guardia_rota_2': ([_ABRE], R)}
TAJOS = {'larga_normal': _LN}
TAJOS.update({a: {n: v for n, v in _LN.items() if n not in hab.SOLO_NORMAL} for a in ('larga_pequeno', 'larga_grande')})


def punta(p, h, esc):
    return p + h * PUNTA * esc


def _golpes(anim):
    """Cada escudazo: (fotograma en que empieza a ir adelante, el del golpe): de la clave cargada (E_ATRAS) a la primera que da (E_DA)."""
    n = hab.FOTOGRAMAS[anim]; out = []; k = hab.CLAVES[anim]
    for a, b in zip(k, k[1:]):
        if a[2] == hab.E_ATRAS and b[2] == hab.E_DA:
            out.append((a[0] * n, b[0] * n))
    return out


def anadir(arma, anim, g, ms, esc, alto):
    """Los escudazos del gesto en g['escudazos']: por cada uno, el camino de la cara del escudo de la carga al golpe."""
    if arma not in TAJOS:
        return
    for c in g['cortes']:
        c['aplana'] = 0.7071   # lo de delante, achatado como el suelo del muñeco (tajo_hoja.gd)
    gs = _golpes(anim)
    if not gs:
        return
    import personaje_prueba_sdf as pj
    from sdf_comun import aplica
    sil = pj.escudos._silueta(pj.escudos.tam(arma))
    ancho = max(abs(q[0]) for q in sil); altura = max(abs(q[1]) for q in sil)
    n, fn = pj.ANIMS[anim]
    out = []
    for f0, f1 in gs:
        T, C, L, U = [], [], [], []
        for j in range(13):
            f = f0 + (f1 - f0) * j / 12
            X = pj.huesos(fn(f / float(n)))
            c = aplica(X['escudo'], np.zeros(3)); lat = aplica(X['escudo'], np.array((ancho, 0.0, 0.0))) - c
            up = aplica(X['escudo'], np.array((0.0, 0.0, altura))) - c
            px = lambda v: [round(float(v[0] * esc), 2), round(float(v[1] * esc), 2), round(float(v[2] * esc * alto), 2)]
            T.append(round(f * ms / 1000, 4)); C.append(px(c)); L.append(px(lat)); U.append(px(up))
        out.append(dict(t=T, c=C, lat=L, up=U, golpe=round(f1 * ms / 1000, 4)))
    g['escudazos'] = out
