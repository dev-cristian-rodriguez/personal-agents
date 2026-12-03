# Revisor de PRs de Jerry

Una segunda mirada, independiente, a cada PR de Jerry. Revisa si arregla lo que pedía el issue, si tiene tests, si toca
zonas delicadas, si se sale del alcance y si tiene CI en rojo. Manda lo que encuentra al canal, con una severidad:
🟢 / 🟡 / 🔴.

| Trabajo programado | Cuándo | Qué manda |
| --- | --- | --- |
| `jerry-pr-review` | Cada 30 min | Una ficha por PR de Jerry con commits nuevos o mergeado en la última media hora (máximo 5 por pasada). Si no hubo PRs, nada. |

Lo que hace está en `skills/funnelchat/jerry-pr-review/SKILL.md`.

**Por qué:** cuando a Jerry se le acaban los créditos de otros modelos, el mismo tipo de modelo escribe, revisa y aprueba
su propio PR; y sus pruebas más fuertes no corren en el camino que más usa.

**Sin token de escritura:** solo informa por el canal.
**Con escritura activada** (`GITHUB_WRITE=true` en `../config.env` + token `set-token.sh writer`), cuando la severidad es 🟡 o 🔴:
- comenta el PR, firmado `🤖 Faro`, una sola vez por commit;
- si ve una mejora fuera del alcance, crea un issue `[propuesta] …` con `necesita-decision`, para que Jerry no lo tome
  hasta que una persona decida (máximo 2 por pasada).

Nunca aprueba, bloquea, mergea ni despliega: el token, el servidor y la skill lo impiden. Ojo: las correcciones de
Jerry leen el PR, así que estos comentarios influyen en su trabajo. Esa es la idea, y Juan debe estar de acuerdo.

La escritura solo está activa con `ENGINE=pool`: la columna «write tools» de `cron.tsv` habilita esas dos herramientas
solo para este trabajo. Con `ENGINE=hermes`, el trabajo usa las herramientas que tenga Hermes.

**Límite conocido:** Jerry suele mergear en minutos, así que muchas revisiones llegan después del merge. Sirven como
alerta para que un humano mire, no como freno.

Instalación: ver `../README.md`.
