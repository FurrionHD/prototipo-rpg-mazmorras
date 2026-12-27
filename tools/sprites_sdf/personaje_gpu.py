# ============================================================
#  personaje_gpu.py -- LOS PERSONAJES NUEVOS EN LA GRAFICA (21/12/2026). El jefe: "estaras usando la grafica verdad" (la
#  regla del 05/11: el horno siempre con grafica). Los fotogramas de personaje_prueba_sdf van en lotes a sdf_gpu.render_lote;
#  las piezas que la grafica no sabe leer (la cabeza abombada, la cinta) las cuenta numpy dentro del mismo lote.
#  La cara en pixel se estampa despues, igual que en personaje_prueba_sdf.fotograma.
# ============================================================
import os
import sdf_gpu

LOTE = int(os.environ.get('HORNO_LOTE', 512))   # (26/12) de 64 a 512: el gasto fijo de cada paso del rayo se reparte (2,5 veces mas rapido)


def fotogramas(trabajos):
    """[(pose, dir)] -> [Image], lo mismo que [pj.fotograma(pose, d)] pero en la grafica."""
    import personaje_prueba_sdf as pj
    import personaje_muerte_arma as muerte_arma
    trabajos = [(muerte_arma.por_direccion(p, d), d) for p, d in trabajos]   # lo que se le ha caido no gira con el al caer
    dirs = [pj.direccion(p, d) for p, d in trabajos]
    sal = []
    for k in range(0, len(trabajos), LOTE):
        tanda = list(range(k, min(k + LOTE, len(trabajos))))
        imgs = sdf_gpu.render_lote([(pj.MODELO, pj.escena(trabajos[i][0]), dirs[i]) for i in tanda])
        sal += [pj.cara(im, trabajos[i][0], dirs[i]) for i, im in zip(tanda, imgs)]
    return sal
