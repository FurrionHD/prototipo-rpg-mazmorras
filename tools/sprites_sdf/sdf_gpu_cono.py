# ============================================================
#  sdf_gpu_cono.py -- EL PASO GRUESO ANTES DE LOS RAYOS (26/12/2026, "cone marching")
#  El personaje ocupa ~1.100 pixeles de 16.384: el 93 % de los rayos son fondo y marchaban los 160 pasos enteros sin
#  tocar nada. Aqui va primero UN rayo por bloque de BxB pixeles, que se para cuando el TUBO del bloque (radio r = media
#  diagonal) roza algo: avanzar d - r nunca se salta nada que este a menos de r del rayo. Los bloques que no se paran
#  son fondo entero y se descartan; los que se paran le dan a sus pixeles el punto de salida (lo de antes esta vacio).
#  CONO=0 vuelve a lo de antes.
# ============================================================
import torch

B = 4


def entrada(lo, O, Fv, limite):
    """-> (vivos, t): los rayos de pixel que hay que marchar y desde donde. None si el lienzo no se deja partir."""
    import sdf_gpu as g
    mo = lo.mo
    W, H = mo.W, mo.H
    if W % B or H % B:
        return None
    if getattr(lo, 'cintas', None):   # (27/12) las CORREAS crecen de otras piezas y no son distancia de verdad: con ellas
        return None                   # el tubo se las saltaba o empezaba dentro (rayas en la gran espada): lo de antes
    bw, bh = W // B, H // B
    Nb = bw * bh
    Oc = O.view(bh, B, bw, B, 3).mean(dim=(1, 3)).reshape(Nb, 3)
    r = B / mo.ppu * 0.7072
    dev = O.device
    fi_b = torch.arange(lo.F, device=dev).repeat_interleave(Nb)
    bi = torch.arange(Nb, device=dev).repeat(lo.F)
    t = torch.zeros(lo.F * Nb, device=dev, dtype=O.dtype)
    parado = torch.zeros(lo.F * Nb, device=dev, dtype=torch.bool)
    vivos = torch.arange(lo.F * Nb, device=dev)
    for _ in range(160):
        if len(vivos) == 0:
            break
        fi = fi_b[vivos]
        d = g._en_tandas(lo, g._a_local(lo, Oc[bi[vivos]] + t[vivos, None] * Fv, fi), fi)
        para = d - r < 0.05
        parado[vivos[para]] = True
        sigue = vivos[~para]
        t[sigue] += (d[~para] - r) * 0.8
        vivos = sigue[~(t[sigue] > limite)]
    # los pixeles de los bloques parados, con el t de su bloque
    Npx = W * H
    fila = torch.arange(H, device=dev).repeat_interleave(W)
    col = torch.arange(W, device=dev).repeat(H)
    blo = (fila // B) * bw + col // B                      # el bloque de cada pixel
    cuales = torch.nonzero(parado)[:, 0]                   # indices (fotograma * Nb + bloque)
    if len(cuales) == 0:
        return torch.zeros(0, dtype=torch.long, device=dev), torch.zeros(0, dtype=O.dtype, device=dev)
    # cada bloque parado -> sus B*B pixeles
    pix_de = torch.argsort(blo, stable=True).view(Nb, B * B)   # ordenados por bloque: cada fila, los pixeles de uno
    f = cuales // Nb; b = cuales % Nb
    rayos = (f[:, None] * Npx + pix_de[b]).reshape(-1)
    t0 = t[cuales].repeat_interleave(B * B)
    k = torch.argsort(rayos)
    return rayos[k], t0[k]
