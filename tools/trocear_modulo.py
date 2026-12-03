"""Como trocear_game.py pero para un MODULO de la pantalla de combate (RefCounted con _pantalla): saca funciones de el a un TEMA suyo en
scripts/ui/<carpeta>/<tema>.gd, que se usa <modulo>.<tema>.<funcion> (03/12, memoria trocear-tras-ballesta).

  python tools/trocear_modulo.py <modulo> <tema> "<cabecera>" <func1>..<func2> [<funcX>] [-<func>]     (SECO=1: solo informa)

El tema llega a su modulo por _pantalla (no guarda una referencia: los RefCounted en circulo no se sueltan nunca). Las const, enum y static
del modulo, por el script (Mod.X). Despues: tools/verificar_modulos.py y prueba_cargar_todo."""
import os
import re
import sys

import trocear_game as T
from trocear_game import RAIZ, leer, escribir, partir, recorrer, tokens, ant, locales, archivos

# modulo -> (archivo, carpeta de sus temas, como se llama en combat.gd, como lo llaman sus temas)
MODULOS = {
    "tactico": ("scripts/ui/combat_tactico.gd", "scripts/ui/tactico", "turno_mapa", "_tm"),
    "enemigos": ("scripts/ui/combat_enemigos.gd", "scripts/ui/enemigos", "enemigos", "_en"),
    "habilidades": ("scripts/ui/combat_habilidades.gd", "scripts/ui/habilidades", "habilidades", "_hab"),
    "magia": ("scripts/ui/combat_magia.gd", "scripts/ui/magia", "magia", "_mag"),
    "espejo": ("scripts/ui/combat_espejo.gd", "scripts/ui/espejo", "espejo", "_esp"),
}
MARCA = "# <<< FIN DE LOS TEMAS >>>\n"
# CAPAS DE DIBUJO (Node/Control, no de la pelea): sus temas son RefCounted con '_c' = la capa (un Node no cuenta referencias: no hay
# circulo). Lo que el tema usa de Control sin prefijo (draw_line...) pasa a _c.draw_line. -> (archivo, carpeta, None, propio, heredados)
DIBUJO = {"draw_arc", "draw_circle", "draw_line", "draw_polyline", "draw_rect", "draw_colored_polygon", "draw_polygon", "draw_multiline",
          "draw_set_transform", "draw_string", "draw_texture", "draw_texture_rect", "draw_texture_rect_region", "draw_primitive",
          "draw_polyline_colors", "draw_dashed_line", "draw_circle_arc", "queue_redraw", "get_rect", "size", "get_global_transform",
          "set_anchors_and_offsets_preset", "mouse_filter", "process_mode", "clip_contents", "modulate", "get_viewport_rect"}
DE_PANTALLA = {"add_child", "call_deferred", "get_tree", "get_viewport", "get_viewport_rect", "is_inside_tree", "queue_free",
               "set_anchors_and_offsets_preset", "set", "get", "create_tween", "get_node", "has_node", "get_node_or_null",
               "set_process", "set_process_input", "remove_child", "move_child", "get_children", "get_rid", "remove_from_group",
               "is_in_group", "get_instance_id", "set_meta", "get_meta", "has_meta", "remove_meta", "get_parent"}
NODOS = {
    "hechizos": ("scripts/fx/capa_hechizos.gd", "scripts/fx/hechizos", None, "_c", DIBUJO),
    # LA PANTALLA DE COMBATE (combat.gd): sus temas llegan a ella por _pantalla, como los modulos; desde fuera, <x>.<tema>.<funcion>
    "pantalla": ("scripts/ui/combat.gd", "scripts/ui/pantalla", None, "_pantalla", DE_PANTALLA),
    # LA COLA DE EFECTOS (combat_fx.gd, un Node): desde fuera se llama _fx.x / fx.x (combat._fx, _pantalla._fx...)
    "fx": ("scripts/fx/combat_fx.gd", "scripts/fx/fx_combate", None, "_fx", DE_PANTALLA | {"get_parent", "is_queued_for_deletion"}),
    # EL PISO DE LA MAZMORRA (dungeon_floor.gd, Node2D): desde fuera se le llama piso.x, _piso.x, suelo.x...
    "piso": ("scripts/world/dungeon_floor.gd", "scripts/world/piso", None, "_piso",
             DE_PANTALLA | {"add_to_group", "get_parent", "z_index", "to_local", "to_global", "global_position"}),
    # LOS MENUS (CanvasLayer): casi todo es suyo; sus temas llegan al menu por _menu
    "maestro": ("scripts/ui/maestro_menu.gd", "scripts/ui/maestro", None, "_menu", DE_PANTALLA | {"add_to_group", "layer", "visible"}),
    "personaje": ("scripts/ui/character_menu.gd", "scripts/ui/personaje", None, "_menu", DE_PANTALLA | {"add_to_group", "layer", "visible"}),
    "inventario": ("scripts/ui/inventory_menu.gd", "scripts/ui/inventario", None, "_menu", DE_PANTALLA | {"add_to_group", "layer", "visible"}),
    # LAS MAGIAS MAYORES (Node2D que pinta): sus temas llegan a la magia por _mm
    "magia_mayor": ("scripts/fx/magia_mayor.gd", "scripts/fx/magia_mayor", None, "_mm", DE_PANTALLA | DIBUJO | {"global_position", "position", "z_index", "visible", "modulate"}),
    "magia_aire": ("scripts/fx/magia_aire.gd", "scripts/fx/magia_aire", None, "_ma", DE_PANTALLA | DIBUJO | {"global_position", "position", "z_index", "visible", "modulate"}),
    "pesca": ("scripts/world/fishing_spot.gd", "scripts/world/pesca", None, "_lago", DE_PANTALLA | {"add_to_group", "to_local", "to_global", "global_position", "position", "z_index", "visible", "modulate"}),
    "bestia_aire": ("scripts/fx/bestia_aire.gd", "scripts/fx/bestia_aire", None, "_ba", DE_PANTALLA | DIBUJO | {"global_position", "position", "z_index", "visible", "modulate"}),
    # LA RED (Node, con @rpc que se QUEDAN): sus temas llegan al nodo por _np / _red
    "red_peleas": ("scripts/net/net_peleas.gd", "scripts/net/peleas", None, "_np",
                   DE_PANTALLA | {"multiplayer", "rpc", "rpc_id", "get_multiplayer", "process_mode"}),
    "red": ("scripts/net/net.gd", "scripts/net/red", None, "_red",
            DE_PANTALLA | {"multiplayer", "rpc", "rpc_id", "get_multiplayer", "process_mode"}),
    # HERRAMIENTAS DE PRUEBAS
    "simulador": ("tools/simulador_peleas.gd", "tools/simulador", None, "_sim", DE_PANTALLA | {"get_process_delta_time", "reparent"}),
    "ver_ataques": ("tools/ver_ataques_dirs.gd", "tools/ver_ataques", None, "_va", DE_PANTALLA | DIBUJO | {"get_child", "get_child_count", "position", "global_position"}),
    # EL JUGADOR Y LOS BICHOS DEL MAPA (CharacterBody2D)
    "jugador": ("scripts/actors/player/player.gd", "scripts/actors/player/jugador", None, "_jug",
                DE_PANTALLA | {"add_to_group", "get_parent", "get_world_2d", "move_and_slide", "collision_mask", "collision_layer",
                               "motion_mode", "velocity", "visible", "global_position", "position", "modulate", "z_index"}),
    "bicho": ("scripts/actors/enemy/enemy.gd", "scripts/actors/enemy/bicho", None, "_bicho",
              DE_PANTALLA | {"add_to_group", "get_parent", "get_world_2d", "move_and_slide", "collision_mask", "collision_layer",
                             "motion_mode", "velocity", "visible", "global_position", "position", "modulate", "z_index",
                             "get_slide_collision", "get_slide_collision_count", "set_physics_process"}),
}
# BIBLIOTECAS DE FUNCIONES ESTATICAS (03/12): sus temas son solo grupos de static func; desde fuera, Clase._TTema.f
LIBS = {
    "pose": ("scripts/fx/pose_jugador.gd", "scripts/fx/pose", None, "Mod", set()),
    "scaffold": ("scripts/ui/menu_scaffold.gd", "scripts/ui/scaffold", None, "Mod", set()),
    "sprites_objeto": ("scripts/ui/sprites_objeto.gd", "scripts/ui/sprites_objeto", None, "Mod", set()),
    "estados": ("scripts/core/status_effects.gd", "scripts/core/estados", None, "Mod", set()),
}
NODOS.update(LIBS)
# Prefijos que SIEMPRE son ese nodo (se reescriben todos los nombres); con cualquier otro, solo los nombres unicos.
PRE_FUERTE = {"red_peleas": r"peleas|_peleas|Net.peleas", "red": r"Net", "jugador": r"__nadie__", "bicho": r"__nadie__", "pantalla": r"_pantalla|pantalla|combat|_combat", "fx": r"_fx|fx", "piso": r"piso|_piso|piso_nodo|suelo"}
# Como se llama a la pantalla desde fuera (los modulos: _pantalla; la escena: combat; las pruebas: pelea, espejo...)
PRE_PANTALLA = r"(?:_pantalla|pantalla|combat|_combat|pelea|_pelea|espejo|anfitrion|cp|pv|_espejo|mia|pt|host|_host)"


def temas_de(txt):
    return dict(re.findall(r"^var (\w+): (_T\w+)(?: = _T\w+\.new\(self\))?   # ", txt, re.M))


def alias_de(t, acceso, propio):
    """Nombres que en ese archivo valen por el modulo (var tm = combat.turno_mapa...)."""
    a = {propio}
    a |= set(re.findall(r"\b(\w+)\s*(?::[^=\n]*)?=\s*[\w.\[\]()]*\b%s\s*(?:#.*)?$" % acceso, t, re.M))
    a |= set(re.findall(r"\b(\w+)\s*(?::[^=\n]*)?=\s*[\w.]+\.get\(\"%s\"\)" % acceso, t))
    a |= set(re.findall(r"(\w+)\s*:\s*\w*Tactico\w*", t)) if acceso == "turno_mapa" else set()
    return a


def scripts_de(t, ruta):
    """Nombres de const/var que son el SCRIPT del modulo (preload/load)."""
    return set(re.findall(r"\b(\w+)\s*(?::[^=\n]*)?=\s*(?:pre)?load\(\"res://%s\"\)(?!\s*\.new)" % re.escape(ruta), t))


def main():
    modulo, tema, cabecera, marcas = sys.argv[1], sys.argv[2], sys.argv[3], sys.argv[4:]
    seco = os.environ.get("SECO") == "1"
    es_nodo = modulo in NODOS
    es_lib = modulo in LIBS
    if es_nodo:
        ruta_m, carpeta, acceso, propio, heredados = NODOS[modulo]
    else:
        ruta_m, carpeta, acceso, propio = MODULOS[modulo]
        heredados = set()
    MOD = os.path.join(RAIZ, *ruta_m.split("/"))
    ruta = os.path.join(RAIZ, *carpeta.split("/"), tema + ".gd")
    txt = leer(MOD)
    cab, piezas, cola = partir(txt)
    assert cab + "".join(p.pre + p.texto for p in piezas) + cola == txt, "el partidor no cuadra"
    nombres = {p.nombre: p.tipo for p in piezas if p.nombre and p.tipo not in ("extends", "class_name")}
    assert tema not in {v for g, v in tokens(txt) if g == "id"}, "el nombre '%s' ya se usa en el modulo" % tema
    assert propio not in {v for g, v in tokens(txt) if g == "id"}, "'%s' ya se usa en el modulo" % propio
    ordf = [p.nombre for p in piezas if p.tipo == "func"]
    elegidas = []
    for m in marcas:
        if m.startswith("-"):
            assert m[1:] in elegidas, m
            elegidas.remove(m[1:])
        elif ".." in m:
            a, b = m.split("..")
            assert ordf.index(a) <= ordf.index(b), m
            elegidas += ordf[ordf.index(a):ordf.index(b) + 1]
        else:
            assert m in ordf, m
            elegidas.append(m)
    assert "_init" not in elegidas
    # SOLO_PRIV=1 (03/12, jugador y bichos): solo lo privado ('_x'), que nadie llama desde fuera; lo publico y lo del motor se quedan.
    solo_priv = os.environ.get("SOLO_PRIV") == "1"
    MOTOR = {"_ready", "_process", "_physics_process", "_input", "_unhandled_input", "_unhandled_key_input", "_exit_tree",
             "_enter_tree", "_notification", "_draw", "_gui_input", "_integrate_forces"}
    if solo_priv:
        elegidas = [n for n in elegidas if n.startswith("_") and n not in MOTOR]
    # (03/12) Las @rpc NUNCA se mudan: la red las busca por su nombre EN EL NODO.
    _por0 = {p.nombre: p for p in piezas if p.nombre}
    elegidas = [n for n in elegidas if "@rpc" not in (_por0[n].pre + _por0[n].texto)]
    mudadas = set(elegidas)
    por = {p.nombre: p for p in piezas if p.nombre}
    estat = {n for n, p in por.items() if p.tipo in ("const", "enum") or re.match(r"(@\w+\s+)*static ", p.texto)}
    usos = {n: set() for n in nombres}
    for p in piezas:
        for r in p.usa(nombres):
            if r != p.nombre:
                usos[r].add(p.nombre)
    todo = {f: leer(f) for f in archivos()}
    cadenas = set()
    for f, t in todo.items():
        cadenas |= set(re.findall(r"[\"'](\w+)[\"']", t))
    es_preload = {n for n, p in por.items() if p.tipo == "const" and re.search(r"=\s*preload\(", p.texto)}
    cand = {n for n, p in por.items() if p.tipo in ("const", "var", "enum") and n not in es_preload and usos[n] and n != "_pantalla"
            # (03/12) una var que nace con self (var arbol_basico = CombatBasico.new(self)) NO se muda: en el tema _pantalla aun es null
            and not (p.tipo == "var" and re.search(r"\bself\b", p.texto.split("#")[0]))
            and not (p.tipo == "var" and (n in cadenas or p.texto.lstrip().startswith("@") or re.search(r":\s*\n\s+(get|set)\b", p.texto)
                                          or re.match(r"var \w+: _T\w+(?: = _T\w+\.new\(self\))?   # ", p.texto)))}
    cambia = True
    while cambia:
        cambia = False
        for n in list(cand):
            dentro = por[n].usa(nombres) - {n} - es_preload
            if not usos[n] <= (mudadas | cand) or not dentro <= (mudadas | cand) or dentro & set(ordf):
                cand.discard(n)
                cambia = True
    if solo_priv:
        cand = {n for n in cand if n.startswith("_")}
        cambia = True
        while cambia:   # lo que queda fuera puede dejar a otras sin poder irse (usan una var publica que se queda)
            cambia = False
            for n in list(cand):
                if not usos[n] <= (mudadas | cand) or not (por[n].usa(nombres) - {n} - es_preload) <= (mudadas | cand):
                    cand.discard(n)
                    cambia = True
    mudadas |= cand
    copias = set()
    for n in mudadas:
        copias |= por[n].usa(nombres) & es_preload
    copias |= {"Pantalla"} & set(nombres)
    quedan = {n: t for n, t in nombres.items() if n not in mudadas and n not in copias and n != "_pantalla"}
    for n in heredados:
        quedan.setdefault(n, "func")

    usa_mod = [False]

    def de_fuera(n):
        if n in estat:
            usa_mod[0] = True
            return "Mod." + n
        return propio + "." + n

    def en_tema(t):
        t = recorrer(t, quedan, de_fuera)
        tk = tokens(t)
        return "".join(propio if (g == "id" and v == "self" and ant(tk, i) != ".") else v for i, (g, v) in enumerate(tk))

    cuerpo = "".join(en_tema(p.pre + p.texto) for p in piezas if p.nombre in mudadas)
    raya = "# " + "=" * 60 + "\n"
    cps = "".join(p.texto for p in piezas if p.nombre in copias)
    cab_mod = 'const Mod = preload("res://%s")\n' % ruta_m if usa_mod[0] else ""
    if es_lib:
        nuevo = (raya + "# %s\n" % cabecera + "# (tema de %s: solo funciones estaticas; desde fuera, por su clase)\n" % os.path.basename(ruta_m)
                 + raya + "extends RefCounted\n\n" + cps + 'const Mod = preload("res://%s")\n\n\n' % ruta_m + cuerpo.strip("\n") + "\n")
    elif es_nodo:
        nuevo = (raya + "# %s\n" % cabecera + "# (tema de %s; llega a la capa por %s)\n" % (os.path.basename(ruta_m), propio)
                 + raya + "extends RefCounted\n\n" + cps + cab_mod
                 + "\nvar %s   # la capa que pinta (un Node: no cuenta referencias, no hay circulo)\n\n\n" % propio
                 + "func _init(capa) -> void:\n\t%s = capa\n\n\n" % propio + cuerpo.strip("\n") + "\n")
    else:
        nuevo = (raya + "# %s\n" % cabecera + "# (tema de %s: combat.%s.%s; llega a el por %s)\n" % (os.path.basename(ruta_m), acceso, tema, propio)
                 + raya + "extends RefCounted\n\n" + cps + cab_mod + "\nvar _pantalla: Pantalla\nvar %s:\n\tget: return _pantalla.%s\n\n\n" % (propio, acceso)
                 + "func _init(pantalla: Pantalla) -> void:\n\t_pantalla = pantalla\n\n\n" + cuerpo.strip("\n") + "\n")

    clase = "_T" + "".join(x.capitalize() for x in tema.split("_"))
    mud_t = {n: nombres[n] for n in mudadas}
    resto = cab
    for p in piezas:
        if p.nombre in mudadas:
            continue
        en_static = p.nombre in estat

        def a_tema(n, en_static=en_static):
            return (clase if n in estat and (en_static or por[n].tipo != "func") else tema) + "." + n
        resto += p.pre + recorrer(p.texto, mud_t, a_tema)
    resto += cola
    if MARCA not in resto:
        aviso = "\n# LOS TEMAS (03/12): cada cosa en su archivo de %s/. LO NUEVO VA EN SU TEMA, no aqui.\n%s" % (carpeta, MARCA)
        if es_nodo:
            m = re.search(r"^func _init\(", resto, re.M) or re.search(r"^(static )?func ", resto, re.M)
            resto = resto[:m.start()] + aviso.lstrip("\n") + "\n\n" + resto[m.start():]
        else:
            m = re.search(r"^var _pantalla[^\n]*\n", resto, re.M)
            resto = resto[:m.end()] + aviso + resto[m.end():]
    sin_init = es_nodo and not re.search(r"^func _init\(", resto, re.M)
    nace = " = %s.new(self)" % clase if sin_init else ""   # sin _init (combat.gd): nace en su propia linea, como los modulos
    linea = 'const %s = preload("res://%s/%s.gd")\nvar %s: %s%s   # %s\n' % (clase, carpeta, tema, tema, clase, nace, cabecera.split(":")[0].strip().lower())
    if es_lib:
        linea = 'const %s = preload("res://%s/%s.gd")   # %s\n' % (clase, carpeta, tema, cabecera.split(":")[0].strip().lower())
    resto = resto.replace(MARCA, linea + MARCA)
    if sin_init or es_lib:
        k = 1
    elif es_nodo:
        resto, k = re.subn(r"(^func _init\([^)]*\)[^\n]*:\n)", r"\1\t%s = %s.new(self)\n" % (tema, clase), resto, count=1, flags=re.M)
    else:
        resto, k = re.subn(r"(^func _init\(pantalla: Pantalla\) -> void:\n\t_pantalla = pantalla\n)", r"\1\t%s = %s.new(pantalla)\n" % (tema, clase), resto, flags=re.M)
    assert k == 1, "no encuentro el _init del modulo"

    print("%s.%s: %d funciones, %d const/var, %d lineas; %s %d -> %d" % (
        modulo, tema, len(elegidas), len(cand), nuevo.count("\n"), os.path.basename(ruta_m), txt.count("\n"), resto.count("\n")))
    if seco:
        return
    # 'var x := _en.f()' no compila en el tema (el modulo llega sin tipo: Godot no sabe que devuelve). Se pone el tipo de la funcion.
    def tipar(m):
        f = por.get(m.group(3))
        r = re.search(r"\)\s*->\s*([\w\[\]]+)\s*:", f.texto) if f is not None and f.tipo == "func" else None
        if r and r.group(1) != "void":
            return "%svar %s: %s = %s.%s" % (m.group(1), m.group(2), r.group(1), propio, m.group(3))
        print("  SIN TIPO (ponerlo a mano): var %s := %s.%s" % (m.group(2), propio, m.group(3)))
        return m.group(0)
    nuevo = re.sub(r"(\s)var (\w+) := %s\.(\w+)" % re.escape(propio), tipar, nuevo)
    # (03/12) DENTRO del propio modulo y del tema, Clase.f (por su class_name, p.ej. StatusEffects.texto_extras en la tabla) -> Clase._TTema.f
    kn0 = re.search(r"^class_name\s+(\w+)", txt, re.M)
    if kn0:
        alt0 = "|".join(sorted(map(re.escape, mudadas), key=len, reverse=True))
        rx0 = r"(?<![\w.])%s\.(%s)\b" % (kn0.group(1), alt0)
        resto = re.sub(rx0, lambda m: "%s.%s.%s" % (kn0.group(1), clase, m.group(1)), resto)
        nuevo = re.sub(rx0, lambda m: "%s.%s.%s" % (kn0.group(1), clase, m.group(1)), nuevo)
    os.makedirs(os.path.dirname(ruta), exist_ok=True)
    assert not os.path.exists(ruta), "ya existe " + ruta
    open(ruta, "w", encoding="utf-8", newline="").write(nuevo)
    escribir(MOD, resto)

    alt = "|".join(sorted(map(re.escape, mudadas), key=len, reverse=True))
    fuera_def = set()
    for f, t in todo.items():
        if os.path.abspath(f) != os.path.abspath(MOD):
            fuera_def |= set(re.findall(r"^\s*(?:static\s+)?(?:func|var|const|signal)\s+(\w+)", t, re.M))
    unicos = mudadas - fuera_def
    n_f = 0
    for f, t in todo.items():
        if os.path.abspath(f) in (os.path.abspath(MOD), os.path.abspath(ruta)):
            continue
        if es_nodo:
            t2 = t
            kn = re.search(r"^class_name\s+(\w+)", txt, re.M)
            if kn:   # CapaHechizos.X (lo estatico) -> CapaHechizos._TTema.X
                t2 = re.sub(r"(?<![\w.])%s\.(%s)\b" % (kn.group(1), alt), lambda m: "%s.%s.%s" % (kn.group(1), clase, m.group(1)), t2)
            if modulo in PRE_FUERTE:
                # Los prefijos fuertes son siempre ese nodo; los demas (pelea, espejo, p...) a veces son otra cosa (PeleaViva):
                # con esos solo los nombres que no existen en ningun otro archivo.
                t2 = re.sub(r"(?<![\w])(%s)\.(%s)\b" % (PRE_FUERTE[modulo], alt),
                            lambda m: "%s.%s.%s" % (m.group(1), tema, m.group(2)), t2)
                if unicos:
                    alt_u = "|".join(sorted(map(re.escape, unicos), key=len, reverse=True))
                    pre_debil = PRE_PANTALLA if modulo == "pantalla" else r"\w+"
                    t2 = re.sub(r"(?<![\w.])(%s)\.(%s)\b" % (pre_debil, alt_u), lambda m: "%s.%s.%s" % (m.group(1), tema, m.group(2)), t2)
        else:
            t2 = re.sub(r"\b%s\.(%s)\b" % (acceso, alt), lambda m: "%s.%s.%s" % (acceso, tema, m.group(1)), t)
            al = alias_de(t, acceso, propio)
            t2 = re.sub(r"(?<![\w.])(%s)\.(%s)\b" % ("|".join(al), alt), lambda m: "%s.%s.%s" % (m.group(1), tema, m.group(2)), t2)
        sc = scripts_de(t, ruta_m)
        if sc:
            t2 = re.sub(r"(?<![\w.])(%s)\.(%s)\b" % ("|".join(sc), alt), lambda m: "%s.%s.%s" % (m.group(1), clase, m.group(2)), t2)
        t2 = re.sub(r"(load\(\"res://%s\"\))\.(%s)\b" % (re.escape(ruta_m), alt), lambda m: "%s.%s.%s" % (m.group(1), clase, m.group(2)), t2)
        if t2 != t:
            escribir(f, t2)
            n_f += 1
    print("  llamadas cambiadas en %d archivos" % n_f)

    otras = set()
    for f in archivos():
        if os.path.abspath(f) not in (os.path.abspath(MOD), os.path.abspath(ruta)):
            otras |= set(re.findall(r"^\s*(?:static\s+)?(?:func|var|const)\s+(\w+)", leer(f), re.M))
    for f in archivos():
        rel = os.path.relpath(f, RAIZ)
        for n, l in enumerate(leer(f).split("\n"), 1):
            if l.lstrip().startswith("#"):
                continue
            for m in re.finditer(r"[\"'](\w+)[\"']", l):
                if m.group(1) in mudadas and re.search(r"(call|call_deferred|get|set|has_method|Callable)\w*\([^)]*$", l[:m.start()]):
                    print("  CADENA %s:%d  %s" % (rel, n, l.strip()[:120]))
            for m in re.finditer(r"([\w)\]]+)\.(\w+)\b", l):
                if m.group(2) in mudadas and m.group(2) not in otras and m.group(1) not in (tema, clase):
                    print("  ACCESO %s:%d  %s" % (rel, n, l.strip()[:120]))


if __name__ == "__main__":
    main()
