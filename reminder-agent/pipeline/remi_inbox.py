#!/usr/bin/env python3
"""Remi inbox (timer, every minute): read the owner's Telegram messages and turn them into reminders.

    message ──► command? (/list /done /cancel /help) ──yes──► answered in code, no model call
                   │ no
                   ▼
          one structured model call: action, text, due, repeat, reply
                   │
          checked in code (date readable and in the future) ──► saved ──► "✅ ... (id N)"

Switches (state/): inbox-off, stop-all, dry-run (prints replies, saves nothing).
"""
import sys
from datetime import datetime
from pathlib import Path

AGENT_DIR = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(AGENT_DIR.parent / "agent-kit"))
sys.path.insert(0, str(AGENT_DIR / "pipeline"))

import remi_store as rs  # noqa: E402

from agentkit import LLM, Agent, DryRunOutbox, JsonStore, LLMError, single_run, strict  # noqa: E402

SCHEMA = strict({
    "action": {"type": "string", "enum": ["add", "unclear"]},
    "text": {"type": "string"},
    "due": {"type": "string"},
    "repeat": {"type": "string", "enum": rs.REPEATS},
    "reply": {"type": "string"},
})


def system_prompt(agent: Agent, now_local: datetime) -> str:
    return (AGENT_DIR / "prompts" / "parse.md").read_text().format(
        now=now_local.strftime(rs.FMT), weekday=now_local.strftime("%A"),
        timezone=agent.get("remi.timezone", "America/Bogota"), language=agent.get("remi.language", "Spanish"))


def command(text: str, data: dict, t: dict, now_naive: datetime) -> str | None:
    """Answer for a /command, or None if the message is not one."""
    parts = text.strip().split()
    if not parts or not parts[0].startswith("/"):
        return None
    cmd, arg = parts[0].split("@")[0].lower(), (parts[1] if len(parts) > 1 else "")
    if cmd in ("/help", "/start"):
        return t["help"]
    if cmd == "/list":
        items = rs.pending(data)
        if not items:
            return t["empty"]
        return "\n".join([t["pending"]] + [f"{r['id']}. {r['text']} — {rs.pretty(r['due'])}{t['repeat'][r['repeat']]}"
                                           for r in items])
    if cmd in ("/done", "/cancel"):
        r = rs.find(data, arg)
        if not r:
            return t["no_id"].format(id=arg or "?")
        if cmd == "/cancel":
            r["state"] = "cancelled"
            return t["cancelled"].format(text=r["text"])
        if r["repeat"] == "none":
            r["state"] = "done"
            return t["done"].format(text=r["text"])
        r["nudged"] = True  # repeating: just acknowledges the current one
        return t["done_repeat"].format(due=rs.pretty(rs.next_after(r["due"], r["repeat"], r["day"], now_naive)))
    return t["help"]


def run(agent: Agent, inbox, llm, outbox, chat: str, now: datetime | None = None) -> dict:
    report = {"messages": 0, "commands": 0, "added": 0, "unclear": 0, "errors": 0}
    sw = agent.switches
    if sw.is_off("inbox"):
        return report
    zone, t = rs.tz(agent), rs.texts(agent)
    now_local = rs.local_now(agent, now)
    now_naive = now_local.replace(tzinfo=None, second=0, microsecond=0)
    store = JsonStore(agent.state / "reminders.json", rs.default())
    data = store.load()
    for msg in inbox.fetch():
        report["messages"] += 1
        reply = command(msg.text, data, t, now_naive)
        if reply is not None:
            report["commands"] += 1
        else:
            try:
                p = llm.json(system_prompt(agent, now_local), msg.text, SCHEMA, max_tokens=1000)
            except LLMError:
                p = None
                report["errors"] += 1
                reply = t["error"]
            if p is not None:
                due = rs.parse_due(p["due"], zone) if p["action"] == "add" else None
                if p["action"] != "add" or not p["text"].strip():
                    reply = t["unclear"]
                    report["unclear"] += 1
                elif due is None or due <= now_naive:
                    reply = t["bad_date"]
                    report["unclear"] += 1
                else:
                    r = rs.add(data, p["text"].strip(), due, p["repeat"])
                    shown = p["reply"].strip() or f"{r['text']} — {rs.pretty(r['due'])}"
                    reply = t["added"].format(reply=shown + t["repeat"][r["repeat"]] * (not p["reply"].strip()),
                                              id=r["id"])
                    report["added"] += 1
        outbox.send(chat, reply)
        if not sw.dry_run:
            store.save(data)  # after each message: a crash never adds the same reminder twice
            inbox.ack(msg)
    return report


def main():
    agent = Agent(AGENT_DIR)
    with single_run(agent.state / "remi_inbox.lock") as mine:
        if not mine:
            return
        from agentkit.telegram import Telegram
        chat = agent.secret("TELEGRAM_CHAT_ID")
        tg = Telegram(agent.secret("TELEGRAM_BOT_TOKEN"), chat, JsonStore(agent.state / "telegram.json"))
        outbox = DryRunOutbox() if agent.switches.dry_run else tg
        llm = LLM(agent.get("llm.model", "claude-opus-5-5"), agent.get("llm.effort", "low"))
        print(run(agent, tg, llm, outbox, chat))


if __name__ == "__main__":
    main()
