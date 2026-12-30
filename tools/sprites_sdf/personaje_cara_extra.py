# ============================================================
#  personaje_cara_extra.py -- MAS OJOS Y MAS BOCAS (18/12 noche, el jefe: "necesito mas tipos de ojo y bocas, la verdad
#  que esta mejor que los que tenemos ahora"). Se suman a los del creador (personaje_cara.py). Sellos de pixeles igual
#  que aquellos: de arriba abajo, el ojo de la DERECHA de la pantalla (el otro se refleja).
#    L linea  W blanco  H brillo  I iris  P iris oscuro  B boca  D dentro de la boca  T lengua/rosa
# ============================================================
OJOS = {
    "redondos": [".LL.", "LHIL", "LIIL", ".LL."],
    "almendra": ["LLL.", "LHIL", ".LL."],
    "afilados": ["LLLL", ".HIL"],
    "pequeños": ["L", "L"],
    "pestañas": ["L.L.", "LLLL", "LHI.", ".II."],
    "tristes": ["L..", "IL.", "IIL"],   # la ceja SUBE hacia la nariz (al reves parecia enfadado)
    "fieros": ["..LL", "LLL.", ".HI."],   # la ceja BAJA hacia la nariz (al reves parecia triste)
    "estrellas": [".H.", "HIH", ".H."],
    "corazones": ["T.T", "TTT", ".T."],
    "dormidos": ["...", "LLL", ".L."],
}
BOCAS = {
    "dientes": ["BBBB", "BWWB", ".BB."],
    "colmillo": ["BBBB", ".W.."],
    "gato": ["B.B.B", ".B.B."],
    "mueca": ["BB..", "..BB"],
    "sonrisa_grande": ["B....B", ".BBBB."],
    "grito": [".BB.", "BDDB", "BDDB", ".BB."],
    "puntito": ["B"],
    "pucheros": [".B.", "B.B"],
    "labios": ["TTT"],             # (30/12) la boca rosada (cuerpo de mujer)
    "labios_llenos": ["TTT", ".T."],
    "sonrisa_dientes": ["BWWB", ".BB."],
}
