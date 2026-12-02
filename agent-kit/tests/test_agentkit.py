import json
import os
import subprocess
from types import SimpleNamespace

import pytest

from agentkit import LLM, FileInbox, FileOutbox, Jobs, JsonStore, Refused, Switches, Throttle, single_run, strict
from agentkit.config import Agent


def test_switches(tmp_path):
    s = Switches(tmp_path)
    assert not s.is_off("mail")
    s.turn_off("mail", "testing")
    assert s.is_off("mail") and not s.is_off("alerts")
    (tmp_path / "stop-all").touch()
    assert s.is_off("alerts")
    s.turn_on("mail")
    assert not (tmp_path / "mail-off").exists()
    assert not s.dry_run
    (tmp_path / "dry-run").touch()
    assert s.dry_run


def test_store_and_single_run(tmp_path):
    st = JsonStore(tmp_path / "x.json", {"n": 0})
    with st.edit() as d:
        d["n"] += 1
    assert st.load() == {"n": 1}
    (tmp_path / "x.json").write_text("{broken")
    assert st.load() == {"n": 0}
    with single_run(tmp_path / "pass.lock") as first:
        with single_run(tmp_path / "pass.lock") as second:
            assert first and not second


def test_file_inbox_outbox(tmp_path):
    FileInbox.drop(tmp_path / "in", id="m1", sender="me", text="hola")
    inbox = FileInbox(tmp_path / "in")
    [m] = inbox.fetch()
    assert m.text == "hola" and m.chat == "me"
    inbox.ack(m)
    assert inbox.fetch() == []
    out = FileOutbox(tmp_path / "out")
    out.send("me", "reply", reply_to="m1")
    assert out.sent()[0]["text"] == "reply"


def test_throttle(tmp_path):
    t = Throttle(JsonStore(tmp_path / "t.json"), gap_s=(100, 100), per_chat_hour=2)
    assert t.can_send("a", now=1000)
    t.record("a", now=1000)
    assert not t.can_send("a", now=1050)
    assert t.can_send("a", now=1101)
    t.record("a", now=1101)
    assert not t.can_send("a", now=1300)      # 2 per hour
    assert t.can_send("b", now=1300)


class FakeClient:
    def __init__(self, text, stop="end_turn"):
        self.calls = []
        self.beta = SimpleNamespace(messages=SimpleNamespace(create=self._create))
        self.text, self.stop = text, stop

    def _create(self, **kw):
        self.calls.append(kw)
        return SimpleNamespace(stop_reason=self.stop, stop_details=None,
                               content=[SimpleNamespace(type="text", text=self.text)])


def test_llm_json_and_refusal():
    c = FakeClient('{"kind": "urgent"}')
    llm = LLM(client=c)
    assert llm.json("sys", "mail", strict({"kind": {"type": "string"}})) == {"kind": "urgent"}
    call = c.calls[0]
    assert call["model"] == "claude-opus-5-5" and call["output_config"]["format"]["type"] == "json_schema"
    assert call["system"][0]["cache_control"] == {"type": "ephemeral"}
    with pytest.raises(Refused):
        LLM(client=FakeClient("", stop="refusal")).json("s", "p", strict({}))


def fake_claude(write):
    def runner(cmd, input, cwd, **kw):
        write(cwd)
        return subprocess.CompletedProcess(cmd, 0, stdout=json.dumps({"result": "ok", "total_cost_usd": 0.01}),
                                           stderr="")
    return runner


def test_job_delivery_filters_files(tmp_path):
    secret = tmp_path / "secret.txt"
    secret.write_text("x")

    def write(cwd):
        (cwd / "report.md").write_text("# hi")
        os.symlink(secret, cwd / "link.txt")
        (cwd / "DELIVERY.json").write_text(json.dumps(
            {"text": " done ", "files": ["report.md", "link.txt", "../secret.txt", "missing.pdf"]}))

    jobs = Jobs(tmp_path / "jobs", runner=fake_claude(write))
    d = jobs.create("Test", "do it")
    out = jobs.run(d)
    assert out["text"] == "done"
    assert [f.name for f in out["files"]] == ["report.md"]
    assert json.loads((d / "status.json").read_text())["state"] == "done"


def test_job_fails_without_delivery(tmp_path):
    jobs = Jobs(tmp_path / "jobs", attempts=2, runner=fake_claude(lambda cwd: None))
    d = jobs.create("Test", "do it")
    assert jobs.run(d) is None
    st = json.loads((d / "status.json").read_text())
    assert st["state"] == "failed" and len(st["attempts"]) == 2


def test_agent_config(tmp_path, monkeypatch):
    (tmp_path / "config.toml").write_text('[mail]\nfolder = "INBOX"\n')
    (tmp_path / ".env").write_text("SECRET_X=abc\n")
    monkeypatch.delenv("AGENT_HOME", raising=False)
    a = Agent(tmp_path)
    assert a.get("mail.folder") == "INBOX" and a.get("mail.nope", 5) == 5
    assert a.secret("SECRET_X") == "abc"
    with pytest.raises(KeyError):
        a.secret("NOPE")


def test_telegram_only_ack_marks_read(tmp_path):
    from agentkit.telegram import Telegram
    tg = Telegram("t", "42", JsonStore(tmp_path / "tg.json"))
    updates = [{"update_id": 5, "message": {"chat": {"id": 7}, "text": "stranger"}},
               {"update_id": 6, "message": {"chat": {"id": 42}, "text": "hola"}},
               {"update_id": 7, "message": {"chat": {"id": 42}, "text": "otra"}}]
    calls = []
    tg._call = lambda method, params: calls.append(params) or [u for u in updates if u["update_id"] >= params["offset"]]
    first = tg.fetch()
    assert [m.text for m in first] == ["hola", "otra"]
    assert JsonStore(tmp_path / "tg.json").load()["offset"] == 6      # the stranger is skipped, nothing read yet
    assert [m.text for m in tg.fetch()] == ["hola", "otra"]           # dry run / crash: same messages again
    tg.ack(first[0])
    assert [m.text for m in tg.fetch()] == ["otra"]
    with pytest.raises(ValueError):
        tg.send(chat="999", text="x")                                  # never writes to another chat


def test_file_outbox_keeps_order(tmp_path):
    box = FileOutbox(tmp_path / "o")
    for i in range(50):
        box.send("me", str(i))
    assert [m["text"] for m in box.sent()] == [str(i) for i in range(50)]
