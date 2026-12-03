---
name: claude-pool
description: "Hand a heavy FunnelChat/Jerry analysis to the company's Claude pool (claude-tarea) instead of answering with Hermes' own model: deep review of a large PR, investigating why something failed across many files, or when the person asks for 'the strong model'. Uses the jerry-pool-task command; read-only GitHub only."
version: 1.0.0
metadata:
  hermes:
    tags: [funnelchat, jerry, pool]
---

# Usar el pool de Claude de la compañía

El modelo con el que conversas es el de Hermes. Para trabajos pesados existe el pool de cuentas de Claude de la
compañía, por medio del comando `jerry-pool-task`.

## Cuándo usarlo

- La persona lo pide («usa Claude», «con el modelo fuerte», «revísalo a fondo»).
- La tarea requiere leer muchos archivos o un PR grande y razonar sobre ellos (revisión profunda, causa de un fallo).
- **No** lo uses para preguntas simples de estado («¿qué PRs mergeó Jerry hoy?»): esas respóndelas tú.

## Cómo

1. Escribe la tarea completa en un archivo temporal: qué hay que hacer, sobre qué issue o PR, y el formato de la
   respuesta. Incluye que el repo es `Funnelchat20/Funnelchat` y que solo hay herramientas de GitHub de lectura.
2. Ejecuta **solo** este comando (ningún otro con la terminal):
   `jerry-pool-task "<descripción corta>" <archivo>`
3. Si no imprime nada, el pool no tenía cupo: dile a la persona que lo intente en un rato o responde tú con lo que
   sepas, aclarando que es una respuesta más simple.
4. Comparte el resultado y aclara que lo hizo Claude (pool de la compañía).

Puede tardar algunos minutos. Avísale a la persona antes de lanzarlo.
