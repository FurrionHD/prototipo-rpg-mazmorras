# Reglas del proyecto (siempre)

- **NO ALARGAR ARCHIVOS.** Cada función o sistema nuevo va en SU archivo. En los grandes solo queda la línea que lo llama.
  Si un archivo pasa de unas 800 líneas, lo nuevo no entra ahí: módulo aparte (`extends RefCounted`, sin `class_name`, con `preload`).
  Ejemplo: `scripts/ui/combat_tiro.gd`. Vale también para herramientas `.py` y pruebas.
- **LEER POCO.** Buscar primero y leer solo las líneas que se van a tocar. Salidas de consola recortadas.
- Hablar siempre en español.
