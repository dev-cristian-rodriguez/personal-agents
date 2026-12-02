"""Telegram as the personal channel: the agents talk to you through your own bot.

Setup: talk to @BotFather -> /newbot -> copy the token. Send any message to your bot, then open
https://api.telegram.org/bot<TOKEN>/getUpdates to see your chat id. Put both in the agent's .env:
    TELEGRAM_BOT_TOKEN=...
    TELEGRAM_CHAT_ID=...        # only this chat is listened to and written to

Uses only the standard library (urllib). Messages from any other chat are ignored.
"""
import json
import urllib.parse
import urllib.request
from pathlib import Path

from .messages import Message

API = "https://api.telegram.org/bot{token}/{method}"
MAX_TEXT = 4000


class Telegram:
    def __init__(self, token: str, chat_id: str, offset_store=None, timeout=20):
        if not token or not chat_id:
            raise ValueError("TELEGRAM_BOT_TOKEN and TELEGRAM_CHAT_ID are required")
        self.token, self.chat_id, self.offsets, self.timeout = token, str(chat_id), offset_store, timeout

    def _call(self, method: str, params: dict) -> dict:
        data = urllib.parse.urlencode(params).encode()
        req = urllib.request.Request(API.format(token=self.token, method=method), data=data)
        with urllib.request.urlopen(req, timeout=self.timeout) as r:
            body = json.loads(r.read())
        if not body.get("ok"):
            raise RuntimeError(f"telegram {method}: {body.get('description')}")
        return body["result"]

    # Outbox
    def send(self, chat=None, text="", reply_to=None, files=()):
        chat = str(chat or self.chat_id)
        if chat != self.chat_id:  # personal agent: never writes to anyone else
            raise ValueError("refusing to write to a chat other than TELEGRAM_CHAT_ID")
        last = None
        for i in range(0, max(len(text), 1), MAX_TEXT):
            params = {"chat_id": chat, "text": text[i:i + MAX_TEXT] or "(empty)"}
            if reply_to and i == 0:
                params["reply_to_message_id"] = reply_to
            last = self._call("sendMessage", params)
        for f in files:
            self._send_file(chat, Path(f))
        return str(last["message_id"]) if last else ""

    def _send_file(self, chat: str, path: Path) -> None:
        boundary = "agentkit-boundary"
        body = (f"--{boundary}\r\nContent-Disposition: form-data; name=\"chat_id\"\r\n\r\n{chat}\r\n"
                f"--{boundary}\r\nContent-Disposition: form-data; name=\"document\"; filename=\"{path.name}\"\r\n"
                f"Content-Type: application/octet-stream\r\n\r\n").encode() + path.read_bytes() + \
            f"\r\n--{boundary}--\r\n".encode()
        req = urllib.request.Request(API.format(token=self.token, method="sendDocument"), data=body,
                                     headers={"Content-Type": f"multipart/form-data; boundary={boundary}"})
        with urllib.request.urlopen(req, timeout=120) as r:
            r.read()

    # Inbox
    def fetch(self) -> list[Message]:
        """Messages are only marked as read by ack(), so a dry run or a crash mid-pass sees them again. Updates that
        are ignored anyway (other chats, stickers...) before the first real message are skipped for good."""
        offset = (self.offsets.load().get("offset", 0) if self.offsets else 0)
        updates = self._call("getUpdates", {"offset": offset, "timeout": 0})
        out, skip_to = [], offset
        for u in updates:
            m = u.get("message") or {}
            if str(m.get("chat", {}).get("id")) == self.chat_id and m.get("text"):
                out.append(Message(id=str(u["update_id"]), channel="telegram", sender=self.chat_id,
                                   chat=self.chat_id, text=m["text"], ts=m.get("date", 0),
                                   name=m.get("from", {}).get("first_name", "")))
            elif not out:
                skip_to = u["update_id"] + 1
        if self.offsets and skip_to > offset:
            self._move_offset(skip_to)
        return out

    def ack(self, msg: Message) -> None:
        self._move_offset(int(msg.id) + 1)

    def _move_offset(self, to: int) -> None:
        if self.offsets:
            with self.offsets.edit() as d:
                d["offset"] = max(d.get("offset", 0), to)
