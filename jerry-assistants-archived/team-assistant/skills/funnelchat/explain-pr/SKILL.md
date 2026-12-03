---
name: explain-pr
description: "How to explain a FunnelChat pull request (usually Jerry's) in plain language: what changed, why, who notices it and what to watch for. Use when someone asks 'what did Jerry do in PR #N?' or 'explain this change'."
version: 1.0.0
metadata:
  hermes:
    tags: [funnelchat, jerry, pr]
---

# Explicar un PR

1. Lee el PR: título, descripción, issue enlazado, lista de archivos cambiados y, si hace falta, el diff de los
   archivos principales (no de todos: tests, lockfiles y archivos generados se resumen en una línea).
2. Identifica la app por la carpeta (`apps/<app>/…`) y si el cambio es de front, back o ambos.
3. Explica en este orden, en 5-8 líneas como máximo:
   - **Qué pasaba:** el problema o la necesidad, en palabras del usuario final.
   - **Qué se cambió:** lo esencial, sin nombres de funciones si la persona no es dev.
   - **Quién lo nota:** qué pantalla o qué clientes ven la diferencia.
   - **Qué vigilar:** si toca pagos, planes, migraciones de base de datos, permisos o envíos de WhatsApp, dilo
     claramente; si no tiene tests nuevos, menciónalo.
   - **Estado:** abierto, mergeado o en producción (usa `jerry-work-status`).
4. Para un dev, agrega los 2-3 archivos clave con su ruta.

No opines si el cambio "está bien" o "está mal": explica. Si ves algo raro (por ejemplo, un check de CI en rojo que se
dejó pasar), descríbelo como un hecho y sugiere que lo mire un dev.
