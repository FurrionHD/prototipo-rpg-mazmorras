# ============================================================
#  LOS CAMPOS DEL ARBOL DE LAS MAGIAS EPICAS (11/12; memoria arboles-magia-mar-de-brasas): lo que cambian sus nodos y la
#  ficha no tenia. Es la base de campos_raras.gd (y esta cadena acaba en spell_data.gd): nadie de fuera la nombra, se usa
#  como SpellData. En la ficha valen "apagado"; los enciende un nodo (Mejoras) y los lee scripts/ui/magia/nodos_mar_brasas.gd
#  (y Geiser, ademas, hechizos_mapa.reparto_hechizo).
# ============================================================
extends "res://scripts/items/magia/campos_fauces.gd"   # (13/12) los de Fauces del Vacío

# --- MAR DE BRASAS ---
# GEISER: al mas cercano de dentro de la franja (el primero del reparto) le sale ademas un chorro: su golpe x(1 + esto).
@export var geiser: float = 0.0
# CENIZA: probabilidad de dejar Cegado a cada uno que pilla.
@export var ceniza: float = 0.0
# SIN SITIO DONDE PISAR: los que pilla no esquivan nada hasta que les llega su turno (la meta sin_esquiva del Suelo traicionero).
@export var sin_pisar: bool = false
# SEGUNDA OLA: al empezar tu turno siguiente la franja vuelve a romper donde la tiraste, con este multiplicador (0 = no).
@export var segunda_ola: float = 0.0

# --- VENABLO DE TORMENTA (memoria arboles-magia-venablo; los lee scripts/ui/magia/nodos_venablo.gd) ---
# REMATE: este tanto mas a los que esten por debajo del 30 % de su vida.
@export var remate: float = 0.0
# CARGA DE ATURDIDO: cargas de Aturdido (por su barra) por cada lanza que entra.
@export var carga_aturde: int = 0
# PARARRAYOS: las lanzas de despues de la primera pegan este tanto mas al que este Electrizado.
@export var pararrayos: float = 0.0
# LANZA CLAVADA: la ultima se queda clavada un turno: al empezar el suyo, chispa de rayo (este tanto de una lanza) a los pegados.
@export var lanza_clavada: float = 0.0
# TRUENO FINAL: si todas las lanzas aciertan al mismo, trueno chico alrededor de el (este tanto de una lanza a todos los de dentro).
@export var trueno_final: float = 0.0
# LANZA DEL CIELO (la Oracion larga): caen del cielo sobre el que elijas, a cualquier distancia. Con Atraviesa, la segunda parte
# va al de al lado mas cercano (no hay "de detras").
@export var lanza_cielo: bool = false

# --- ESTALLIDO SOLAR (memoria arboles-magia-estallido-solar; los lee scripts/ui/magia/nodos_estallido.gd) ---
# CORAZON DEL SOL: el mas cercano al centro se lleva ademas un 2.o golpe con este tanto del suyo.
@export var corazon_sol: float = 0.0
# AMANECER LLENO: si pilla a 3 enemigos o mas, este tanto mas a todos.
@export var amanecer_lleno: float = 0.0
# CONTRA LA OSCURIDAD: este tanto mas a los enemigos de oscuridad.
@export var contra_oscuridad: float = 0.0
# SEGUNDO AMANECER (la Oracion larga): el sol se queda en el cielo estos turnos (0 = no). Al empezar tu turno estalla sobre
# los de dentro con sol_golpe del daño, y tus aliados que empiezan dentro se curan sol_cura de su vida.
@export var sol_turnos: int = 0
@export var sol_golpe: float = 0.0
@export var sol_cura: float = 0.0
# SOL QUE CURA: la cura del sol ademas quita un estado malo.
@export var sol_limpia: bool = false
# QUEMADURA SOLAR: cada turno dentro del sol, una carga (+8 % de daño de luz recibido por carga, sin Sigilo, quema cada turno
# mas con las cargas; al irse el sol, Lento 1 turno).
@export var quemadura_solar: bool = false
# SOL QUE CRECE: cada estallido del sol del cielo pega mas: x1, x1,3, x1,6.
@export var sol_crece: bool = false
# LUNA DE MEDIODIA: con tu sol arriba el hechizo pasa a ser la Luna de mediodia (resources/spells/luna_de_mediodia.tres).
@export var luna_mediodia: bool = false

# --- LOS MANTOS (memoria arboles-magia-mantos; lo hace scripts/ui/magia/nodos_mantos.gd). El grupo, los usos, la Chispa que
# salta (centellas), la Corriente (marea) y el final van por los campos de los Filos (filo_grupo, filo_chispa, filo_final 6).
@export var manto_contra: float = 0.0       # CONTRAGOLPE: parte del golpe cuerpo a cuerpo que devuelve (+1 carga de su estado)
@export var manto_aura: float = 0.0         # AURA: % del Ataque a los enemigos pegados al empezar su turno...
@export var manto_aura_radio: float = 40.0  # ...a esta distancia
@export var manto_piel: float = 0.0         # PIEL DEL ELEMENTO: lo que le entra de su elemento (0,25 = -75 %)
@export var manto_hoguera: bool = false     # LA HOGUERA NO ARDE (brasas): si le intentan quemar, Hoguera (+10 % 2 turnos)
@export var manto_escudo: float = 0.0       # ESCUDO DEL ELEMENTO: parte de la vida max al ponerselo
@export var manto_faro: float = 0.0         # FARO (Manto aureo): lo que recibe de MENOS; y genera x3 de amenaza (nodos_mantos)
@export var manto_renace: float = 0.0       # RENACE (Manto aureo): si cae, se levanta UNA vez con esto de su vida; el manto se gasta
# --- MANTO UMBRIO (12/12; nodos_umbrio.gd)
@export var manto_terror: float = 0.0       # TERROR: al que le pega cuerpo a cuerpo, esta prob de 1 carga de Miedo (con el Contragolpe)
@export var manto_acecho: float = 0.0       # ACECHO: su amenaza se multiplica por esto (0,3) y al ponerselo entra en Sigilo
@export var manto_pacto: int = 0            # PACTO: si cae, aguanta como sombra estos turnos suyos; si le curan, se salva

# --- VORAGINE DE SOMBRA (memoria arboles-magia-voragine; lo hace scripts/ui/magia/nodos_voragine.gd). El Pozo estrecho, el
# Remolino ancho, Mas vueltas y el Silencio van por campos que ya existian (forma_radio, forma_caida, forma_atrae, hits,
# silencio_prob, prob_estado).
@export var vor_debil: float = 0.0          # SIN FUERZA: el Debil quita esto del Ataque (0 = el de la ficha)
@export var ni_el_nombre: float = 0.0       # NI EL NOMBRE: si mata a alguien dentro, el pozo crece esto y da un tiron-golpe mas
@export var dos_pozos: bool = false         # DOS POZOS: se apunta un pozo de SALIDA; los que quedan vivos salen por el
@export var pozo_turnos: int = 0            # POZO QUE SE QUEDA: turnos que sigue abierto (al empezar tu turno)...
@export var pozo_golpe: float = 0.0         # ...tirando y pegando esto de un golpe a los de dentro
@export var escupe: float = 0.0             # ESCUPE: al cerrarse, un golpe mas de esto...
@export var escupe_px: float = 40.0         # ...y los despide hacia fuera esta distancia
@export var traga_escudos: bool = false     # SE TRAGA LOS ESCUDOS: sus golpes gastan los escudos al doble

# --- SHOCK TERMICO FULMINANTE (legendaria; memoria arboles-magia-shock-termico, 13/12). Lo usa scripts/ui/magia/nodos_shock.gd.
# EL SHOCK es la regla general de elements.gd (AMPLIFICA_POR_ESTADO: el agua sobre la Quemadura hace un 50 % mas y la gasta).
@export var shock_mult: float = 0.0        # SHOCK MAS FUERTE: lo que hace de mas el agua sobre la Quemadura (0 = el 50 % general)
@export var shock_vulnerable: int = 0      # VIDRIO ROTO: turnos de Vulnerable al que sufre el shock
@export var shock_congela: int = 0         # ESCARCHA: cargas a la barra de Congelado del que sufre el shock
@export var tercer_golpe: float = 0.0      # TERCER GOLPE: un golpe de Hielo al final con esto de un golpe (el doble si hubo shock)
@export var cristal_turnos: int = 0        # CRISTAL: turnos que queda Cristalizado el que sufre el shock

# --- LA TORMENTA (legendaria; memoria arboles-magia-tormenta, 13/12). Lo usa scripts/ui/magia/nodos_tormenta.gd. El Ojo de la
# tormenta, Mas truenos, Diluvio, Cielo entero y Mas alcance van con campos que ya existian.
@export var vendaval: float = 0.0          # TORMENTA PERFECTA: a la mitad, un golpe de Viento con esta parte del hechizo a cada uno...
@export var vendaval_px: float = 96.0      # ...que los arrastra hacia el centro hasta esta distancia
@export var supercelula: int = 0           # SUPERCELULA: veces que descarga (la primera, al lanzarla; las demas, al empezar el turno)
@export var supercelula_paso: float = 64.0 # ...y lo que se mueve sola antes de cada una
@export var agua_no_se_va: bool = false    # EL AGUA NO SE VA: el rayo no gasta el Mojado
@export var trueno_mojado: int = 0         # TRUENO QUE ATURDE: cargas de Aturdido que suma cada rayo sobre un Mojado
@export var rayo_mayor: float = 0.0        # RAYO MAYOR: al acabar, sobre el que mas golpes ha recibido, esta parte del hechizo...
@export var rayo_mayor_golpe: float = 0.02 # ...y esto mas por golpe recibido...
@export var rayo_mayor_tope: float = 0.60  # ...hasta esto
