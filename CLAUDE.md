# Reglas del proyecto (siempre)

- **NO ALARGAR ARCHIVOS.** Cada función o sistema nuevo va en SU archivo. En los grandes solo queda la línea que lo llama.
  Si un archivo pasa de unas 800 líneas, lo nuevo no entra ahí: módulo aparte (`extends RefCounted`, sin `class_name`, con `preload`).
  Ejemplo: `scripts/ui/combat_tiro.gd`. Vale también para herramientas `.py` y pruebas.
- **LEER POCO.** Buscar primero y leer solo las líneas que se van a tocar. Salidas de consola recortadas.
- Hablar siempre en español.
- **AL EMPEZAR EN EL OTRO PC (09/12):** leer `docs/NOTA_4_DIAS_05-09_12.md` (lo hecho del 05 al 09/12, pendientes y reglas) y guardarlo en memoria.
