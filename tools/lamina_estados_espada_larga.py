# (27/11) BORRADOR de los iconos de los 7 estados nuevos de la espada larga (lamina para el jefe; nada horneado). python tools/lamina_estados_espada_larga.py
import os
import sys

sys.path.insert(0, os.path.join(r"C:\Users\dasui\Documents\prototipo-rpg-mazmorras", "tools"))
import iconos_estados_pixel as I

D = {
    # GUARDIA DEL BUEY: cuernos de buey sobre la hoja en alto
    "guardia_buey": ((0.9, 0.7, 0.45), ("a..........a", "aa........aa", ".aa..ww..aa.", "..aa.lw.aa..", "...aallwa...",
                                         ".....lw.....", ".....lw.....", ".....lw.....", "....oaao....", ".....hh.....",
                                         ".....hh.....", ".....aa....."), {'a': (240, 230, 200), 'h': (132, 82, 46)}),
    # JURAMENTO: el pergamino con el sello azul
    "juramento": ((0.6, 0.75, 0.95), ("..oooooooo..", ".oaaaaaaaao.", ".oaddddddao.", ".oaaaaaaaao.", ".oaddddddao.",
                                      ".oaaaaaaaao.", ".oaddddaaao.", ".oaaaaabbao.", ".oaaaaabbbo.", ".ooooooobbo.",
                                      "........bb..", "............"), {'a': (236, 222, 190), 'd': (150, 130, 100), 'b': (80, 110, 220)}),
    # VOZ DE MANDO: la bocina dorada con dos ondas
    "voz_mando": ((0.95, 0.8, 0.4), ("............", "........l...", "...oo..l..l.", "..olo.l..l..", ".ollo.l..l..",
                                     "ommlo.l..l..", "ommlo.l..l..", ".ollo.l..l..", "..olo.l..l..", "...oo..l..l.",
                                     "........l...", "............"), {}),
    # GRITO DE VICTORIA: el puño en alto
    "grito_victoria": ((1.0, 0.7, 0.35), ("....oooo....", "...ollllo...", "..olwwllo...", "..ollllllo..", "..ollllllo..",
                                          "...ollllo...", "....ollo....", "....ollo....", "....ollo....", "....ollo....",
                                          "....ommo....", "....oooo...."), {}),
    # DESARMADO: la mano abierta, vacia, y el arma cayendo
    "desarmado": ((0.75, 0.75, 0.8), ("..........a.", ".........a..", "........a...", ".......a....", "..o.o.......",
                                      ".olololo....", ".olllllo.o..", ".olllllloo..", ".ollllllo...", "..olllmo....",
                                      "...ommo.....", "....oo......"), {'a': (210, 215, 230)}),
    # BRAZO VENCIDO: el brazo caido, con el puño flojo
    "guardia_vencida": ((0.75, 0.6, 0.5), ("............", "oooooo......", "olllllo.....", "ommmmllo....", ".ooooomlo...",
                                         ".....omlo...", ".....omlo...", "....ommlo...", "...ollllo...", "...ollllo...",
                                         "....oooo....", "............"), {}),
    # SEGUNDO ALIENTO: el soplo que vuelve
    "segundo_aliento": ((0.7, 0.9, 0.85), ("............", "..ooooooo...", ".ollllllo...", "........oo..", "ooooooooo.o.",
                                           "lllllllllo..", "............", ".ooooooo....", "olllllllo...", ".......oo...",
                                           "......oo....", "............"), {}),
}
for k, (_c, f, _a) in D.items():
    assert len(f) == 12 and all(len(r) == 12 for r in f), k
lista = [(k, k.replace("_", " ").capitalize(), c, f, a) for k, (c, f, a) in D.items()]
print(I.lamina(lista, "estados_espada_larga.png"))
