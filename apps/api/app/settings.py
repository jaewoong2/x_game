"""Local defaults only. No player route serves files outside web/."""
import os
from pathlib import Path
from dotenv import load_dotenv

API = Path(__file__).resolve().parents[1]
ROOT = API.parents[1]
SEED = ROOT / "content/cases/case01.json"
LOCAL = ROOT / ".local"
load_dotenv(ROOT / ".env", encoding="utf-8-sig")


def database_url():
    return os.getenv("DATABASE_URL") or f"sqlite:///{(LOCAL / 'deadfeed.db').as_posix()}"


def origins():
    default = "http://localhost:8081,http://127.0.0.1:8081"
    return [x.strip() for x in os.getenv("WEB_ORIGINS", default).split(",") if x.strip()]
