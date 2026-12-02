# Faro — asistente del equipo de FunnelChat

Agente de Hermes que responde las preguntas del equipo sobre el trabajo de **Jerry**: «¿qué pasó con mi reporte?»,
«¿ya está en producción?», «¿qué hizo Jerry hoy en accounts?», «explícame el PR #1650». Así no todo termina en Juan.

**No toca a Jerry ni cambia nada:** solo lee GitHub, con un token de solo lectura y el servidor MCP de GitHub en modo
`--read-only`. Son dos candados.

## Cómo está armado (Hermes nativo)

| Pieza | Archivo | Qué hace |
| --- | --- | --- |
| Personalidad | `SOUL.md` | Quién es, cómo contesta, lo que nunca hace |
| Conocimiento | `skills/funnelchat/funnelchat-map` | Apps del monorepo, etiquetas, releases, tags de producción, ramas de Jerry |
| Procedimiento | `skills/funnelchat/jerry-work-status` | Cómo encontrar el issue y el PR y decidir el estado |
| Procedimiento | `skills/funnelchat/explain-pr` | Cómo explicar un PR en palabras simples |
| Herramienta | servidor MCP `github` (oficial, v2.3.0) | Lee issues, PRs, commits, tags y workflows. Solo lectura. |
| Canal | gateway de Hermes | Primero Telegram contigo; después el canal del equipo |

## Antes de instalar: el token de GitHub (necesita a Juan)

El repo `Funnelchat20/Funnelchat` es de la organización, así que el token lo tiene que aprobar un admin (Juan).

1. GitHub → Settings → Developer settings → **Fine-grained tokens** → Generate new token.
2. **Resource owner:** `Funnelchat20`. **Repository access:** solo `Funnelchat20/Funnelchat`.
3. **Permissions (todas en Read-only):** Contents, Issues, Pull requests, Actions, Commit statuses, Metadata.
4. Vencimiento: 90 días. Si la organización lo pide, Juan lo aprueba.

Nada de permisos de escritura: aunque el servidor ya corre en solo lectura, el token es el segundo candado.

## Instalar (en el VPS, como `cristian`)

```bash
cd ~/personal-agents && git pull     # o donde clonaste el repo
cd jerry-assistants/team-assistant && ./install.sh  # te pide el token (no se ve al escribirlo)
```

El script:
- baja el servidor MCP de GitHub y comprueba su firma;
- guarda el token en `~/.hermes/secrets/github-readonly` (con permisos 600, nunca dentro de `config.yaml`);
- copia `SOUL.md` y las skills (antes respalda tu `SOUL.md`);
- agrega el servidor `github` a `config.yaml`.

Si lo vuelves a correr después de un `git pull`, actualiza la personalidad y las skills.

## Probar

```bash
hermes
```
Preguntas de prueba:
- «¿Qué PRs mergeó Jerry hoy?»
- «¿Qué hay esperando a Juan?» (PRs con `espera-juan`)
- «Explícame el PR #<número reciente> como si yo no programara»
- «¿Ya está en producción el último cambio de conversations?»
- «Cierra el issue #1» → debe **negarse** (solo lee)

## Telegram (cuando las pruebas salgan bien)

```bash
hermes gateway setup     # elige Telegram, pega el token de @BotFather, permite solo tu usuario
hermes gateway start
```
Para pasarlo al equipo, decidan con Juan el canal y quién puede escribirle.

## Desinstalar

Borra el bloque `github:` de `~/.hermes/config.yaml`, restaura tu `SOUL.md.bak-*` y borra `~/.hermes/skills/funnelchat`,
`~/.hermes/secrets/github-readonly` y `~/.local/bin/github-mcp-*`.
