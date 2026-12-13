# HERRAMIENTA. EL DIBUJO DE UN ARBOL PROPUESTO (11/12, el jefe: "un dibujo con linea, nombre, descripcion"): cajas con
# nombre y descripcion unidas por lineas, por niveles, para que lo vea entero de un vistazo antes de aprobarlo.
#   python tools/dibujo_arbol.py <clave>     (sale en <proyecto>/material/arboles/<clave>.png)
# Cada propuesta es un dict en PROPUESTAS: raiz {nombre, desc}, ramas A y B (nv2: un nodo; nv3, nv4: listas de opciones)
# y comunes del Nv5. Un nodo: (nombre, descripcion[, "comun"]).
import os
import sys
import textwrap
from PIL import Image, ImageDraw, ImageFont

RAIZ = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
FUENTE = "C:/Windows/Fonts/segoeui.ttf"
FUENTE_B = "C:/Windows/Fonts/segoeuib.ttf"
FONDO = (28, 26, 34)
LINEA = (120, 116, 132)
TEXTO = (232, 228, 240)
GRIS = (170, 166, 182)
COMUN = (150, 150, 160)

PROPUESTAS = {
    "estallido_solar": {
        "raiz": ("Estallido solar", "Un sol en el sitio que eliges (hasta 180), radio 100: ×1,4 en el centro, ×0,1 en el borde. "
                                    "40 % Vulnerable (+20 %). 15 de maná, 3 frases."),
        "A": {"titulo": "A  ESTALLIDO (el sol de golpe)", "color": (240, 200, 70),
              "nv2": ("Sol concentrado", "Radio 100 → 60, el borde pega ×0,6 (no ×0,1). ×1,2 para siempre (pilla a menos)."),
              "nv3": [("Corazón del sol", "El más cercano al centro se lleva un 2.º golpe al 60 %."),
                      ("Sol abrasador", "El Vulnerable pasa del 40 % al 75 %.")],
              "nv4": [("Amanecer lleno", "Si pilla a 3 enemigos o más, +25 % a todos."),
                      ("Contra la oscuridad", "+30 % a los enemigos de oscuridad.")]},
        "B": {"titulo": "B  SEGUNDO AMANECER (Oración larga)", "color": (120, 160, 230),
              "nv2": ("Segundo amanecer", "3 → 4 frases («Y que no se ponga hasta que yo lo diga»), daño y maná ×1,31. "
                                          "El sol se queda en el cielo como un campo 3 turnos: al empezar tu turno estalla al 40 % "
                                          "sobre los de dentro; tus aliados que empiezan dentro se curan un 5 %."),
              "nv3": [("Quemadura solar", "Cada turno dentro del sol sube una carga: +8 % de daño de luz recibido por carga, sin "
                                          "Sigilo, y quema más cada turno con las cargas. Al irse: Lento 1 turno."),
                      ("Sol que crece", "Cada turno en el cielo estalla más fuerte: ×1, ×1,3, ×1,6.")],
              "nv4": [("Luna de mediodía", "Con tu sol arriba el hechizo CAMBIA: Luna de mediodía, de oscuridad, 2 frases. "
                                           "Tu luna llena se queda 3 turnos. SOLA (si el sol ya se fue): golpe de noche, 30 % "
                                           "de oscuridad a los enemigos de dentro, y tus aliados dentro esquivan más. CON EL SOL: "
                                           "ECLIPSE, 30 % de luz + 30 % de oscuridad a los enemigos (nunca a los tuyos) y tus "
                                           "aliados dentro se curan y esquivan más."),
                      ("Sol que cura", "La cura sube al 10 % y quita un estado malo.")]},
        "nv5": [("Más alcance", "Lo lanzas más lejos: 180 → 260.", "comun"),
                ("Sol más grande", "El estallido y el campo, más grandes: radio 100 → 125.", "comun")],
    },
    "mantos": {
        "raiz": ("Mantos: brasas, centellas, marea", "A uno de los tuyos (tú incluido): 10 golpes (también entre peleas), "
                 "+15 % de su Ataque como daño del elemento por golpe, 15 % de su estado (Quemadura / Electrizado / "
                 "Empapado). Afinidad: resiste su elemento, le pega más el contrario. 14 de maná, 3 frases."),
        "A": {"titulo": "A  MANTO HONDO (a uno)", "color": (240, 130, 70),
              "nv2": ("Manto hondo", "15 % → 25 % del Ataque por golpe. ×1,2 para siempre (pilla a uno)."),
              "nv3": [("Agarra mejor", "Su estado: 15 % → 30 %."),
                      ("Más usos", "10 → 15 golpes.")],
              "nv4": [("Contragolpe", "Al que te pega cuerpo a cuerpo le devuelves un 20 % de ese golpe como daño del "
                                      "elemento y 1 carga de su estado (1 vez por acción enemiga)."),
                      ("Aura", "Los enemigos pegados a ti (a 40) reciben al empezar su turno un 10 % de tu Ataque como "
                               "daño del elemento. Brasas quema, centellas salta al de al lado, marea moja.")]},
        "B": {"titulo": "B  MANTO PARA EL GRUPO (Oración larga)", "color": (110, 170, 230),
              "nv2": ("Manto para el grupo", "+1 frase, maná ×1,5: a TODOS los tuyos a 60, 8 golpes cada uno."),
              "nv3": [("Agarra mejor", "Su estado: 15 % → 30 %."),
                      ("Velocidad", "Mientras lo llevan, Velocidad +10 % (centellas +20 %).")],
              "nv4": [("Piel del elemento", "Su elemento casi no les entra (de la resistencia suave del imbuido a "
                                            "-75 %) y no les pueden poner su estado."),
                      ("EL PROPIO DE CADA MANTO", "BRASAS «La hoguera no arde»: no se pueden quemar; si les ponen "
                                                  "Quemadura, se les vuelve +10 % de daño 2 turnos. CENTELLAS «Salto de "
                                                  "chispa»: cada golpe salta al enemigo más cercano al golpeado con el 30 % "
                                                  "del daño del elemento. MAREA «Resaca»: cada golpe empuja un poco al "
                                                  "enemigo (como el Empuje del Torrente).")]},
        "nv5": [("Escudo del elemento", "Al ponérselo, un ESCUDO del elemento del 30 % de su vida máxima (como los "
                                        "elementales de otros juegos): el daño de SU elemento lo gasta a la mitad y al que lo "
                                        "rompe le pone su estado. Dura hasta que se rompe o acaba la pelea.", "comun"),
                ("Estalla al acabarse", "Al acabarse (o al volver a ponérselo) revienta alrededor (a 60): 60 % de su Ataque "
                                        "como daño del elemento y 1 carga de su estado a cada enemigo. Brasas: anillo de "
                                        "fuego; centellas: descarga; marea: ola que empuja.", "comun")],
    },
    "manto_aureo": {
        "raiz": ("Manto áureo (legendaria, luz)", "A uno de los tuyos (tú incluido): 15 golpes (también entre peleas), "
                 "+25 % de su Ataque como daño de LUZ por golpe, 15 % de Vulnerable. Afinidad FUERTE: resiste mucho la luz "
                 "y la oscuridad le pega bastante más. 19 de maná, 3 frases. (El árbol de los Mantos, con números de "
                 "legendaria y lo suyo de luz.)"),
        "A": {"titulo": "A  MANTO HONDO (a uno: el que aguanta)", "color": (240, 200, 90),
              "nv2": ("Manto hondo", "25 % → 40 % del Ataque por golpe. ×1,2 para siempre (pilla a uno)."),
              "nv3": [("Agarra mejor", "Vulnerable: 15 % → 30 %."),
                      ("Más usos", "15 → 22 golpes.")],
              "nv4": [("Contragolpe", "Al que te pega cuerpo a cuerpo le devuelves un 30 % de ese golpe como daño de "
                                      "luz y 1 carga de Vulnerable (1 vez por acción enemiga)."),
                      ("FARO (propio)", "«Lo oscuro viene con más ganas»: los enemigos prefieren atacarle (amenaza ×3) "
                                        "y él recibe un 15 % menos de daño mientras lo lleva.")],
              "nv5": None},
        "B": {"titulo": "B  MANTO PARA EL GRUPO (Oración larga)", "color": (110, 170, 230),
              "nv2": ("Manto para el grupo", "+1 frase («Que el mediodía nos alcance a todos los que luchan a mi lado»), "
                                             "maná ×1,5: a TODOS los tuyos a 60, 12 golpes cada uno."),
              "nv3": [("Agarra mejor", "Vulnerable: 15 % → 30 %."),
                      ("Velocidad", "Mientras lo llevan, Velocidad +10 %.")],
              "nv4": [("Piel de luz", "La luz casi no les entra (-75 %) y no les pueden poner Vulnerable."),
                      ("Aura", "Los enemigos pegados a ellos (a 40) reciben al empezar su turno un 15 % de su Ataque "
                               "como daño de luz.")]},
        "nv5": [("Escudo de luz", "Al ponérselo, un ESCUDO de luz del 40 % de su vida máxima: la luz lo gasta a la mitad "
                                  "y al que lo rompe le pone Vulnerable. Dura hasta que se rompe o acaba la pelea.", "comun"),
                ("Renace", "Si cae mientras lo lleva, se levanta UNA vez con el 25 % de su vida en un destello de luz, "
                           "y el manto se gasta.", "comun"),
                ("Mediodía", "Al acabarse (o al volver a ponérselo) estalla en un destello alrededor (a 60): 80 % de su "
                             "Ataque como daño de luz y Vulnerable a cada enemigo.", "comun")],
    },
    "manto_umbrio": {
        "raiz": ("Manto umbrío (legendaria, oscuridad)", "A uno de los tuyos (tú incluido): 15 golpes (también entre "
                 "peleas), +25 % de su Ataque como daño de OSCURIDAD por golpe, 15 % de Cegado. Afinidad FUERTE: resiste "
                 "mucho la oscuridad y la luz le encuentra a la primera. 19 de maná, 3 frases. (El árbol de los Mantos, "
                 "como el Áureo, con lo suyo de oscuridad.)"),
        "A": {"titulo": "A  MANTO HONDO (a uno: el que acecha)", "color": (150, 90, 210),
              "nv2": ("Manto hondo", "25 % → 40 % del Ataque por golpe. ×1,2 para siempre (pilla a uno)."),
              "nv3": [("Agarra mejor", "Cegado: 15 % → 30 %."),
                      ("Más usos", "15 → 22 golpes.")],
              "nv4": [("TERROR (propio)", "Al que le pega cuerpo a cuerpo le devuelve un 30 % de ese golpe como daño de "
                                          "oscuridad y tiene un 25 % de ponerle 1 carga de Miedo (1 vez por acción enemiga)."),
                      ("ACECHO (propio)", "Lo contrario del Faro: los enemigos le pierden de vista (amenaza ×0,3) y al "
                                          "ponérselo entra en Sigilo (su primer golpe sale con el bonus del Sigilo).")],
              "nv5": None},
        "B": {"titulo": "B  MANTO PARA EL GRUPO (Oración larga)", "color": (90, 120, 200),
              "nv2": ("Manto para el grupo", "+1 frase («Que la medianoche nos cubra a todos los que luchan a mi lado»), "
                                             "maná ×1,5: a TODOS los tuyos a 60, 12 golpes cada uno."),
              "nv3": [("Agarra mejor", "Cegado: 15 % → 30 %."),
                      ("Velocidad", "Mientras lo llevan, Velocidad +10 %.")],
              "nv4": [("Piel de sombra", "La oscuridad casi no les entra (-75 %) y no les pueden Cegar."),
                      ("Aura", "Los enemigos pegados a ellos (a 40) reciben al empezar su turno un 15 % de su Ataque "
                               "como daño de oscuridad.")]},
        "nv5": [("Escudo de sombra", "Al ponérselo, un ESCUDO de oscuridad del 40 % de su vida máxima (como el de luz): "
                                     "la oscuridad lo gasta a la mitad y al que lo rompe le pone Cegado. En la barra, el "
                                     "humo con fantasmitas; en el cuerpo, ALAS DE MURCIÉLAGO y CUERNOS.", "comun"),
                ("Pacto", "El reverso del Renace: si cae, NO muere: se queda 2 turnos como sombra que sigue pegando "
                          ". Si en esos 2 turnos le curan, se salva con esa vida; si no, cae de verdad. Una vez; "
                          "el manto se gasta.", "comun"),
                ("Medianoche", "Al acabarse (o al volver a ponérselo) estalla en oscuridad alrededor (a 60): 80 % de su "
                               "Ataque como daño de oscuridad y Cegado a cada enemigo.", "comun")],
    },
    "tormenta": {
        "raiz": ("Tormenta (legendaria)", "Una nube de 3,5 casillas de radio donde apunte (hasta 6). Caen 20 golpes, "
                 "cada uno sobre un enemigo AL AZAR de los de dentro: 14 de lluvia (20 % de Mojado cada uno) y 6 rayos (un 50 % "
                 "más al Mojado, y se lo gasta; alcanzan a los de al lado). 15 de maná, 3 frases."),
        "A": {"titulo": "A  OJO DE LA TORMENTA (3 frases)", "color": (230, 190, 90),
              "nv2": ("Ojo de la tormenta", "Nube de 3,5 → 2 casillas: todo cae muy junto y los rayos alcanzan a casi todos. "
                                            "×1,2 para siempre (pilla a menos). Sigue en 3 frases."),
              "nv3": [("Más truenos", "De 14 de lluvia y 6 rayos a 10 y 10."),
                      ("Diluvio", "Un 40 % más de golpes (20 → 28), cada uno al 80 %: más tiradas de Mojado, Electrizado y "
                                  "Aturdido.")],
              "nv4": [("El agua no se va", "El rayo ya no gasta el Mojado: todos los rayos hacen un 50 % más, no solo el primero."),
                      ("Trueno que aturde", "Cada rayo sobre un Mojado suma 1 carga a la barra de Aturdido.")],
              "nv5": None},
        "B": {"titulo": "B  LAS LARGAS (4 frases, daño y maná ×1,31)", "color": (110, 170, 230),
              "nv2": ("Tormenta perfecta", "+1 frase. A LA MITAD entra el VENDAVAL: junta a los de dentro hacia el centro y les da "
                                           "un golpe de VIENTO (un 20 % del hechizo a cada uno), que extiende el Mojado y el "
                                           "Electrizado a los pegados. Luego cae la otra mitad."),
              "nv3": [("Cielo entero", "Nube de 3,5 → 5 casillas y 20 → 26 golpes."),
                      ("Más truenos", "De 14 de lluvia y 6 rayos a 10 y 10.")],
              "nv4": [("El agua no se va", "El rayo ya no gasta el Mojado."),
                      ("Trueno que aturde", "Cada rayo sobre un Mojado suma 1 carga a la barra de Aturdido.")]},
        "B2": ("Supercélula", "+1 frase. La nube se queda 3 turnos: descarga al lanzarla y al empezar los 2 turnos siguientes "
                              "del lanzador, con la MITAD de los golpes cada vez. Antes de cada descarga se mueve sola hacia "
                              "donde haya más enemigos, 2 casillas como mucho."),
        "nv5": [("Rayo mayor", "Al acabar la tormenta cae un rayo enorme sobre el que más golpes se ha llevado: un 20 % del hechizo "
                               "y un 2 % más por cada golpe recibido (hasta un 60 %).", "comun"),
                ("Más alcance", "Lo puede lanzar más lejos: 6 → 8 casillas.", "comun")],
    },
    "shock_termico": {
        "raiz": ("Shock térmico fulminante (legendaria, fuego y agua)", "Un círculo de 2 casillas de radio donde apunte (hasta "
                 "4,5): un golpe de FUEGO (75 % de Quemadura) y luego uno de AGUA (70 % de Mojado). El agua sobre lo que tiene "
                 "Quemadura hace un 50 % más y GASTA la Quemadura: el SHOCK (regla general: vale la Quemadura de cualquier "
                 "magia). ×1,6 en el centro → ×0,7 en el borde. Deja obsidiana. 16 de maná, 3 frases."),
        "A": {"titulo": "A  CENTRO AL ROJO (el shock: a pocos, más fuerte)", "color": (230, 110, 60),
              "nv2": ("Centro al rojo", "Radio 2 → 1,5 casillas y el borde pega casi como el centro (×0,7 → ×1,1). "
                                        "×1,2 para siempre (pilla a menos)."),
              "nv3": [("Siempre prende", "La Quemadura del golpe de fuego: 75 % → 100 %, para que el shock salte casi siempre."),
                      ("Shock más fuerte", "El agua sobre la Quemadura: +50 % → +80 %.")],
              "nv4": [("Vidrio roto", "Al que sufre el shock: Vulnerable durante 2 turnos (el vidrio se parte)."),
                      ("Escarcha", "Al que sufre el shock le suma 3 cargas a la barra de Congelado (el agua se hiela "
                                   "sobre la piel caliente).")],
              "nv5": None},
        "B": {"titulo": "B  TERCER GOLPE (el vidrio: a todos y lo que queda)", "color": (90, 150, 220),
              "nv2": ("Tercer golpe", "Un 3.er golpe de HIELO al final (el vidrio que se rompe): un 60 % de un golpe; "
                                      "al que ha sufrido el shock, el doble."),
              "nv3": [("Vapor", "Donde salta el shock queda vapor durante 2 turnos: los enemigos de dentro tienen un "
                                "30 % de probabilidad base de quedar con Ceguera al empezar su turno."),
                      ("Obsidiana que corta", "El suelo de obsidiana se queda 2 turnos: el que empieza su turno encima "
                                              "recibe un 30 % del Ataque mágico como Daño Físico y un 40 % de Sangrado.")],
              "nv4": [("Siempre prende", "La Quemadura del golpe de fuego: 75 % → 100 %."),
                      ("Vidrio roto", "Al que sufre el shock: Vulnerable durante 2 turnos.")]},
        "nv5": [("Cristal", "Los que sufren el shock quedan CRISTALIZADOS (2 turnos): el siguiente golpe que reciben, de "
                            "quien sea, rompe el cristal y les hace el doble de daño.", "comun"),
                ("Más alcance", "Lo puede lanzar más lejos: 4,5 → 7 casillas.", "comun"),
                ("Círculo más grande", "Radio del círculo: +0,5 casillas.", "comun")],
    },
    "voragine_sombra": {
        "raiz": ("Vorágine de sombra", "Un pozo donde eliges (hasta 180), radio 100: 3 tirones-golpe de oscuridad a todos "
                 "los de dentro (×0,4 en el centro, ×0,03 en el borde) y los JUNTA hacia el centro (60). 45 % de Débil "
                 "(-20 % de Ataque). 15 de maná, 3 frases."),
        "A": {"titulo": "A  POZO ESTRECHO (aprieta)", "color": (150, 90, 210),
              "nv2": ("Pozo estrecho", "Radio 100 → 60 y el borde pega casi como el centro (×0,4 → ×0,25). "
                                       "×1,2 para siempre (pilla a menos)."),
              "nv3": [("Sin fuerza", "Débil: 45 % → 75 % y -20 % → -30 % de Ataque."),
                      ("Silencio", "A los de dentro, Silencio 1 turno: no pueden lanzar magias.")],
              "nv4": [("Más vueltas", "3 → 4 tirones-golpe, cada uno ×0,85."),
                      ("Ni el nombre", "Si mata a alguien dentro, el pozo crece (+30 de radio) y da un tirón-golpe "
                                       "más al resto.")]},
        "B": {"titulo": "B  DOS POZOS (Oración larga)", "color": (90, 120, 200),
              "nv2": ("Dos pozos", "+1 frase, daño y maná ×1,31. Abres DOS pozos: el de entrada (lo de siempre) y uno "
                                   "de SALIDA donde quieras (hasta 180 de ti). Los que sigan vivos tras los tirones salen "
                                   "por el otro: los llevas donde te convenga."),
              "nv3": [("Remolino ancho", "Radio 100 → 140 y tira más fuerte (60 → 90)."),
                      ("Pozo que se queda", "El pozo de entrada se queda 2 turnos: al empezar su turno, al que esté "
                                            "dentro le tira, le pega un 30 % y lo saca por el otro.")],
              "nv4": [("Sin fuerza", "Débil: 45 % → 75 % y -20 % → -30 % de Ataque."),
                      ("Silencio", "A los de dentro, Silencio 1 turno: no pueden lanzar magias.")]},
        "nv5": [("Escupe", "Al cerrarse, el pozo los escupe hacia fuera (con Dos pozos, por el de salida): salen "
                           "despedidos 40 y un golpe más del 40 %.", "comun"),
                ("Se traga los escudos", "Sus golpes pegan DOBLE a los escudos (los rompen antes).", "comun")],
    },
}

W_CAJA = 300
PAD = 12
SEP_X = 30
SEP_Y = 46


def _f(tam, negrita=False):
    return ImageFont.truetype(FUENTE_B if negrita else FUENTE, tam)


def _alto_caja(nodo):
    lineas = textwrap.wrap(nodo[1], 37)
    return PAD * 2 + 26 + 19 * len(lineas)


def _caja(d, x, y, nodo, color, alto):
    comun = len(nodo) > 2 and nodo[2] == "comun"
    borde = COMUN if comun else color
    d.rounded_rectangle([x, y, x + W_CAJA, y + alto], 10, fill=(40, 38, 50), outline=borde, width=3)
    d.text((x + PAD, y + PAD - 2), nodo[0] + ("   (común)" if comun else ""), font=_f(19, True), fill=borde)
    yy = y + PAD + 26
    for l in textwrap.wrap(nodo[1], 37):
        d.text((x + PAD, yy), l, font=_f(15), fill=TEXTO)
        yy += 19
    return (x + W_CAJA // 2, y, x + W_CAJA // 2, y + alto)   # arriba y abajo (centro)


import dibujo_arbol_fauces as _FAUCES  # noqa: E402  (13/12) cada propuesta nueva en SU archivo
PROPUESTAS.update(_FAUCES.PROPUESTAS)
import dibujo_arbol_heraldo as _HERALDO  # noqa: E402
PROPUESTAS.update(_HERALDO.PROPUESTAS)


def dibujar(clave):
    p = PROPUESTAS[clave]
    cols = 4
    ancho = cols * W_CAJA + (cols + 1) * SEP_X
    b2 = p.get("B2")   # (13/12) una TERCERA puerta: las dos de la derecha se juntan en la rama B
    filas = [[p["raiz"]], [p["A"]["nv2"], p["B"]["nv2"]] + ([b2] if b2 else []), p["A"]["nv3"] + p["B"]["nv3"], p["A"]["nv4"] + p["B"]["nv4"], p["nv5"]]
    altos = [max(_alto_caja(n) for n in f) for f in filas]
    alto = sum(altos) + SEP_Y * (len(filas) + 1) + 60 + 40
    img = Image.new("RGB", (ancho, alto), FONDO)
    d = ImageDraw.Draw(img)
    x_col = [SEP_X + i * (W_CAJA + SEP_X) for i in range(cols)]
    x_a = (x_col[0] + x_col[1]) // 2
    x_b = (x_col[2] + x_col[3]) // 2
    centro = (ancho - W_CAJA) // 2
    y = SEP_Y
    # Titulos de rama
    puestos = []
    nv5_rama = len(p["nv5"]) == 4   # (12/12) un Nv5 distinto en cada rama: [A1, A2, B1, B2]
    tres = [centro - W_CAJA - SEP_X, centro, centro + W_CAJA + SEP_X]   # (12/12) tres comunes en el Nv5
    xs = [[centro], [x_a, x_col[2], x_col[3]] if b2 else [x_a, x_b], x_col, x_col, x_col if nv5_rama else
          (tres if len(p["nv5"]) == 3 else ([x_a, x_b] if len(p["nv5"]) == 2 else [centro]))]
    colores = [[(220, 200, 120)], [p["A"]["color"], p["B"]["color"], p["B"]["color"]],
               [p["A"]["color"]] * 2 + [p["B"]["color"]] * 2, [p["A"]["color"]] * 2 + [p["B"]["color"]] * 2,
               [p["A"]["color"]] * 2 + [p["B"]["color"]] * 2 if nv5_rama else [COMUN] * len(p["nv5"])]
    niveles = ["", "Nv2", "Nv3", "Nv4", "Nv5"]
    for i, fila in enumerate(filas):
        if i == 1:
            y_tit = y - 32
        if niveles[i]:
            d.text((4, y + 4), niveles[i], font=_f(14, True), fill=GRIS)
        puestos.append([_caja(d, xs[i][k], y, n, colores[i][k], altos[i]) for k, n in enumerate(fila)])
        y += altos[i] + SEP_Y + (50 if i == 0 else 0)
    # Lineas en BARRA: de los de arriba baja un palo hasta una barra a media altura y de ella a cada uno de abajo.
    def bus(arriba, abajo, col):
        ym = (arriba[0][3] + abajo[0][1]) // 2
        for a in arriba:
            d.line([(a[2], a[3]), (a[2], ym)], fill=col, width=2)
        for b in abajo:
            d.line([(b[0], ym), (b[0], b[1])], fill=col, width=2)
        xs_ = [a[2] for a in arriba] + [b[0] for b in abajo]
        d.line([(min(xs_), ym), (max(xs_), ym)], fill=col, width=2)
    bus(puestos[0], puestos[1], LINEA)
    for k, rama in enumerate(["A", "B"]):
        col = p[rama]["color"]
        bus(puestos[1][1:] if k == 1 else [puestos[1][k]], puestos[2][2 * k:2 * k + 2], col)
        bus(puestos[2][2 * k:2 * k + 2], puestos[3][2 * k:2 * k + 2], col)
    if nv5_rama:
        for k, rama in enumerate(["A", "B"]):
            bus(puestos[3][2 * k:2 * k + 2], puestos[4][2 * k:2 * k + 2], p[rama]["color"])
    else:
        bus(puestos[3], puestos[4], LINEA)
    # Los titulos de rama, encima de las lineas y con su fondo.
    for x_t, rama in ((x_a, "A"), (x_b, "B")):
        caja_t = d.textbbox((x_t, y_tit), p[rama]["titulo"], font=_f(20, True))
        d.rectangle([caja_t[0] - 6, caja_t[1] - 4, caja_t[2] + 6, caja_t[3] + 4], fill=FONDO)
        d.text((x_t, y_tit), p[rama]["titulo"], font=_f(20, True), fill=p[rama]["color"])
    d.text((SEP_X, alto - 34), "Cada nivel: eliges UNO de los que cuelgan del que tienes. (común) = está en las dos ramas.",
           font=_f(14), fill=GRIS)
    sal = os.path.join(RAIZ, "material", "arboles")
    os.makedirs(sal, exist_ok=True)
    ruta = os.path.join(sal, clave + ".png")
    img.save(ruta)
    print("ARBOL:", ruta)


if __name__ == "__main__":
    dibujar(sys.argv[1] if len(sys.argv) > 1 else "estallido_solar")
