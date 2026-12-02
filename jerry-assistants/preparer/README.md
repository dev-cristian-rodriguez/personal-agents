# Preparador de pedidos para Jerry

Se asegura de que lo que le llega a Jerry esté claro y completo. Tiene dos modos:

- **Triage (programado):** revisa los issues nuevos con una lista de completitud: app, qué pasa y qué debería pasar,
  pasos, cuenta, desde cuándo, evidencia y alcance. Te manda los incompletos con las preguntas exactas para quien los
  reportó y un comentario listo para pegar en el issue.
- **Entrevista (chat):** cuando alguien del equipo le escribe a Faro "quiero reportar un error", le hace las preguntas
  que falten, una o dos a la vez, y le entrega el reporte armado para enviárselo a Jerry.

| Trabajo programado | Cuándo | Qué manda |
| --- | --- | --- |
| `jerry-issue-triage` | Cada hora (al minuto 5), de 7:00 a 22:00 | Issues incompletos de la última hora, con preguntas y comentario sugerido (máximo 5). Si todo está completo, nada. |

Lo que hace está en `skills/funnelchat/issue-preparer/SKILL.md`.

**La pieza clave:** Jerry **no toma los issues con la etiqueta `necesita-datos`** (`my-jerry/pipeline/backlog.py:70`).
Poner esa etiqueta pausa un issue incompleto sin tocar a Jerry; al quitarla, Jerry lo vuelve a considerar. Hoy esa
etiqueta solo frena el camino del backlog de Jerry: los pedidos que llegan por WhatsApp (encargos-auto) y por Sentry
siguen su propio camino.

**Sin token de escritura:** solo sugiere por el canal; la etiqueta y el comentario los pone una persona.
**Con escritura activada** (`GITHUB_WRITE=true` en `../config.env` + token `set-token.sh writer`):
- comenta en el issue las preguntas que faltan, firmado `🤖 Faro`, y le pone `necesita-datos` para pausarlo para Jerry;
- cuando alguien responde y el issue queda completo, comenta un resumen para Jerry y le quita `necesita-datos`;
- en el chat (modo entrevista), crea el issue si la persona lo pide.

Nunca cierra issues ni cambia el título, el cuerpo o los asignados. Al cambiar etiquetas manda la lista completa, porque
`issue_write` reemplaza todas. La escritura en los trabajos programados solo está activa con `ENGINE=pool`.

Instalación: ver `../README.md`.
