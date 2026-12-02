import sys
from email.message import EmailMessage
from pathlib import Path

import pytest

AGENT_DIR = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(AGENT_DIR / "pipeline"))

import mail_digest  # noqa: E402
import mail_pass  # noqa: E402
from imap_mailbox import Mail, parse, reply_draft  # noqa: E402

from agentkit import Agent, FileOutbox, LLMError  # noqa: E402

NOW = 1_800_000_000


def mail(uid, sender="ana@example.com", subject="Hola", body="¿Nos vemos mañana?"):
    return Mail(uid=uid, message_id=f"<{uid}@x>", sender=sender, sender_name=sender.split("@")[0], to="me@x.com",
                subject=subject, date="", body=body)


class FakeMailbox:
    def __init__(self, mails, max_uid=10):
        self.mails, self._max, self.drafts = mails, max_uid, []

    def max_uid(self):
        return self._max

    def fetch_new(self, last_uid, limit):
        return [m for m in self.mails if m.uid > last_uid][:limit]

    def append_draft(self, d):
        self.drafts.append(d)


class FakeLLM:
    def __init__(self, answers):
        self.answers, self.prompts = answers, []

    def json(self, system, prompt, schema, max_tokens=4000):
        self.prompts.append(prompt)
        a = self.answers.pop(0)
        if isinstance(a, Exception):
            raise a
        return {"reason": "", "reply_draft": "", **a}


@pytest.fixture
def agent(tmp_path, monkeypatch):
    monkeypatch.setenv("AGENT_HOME", str(tmp_path))
    (tmp_path / "config.toml").write_text(
        '[rules]\nlanguage="Spanish"\nvip=["boss@work.com"]\nignore=["shop.com"]\n[mail]\nfrom="me@x.com"\n')
    return Agent(tmp_path)


def started(agent, last_uid=10):
    mail_pass.JsonStore(agent.state / "triage.json").save({"last_uid": last_uid, "items": []})


def test_first_run_starts_from_newest_without_history(agent, tmp_path):
    mb, llm = FakeMailbox([mail(5)], max_uid=42), FakeLLM([])
    out = mail_pass.run(agent, mb, llm, FileOutbox(tmp_path / "out"), "me", now=NOW)
    assert out["seen"] == 0 and llm.prompts == []
    assert mail_pass.JsonStore(agent.state / "triage.json").load()["last_uid"] == 42


def test_urgent_alerts_and_reply_becomes_draft(agent, tmp_path):
    started(agent)
    mb = FakeMailbox([mail(11, subject="Servidor caído"), mail(12), mail(13, sender="deals@shop.com")])
    llm = FakeLLM([{"category": "urgent", "summary": "Se cayó el servidor"},
                   {"category": "needs_reply", "summary": "Ana pregunta por mañana", "reply_draft": "¡Sí, nos vemos!"}])
    out_box = FileOutbox(tmp_path / "out")
    out = mail_pass.run(agent, mb, llm, out_box, "me", now=NOW)
    assert out == {"seen": 3, "triaged": 2, "alerts": 1, "drafts": 1, "ignored": 1, "errors": 0}
    assert "Servidor caído" in out_box.sent()[0]["text"]
    [d] = mb.drafts
    assert d["To"] == "ana@example.com" and d["Subject"] == "Re: Hola" and d["In-Reply-To"] == "<12@x>"
    assert mail_pass.JsonStore(agent.state / "triage.json").load()["last_uid"] == 13
    assert len(llm.prompts) == 2  # the ignored sender never reached the model


def test_switches_and_dry_run(agent, tmp_path):
    started(agent)
    (agent.state / "mail-off").touch()
    assert mail_pass.run(agent, FakeMailbox([mail(11)]), FakeLLM([]), FileOutbox(tmp_path / "o"), "me")["seen"] == 0
    (agent.state / "mail-off").unlink()
    (agent.state / "alerts-off").touch()
    (agent.state / "drafts-off").touch()
    mb, box = FakeMailbox([mail(11)]), FileOutbox(tmp_path / "o")
    mail_pass.run(agent, mb, FakeLLM([{"category": "urgent", "summary": "x", "reply_draft": "y"}]), box, "me", NOW)
    assert box.sent() == [] and mb.drafts == []
    for f in ("alerts-off", "drafts-off"):
        (agent.state / f).unlink()
    (agent.state / "dry-run").touch()
    mb = FakeMailbox([mail(12)])
    mail_pass.run(agent, mb, FakeLLM([{"category": "needs_reply", "summary": "x", "reply_draft": "y"}]), box, "me", NOW)
    assert mb.drafts == []
    assert mail_pass.JsonStore(agent.state / "triage.json").load()["last_uid"] == 11  # dry run didn't record 12


def test_model_error_does_not_block_the_rest(agent, tmp_path):
    started(agent)
    mb = FakeMailbox([mail(11), mail(12)])
    out = mail_pass.run(agent, mb, FakeLLM([LLMError("boom"), {"category": "fyi", "summary": "ok"}]),
                        FileOutbox(tmp_path / "o"), "me", NOW)
    assert out["errors"] == 1 and out["triaged"] == 2
    items = mail_pass.JsonStore(agent.state / "triage.json").load()["items"]
    assert "not triaged" in items[0]["summary"]


def test_alert_cap_per_hour(agent, tmp_path):
    started(agent)
    agent.config["alerts"] = {"max_per_hour": 2}
    box = FileOutbox(tmp_path / "o")
    mail_pass.run(agent, FakeMailbox([mail(i) for i in range(11, 15)]),
                  FakeLLM([{"category": "urgent", "summary": str(i)} for i in range(4)]), box, "me", NOW)
    assert len(box.sent()) == 2


def test_digest(agent, tmp_path):
    items = [{"at": NOW - 100, "from": "Ana", "subject": "Hola", "category": "needs_reply", "summary": "pregunta",
              "draft": True},
             {"at": NOW - 100, "from": "Shop", "subject": "Oferta", "category": "newsletter", "summary": ""},
             {"at": NOW - 90000, "from": "Old", "subject": "old", "category": "urgent", "summary": "old"}]
    mail_pass.JsonStore(agent.state / "triage.json").save({"last_uid": 1, "items": items})
    box = FileOutbox(tmp_path / "o")
    text = mail_digest.run(agent, box, "me", now=NOW)
    assert "2 new" in text and "draft ready" in text and "1 newsletters" in text and "old" not in text
    assert mail_digest.build([], NOW).startswith("📭")


def test_parse_html_and_draft_subject():
    m = EmailMessage()
    m["From"] = "Ana <ANA@Example.com>"
    m["Subject"] = "Re: plan"
    m["Message-ID"] = "<1@x>"
    m.set_content("<p>Hola&nbsp;<b>Cris</b></p><script>x()</script>", subtype="html")
    parsed = parse(7, bytes(m))
    assert parsed.sender == "ana@example.com" and "Hola" in parsed.body and "x()" not in parsed.body
    assert reply_draft(parsed, "me@x.com", "ok")["Subject"] == "Re: plan"
