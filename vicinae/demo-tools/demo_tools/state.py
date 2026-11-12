"""Small persisted state: the last directory a snap was saved to."""

import json
from pathlib import Path

STATE_FILE = Path.home() / ".config" / "demo-tools" / "state.json"
DEFAULT_SAVE_DIR = Path.home() / "Desktop"


def _load() -> dict:
    try:
        return json.loads(STATE_FILE.read_text())
    except (FileNotFoundError, json.JSONDecodeError):
        return {}


def last_save_dir() -> Path:
    saved = _load().get("last_save_dir")
    return Path(saved) if saved and Path(saved).is_dir() else DEFAULT_SAVE_DIR


def remember_save_dir(directory: Path) -> None:
    state = _load() | {"last_save_dir": str(directory)}
    STATE_FILE.parent.mkdir(parents=True, exist_ok=True)
    STATE_FILE.write_text(json.dumps(state, indent=2))
