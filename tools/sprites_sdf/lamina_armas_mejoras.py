# ============================================================
#  lamina_armas_mejoras.py -- CADA ARMA POR TIER Y MEJORA (25/12, el jefe: "muestrame todas las armas" como el baston):
#  filas T1..T3 (su forma), columnas +0 +3 +6 +9 +12 +15, con los colores del juego (paleta_equipo.gd por tier y banda):
#  el metal (hoja, cabeza, placa) METAL con su brillo que sube con la mejora; guardas y anillas ACENTO (en las de madera,
#  el metal); madera LEÑO; cuero FIBRA; el cristal de la varita, de un color por tier (como el baston).
#  python tools/sprites_sdf/lamina_armas_mejoras.py [arma ...] -> tools/salida/sdf/personajes/tiers_armas/mejoras_<arma>.png
# ============================================================
import os, sys
from PIL import Image, ImageDraw
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import personaje_paleta as paleta
import personaje_tiers_armas as ta
import lamina_tiers_armas as lt
from lamina_baston_mejoras import CRISTAL, MEJORAS

FONDO = (40, 40, 48, 255)
MADERA = ('baston', 'varita', 'arco')


def colores(arma, tier, mejoras):
    import personaje_prueba_sdf as pj
    i, b = tier - 1, paleta.banda(mejoras)
    brillo = mejoras / 15.0 * 0.85
    metal = paleta.TABLA['METAL'][i][b]
    tm = paleta._tonos(metal, brillo=True)
    tm[3] = paleta._derivar(metal, 1.3 + 0.25 * brillo, 0.85)   # (25/12, el jefe: el brillo del color de su metal, no blanco)
    leno = paleta.TABLA['LEÑO'][i][b]
    acento = tm if arma in MADERA else paleta._tonos(paleta.ACENTOS[i])
    mat = dict(pj.MAT)
    mat.update({'acero': tm, 'placa': tm, 'hierro_g': paleta._tonos(paleta._derivar(metal, 0.7, 1.0), brillo=True),
                'laton': acento, 'mango': paleta._tonos(leno), 'tablero': paleta._tonos(leno), 'arco': paleta._tonos(leno),
                'madera_clara': paleta._tonos(paleta._derivar(leno, 1.25, 0.9)), 'cuero': paleta._tonos(paleta.TABLA['FIBRA'][i][b]),
                'cristal_b': CRISTAL[tier]})
    return mat


def lamina(arma):
    if arma in lt.ARCOS:
        L = lt.ARCOS[arma][3]; alto = L
    else:
        a, b = ta.LARGOS[arma]; L = b - a; alto = 9.0
    eg = min(10.0, 150.0 * 1.15 / L)
    Wg, Hg = int(L * eg / 1.15) + 16, int(alto * eg / 1.15)
    Wc, Hc = int(L * 3.45 / 1.15) + 6, int(alto * 3.45 / 1.15)
    cw, ch = max(Wg, Wc * 2) + 14, Hg + Hc * 2 + 12
    I = Image.new('RGBA', (40 + cw * len(MEJORAS), 22 + ch * 3), FONDO)
    d = ImageDraw.Draw(I)
    for j, mj in enumerate(MEJORAS):
        d.text((44 + j * cw, 4), '%s +%d' % (arma, mj), fill=(255, 255, 255, 255))
    for i, t in enumerate((1, 2, 3)):
        y = 22 + i * ch
        d.text((6, y + ch // 2), 'T%d' % t, fill=(255, 255, 255, 255))
        for j, mj in enumerate(MEJORAS):
            m = colores(arma, t, mj)
            x = 40 + j * cw
            I.alpha_composite(lt.una(arma, t, eg, Wg, Hg, m), (x, y))
            I.alpha_composite(lt.una(arma, t, 3.45, Wc, Hc, m).resize((Wc * 2, Hc * 2), Image.NEAREST), (x, y + Hg + 4))
    return I


if __name__ == '__main__':
    for arma in (sys.argv[1:] or [a for a in ta.ARMAS if a != 'baston'] + ['arco', 'ballesta']):
        I = lamina(arma)
        I.save(os.path.join(lt.SALIDA, 'mejoras_%s.png' % arma))
        I.resize((I.width * 2, I.height * 2), Image.NEAREST).save(os.path.join(lt.SALIDA, 'mejoras_%s_x2.png' % arma))
        print(arma)
