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

**Fase 1 (esta):** solo informa por el canal. No comenta en GitHub, no aprueba y no bloquea.
**Fase 2 (con el OK de Juan):** dejar la revisión como comentario en el PR. Para eso hace falta un token con permiso
de escritura en Pull requests. Ojo: las correcciones de Jerry leen el PR, así que el comentario influiría en su trabajo.

**Límite conocido:** Jerry suele mergear en minutos, así que muchas revisiones llegan después del merge. Sirven como
alerta para que un humano mire, no como freno.

Instalación: ver `../README.md`.
