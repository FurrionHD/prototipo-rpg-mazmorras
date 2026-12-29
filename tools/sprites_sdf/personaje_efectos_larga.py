# ============================================================
#  personaje_efectos_larga.py -- LOS EFECTOS DE LA ESPADA LARGA A DOS MANOS en los GIF (22/12). Lo llama personaje_efectos.py.
#  Como el mandoble: sus claves dicen el camino de la hoja (personaje_larga_hab.py), y la estela va por el (como en la gran
#  espada, que salia perfecta). Cada corte: (fotograma de salida, de llegada, el del golpe); el radio, mas corto que el del
#  mandoble (la hoja: 10,5 contra 12).
# ============================================================
_cruz = [(4, 7, 7), (10, 13, 13)]
TAJOS = {'larga': {'atacar': ([(4.2, 7.4, 6)], 44), 'tajo_pesado': ([(6, 9, 9)], 54), 'desarmante': ([(3, 7, 6)], 50),
                   'estocada': ([(9.5, 11, 11)], 52), 'media_espada': ([(6, 8, 8)], 46), 'buey_alzar': ([], 0),
                   'cruz': (_cruz, 56), 'cruz_3': (_cruz + [(16, 19, 18)], 56),
                   'cruz_4': (_cruz + [(16, 19, 18), (22, 25, 25)], 56)}}
SUELO = {}
