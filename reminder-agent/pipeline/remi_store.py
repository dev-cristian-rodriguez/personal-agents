"""Reminders: storage, time handling and repeat rules, all in code (the model only parses the owner's sentence).

Times are kept as local wall-clock strings ("2026-12-05T09:00") in the configured timezone, so "every Monday at 8"
stays at 8 across daylight-saving changes. state/reminders.json:

    {"next_id": 4, "items": [{"id": "3", "text": "...", "due": "2026-12-05T09:00", "repeat": "none|daily|weekly|
      monthly|weekdays", "day": 5, "state": "pending|sent|done|cancelled", "sent_at": null, "nudged": false}]}
"""
import calendar
from datetime import datetime, timedelta
from zoneinfo import ZoneInfo

REPEATS = ["none", "daily", "weekly", "monthly", "weekdays"]
FMT = "%Y-%m-%dT%H:%M"

TEXTS = {
    "es": {
        "help": "Escríbeme lo que quieres recordar, por ejemplo:\n• recuérdame pagar la luz el 5 a las 9\n"
                "• cada lunes a las 8 sacar la basura\n• en 2 horas llamar a mamá\n\n"
                "Comandos: /list pendientes · /done <id> hecho · /cancel <id> borrar",
        "empty": "No tienes recordatorios pendientes.",
        "pending": "📋 Pendientes:",
        "added": "✅ {reply} (id {id})",
        "unclear": "No entendí bien. ¿Me lo dices con qué y cuándo? Ej: «mañana a las 7 ir al gym».",
        "bad_date": "No pude entender la fecha o ya pasó. ¿Me lo repites con día y hora?",
        "no_id": "No encuentro el recordatorio {id}. Mira /list.",
        "done": "👍 Hecho: {text}",
        "done_repeat": "👍 Listo. El próximo es {due}.",
        "cancelled": "🗑️ Borrado: {text}",
        "remind": "⏰ {text}",
        "late": "⏰ {text} (tarde: era para {due})",
        "nudge": "🔔 ¿Ya hiciste esto? {text}  (/done {id})",
        "agenda": "🗓️ Hoy:",
        "agenda_empty": "🗓️ Hoy no tienes recordatorios.",
        "error": "Ahora no pude procesarlo; inténtalo en un rato.",
        "repeat": {"none": "", "daily": " · cada día", "weekly": " · cada semana", "monthly": " · cada mes",
                   "weekdays": " · lun-vie"},
    },
    "en": {
        "help": "Tell me what to remember, e.g.:\n• remind me to pay the power bill on the 5th at 9\n"
                "• every Monday at 8 take out the trash\n• in 2 hours call mom\n\n"
                "Commands: /list pending · /done <id> done · /cancel <id> delete",
        "empty": "No pending reminders.",
        "pending": "📋 Pending:",
        "added": "✅ {reply} (id {id})",
        "unclear": "I didn't get that. What and when? E.g. \"tomorrow at 7 go to the gym\".",
        "bad_date": "I couldn't read the date, or it already passed. Can you say it again with day and time?",
        "no_id": "I can't find reminder {id}. See /list.",
        "done": "👍 Done: {text}",
        "done_repeat": "👍 Done. Next one is {due}.",
        "cancelled": "🗑️ Deleted: {text}",
        "remind": "⏰ {text}",
        "late": "⏰ {text} (late: it was for {due})",
        "nudge": "🔔 Did you do this? {text}  (/done {id})",
        "agenda": "🗓️ Today:",
        "agenda_empty": "🗓️ Nothing for today.",
        "error": "I couldn't process that right now; try again in a while.",
        "repeat": {"none": "", "daily": " · daily", "weekly": " · weekly", "monthly": " · monthly",
                   "weekdays": " · Mon-Fri"},
    },
}


def texts(agent) -> dict:
    return TEXTS.get(agent.get("remi.ui_language", "es"), TEXTS["es"])


def tz(agent) -> ZoneInfo:
    return ZoneInfo(agent.get("remi.timezone", "America/Bogota"))


def local_now(agent, now: datetime | None = None) -> datetime:
    """Aware datetime in the owner's timezone."""
    return (now or datetime.now(tz(agent))).astimezone(tz(agent))


def parse_due(value: str, zone: ZoneInfo) -> datetime | None:
    """Model output -> naive local datetime (minute precision), or None if unreadable."""
    try:
        dt = datetime.fromisoformat(value.strip())
    except (ValueError, AttributeError):
        return None
    if dt.tzinfo is not None:
        dt = dt.astimezone(zone).replace(tzinfo=None)
    return dt.replace(second=0, microsecond=0)


def aware(due: str, zone: ZoneInfo) -> datetime:
    return datetime.strptime(due, FMT).replace(tzinfo=zone)


def step(due: datetime, repeat: str, day: int) -> datetime:
    """One occurrence after `due` (naive local). Monthly keeps the original day, clamped to the month's end."""
    if repeat == "daily":
        return due + timedelta(days=1)
    if repeat == "weekly":
        return due + timedelta(days=7)
    if repeat == "weekdays":
        nxt = due + timedelta(days=1)
        while nxt.weekday() >= 5:
            nxt += timedelta(days=1)
        return nxt
    if repeat == "monthly":
        y, m = (due.year + 1, 1) if due.month == 12 else (due.year, due.month + 1)
        return due.replace(year=y, month=m, day=min(day, calendar.monthrange(y, m)[1]))
    raise ValueError(f"not a repeating reminder: {repeat}")


def next_after(due: str, repeat: str, day: int, now_local_naive: datetime) -> str:
    """Next occurrence strictly after now: missed occurrences are skipped, never sent in a burst."""
    dt = datetime.strptime(due, FMT)
    while dt <= now_local_naive:
        dt = step(dt, repeat, day)
    return dt.strftime(FMT)


def pretty(due: str) -> str:
    return datetime.strptime(due, FMT).strftime("%a %d %b %H:%M")


def find(data: dict, rid: str) -> dict | None:
    return next((r for r in data["items"] if r["id"] == rid and r["state"] in ("pending", "sent")), None)


def add(data: dict, text: str, due: datetime, repeat: str) -> dict:
    rid = str(data.get("next_id", 1))
    data["next_id"] = int(rid) + 1
    r = {"id": rid, "text": text, "due": due.strftime(FMT), "repeat": repeat, "day": due.day, "state": "pending",
         "sent_at": None, "nudged": False}
    data["items"].append(r)
    return r


def pending(data: dict) -> list:
    return sorted((r for r in data["items"] if r["state"] == "pending"), key=lambda r: r["due"])


def default() -> dict:
    return {"next_id": 1, "items": []}
