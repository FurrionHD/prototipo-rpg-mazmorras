# ============================================================
#  ritmo_pelea.gd -- EL RELOJ DE LA PELEA para los efectos sueltos (14/12/2026, el jefe: "todo el combate se tiene que poder
#  poner a x2").
# ============================================================
#  'vel' = lo rapido que va la pelea respecto a x1: 1 fuera de ella, 2 a x2 (y lo que ponga el ritmo de los aliados). Lo
#  fija CombatFX al cambiar su escala_tiempo (que tambien llega al jugador por la instantanea) y vuelve a 1 al cerrarse.
#  Un efecto que vive por su cuenta (no en la cola de CombatFX) y cuenta en segundos de verdad hace  _t += delta * vel.
#  Lo que ya va con BarridoAire.ritmo (= escala_tiempo, con el ritmo base dentro) NO lo multiplica otra vez.
#  Medirlo: tools/medir_x2.tscn (cada habilidad a x1 y a x2; lo que no baja a la mitad sale en la lista).
# ============================================================
extends RefCounted

static var vel: float = 1.0
