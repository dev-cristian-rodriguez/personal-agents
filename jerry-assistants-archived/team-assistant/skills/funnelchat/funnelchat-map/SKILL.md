---
name: funnelchat-map
description: "Map of the FunnelChat monorepo (Funnelchat20/Funnelchat): apps and packages, labels, releases, deploy tags that mark what is in production, and how Jerry names its branches and PRs. Load before searching GitHub for anything about FunnelChat or Jerry."
version: 1.0.0
metadata:
  hermes:
    tags: [funnelchat, context]
---

# Mapa de FunnelChat

Todo el código vive en **un solo repo: `Funnelchat20/Funnelchat`** (monorepo desde el 17-nov-2026). Los repos viejos
(`Funnelchat20/accounts`, `conversations`, …) están archivados: no busques trabajo nuevo ahí.

## Apps (carpeta → qué es)

| Carpeta | Qué es |
| --- | --- |
| `apps/accounts` | Identidad y billetera: cuentas, agentes, planes, pagos, dispositivos (Laravel + 3 fronts React) |
| `apps/conversations` | Contactos, mensajes, difusiones, flujos y chat (Laravel + fronts `chat` y `conversations`) |
| `apps/backoffice` | Backoffice interno: usuarios, planes, pagos, novedades, betas, Superagentes, Nova y Pay (Next.js) |
| `apps/pay` | Checkout propio sobre Stripe en pay.funnelchat.app (Next.js en Vercel) |
| `apps/ads` | Funnelchat Ads: campañas Click to WhatsApp en Meta, atribución, creativos con IA |
| `apps/communities` | Grupos, campañas y mensajes programados de WhatsApp (Laravel + React) |
| `apps/stats` | Analítica y tableros (Laravel + React) |
| `apps/super-agents` | Agentes de IA de WhatsApp (FastAPI) y sus paneles (Next.js) |
| `apps/nova` | Nova, el asistente IA global, y su servidor MCP |
| `apps/wapi-go` | API de WhatsApp en Go sobre Lambda: webhooks de Z-API, UAZAPI y Meta |
| `apps/whalinks` | Acortador de links de WhatsApp con analítica |
| `apps/webhook-service` | Webhooks de estado de mensajes (Go en Lambda) |
| `packages/frontend-library` | Componentes y layout compartidos de los fronts |
| `packages/platform-gate` | Middleware de API keys |
| `packages/wapi-gateway` | SDK de los proveedores de WhatsApp |

Cuando alguien habla de "el chat", "difusiones" o "flujos" casi siempre es `conversations`; "planes", "pagos" o
"cuenta" suele ser `accounts`; "grupos" es `communities`.

## Convenciones que sirven para buscar

- **Etiquetas:** cada issue y PR lleva `app:<app>` (por ejemplo `app:conversations`). Úsala para filtrar.
- **Releases:** llevan el prefijo de la app: `<app>-vX.Y.Z`.
- **Qué está en producción:** cada deploy a producción mueve el tag `deploy-production-<app>-<parte>` al commit
  desplegado. Un cambio está en producción si su commit de merge es ancestro de (o igual a) ese tag. Si no puedes
  comprobarlo con los tags, mira los workflow runs de deploy de esa app (`<app>-*.yml`) que terminaron bien después
  del merge, y dilo como deducción.

## Jerry en GitHub

- Usuario de GitHub de Jerry: **`jerry-funnelchat`** (antes del 17-nov algunos PRs salieron con `juanmanuelcanchala-ai`,
  que es la cuenta de Juan).
- Ramas de Jerry: `hermes/<app>-<n>` y `agent/...` (por ejemplo `agent/rollback-…` para reversiones automáticas).
- Etiqueta `espera-juan`: el PR quedó esperando la decisión de Juan (Jerry no lo pudo cerrar solo).
- Los PRs suelen enlazar su issue con `Closes #N` en la descripción.
- Jerry mergea y despliega solo la mayoría de sus PRs. Que un PR esté mergeado no siempre significa que ya esté en
  producción: revisa el tag de deploy.
