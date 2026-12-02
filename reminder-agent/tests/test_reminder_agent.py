import sys
from datetime import datetime
from pathlib import Path
from zoneinfo import ZoneInfo

import pytest

AGENT_DIR = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(AGENT_DIR / "pipeline"))

import remi_agenda  # noqa: E402
import remi_due  # noqa: E402
import remi_inbox  # noqa: E402
import remi_store as rs  # noqa: E402

from agentkit import Agent, FileInbox, JsonStore, LLMError  # noqa: E402


class ListOutbox:
    """Keeps send order exactly (agentkit's FileOutbox orders by millisecond, ties are random)."""

    def __init__(self):
        self.messages = []

    def send(self, chat, text, reply_to=None, files=()):
        self.messages.append({"chat": chat, "text": text})
        return str(len(self.messages))

    def sent(self):
        return list(self.messages)

BOG = ZoneInfo("America/Bogota")
NOW = datetime(2026, 12, 1, 10, 0, tzinfo=BOG)  # Tuesday


class FakeLLM:
    def __init__(self, answers):
        self.answers, self.calls = answers, []

    def json(self, system, prompt, schema, max_tokens=4000):
        self.calls.append((system, prompt))
        a = self.answers.pop(0)
        if isinstance(a, Exception):
            raise a
        return {"action": "add", "text": "", "due": "", "repeat": "none", "reply": "", **a}


@pytest.fixture
def agent(tmp_path, monkeypatch):
    monkeypatch.setenv("AGENT_HOME", str(tmp_path))
    (tmp_path / "config.toml").write_text('[remi]\ntimezone = "America/Bogota"\nui_language = "es"\n')
    return Agent(tmp_path)


@pytest.fixture
def io(tmp_path):
    return tmp_path / "in", ListOutbox()


def say(inbox_dir, *texts):
    for i, t in enumerate(texts):
        FileInbox.drop(inbox_dir, id=f"m{i}-{abs(hash(t))}", sender="me", text=t)


def store(agent):
    return JsonStore(agent.state / "reminders.json", rs.default())


def seed(agent, *items):
    data = rs.default()
    for text, due, repeat in items:
        rs.add(data, text, datetime.strptime(due, rs.FMT), repeat)
    store(agent).save(data)
    return data


def last(out):
    return out.sent()[-1]["text"]


def test_commands_without_model(agent, io):
    inbox_dir, out = io
    seed(agent, ("pagar luz", "2026-12-05T09:00", "none"), ("basura", "2026-12-07T08:00", "weekly"))
    llm = FakeLLM([])
    say(inbox_dir, "/list")
    remi_inbox.run(agent, FileInbox(inbox_dir), llm, out, "me", NOW)
    assert "1. pagar luz" in last(out) and "cada semana" in last(out)
    say(inbox_dir, "/done 1")
    remi_inbox.run(agent, FileInbox(inbox_dir), llm, out, "me", NOW)
    assert "Hecho: pagar luz" in last(out)
    say(inbox_dir, "/cancel 2")
    remi_inbox.run(agent, FileInbox(inbox_dir), llm, out, "me", NOW)
    assert "Borrado: basura" in last(out)
    say(inbox_dir, "/done 99")
    remi_inbox.run(agent, FileInbox(inbox_dir), llm, out, "me", NOW)
    assert "No encuentro el recordatorio 99" in last(out)
    say(inbox_dir, "/help")
    remi_inbox.run(agent, FileInbox(inbox_dir), llm, out, "me", NOW)
    assert "/list" in last(out)
    assert llm.calls == []
    assert [r["state"] for r in store(agent).load()["items"]] == ["done", "cancelled"]


def test_done_on_repeating_keeps_it(agent, io):
    inbox_dir, out = io
    seed(agent, ("gym", "2026-12-01T07:00", "daily"))
    say(inbox_dir, "/done 1")
    remi_inbox.run(agent, FileInbox(inbox_dir), FakeLLM([]), out, "me", NOW)
    assert "próximo" in last(out)
    assert store(agent).load()["items"][0]["state"] == "pending"


def test_natural_language_add(agent, io):
    inbox_dir, out = io
    llm = FakeLLM([{"text": "pagar la luz", "due": "2026-12-05T09:00", "reply": "Te recuerdo pagar la luz el 5 a las 9"}])
    say(inbox_dir, "recuérdame pagar la luz el 5 a las 9")
    rep = remi_inbox.run(agent, FileInbox(inbox_dir), llm, out, "me", NOW)
    assert rep["added"] == 1
    assert last(out) == "✅ Te recuerdo pagar la luz el 5 a las 9 (id 1)"
    [r] = store(agent).load()["items"]
    assert r["due"] == "2026-12-05T09:00" and r["repeat"] == "none" and r["day"] == 5
    system, prompt = llm.calls[0]
    assert "2026-12-01T10:00" in system and "America/Bogota" in system and prompt.startswith("recuérdame")


def test_due_with_timezone_offset_is_converted(agent, io):
    inbox_dir, out = io
    llm = FakeLLM([{"text": "llamar", "due": "2026-12-01T17:00:00+00:00", "reply": "ok"}])
    say(inbox_dir, "a las 12 llamar")
    remi_inbox.run(agent, FileInbox(inbox_dir), llm, out, "me", NOW)
    assert store(agent).load()["items"][0]["due"] == "2026-12-01T12:00"  # UTC-5


@pytest.mark.parametrize("answer", [
    {"due": "2026-11-30T09:00", "text": "ayer"},     # past
    {"due": "el viernes", "text": "algo"},            # unreadable
    {"due": "2026-12-01T10:00", "text": "ya"},        # exactly now
])
def test_bad_date_asks_again(agent, io, answer):
    inbox_dir, out = io
    say(inbox_dir, "algo")
    rep = remi_inbox.run(agent, FileInbox(inbox_dir), FakeLLM([answer]), out, "me", NOW)
    assert rep["added"] == 0 and "fecha" in last(out)
    assert store(agent).load()["items"] == []


def test_unclear_and_model_error(agent, io):
    inbox_dir, out = io
    say(inbox_dir, "hola")
    remi_inbox.run(agent, FileInbox(inbox_dir), FakeLLM([{"action": "unclear"}]), out, "me", NOW)
    assert "No entendí" in last(out)
    say(inbox_dir, "mañana gym")
    rep = remi_inbox.run(agent, FileInbox(inbox_dir), FakeLLM([LLMError("down")]), out, "me", NOW)
    assert rep["errors"] == 1 and "inténtalo" in last(out)


def test_inbox_switches_and_dry_run(agent, io):
    inbox_dir, out = io
    say(inbox_dir, "mañana gym")
    (agent.state / "inbox-off").touch()
    assert remi_inbox.run(agent, FileInbox(inbox_dir), FakeLLM([]), out, "me", NOW)["messages"] == 0
    (agent.state / "inbox-off").unlink()
    (agent.state / "dry-run").touch()
    llm = FakeLLM([{"text": "gym", "due": "2026-12-02T07:00", "reply": "ok"}])
    remi_inbox.run(agent, FileInbox(inbox_dir), llm, out, "me", NOW)
    assert store(agent).load()["items"] == []
    assert len(FileInbox(inbox_dir).fetch()) == 1  # not acknowledged in dry run


def test_due_sends_and_reschedules(agent, io):
    _, out = io
    seed(agent,
         ("one-off", "2026-12-01T09:55", "none"),
         ("daily", "2026-12-01T09:58", "daily"),
         ("later", "2026-12-01T11:00", "none"))
    rep = remi_due.run(agent, out, "me", NOW)
    assert rep == {"sent": 2, "late": 0, "nudged": 0}
    assert [m["text"] for m in out.sent()] == ["⏰ one-off", "⏰ daily"]
    items = store(agent).load()["items"]
    assert items[0]["state"] == "sent"
    assert items[1]["due"] == "2026-12-02T09:58" and items[1]["state"] == "pending"
    assert items[2]["state"] == "pending"
    assert remi_due.run(agent, out, "me", NOW)["sent"] == 0  # nothing twice


def test_late_once_no_burst(agent, io):
    _, out = io
    seed(agent, ("basura", "2026-11-17T08:00", "weekly"))  # server off for two weeks
    rep = remi_due.run(agent, out, "me", NOW)
    assert rep["late"] == 1 and len(out.sent()) == 1 and "tarde" in last(out)
    assert store(agent).load()["items"][0]["due"] == "2026-12-08T08:00"
    assert remi_due.run(agent, out, "me", NOW)["sent"] == 0


def test_repeat_rules():
    d = datetime(2026, 1, 31, 9, 0)
    assert rs.step(d, "monthly", 31) == datetime(2026, 2, 28, 9, 0)
    assert rs.step(datetime(2026, 2, 28, 9, 0), "monthly", 31) == datetime(2026, 3, 31, 9, 0)
    assert rs.step(datetime(2026, 12, 31, 9, 0), "monthly", 31) == datetime(2027, 1, 31, 9, 0)
    assert rs.step(datetime(2026, 12, 4, 8, 0), "weekdays", 4) == datetime(2026, 12, 7, 8, 0)  # Fri -> Mon
    assert rs.step(datetime(2026, 12, 1, 8, 0), "weekly", 1) == datetime(2026, 12, 8, 8, 0)
    assert rs.next_after("2026-11-30T08:00", "daily", 30, datetime(2026, 12, 1, 10, 0)) == "2026-12-02T08:00"


def test_nudge_once(agent, io):
    _, out = io
    agent.config["remi"]["nudge_after_min"] = 30
    seed(agent, ("pastilla", "2026-12-01T09:59", "none"))
    remi_due.run(agent, out, "me", NOW)
    remi_due.run(agent, out, "me", datetime(2026, 12, 1, 10, 20, tzinfo=BOG))
    assert len(out.sent()) == 1
    rep = remi_due.run(agent, out, "me", datetime(2026, 12, 1, 10, 31, tzinfo=BOG))
    assert rep["nudged"] == 1 and "/done 1" in last(out)
    assert remi_due.run(agent, out, "me", datetime(2026, 12, 1, 11, 31, tzinfo=BOG))["nudged"] == 0


def test_due_switches_and_dry_run(agent, io):
    _, out = io
    seed(agent, ("x", "2026-12-01T09:59", "none"))
    (agent.state / "due-off").touch()
    assert remi_due.run(agent, out, "me", NOW)["sent"] == 0
    (agent.state / "due-off").unlink()
    (agent.state / "stop-all").touch()
    assert remi_due.run(agent, out, "me", NOW)["sent"] == 0
    (agent.state / "stop-all").unlink()
    (agent.state / "dry-run").touch()
    assert remi_due.run(agent, out, "me", NOW)["sent"] == 1
    assert store(agent).load()["items"][0]["state"] == "pending"  # nothing saved


def test_now_in_utc_is_read_in_owner_timezone(agent, io):
    _, out = io
    seed(agent, ("x", "2026-12-01T09:59", "none"))
    utc_now = datetime(2026, 12, 1, 15, 0, tzinfo=ZoneInfo("UTC"))  # = 10:00 Bogotá
    assert remi_due.run(agent, out, "me", utc_now)["late"] == 0


def test_agenda(agent, io):
    _, out = io
    seed(agent, ("gym", "2026-12-01T18:00", "daily"), ("luz", "2026-12-05T09:00", "none"))
    text = remi_agenda.run(agent, out, "me", NOW)
    assert "18:00 gym" in text and "luz" not in text
    (agent.state / "agenda-off").touch()
    assert remi_agenda.run(agent, out, "me", NOW) is None
    (agent.state / "agenda-off").unlink()
    store(agent).save(rs.default())
    assert remi_agenda.build(agent, NOW).startswith("🗓️ Hoy no")
