"""Small JSON state files with atomic writes and an exclusive lock (a restart never leaves half a file)."""
import fcntl
import json
import os
from contextlib import contextmanager
from pathlib import Path


class JsonStore:
    def __init__(self, path, default=None):
        self.path = Path(path)
        self.default = {} if default is None else default

    def load(self):
        try:
            return json.loads(self.path.read_text())
        except (FileNotFoundError, json.JSONDecodeError):
            return json.loads(json.dumps(self.default))

    def save(self, data) -> None:
        self.path.parent.mkdir(parents=True, exist_ok=True)
        tmp = self.path.with_suffix(self.path.suffix + ".tmp")
        tmp.write_text(json.dumps(data, ensure_ascii=False, indent=1))
        os.replace(tmp, self.path)

    @contextmanager
    def edit(self):
        """with store.edit() as data: ... -> saved on exit, one writer at a time."""
        self.path.parent.mkdir(parents=True, exist_ok=True)
        with open(self.path.with_suffix(self.path.suffix + ".lock"), "w") as lock:
            fcntl.flock(lock, fcntl.LOCK_EX)
            data = self.load()
            yield data
            self.save(data)


@contextmanager
def single_run(lock_path):
    """Skip this run if another one of the same pass is still going (timers can overlap)."""
    lock_path = Path(lock_path)
    lock_path.parent.mkdir(parents=True, exist_ok=True)
    with open(lock_path, "w") as f:
        try:
            fcntl.flock(f, fcntl.LOCK_EX | fcntl.LOCK_NB)
        except BlockingIOError:
            yield False
            return
        yield True
