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

**Fase 1 (esta):** solo sugiere. La etiqueta y el comentario los pone una persona.
**Fase 2 (con el OK de Juan):** que el preparador ponga la etiqueta y comente solo. Para eso hace falta un token con
permiso de escritura en Issues, que también permite cerrar o editar issues; por eso sería un perfil de Hermes aparte y
con la lista de herramientas restringida.

Instalación: ver `../README.md`.
