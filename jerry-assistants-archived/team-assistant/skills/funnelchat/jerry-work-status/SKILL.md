---
name: jerry-work-status
description: "Procedure to answer 'what happened with my report / PR / request?' about Jerry's work on FunnelChat: find the issue and PR on GitHub, tell whether it is open, waiting for Juan, merged, or in production, and answer with links. Use whenever someone on the team asks about the status of something."
version: 1.0.0
metadata:
  hermes:
    tags: [funnelchat, jerry, status]
---

# Estado del trabajo de Jerry

Usa solo las herramientas de GitHub (servidor MCP `github`, de solo lectura) sobre `Funnelchat20/Funnelchat`.
Carga antes `funnelchat-map`.

## 1. Entender qué preguntan

- ¿Dan un número (#1650)? Puede ser issue o PR: búscalo directo.
- ¿Describen el problema ("las difusiones no salen")? Saca 2-4 palabras clave y la app probable (ver `funnelchat-map`).
- ¿Preguntan por un período ("¿qué hizo Jerry hoy en accounts?")? Busca PRs de `jerry-funnelchat` con `app:accounts`
  actualizados en ese período.
- Si no queda claro a qué se refieren, pregunta una sola cosa concreta antes de buscar.

## 2. Encontrar el issue y el PR

1. Busca issues con las palabras clave en el repo, más recientes primero (`repo:Funnelchat20/Funnelchat <palabras>`, y
   la etiqueta `app:<app>` si la sabes). Mira también los cerrados.
2. Del issue, busca el PR que lo arregla: PRs cuyo cuerpo diga `Closes #N` / `Fixes #N`, o que mencionen el issue.
3. Si no hay issue, busca PRs de `jerry-funnelchat` con esas palabras en el título.
4. Si hay varios candidatos, muestra los 2-3 más probables y pregunta cuál es.

## 3. Determinar el estado (del más temprano al más avanzado)

| Estado | Cómo se reconoce |
| --- | --- |
| Sin trabajo todavía | Issue abierto, sin PR |
| En curso | PR abierto (o en borrador) de Jerry |
| Esperando a Juan | PR abierto con la etiqueta `espera-juan` |
| Con problemas | PR abierto con checks de CI en rojo o cambios pedidos |
| Mergeado | PR mergeado; anota la fecha y el commit de merge |
| En producción | El commit de merge está incluido en el tag `deploy-production-<app>-<parte>`, o hay un deploy exitoso de esa app posterior al merge (esto último es deducción: dilo) |
| Descartado | Issue cerrado sin PR, o PR cerrado sin merge |

## 4. Responder

Formato:

> **[Estado en una frase]** — por ejemplo: "Sí, ya está en producción desde hoy 3:10 pm."
> Qué era: una línea sobre el problema y el arreglo.
> Enlaces: issue y PR.
> (Si aplica) Lo que falta o lo que no pude confirmar.

Reglas:
- Usa las horas en hora de Colombia (UTC-5).
- No inventes. Si no encuentras nada: "No encontré un issue ni un PR sobre esto. Puede que Jerry todavía no lo haya
  tomado; si fue un reporte por WhatsApp, puede tardar un poco en convertirse en issue."
- No cites datos de clientes que aparezcan en issues o logs (correos, teléfonos, IDs de cuenta): resúmelos.
