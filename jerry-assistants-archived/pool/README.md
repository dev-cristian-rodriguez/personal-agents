# El pool de Claude de la compañía para los ayudantes de Jerry

Por defecto, los ayudantes piensan con el modelo que tenga configurado tu Hermes. Esta carpeta deja listo el **pool de
cuentas de Claude de FunnelChat** (`claude-tarea`), para que el trabajo pesado se cobre a la compañía y no a ti.

## Cómo funciona

```
Hermes (reloj y canal)
  └─ trabajo programado "sin agente" (--no-agent) ─► ~/.hermes/scripts/<job>.sh
        └─ jerry-pool-job: arma el prompt (límites + skills + tarea)
              └─ jerry-pool-task ─► claude-tarea ─► reserva una cuenta del pool ─► Claude Code (-p)
                                                     herramientas: SOLO GitHub de lectura
        └─ lo que imprime ─► Hermes lo manda a Telegram (si no imprime nada, no manda nada)
```

- **Hermes no gasta su modelo** en esos trabajos: solo los programa y entrega el resultado.
- `claude-tarea` está en **modo TOKEN**: la API del pool entrega un token temporal de la cuenta reservada. En el VPS
  nadie inicia sesión en las cuentas del pool.
- **Si el pool no tiene cupo**, esa ejecución se salta en silencio (`--no-esperar`) y se reintenta en la siguiente.
- Claude Code corre en una carpeta temporal vacía, **solo con las herramientas de GitHub de solo lectura**: sin
  terminal, sin escribir archivos y sin web.
- Modelo: `sonnet` por defecto. Para usar otro: `POOL_MODEL=opus` en el entorno del gateway.

Además, la skill `claude-pool` le permite a Faro, **en el chat**, mandar una tarea pesada al pool cuando se lo pidan
("revisa a fondo el PR #N con Claude").

## Antes de instalar

1. **Confírmalo con Juan.** El pool y su llave (`CLAUDE_RESERVAS_KEY`) son de la compañía, y el VPS va a aparecer como
   una máquina más en el panel de reservas.
2. **Instala Claude Code** en el VPS, como `cristian`, **sin iniciar sesión**:
   ```bash
   curl -fsSL https://claude.ai/install.sh | bash && source ~/.bashrc
   claude --version
   ```
3. **Instala `claude-tarea`**, con el mismo instalador que usaste en tu PC:
   ```bash
   curl -fsSL https://claude-reservas.vercel.app/instalar.sh | bash
   ```
   Te pide la llave del pool. En `~/.config/claude-reservas/env` deja `CLAUDE_RESERVAS_MODO=token` y ponle un nombre a
   la máquina, por ejemplo `CLAUDE_RESERVAS_MAQUINA=vps-diego-asistentes`, para reconocerla en el panel.
4. **Comprueba que ve el pool:**
   ```bash
   claude-tarea estado
   ```

## Instalar los ayudantes con el pool

```bash
cd ~/personal-agents/jerry-assistants
ENGINE=pool DELIVER=local ./install-assistant.sh all
hermes cron run jerry-supervisor-daily
ls ~/.hermes/cron/output/
```

Para una prueba directa, sin Hermes:
```bash
echo "Lista los 3 últimos PRs mergeados por jerry-funnelchat en Funnelchat20/Funnelchat, con su link." > /tmp/t.txt
jerry-pool-task "prueba" /tmp/t.txt
```

Cuando funcione, reinstala con Telegram (`ENGINE=pool ./install-assistant.sh all`) y activa los trabajos con
`hermes cron resume <nombre>`.

## Volver al modelo de Hermes

`./install-assistant.sh all`, es decir, sin `ENGINE=pool`. Los trabajos se recrean pausados y usan el modelo de Hermes.

## Pendiente de verificar en la primera instalación

Esto no se pudo probar contra el pool real antes de subirlo. Verifica estos tres puntos:
- que Hermes encuentre el script con `--script <job>.sh` en `~/.hermes/scripts/`; si no, mándame el error;
- que `claude-tarea` acepte el `-p` largo con las skills;
- el gasto en el panel del pool después de un día. Con los horarios actuales son unas 97 ejecuciones al día; si es
  mucho, baja la frecuencia en `<ayudante>/cron.tsv`.
