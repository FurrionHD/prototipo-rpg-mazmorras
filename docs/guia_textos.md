# Guía de textos del juego

Cómo se escriben las descripciones que lee el jugador: magias, habilidades, armas, objetos, sets,
estados y menús. Sale de los textos oficiales en español de Honkai: Star Rail (reliquias, conos de
luz y habilidades) y de Genshin Impact (artefactos), comparados con los nuestros el 06/11/2026.

La regla de fondo: **alguien que no ha visto el código tiene que entender exactamente qué pasa**.
Si una frase se puede leer de dos maneras, está mal.

## 1. Las reglas

1. **Se habla del «portador».** «El daño que inflige el portador aumenta en un 20 %», no «haces un
   20 % más». En habilidades y magias, el sujeto es quien la usa o el objetivo: «Inflige…»,
   «El objetivo queda…».
   - **En magias, «el lanzador»** (la magia no se porta, se lanza): «+ 12 por el poder mágico del
     lanzador».
   - **En habilidades, «quien la usa»** (HSR pone el nombre del personaje; nosotros no tenemos uno
     fijo): «Quien la usa obtiene Fortaleza durante 3 turnos (Ataque +25 %)». El daño, «del daño
     de un ataque básico». Nada de «CD»: «se recarga en 3 turnos».
   - **En pasivas y desarrollos, «quien la tiene»** (decidido 07/11; salen también en la ficha de los
     compañeros): «Quien la tiene esquiva mejor en combate».
   - **A quien se le echa, como HSR: «un aliado» y después «ese aliado»** (decidido 06/11 tras
     contarlo en los textos oficiales, ver sección 4): «Otorga Fortaleza a un aliado durante 3
     turnos», «Los golpes de ese aliado infligen…». «Todos los aliados» si va a todos. A un
     enemigo, «un enemigo» (17/11: HSR nunca dice «seleccionado»).
   - **Los números, de los datos y concretos:** nada de «resiste lo mismo que el fuego»; «recibe
     un 20 % menos de Daño de Fuego y un 20 % más de Daño de Agua».
2. **Cada porcentaje (y cada número) dice de qué es. LEY PARA TODO: fichas, avisos, HUD, menús y log.** Nunca «el 30 %»
   ni «al 20 %» a secas.
   - Mal: «Dasui: peto al 20 %». Bien: «Durabilidad del peto de Dasui: 20 %».
   - Mal: «hace el 30 % a quien la forma normal no tocaba».
   - Bien: «reciben como Daño de Viento un 30 % del daño que esa habilidad les habría infligido».
3. **Si solo mejora algo que ya existe, se dice.** «Los ataques y habilidades del portador que ya
   pueden causar Quemadura suman un 10 % a su probabilidad base de causarla.» Así queda claro que
   el set no da Quemadura por sí solo.
4. **Si se suma o se multiplica, se nota en la frase.**
   - Se suma: «suman un 10 % a su probabilidad base» (un 30 % pasa a ser un 40 %).
   - Se multiplica: «aumenta en un 25 %» (25 de daño pasa a ser 31).
   - Daño extra sobre otra base: «infligen un daño adicional equivalente al 5 % del daño del golpe
     que los causó».
5. **Los límites van en su propia frase, al final:** «Hasta un máximo de 5 acumulaciones.»,
   «Este efecto solo se puede activar 1 vez por combate.», «Se activa 1 vez por habilidad.»,
   «Este efecto no se puede acumular.», «Este efecto se puede volver a activar tras 4 turnos del
   portador.»
6. **Duraciones siempre con «durante»:** «durante 2 turnos».
7. **Lo que no hace, si se puede pensar que sí:** «No funciona con la magia.», «El daño con el
   tiempo no cuenta.»
8. **Los bonus fijos, en formato corto:** «Vida +12 %», «Defensa +12 %». Los efectos, en frases
   completas.
9. **Nada de jerga de desarrollo ni palabras de pasillo.** Si no lo diría un manual de juego,
   fuera (ver el glosario).
10. **Los números salen de los datos, nunca escritos a mano** (`num_txt`, `_pct`, `resumen()`).
    En la `descripcion` de sabor no va ninguna cifra.
11. **Hay que comprobarlo en el código antes de escribirlo.** Un texto bonito que miente es peor
    que uno feo.

## 1b. El repaso del 17/11 (habilidades y magias, al estilo HSR)

- **El daño sale de la stat, no del básico.** Habilidades: «Inflige un 200 % del Ataque de quien la usa como Daño
  Físico a todos los enemigos del cono.» Enemigos, sin repetir su nombre: «un 85 % de su Ataque … a un objetivo». Magias:
  «un 107 % del Ataque mágico del lanzador como Daño Mágico de Fuego». Nunca «del daño de un ataque básico» ni «del daño
  del hechizo» (no es ninguna stat que el jugador vea).
- **Quién recibe:** las de los personajes, «enemigo» («a un enemigo», «a todos los enemigos del cono»); las de los
  enemigos, «objetivo». Nunca «el objetivo seleccionado» (HSR no lo dice ni una vez).
- **La forma, en su propia línea y en casillas** (1 casilla = el personaje): «Forma: cono · 2 casillas · 120° · delante»,
  «Forma: círculo · 2 casillas de radio · alrededor de quien la usa», «Forma: un aliado · hasta 4,5 casillas».
- **Tipo y elemento en la frase del daño:** «como Daño Físico», «como Daño Mágico de Rayo». El elemento del personaje
  sale del arma (hoy ninguna lo tiene: `AbilityData.elemento_de_arma`); la imbuición, en su línea al final: «Por su
  imbuición de Fuego, cada golpe inflige además un 30 % (2,4) del Ataque de quien la usa como Daño Mágico de Fuego».
- **El % y el número de quien la lleva:** «un 200 % (16) del Ataque…». Ajuste del jugador (`AbilityData.modo_cifras`):
  solo %, solo número («Inflige 16 de Daño Físico…») o los dos (por defecto). Sin nadie delante, solo el %.
- **Los estados que solo cambian stats se dicen por lo que hacen**, como HSR: «Tiene un 45 % de probabilidad base de
  reducir el Ataque de cada enemigo alcanzado en un 20 % durante 3 turnos.», «Aumenta la Velocidad de todos los aliados
  del círculo en un 25 % durante 3 turnos.» Los que tienen mecánica propia, por su nombre: «causar Sangrado».
- **La cura:** «… un 24 % de la vida máxima de cada uno + un X % (N) del Ataque mágico del lanzador». La X se calcula con
  quien la lanza (la fórmula frena la Magia y el bastón a la mitad, decisión del 21/09).
- **El «Ataque» de la ficha del personaje lleva el arma de la mano** (su `motion_value`), como la ficha del arma: es el
  número del que salen los %.
- Fuera «No hace daño.» en las de apoyo y la coletilla «Lo reduce la Defensa mágica…».

## 1c. El repaso del 12/12 (árboles: descripción y cartas). MANDA sobre 1b donde choquen

Sale de las correcciones del jefe y de contar las 806 habilidades oficiales de HSR en español
(`character_skills.json`, 12/12). **Antes de escribir un texto: leer esta guía entera y mirar en el código qué pasa.**

1. **Lo que añade el árbol va DENTRO de la descripción**, nunca en un bloque aparte. Si cambia un número o una duración,
   cambia en su frase («reducir el Ataque en un 30 %», no «20 %» arriba y «ahora 30 %» abajo). Si añade algo del mismo tema,
   va pegado a esa frase, en la misma línea. Si dos frases seguidas empiezan igual («Mientras le dure su Fortaleza, …»),
   se juntan en una enumeración: «…, quien la usa suma un 15 %…, se cura un 5 %… y su Ataque aumenta…».
2. **Los estados, SIEMPRE por su nombre** en la frase («causar Desjarretado», «obtiene Fortaleza»), sin paréntesis. Lo que
   hace cada uno va en un **bloque al final, tras una raya** (como Epic Seven), con el número de ESA habilidad o magia (no
   el de la ficha del estado). Esto cambia lo de 1b («los de stats por lo que hacen»).
3. **Controles (Aturdido, Miedo, Parálisis, Derribado, Congelado): por cargas.** Nunca «causar Miedo durante 2 turnos»:
   «tiene un 50 % de probabilidad base de sumar 3 cargas a la barra de Miedo de cada enemigo alcanzado; si es esta
   habilidad la que la llena, queda con Miedo durante 2 turnos» (entra con los turnos de lo que llena la barra).
4. **El daño, de la stat:** «un 81 % del Ataque mágico del lanzador como Daño Mágico de Oscuridad». Nunca «del daño del
   hechizo / de un golpe / de su daño». Si de verdad es un ataque básico (la Escolta, la Presa: el código lo resuelve como
   un básico), se dice: «un ataque básico que inflige un 150 % de su daño». Si sale del daño de un golpe concreto (lo que
   salpica, el sello del Pulso), «un daño equivalente al X % del daño de ese golpe».
5. **Fórmulas de HSR** (contadas): «el daño que inflige … aumenta en un X %» (130), «… se reduce en un X %» (19),
   «tiene una probabilidad base del X % de …» (60), «un Daño de Fuego adicional equivalente al X % del ATQ» (cuando es de
   la stat), «durante N turnos» (201), límites al final: «hasta un máximo de N acumulaciones», «Este efecto solo puede
   activarse 1 vez…» (36). Lo que se apila: **acumulaciones**; un recurso que se gasta por uso puede ser «cargas» o
   «acumulaciones» con nombre propio (Moze: «gasta 1 punto de carga»; nuestra Escolta: «acumulaciones de Respaldo»).
   «Lo que le falta de vida»: «según la vida que le falta» (HSR: «los PV que le falten»).
6. **Decir lo que pasa DE VERDAD, explicado:** «Escolta durante 30 turnos» engañaba (se gasta por entradas) y «5
   entradas» no se entiende: «obtiene 5 acumulaciones de Respaldo. Cada vez que el aliado al que escolta ataca, quien la
   usa gasta una acumulación y ataca justo detrás…». Un texto que lee la ficha del estado y no lo que da el nodo, miente.
7. **Frases que se lean bien:** nada de cola colgando («, que tienen 15 puntos más…»), ni «el golpe que le iba» («el
   siguiente golpe que iba a recibir ese aliado»), ni «con un… con un…», ni el mismo arranque repetido.
8. Mientras el jefe revisa un texto, se enseña sin pasar pruebas; las pruebas y el commit, tras su visto bueno.

## 2. Números

- Coma decimal y sin «,0» que sobre: «12 %», «4,5 %». Nunca «12.0 %».
- Espacio antes del %: «25 %».
- «1 turno» / «2 turnos»: el plural lo pone el código (`_turnos`).

## 3. Glosario

| No escribir | Escribir |
|---|---|
| encajar un golpe | recibir un ataque / recibir un golpe |
| pegar (en un efecto) | infligir |
| te hace / haces (en un efecto) | el portador recibe / el portador inflige |
| carga (de un estado) | acumulación |
| DoT, daño por turno | daño con el tiempo |
| prob. | probabilidad base (si la resisten la eficacia y la resistencia) / probabilidad (si no) |
| prender / abrir (un estado) | causar (Quemadura, Sangrado…) |
| dejar (un estado) | dejar + el estado («deja Electrizado») o «queda» + el estado |
| la barra | la barra de turno |
| motion value, mv, proc, stack, buff, debuff | se explica con palabras |

Los elementos, con mayúscula cuando son tipo de daño: Daño de Fuego, Daño de Viento, Daño de Rayo,
Daño de Luz, Daño de Oscuridad. Los estados, con la mayúscula de su nombre: Quemadura, Sangrado,
Veneno, Electrizado, Mojado, Pegajoso, Aturdido, Lento, Frío, Congelado, Deshielo, Ceguera.

**Distancias (decidido 06/11):** nada de «px». Se dicen en palabras, comparando, pero sin frases
forzadas del tipo «el doble de lejos que el gusano». Primer caso, los cebos: «Atracción: Corta /
Media / Larga». Pendiente de aplicar igual a Hilo conductor, Filo de aire y Campo magnético.

## 2c. Decidido en el pase de menús (07/11)

- **«No se ha podido…»**, no «No se pudo…». **«Pulsa»**, no «Toca». Teclas entre corchetes: «[Esc]», «[C]», «[Espacio]».
- **«Nv. 5»** con espacio. **«×3»** con el signo ×, detrás del nombre: «Compras Hierro ×3».
- **«Cristal de categoría 3»**, **«atributo secundario»** (no sub-stat), **«tu cuenta de Steam»**, **«ID»**.
- Sitios del pueblo en minúscula (el hogar, la herrería, la boticaria); oficios con mayúscula («Tiene Herrería»).
- Las magias se **lanzan** (no «echar»). Fichas de personaje, chips y la ficha de detalle del combate, en **tercera
  persona** (enseñan compañeros y enemigos); las instrucciones al jugador, en «tú».
- Barras de vida, energía y maná: con decimales y **coma** («12,50 / 30,00»).
- Antes de cada tabla, `python -I tools/volcar_cadenas_ui.py --revisar <archivos>`.

## 2b. Pociones y objetos (al estilo de la comida de Genshin, 06/11)

- **Efecto:** «Restaura un 12 % de la vida máxima y 90 de vida a quien la bebe (114 para Dasui).»
  Primero el %, luego lo fijo. El número de ejemplo es el del líder.
- **Se reparte en:** «3 turnos en combate · 6 s fuera de combate». Solo en lo que se reparte.
- **Platos:** una frase con la duración dentro: «💨 Reflejos: aumenta la Agilidad de quien se lo come
  en un 12 %, su Probabilidad de crítico en un 6 % y su Esquiva en un 6 % durante 20 minutos.»
  (`StatusEffects.efecto_frase`).
- **Bonus sueltos de estados y habilidades:** formato corto, «Agilidad +12 % · Esquiva +6 %»
  (`StatusEffects.efecto_legible`).

## 4. Ejemplos de referencia

**Fuentes** (los textos oficiales en español, en JSON):
- Honkai: Star Rail: `https://raw.githubusercontent.com/Mar-7th/StarRailRes/master/index_new/es/<f>.json`
  con `<f>` = `character_skills`, `relic_sets`, `light_cones`.
- Genshin Impact: `https://raw.githubusercontent.com/theBowja/genshin-db/main/src/data/Spanish/artifacts/<a>.json`.
  Comida: `.../src/data/Spanish/foods/<plato>.json` (p. ej. `sweetmadame`, `jueyunchilichicken`): «Restaura un
  22 % de la Vida Máx. y 1200 pts. de Vida al personaje seleccionado.», «Aumenta la Prob. CRIT de todos los
  miembros del equipo en un 9 % durante 300 s.»

Cómo nombra HSR a quien recibe una habilidad de apoyo (contado en `character_skills`, 06/11): «un
aliado» (65 veces), «todos los aliados» (82), y después «ese aliado»; «aliado seleccionado» sale una
vez. Ejemplos: «Otorga una Gracia a un aliado y aumenta el ATQ de ese aliado en un 25 %» (Tingyun),
«Cura a un aliado con una cantidad de PV equivalente al 10 % de los PV máx. de Bailu + 200» (Bailu),
«Otorga a un aliado un escudo… durante 3 turnos» (Siete de Marzo).

**Honkai: Star Rail**, set «Prisionero aislado»: «Por cada estado de Daño con el tiempo que tenga el
objetivo, el portador ignora un 6 % de su DEF cuando le inflige daño, hasta un máximo de 3 estados
de Daño con el tiempo.»

**Honkai: Star Rail**, Hook: «Inflige un 100 % del ATQ de Hook como Daño de Fuego a un enemigo.
Además, tiene un 100 % de probabilidad base de afectar con Quemadura al enemigo atacado durante
2 turnos.»

**Genshin Impact**, «Bruja Carmesí en Llamas» (4 piezas): «Aumenta el daño causado por Sobrecarga,
Quemadura y Crepitar en un 40 %… Puede acumularse hasta un máximo de 3 veces.»

**Nuestro**, Ignición, antes: «+10 % de prender Quemadura, y tus Quemaduras pegan un 25 % más.»
Después: «Los ataques y habilidades del portador que ya pueden causar Quemadura suman un 10 % a su
probabilidad base de causarla. El daño de las Quemaduras que causa el portador aumenta en un 25 %.»

## 5. Estado del pase

| Sección | Estado |
|---|---|
| Sets de runas (`Runas.efecto_txt`) | Hecho 06/11 |
| Magias (fichas, línea compacta, Filos y Mantos con su afinidad; sabor y tildes) | Hecho 06/11 |
| Habilidades (fichas; sets con distancias sin px) | Hecho 06/11 |
| Armas y armaduras (fichas: etiquetas completas, columna de 200 medida, números con coma vía `MenuScaffold.valor_es`) | Hecho 06/11 |
| Objetos y consumibles (fichas, pociones, platos, unturas, cebos; sabor de pociones) | Hecho 06/11 |
| Estados (ficha del chip en tercera persona, coletillas, chip de la imbuición, sabor) | Hecho 06/11 |
| Menús y avisos (todos los menús, avisos del HUD y de la red, chips de estado, barras con coma; revisor `tools/volcar_cadenas_ui.py --revisar`) | Hecho 07/11 |
| Log de combate (frases; números con coma y sin ceros: `CombatPantalla._n`) | Hecho 06/11 |
| Repaso estilo HSR de habilidades y magias (daño de la stat, forma en casillas, % y número, estados de stats como HSR, cura, Ataque con el arma) | Hecho 17/11 |
| Fuera de `scripts/ui` (pasivas y desarrollos con «quien la tiene», slayers sacados de `dmg_vs`/`dmg_from`, pesos y tallas con coma, «versión del juego» en vez de «build», «No se ha podido») | Hecho 07/11 |
| Tildes del sabor (grimorios, carbones, flechas y virotes, materiales), «Ataque de carga:» sin gritar, nombres (Carbón…, Micónido) y frases mágicas con tilde (se comparan con `SpellBook.normalizar`, que las quita) | Hecho 07/11 |
