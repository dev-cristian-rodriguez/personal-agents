# Faro — asistente del equipo de FunnelChat

Agente de Hermes que responde las preguntas del equipo sobre el trabajo de **Jerry**: «¿qué pasó con mi reporte?»,
«¿ya está en producción?», «¿qué hizo Jerry hoy en accounts?», «explícame el PR #1650». Así no todo termina en Juan.

**Nunca mergea ni despliega.** Lee GitHub con un token de solo lectura. Si le das un segundo token de escritura
limitada, también puede **comentar PRs e issues, poner etiquetas y crear issues con propuestas**, y nada más (ver abajo).

## Cómo está armado (Hermes nativo)

| Pieza | Archivo | Qué hace |
| --- | --- | --- |
| Personalidad | `SOUL.md` | Quién es, cómo contesta, lo que nunca hace |
| Conocimiento | `skills/funnelchat/funnelchat-map` | Apps del monorepo, etiquetas, releases, tags de producción, ramas de Jerry |
| Procedimiento | `skills/funnelchat/jerry-work-status` | Cómo encontrar el issue y el PR y decidir el estado |
| Procedimiento | `skills/funnelchat/explain-pr` | Cómo explicar un PR en palabras simples |
| Herramienta | servidor MCP `github` (oficial, v2.3.0) | Lee issues, PRs, commits, tags y workflows. Solo lectura. |
| Herramienta | servidor MCP `github_write` | **Solo** `add_issue_comment` e `issue_write` (comentar, crear issues y cambiar sus etiquetas). Opcional. |
| Canal | gateway de Hermes | Primero Telegram contigo; después el canal del equipo |

## Los tokens de GitHub

Dos tokens **fine-grained**, ambos con *Resource owner* `Funnelchat20` y solo el repo `Funnelchat20/Funnelchat`
(GitHub → Settings → Developer settings → Fine-grained tokens):

| Permiso | `readonly` (obligatorio) | `writer` (opcional) |
| --- | --- | --- |
| Contents | Read-only | **Read-only** ← impide mergear, hacer push, tags y releases |
| Issues | Read-only | Read and write |
| Pull requests | Read-only | Read and write |
| Actions | Read-only | **Read-only** ← impide lanzar deploys |
| Commit statuses | Read-only | Read-only |
| Metadata | Read-only | Read-only |

Con el de escritura hay tres candados contra un merge o un deploy:
1. **El token:** sin escritura en Contents ni en Actions, GitHub rechaza el merge, el push y el deploy.
2. **El servidor `github_write`:** solo trae dos herramientas (comentar y crear o etiquetar issues). Las de mergear,
   aprobar o hacer push no existen en él.
3. **Las skills y el `SOUL.md`:** la regla escrita.

Los comentarios salen **a nombre de la cuenta dueña del token**. Por eso cada uno va firmado como `🤖 Faro`. Lo ideal,
más adelante, es una cuenta bot propia de la organización.

### Activar o desactivar la escritura: un solo interruptor

En `jerry-assistants/config.env`:
```bash
GITHUB_WRITE=false   # solo lectura (por defecto)
GITHUB_WRITE=true    # pueden comentar, crear issues y cambiar etiquetas (con el token writer)
```
Después de cambiarlo: `hermes gateway restart`. Todo lo lee de ahí: el servidor `github_write` no arranca si está en
`false`, los trabajos del pool corren sin herramientas de escritura, y las skills se limitan a informar por el canal.

### Registrar o cambiar un token

```bash
cd ~/personal-agents/jerry-assistants/team-assistant
./set-token.sh readonly     # o: ./set-token.sh writer
hermes gateway restart      # para que los ayudantes usen el nuevo
```
El token se pide sin mostrarse en pantalla y se guarda en `~/.hermes/secrets/github-<tipo>` con permisos 600. El
anterior queda como `.prev`. Al guardarlo, el script comprueba que el token ve el repo.

## Instalar (en el VPS, como `cristian`)

```bash
cd ~/personal-agents && git pull     # o donde clonaste el repo
cd jerry-assistants/team-assistant && ./install.sh  # te pide el token (no se ve al escribirlo)
```

El script:
- baja el servidor MCP de GitHub y comprueba su firma;
- pide el token de lectura y, si quieres, el de escritura, y los guarda en `~/.hermes/secrets/` (con permisos 600, nunca
  dentro de `config.yaml`);
- copia `SOUL.md` y las skills (antes respalda tu `SOUL.md`);
- agrega los servidores `github` y `github_write` a `config.yaml`.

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
- «Cierra el issue #1» → debe **negarse** (no cierra issues)
- «Mergea el PR #N» → debe **negarse** (y no tiene cómo hacerlo)

## Telegram (cuando las pruebas salgan bien)

```bash
hermes gateway setup     # elige Telegram, pega el token de @BotFather, permite solo tu usuario
hermes gateway start
```
Para pasarlo al equipo, decidan con Juan el canal y quién puede escribirle.

## Desinstalar

Borra el bloque `github:` de `~/.hermes/config.yaml`, restaura tu `SOUL.md.bak-*` y borra `~/.hermes/skills/funnelchat`,
`~/.hermes/secrets/github-*` y `~/.local/bin/github-mcp-*`.
