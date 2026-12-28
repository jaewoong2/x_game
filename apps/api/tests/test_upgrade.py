"""기존 저장이 있는 실제 v001 스키마에서 마이그레이션한다."""
from unittest import TestCase
from uuid import uuid4
from alembic import command
from alembic.config import Config

from app import play
from app.db import engine_for, runs, upgrade
from app.publication import publish, read_draft
from app.settings import API, SEED


class Upgrade(TestCase):
    def test_legacy_run_stays_on_legacy_rules(self):
        db = engine_for("sqlite:///:memory:")
        self.addCleanup(db.dispose)
        cfg = Config()
        cfg.set_main_option("script_location", str(API / "migrations").replace("%", "%%"))
        with db.begin() as conn:
            cfg.attributes["connection"] = conn
            command.upgrade(cfg, "v001_local")
        draft = read_draft(SEED)
        version = publish(db, draft)
        run_id, token, key = str(uuid4()), str(uuid4()), str(uuid4())
        with db.begin() as conn:
            conn.execute(runs.insert().values(
                run_id=run_id, case_id=draft["id"], version=version, start_hash=play._digest(key),
                salt="test", token_hash=play._digest(token), seq=0, history=[draft["start"]]))
        upgrade(db)
        state = play.read(db, run_id, token)
        self.assertIsNone(state["investigation"])
        for _ in range(5):
            state = play.choose(db, run_id, token, state["choices"][0]["id"], uuid4(), state["seq"])
        self.assertTrue(state["missions"])
        self.assertIsNone(state["investigation"])
        with self.assertRaises(play.PlayError) as error:
            play.prove(db, run_id, token, state["missions"][0]["id"], ["a"], uuid4(), state["seq"])
        self.assertEqual(error.exception.status, 422)
        self.assertEqual(play.read(db, run_id, token), state)
        self.assertIsNotNone(play.start(db, draft["id"], uuid4())["state"]["investigation"])
