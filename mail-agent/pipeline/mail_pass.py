#!/usr/bin/env python3
"""Mail pass (timer, every 10 min): read new emails, triage each one, alert on urgent ones, leave reply drafts.

    new email -> rules (ignore list, no model) -> model triage (category, summary, draft)
              -> urgent: Telegram alert now   -> needs_reply: draft in your Drafts folder (never sent)
              -> everything: kept for the morning digest (mail_digest.py)

Switches (state/): mail-off (this pass), alerts-off (no Telegram alerts), drafts-off (no drafts), stop-all, dry-run.
First run: starts from the newest email, without going through your history (like Jerry's inbox).

    python3 pipeline/mail_pass.py            normal pass
    touch state/dry-run                      then a pass only prints what it would do
"""
import sys
import time
from pathlib import Path

AGENT_DIR = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(AGENT_DIR.parent / "agent-kit"))
sys.path.insert(0, str(AGENT_DIR / "pipeline"))

from agentkit import LLM, Agent, DryRunOutbox, JsonStore, LLMError, Throttle, single_run, strict  # noqa: E402
from imap_mailbox import reply_draft  # noqa: E402

CATEGORIES = ["urgent", "needs_reply", "fyi", "receipt", "newsletter", "spam"]
SCHEMA = strict({
    "category": {"type": "string", "enum": CATEGORIES},
    "summary": {"type": "string"},
    "reason": {"type": "string"},
    "reply_draft": {"type": "string"},
})
KEEP_DAYS = 7


def system_prompt(agent: Agent) -> str:
    return (AGENT_DIR / "prompts" / "triage.md").read_text().format(
        about_me=agent.get("rules.about_me", "(not given)"),
        vip=", ".join(agent.get("rules.vip", [])) or "(none)",
        language=agent.get("rules.language", "English"))


def ignored(agent: Agent, sender: str) -> bool:
    return any(sender == s or sender.endswith("@" + s.lstrip("@")) for s in agent.get("rules.ignore", []))


def run(agent: Agent, mailbox, llm, notifier, chat: str, now: float | None = None) -> dict:
    now = now or time.time()
    sw = agent.switches
    report = {"seen": 0, "triaged": 0, "alerts": 0, "drafts": 0, "ignored": 0, "errors": 0}
    if sw.is_off("mail"):
        return report
    store = JsonStore(agent.state / "triage.json", {"last_uid": None, "items": []})
    data = store.load()
    if data["last_uid"] is None:  # first run: no history
        data["last_uid"] = mailbox.max_uid()
        store.save(data)
        return report
    throttle = Throttle(JsonStore(agent.state / "alerts.json"), gap_s=(0, 0),
                        per_chat_hour=agent.get("alerts.max_per_hour", 6))
    system = system_prompt(agent)
    vip = {v.lower() for v in agent.get("rules.vip", [])}
    for mail in mailbox.fetch_new(data["last_uid"], agent.get("mail.max_per_pass", 25)):
        report["seen"] += 1
        item = {"uid": mail.uid, "at": now, "from": mail.sender_name or mail.sender, "sender": mail.sender,
                "subject": mail.subject}
        if ignored(agent, mail.sender):
            item.update(category="ignored", summary="")
            report["ignored"] += 1
        else:
            try:
                t = llm.json(system, f"From: {mail.sender_name} <{mail.sender}>\nTo: {mail.to}\nDate: {mail.date}\n"
                                     f"Subject: {mail.subject}\n\n{mail.body}", SCHEMA)
            except LLMError as e:
                # The email is kept for the digest as "not triaged" instead of blocking the next ones.
                t = {"category": "fyi", "summary": f"(not triaged: {e})", "reason": "", "reply_draft": ""}
                report["errors"] += 1
            report["triaged"] += 1
            if mail.sender in vip and t["category"] in ("fyi", "newsletter"):
                t["category"] = "needs_reply" if t["reply_draft"] else "fyi"
            item.update(category=t["category"], summary=t["summary"])
            if t["category"] == "urgent" and not sw.is_off("alerts") and throttle.can_send(chat, now):
                notifier.send(chat, f"🔴 {item['from']}: {mail.subject}\n{t['summary']}")
                if not sw.dry_run:
                    throttle.record(chat, now)
                report["alerts"] += 1
            if t["reply_draft"] and t["category"] in ("urgent", "needs_reply") and not sw.is_off("drafts"):
                if sw.dry_run:
                    print(f"[dry-run] draft for {mail.sender}: {t['reply_draft'][:200]}")
                else:
                    mailbox.append_draft(reply_draft(mail, agent.get("mail.from", ""), t["reply_draft"]))
                item["draft"] = True
                report["drafts"] += 1
        data["items"].append(item)
        data["last_uid"] = max(data["last_uid"], mail.uid)
        if not sw.dry_run:
            store.save(data)  # after each email: a crash never triages the same email twice
    data["items"] = [i for i in data["items"] if now - i["at"] < KEEP_DAYS * 86400]
    if not sw.dry_run:
        store.save(data)
    return report


def main():
    from imap_mailbox import ImapMailbox
    agent = Agent(AGENT_DIR)
    with single_run(agent.state / "mail_pass.lock") as mine:
        if not mine:
            return
        mailbox = ImapMailbox(agent.get("mail.imap_host"), agent.secret("IMAP_USER"), agent.secret("IMAP_PASSWORD"),
                              agent.get("mail.folder", "INBOX"), agent.get("mail.drafts_folder", "Drafts"))
        if not agent.get("mail.from"):
            agent.config.setdefault("mail", {})["from"] = agent.secret("IMAP_USER")
        llm = LLM(agent.get("llm.model", "claude-opus-5-5"), agent.get("llm.effort", "low"))
        if agent.switches.dry_run:
            notifier, chat = DryRunOutbox(), "me"
        else:
            from agentkit.telegram import Telegram
            chat = agent.secret("TELEGRAM_CHAT_ID")
            notifier = Telegram(agent.secret("TELEGRAM_BOT_TOKEN"), chat)
        print(run(agent, mailbox, llm, notifier, chat))


if __name__ == "__main__":
    main()
