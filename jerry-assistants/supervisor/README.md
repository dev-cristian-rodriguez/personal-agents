# Supervisor de Jerry

Vigila a Jerry **desde afuera**, leyendo GitHub, y avisa cuando algo se ve mal. No arregla nada: detecta y avisa.

| Trabajo programado | Cuándo | Qué manda |
| --- | --- | --- |
| `jerry-supervisor-alerts` | Cada 30 min, de 7:00 a 22:00 | Solo si hay algo: posible parada de Jerry, merge con CI rojo, merge delicado (migraciones, pagos, workflows), reversiones, deploys fallidos. Si no hay nada, no manda nada (`[SILENT]`). |
| `jerry-supervisor-daily` | 7:30 todos los días | Resumen del día anterior: actividad, lo que hay que mirar, lo que espera a Juan, main en rojo. |

Lo que hace está en `skills/funnelchat/jerry-supervisor/SKILL.md`.

**Por qué:** en el análisis vimos que Jerry se vigila a sí mismo solo en parte y desde su propio servidor, que se queda
sin cupo de modelos durante horas, que su freno general deja pasar merges y que cuenta como verde un check rojo si main
también está rojo.

**Lo que no ve:** solo ve GitHub. No ve el servidor de Jerry, sus logs, Sentry ni AWS; eso requiere accesos que da Juan
(fase 2). Por eso, "Jerry está parado" es una deducción a partir de la falta de PRs.

Instalación: ver `../README.md`.
