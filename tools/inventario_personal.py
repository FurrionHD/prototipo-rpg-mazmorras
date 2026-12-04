# ============================================================
#  inventario_personal.py
#  LISTA DE TODO LO QUE CAMBIA ALGO PERSONAL DEL JUGADOR (para la SALA DUENA, 04/12).
#  Recorre scripts/ y apunta cada linea que ESCRIBE en un campo personal de Game (dinero, bolsa, cristales,
#  baul, equipo, nivel, oficios, gacha...): asignar, sumar/restar, append/erase..., o los metodos del Monton
#  que lo cambian (anadir, quitar...). Lo de LEER no sale.
#  Uso:  python tools/inventario_personal.py            -> resumen por campo y archivo
#        python tools/inventario_personal.py --lineas   -> ademas cada linea
#        python tools/inventario_personal.py --campo money
# ============================================================
import os
import re
import sys

RAIZ = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "scripts")

# Campos personales de Game (los de planos_mundo.CAMPOS_PERSONALES con su nombre en game.gd).
CAMPOS = {
    "dinero": ["money"],
    "bolsa": ["bolsa", "cristales", "carbonera", "consumables", "cebo_activo", "materiales_vistos"],
    "baul_personal": ["baul", "owned_weapons", "owned_armor"],
    "mochilas_herramientas": ["owned_mochilas", "mochila_equipo", "owned_tools", "equipped_pico", "equipped_hoz",
                              "equipped_hacha", "equipped_cana", "equipped_lampara", "equipped_cuchillo",
                              "lampara_llama", "lampara_llama_total"],
    "equipo": ["equipped_main", "equipped_off", "equipped_casco", "equipped_pecho", "equipped_manos",
               "equipped_pantalones", "equipped_botas", "equip_meta", "equipped_spells"],
    "grupo_y_personaje": ["party", "plantilla", "lider_idx", "player_level", "player_fuerza", "player_resistencia",
                          "player_destreza", "player_agilidad", "player_magia", "player_voluntad",
                          "player_base_hp", "player_base_attack", "player_base_defense", "player_base_magic",
                          "player_base_speed", "player_base_mp", "player_base_magia_factor", "player_base_crit",
                          "player_base_eficacia", "player_base_resist_voluntad", "player_current_hp",
                          "player_current_mp", "ability_internal", "ability_consolidado", "ability_base_nivel",
                          "desarrollos_rango", "pasivas_rng"],
    "oficios": ["mezcla_exp", "cocina_exp", "peleteria_exp", "herreria_exp", "carpinteria_exp", "esquivas_exp",
                "hechizos_exp", "recitado_exp", "dano_recibido_exp", "dano_infligido_exp", "dano_bloqueado_exp"],
    "gacha_y_varios": ["gacha_historial", "registro_pesca", "pack_inicial_reclamado", "velocidad_combate"],
}

MUTA_ARRAY = r"(append|append_array|erase|remove_at|clear|push_back|push_front|pop_back|pop_front|insert|sort|" \
             r"sort_custom|resize|merge|assign|fill|reverse|shuffle)"
MUTA_MONTON = r"(anadir|anadir_de|anadir_cristal|anadir_lista|quitar|quitar_de|quitar_material|sacar_uno|" \
              r"quitar_al_azar|vaciar)"


def patrones(campo):
    c = re.escape(campo)
    return [
        re.compile(r"\bGame\." + c + r"\s*(\+|-|\*|/)?=[^=]"),
        re.compile(r"\bGame\." + c + r"\s*\[[^\]]*\]\s*(\+|-|\*|/)?=[^=]"),
        re.compile(r"\bGame\." + c + r"\." + MUTA_ARRAY + r"\("),
        re.compile(r"\bGame\." + c + r"\." + MUTA_MONTON + r"\("),
    ]


def main():
    lineas = "--lineas" in sys.argv
    solo = None
    if "--campo" in sys.argv:
        solo = sys.argv[sys.argv.index("--campo") + 1]
    tabla = {}  # grupo -> campo -> [(archivo, n_linea, texto)]
    for grupo, campos in CAMPOS.items():
        for campo in campos:
            if solo and campo != solo:
                continue
            pats = patrones(campo)
            for base, _dirs, archivos in os.walk(RAIZ):
                for a in archivos:
                    if not a.endswith(".gd"):
                        continue
                    ruta = os.path.join(base, a)
                    rel = os.path.relpath(ruta, os.path.join(RAIZ, "..")).replace("\\", "/")
                    with open(ruta, encoding="utf-8", errors="replace") as f:
                        for i, t in enumerate(f, 1):
                            s = t.strip()
                            if s.startswith("#"):
                                continue
                            codigo = s.split("#", 1)[0]
                            if any(p.search(codigo) for p in pats):
                                tabla.setdefault(grupo, {}).setdefault(campo, []).append((rel, i, s[:150]))
    total = 0
    for grupo, campos in tabla.items():
        n_g = sum(len(v) for v in campos.values())
        total += n_g
        print("== %s: %d sitios" % (grupo, n_g))
        for campo, sitios in sorted(campos.items()):
            por_archivo = {}
            for rel, i, s in sitios:
                por_archivo.setdefault(rel, []).append((i, s))
            print("   %-24s %3d  en %d archivos" % (campo, len(sitios), len(por_archivo)))
            if lineas:
                for rel, ls in sorted(por_archivo.items()):
                    for i, s in ls:
                        print("        %s:%d  %s" % (rel, i, s))
    print("TOTAL: %d sitios que escriben algo personal" % total)
    # PUNTOS CIEGOS (lo que el patron Game.x no ve): se listan para revisarlos A MANO.
    #  1) game.gd escribiendo sus propios campos sin el "Game."
    #  2) ALIAS: "var b = Game.bolsa" y luego b.anadir(...): se apunta donde se coge el alias
    todos = [c for cs in CAMPOS.values() for c in cs]
    propio = re.compile(r"^\s*(" + "|".join(map(re.escape, todos)) + r")\s*(\+|-)?=[^=]")
    propio2 = re.compile(r"^\s*(" + "|".join(map(re.escape, todos)) + r")\." + MUTA_ARRAY[:-1] + "|" +
                         MUTA_MONTON[1:] + r"\(")
    alias = re.compile(r"\bvar\s+\w+\s*(:\s*\w+)?\s*:?=\s*Game\.(" + "|".join(map(re.escape, todos)) + r")\b(?!\.)\s*$")
    n1 = n2 = 0
    for base, _dirs, archivos in os.walk(RAIZ):
        for a in archivos:
            if not a.endswith(".gd"):
                continue
            ruta = os.path.join(base, a)
            rel = os.path.relpath(ruta, os.path.join(RAIZ, "..")).replace("\\", "/")
            with open(ruta, encoding="utf-8", errors="replace") as f:
                for i, t in enumerate(f, 1):
                    s = t.split("#", 1)[0].rstrip()
                    if rel.endswith("core/game.gd") and (propio.search(s) or propio2.search(s)):
                        n1 += 1
                        if lineas:
                            print("   [game.gd propio] %s:%d  %s" % (rel, i, s.strip()[:140]))
                    if alias.search(s):
                        n2 += 1
                        if lineas:
                            print("   [alias] %s:%d  %s" % (rel, i, s.strip()[:140]))
    print("PUNTOS CIEGOS a revisar a mano: game.gd propio %d · alias %d" % (n1, n2))


if __name__ == "__main__":
    main()
