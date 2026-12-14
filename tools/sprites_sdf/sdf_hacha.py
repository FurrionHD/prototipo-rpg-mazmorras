# ============================================================
#  sdf_hacha.py -- LA HOJA DEL HACHA del minotauro, para la CPU y para la GRAFICA (14/12/2026). Estaba en lambdas dentro de
#  minotauro_sdf.escena y la grafica no las leia (todo el fotograma a la CPU): la misma cuenta, enseñada (como la roca del coloso).
#  'cab' = donde va la hoja; 'abajo' / 'afuera' / 'normal' = su marco; es_filo = solo el borde que corta.
# ============================================================
import numpy as np


def sd_hacha(P, cab, abajo, afuera, normal, es_filo):
    from sdf_comun import SONDA
    if P is SONDA:
        return ('hacha', cab, abajo, afuera, normal, 1.0 if es_filo else 0.0)
    q = P - cab
    t = q @ abajo; dd = q @ afuera; n = q @ normal
    e = np.sqrt(((dd - 3.4) / 3.6) ** 2 + (t / (1.4 + 0.75 * np.clip(dd, 0, 6))) ** 2) - 1.0
    if es_filo:
        return np.maximum(np.maximum(np.abs(e * 2.0 + 0.5) - 0.5, 4.2 - dd), np.abs(n) - 0.4)
    return np.maximum(np.maximum(e * 2.0, 0.6 - dd), np.abs(n) - 0.35)


def params(fotos, ids, ten):
    def col(j):
        return ten(np.array([[np.asarray(f.leidas[i][j], dtype=float) for f in fotos] for i in ids]))
    return tuple(col(j) for j in range(1, 6))


def distancia(px, py, pz, par):
    import torch
    c, ab, af, no, filo = par
    vx = px - c[..., 0]; vy = py - c[..., 1]; vz = pz - c[..., 2]
    def eje(v):
        return vx * v[..., 0] + vy * v[..., 1] + vz * v[..., 2]
    t = eje(ab); dd = eje(af); n = eje(no).abs()
    u = (dd - 3.4) / 3.6
    w = t / (1.4 + 0.75 * torch.clamp(dd, 0.0, 6.0))
    e = torch.sqrt(u * u + w * w) - 1.0
    hoja = torch.maximum(torch.maximum(e * 2.0, 0.6 - dd), n - 0.35)
    borde = torch.maximum(torch.maximum((e * 2.0 + 0.5).abs() - 0.5, 4.2 - dd), n - 0.4)
    return torch.where(filo > 0.5, borde, hoja)
