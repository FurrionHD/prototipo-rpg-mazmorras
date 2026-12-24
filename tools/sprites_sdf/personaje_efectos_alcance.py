# ============================================================
#  personaje_efectos_alcance.py -- (23/12): EL EFECTO QUE LLEGA AL BORDE DEL ALCANCE. El jefe: si el golpe llega mas
#  lejos que el arma, el efecto tiene que cubrir esa distancia (le gusto con el rompepiernas). Lo pinta scripts/fx/alcance_sdf.gd:
#    cono    (tajos en abanico) de cada punto por donde pasa la punta sale aire HACIA FUERA, a su altura, hasta el borde del cono
#    corte   (tajos verticales en linea) el arco de la punta vuela RECTO hacia delante hasta el final de la linea
#    anillo  (estocadas) al clavar, anillos de aire que corren por delante de la punta hasta el final de la linea
#  Medidas de la ficha de cada habilidad (forma_radio, apertura / ancho). Con una espada y con dos, y con cualquier escudo.
#  (Se probo aparte en <arma>/prueba_alcance/ y al jefe le gusto: ya va en todas.)
# ============================================================
_UNA = {'quebrantador': ('cono', 69, 100), 'doble': ('cono', 69, 130), 'doble_3': ('cono', 69, 130), 'doble_4': ('cono', 69, 130),
        'cambio': ('corte', 79, 14), 'tendones': ('cono', 69, 150)}
_LARGA = {'tajo_pesado': ('corte', 84, 20), 'tajo_pesado_escudo': ('corte', 84, 20), 'desarmante': ('cono', 74, 90),
          'estocada': ('anillo', 94, 10), 'media_espada': ('anillo', 70, 10),
          'cruz': ('cono', 80, 110), 'cruz_3': ('cono', 80, 110), 'cruz_4': ('cono', 80, 110),
          'guardia_rota': ('cono', 74, 100), 'guardia_rota_2': ('cono', 74, 100)}
_ESTOQUE = {'fintas': ('anillo', 69, 60), 'estocada': ('anillo', 99, 8), 'estocada_doble': ('anillo', 99, 8),
            'punzada': ('anillo', 79, 8), 'danza': ('anillo', -14, 20), 'danza_4': ('anillo', -14, 20)}   # (la danza: el alcance lo cubre el cuerpo, que avanza;
#  el aire, corto por delante de cada estocada: r1 negativo = esa distancia fija)
ALCANCE = {('maza', 'rompepiernas'): ('cono', 64, 100)}
for _m in ('mazas', 'maza_pequeno', 'maza_normal', 'maza_grande'):
    ALCANCE[(_m, 'rompepiernas')] = ALCANCE[('maza', 'rompepiernas')]
ALCANCE.update({(arma, a): v for arma in ('una', 'dual') for a, v in _UNA.items()})
ALCANCE.update({(arma, a): v for arma in ('larga', 'larga_normal', 'larga_pequeno', 'larga_grande') for a, v in _LARGA.items()})
ALCANCE.update({(arma, a): v for arma in ('estoque', 'estoque_pequeno', 'estoque_normal', 'estoque_grande') for a, v in _ESTOQUE.items()})
# el Avance cubierto (110 en linea): como la danza, el alcance lo cubre la carrera
ALCANCE.update({('estoque_pequeno', a): ('anillo', -14, 16) for a in ('avance', 'avance_doble')})


def anadir(arma, anim, g, ms, esc, alto):
    if (arma, anim) not in ALCANCE:
        return
    modo, r1, med = ALCANCE[(arma, anim)]
    g['suelo'] = None   # (el rompepiernas: sin surcos ni tierra, va a las piernas)
    if modo == 'anillo':
        g['alcance'] = [dict(modo='anillo', t=e['t'], f=e['f'], d=e['d'], golpe=e['golpe'], r1=r1)
                        for e in (g.get('estocadas') or [dict(t=c['t'], f=c['f'], d=c['d'], golpe=c['golpes'][0]) for c in g['cortes']])]
    else:
        g['alcance'] = [dict(modo=modo, t=c['t'], f=c['f'], r1=r1, med=med) for c in g['cortes']]
