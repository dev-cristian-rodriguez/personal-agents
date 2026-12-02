"""agentkit: the reusable parts of Jerry's design, for small personal agents.

- switches   kill switches and dry-run (state/<name>-off, state/stop-all, state/dry-run)
- store      atomic JSON state, edit lock, single-run lock for timers
- messages   Message, Inbox/Outbox protocols, file adapters, Throttle
- telegram   Telegram bot as inbox + outbox (your personal channel)
- llm        one structured JSON call to Claude (Anthropic SDK)
- jobs       Claude Code jobs in their own folder with TASK.md / PROGRESS.md / DELIVERY.json
- config     agent folder, config.toml and .env loading
"""
from .config import Agent, load_env
from .jobs import Jobs
from .llm import LLM, LLMError, Refused, strict
from .messages import DryRunOutbox, FileInbox, FileOutbox, Message, Throttle
from .store import JsonStore, single_run
from .switches import Switches

__all__ = ["Agent", "load_env", "Jobs", "LLM", "LLMError", "Refused", "strict", "DryRunOutbox", "FileInbox",
           "FileOutbox", "Message", "Throttle", "JsonStore", "single_run", "Switches"]
