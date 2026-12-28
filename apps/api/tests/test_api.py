"""Run against SQLite or an isolated random schema on a disposable PostgreSQL database."""
from collections import deque
from concurrent.futures import ThreadPoolExecutor
from copy import deepcopy
import os
from pathlib import Path
from tempfile import TemporaryDirectory
from unittest import TestCase
from uuid import uuid4

from alembic.autogenerate import compare_metadata
from alembic.migration import MigrationContext
from fastapi.testclient import TestClient
import sqlalchemy as sa
from app.db import engine_for, meta
from app.content import load_case, CaseError
from app.main import create_app
from app.publication import bootstrap, list_cases, publish, read_draft, switch
from app.settings import SEED

V1 = "/api/v1"


def fresh():
    return str(uuid4())


class Preview(TestCase):
    def setUp(self):
        tmp = TemporaryDirectory()
        self.addCleanup(tmp.cleanup)
        self.draft = read_draft(SEED)
        pg_url = os.environ.get("DEADFEED_TEST_POSTGRES")
        if pg_url:
            assert pg_url.startswith(("postgresql+psycopg://", "postgresql://"))
            schema = "test_" + uuid4().hex
            root = engine_for(pg_url)
            self.addCleanup(root.dispose)
            with root.begin() as conn:
                conn.execute(sa.schema.CreateSchema(schema))
            def drop_test_schema():
                with root.begin() as conn:
                    conn.execute(sa.schema.DropSchema(schema, cascade=True))
            self.addCleanup(drop_test_schema)
            self.db = engine_for(pg_url)
            @sa.event.listens_for(self.db, "connect")
            def scope(dbapi, _):
                dbapi.execute(f"SET search_path TO {schema}")
                dbapi.commit()
        else:
            self.db = engine_for(f"sqlite:///{Path(tmp.name).as_posix()}/test.db")
        self.addCleanup(self.db.dispose)
        self.client = self.enterContext(TestClient(create_app(self.db)))
        self.start_body = {"case_id": "case01", "request_id": fresh()}
        self.started = self.start()
        self.state = self.started["state"]
        self.path = V1 + "/runs/" + self.state["run_id"]
        self.auth = {"Authorization": "Bearer " + self.started["token"]}

    def start(self, body=None):
        reply = self.client.post(V1 + "/runs", json=body or self.start_body)
        self.assertEqual(reply.status_code, 200, reply.text)
        return reply.json()

    def click(self, body):
        return self.client.post(self.path + "/choices", headers=self.auth, json=body)

    def action(self, state):
        return {"request_id": fresh(), "expected_seq": state["seq"],
                "choice_id": state["choices"][0]["id"]}

    def test_start_retry_and_replay_after_two_choices(self):
        first = self.action(self.state)
        result = self.click(first).json()
        self.assertTrue(result["posts"])
        self.assertEqual(self.click(self.action(result)).json()["seq"], 2)
        self.assertEqual(self.click(first).json(), result)
        self.assertEqual(self.start(), self.started)
        self.assertEqual(self.client.get(self.path, headers=self.auth).json()["seq"], 2)
        self.assertEqual(self.click({**first, "expected_seq": 1}).status_code, 409)
        self.assertEqual(self.click({**first, "request_id": fresh()}).status_code, 409)

    def test_old_receipt_keeps_dm_locked_after_revisit_and_release_switch(self):
        # Only this test draft has a shortcut to the DM before its attachment.
        draft = deepcopy(self.draft)
        dm = next(d for d in draft["dms"] if d["id"] == "dm_clock")
        for key, src, dst in (("early", draft["start"], dm["scene"]),
                              ("back", dm["scene"], "sc_clock_inquiry")):
            draft["choices"].append({"id": key, "module": dm["module"], "from": src, "to": dst,
                                     "label": key, "action": "navigate", "order": 0})
        self.assertEqual(publish(self.db, draft), 2)
        started = self.start({**self.start_body, "request_id": fresh()})
        state = started["state"]
        path = V1 + "/runs/" + state["run_id"]
        auth = {"Authorization": "Bearer " + started["token"]}

        def choose(body):
            response = self.client.post(path + "/choices", headers=auth, json=body)
            self.assertEqual(response.status_code, 200)
            return response.json()

        first = self.action(state)
        denied = choose(first)
        self.assertEqual(denied["dms"][0]["reply"], dm["fallback"])
        self.assertEqual(denied["notes"], [])
        switch(self.db, "case01", 1)
        inquiry = choose(self.action(denied))
        label = next(c["label"] for c in draft["choices"] if c["id"] == "s10_ask_doy")
        option = next(c for c in inquiry["choices"] if c["label"] == label)
        revisit = choose({**self.action(inquiry), "choice_id": option["id"]})
        self.assertEqual(revisit["dms"][0]["reply"], dm["reply"])
        self.assertEqual(len(revisit["notes"]), len(inquiry["notes"]) + 1)
        self.assertEqual(choose(first), denied)
        self.assertEqual(self.client.get(path, headers=auth).json(), revisit)
        self.assertEqual(revisit["version"], 2)

    def test_racing_choices(self):
        body = self.action(self.state)
        with ThreadPoolExecutor(2) as pool:
            results = list(pool.map(self.click, [body, {**body, "request_id": fresh()}]))
        self.assertEqual(sorted(r.status_code for r in results), [200, 409])
        self.assertEqual(self.client.get(self.path, headers=self.auth).json()["seq"], 1)

    def test_unauthorized_and_injected_targets(self):
        self.assertIn(self.client.get(self.path).status_code, {401,403})
        self.assertEqual(self.client.get(self.path, headers={"Authorization":"Bearer other"}).status_code, 404)
        self.assertEqual(self.click({**self.action(self.state), "to":"sc_feed"}).status_code, 422)
        self.assertEqual(self.click({**self.action(self.state), "choice_id":"s01_open"}).status_code, 422)
        other = self.start({**self.start_body, "request_id":fresh()})["state"]
        self.assertEqual(self.click(self.action(other)).status_code, 422)
        self.assertEqual(self.client.get(self.path, headers=self.auth).json()["seq"], 0)

    def test_validation_errors_do_not_echo_credentials_or_unknown_fields(self):
        key = fresh()
        marker = "synthetic-private-value"
        for response in (
            self.client.post(V1 + "/runs", json={"request_id": key}),
            self.client.post(V1 + "/runs", json={"case_id": marker + "!", "request_id": key}),
            self.click({**self.action(self.state), marker: self.started["token"]}),
            self.client.get(V1 + "/runs/" + marker, headers=self.auth),
        ):
            self.assertEqual(response.status_code, 422)
            for sensitive in (marker, key, self.started["token"]):
                self.assertFalse(sensitive in response.text, "검증 실패 응답에 요청 값이 포함됐습니다.")
            self.assertEqual(set(response.json()["detail"][0]), {"loc", "type", "msg"})
            self.assertEqual(response.headers["cache-control"], "no-store")
        self.assertEqual(self.client.get(self.path, headers=self.auth).json(), self.state)

    def test_web_root_and_public_boundary(self):
        for path in ["/", "/app.js", "/style.css", "/openapi.json", V1 + "/health"]:
            self.assertEqual(self.client.get(path).status_code, 200)
        for path in ["/.env", "/studio", "/content/cases/case01.json", "/app/main.py", "/.local/deadfeed.db"]:
            self.assertEqual(self.client.get(path).status_code, 404)
        self.assertEqual(set(self.client.get(V1 + "/cases").json()[0]), {"case_id","title","description","version"})
        self.assertEqual(set(self.state["choices"][0]), {"id", "label"})
        self.assertNotIn(self.draft["start"], str(self.state))
        for key in ["people","secret","origin","answer","writer","to","history","token"]:
            self.assertNotIn(key, self.state)
        self.assertEqual(self.state["notes"], [])

    def test_versions_switch_hide_and_resume(self):
        edit = deepcopy(self.draft)
        edit["scenes"][0]["title"] = "수정한 첫 화면"
        self.assertEqual(publish(self.db, edit), 2)
        self.assertEqual(publish(self.db, edit), 2)
        self.assertEqual(len(list_cases(self.db, full=True)), 2)
        another = self.start({**self.start_body, "request_id":fresh()})["state"]
        self.assertEqual(another["scene"]["title"], "수정한 첫 화면")
        self.assertEqual(self.client.get(self.path, headers=self.auth).json(), self.state)
        switch(self.db, "case01")
        bootstrap(self.db)
        self.assertEqual(list_cases(self.db), [])
        self.assertEqual(self.client.post(V1+"/runs", json={**self.start_body, "request_id":fresh()}).status_code,404)
        self.assertEqual(self.click(self.action(self.state)).json()["version"], 1)
        switch(self.db, "case01", 1)
        self.assertEqual(list_cases(self.db)[0]["version"], 1)
        with self.assertRaises(CaseError):
            switch(self.db, "case01", 99)
        self.assertEqual(list_cases(self.db)[0]["version"], 1)

    def test_second_case_and_rejected_change(self):
        new = deepcopy(self.draft)
        new.update(id="case_lab", title="두 번째 작품")
        new["modules"][-1]["enabled"] = False
        self.assertEqual(publish(self.db, new), 1)
        self.assertEqual(len(list_cases(self.db)), 2)
        self.assertEqual(self.start({"case_id":"case_lab","request_id":fresh()})["state"]["title"], new["title"])
        new["choices"][0]["to"] = "deleted"
        with self.assertRaises(CaseError):
            publish(self.db, new)
        self.assertEqual(len(list_cases(self.db, full=True)), 2)

    def test_migration_matches_model(self):
        with self.db.connect() as conn:
            self.assertEqual(compare_metadata(MigrationContext.configure(conn), meta), [])

    def test_empty_studio_template_with_and_without_optional_branch(self):
        template = read_draft(SEED.parents[1] / "templates/case_lab.json")
        publish(self.db, template)
        old = self.start({"case_id":"case_lab", "request_id":fresh()})
        self.assertEqual(len(old["state"]["choices"]), 2)
        template["modules"][1]["enabled"] = False
        self.assertEqual(publish(self.db, template), 2)
        new = self.start({"case_id":"case_lab", "request_id":fresh()})
        self.assertEqual(len(new["state"]["choices"]), 1)
        previous = self.client.get(V1+"/runs/"+old["state"]["run_id"],
                                   headers={"Authorization":"Bearer "+old["token"]})
        self.assertEqual(previous.json(), old["state"])

    def test_paths_to_every_ending(self):
        case = load_case(self.draft)
        paths = {case["start"]: []}
        visit = deque(paths)
        while visit:
            here = visit.popleft()
            options = sorted([c for c in case["choices"] if c["from"] == here], key=lambda c: c["order"])
            for ix, c in enumerate(options):
                if c["to"] not in paths:
                    paths[c["to"]] = paths[here] + [(ix,c["label"])]
                    visit.append(c["to"])
        endings = [s for s in case["scenes"] if s["kind"] == "ending"]
        self.assertEqual(len(endings), 2)
        for scene in endings:
            start = self.start({"case_id":"case01","request_id":fresh()})
            state = start["state"]
            for ix, label in paths[scene["id"]]:
                edge = state["choices"][ix]
                self.assertEqual(edge["label"], label)
                response = self.client.post(V1 + "/runs/" + state["run_id"] + "/choices",
                    headers={"Authorization":"Bearer "+start["token"]},
                    json={"request_id":fresh(), "choice_id":edge["id"], "expected_seq":state["seq"]})
                self.assertEqual(response.status_code, 200)
                state = response.json()
            self.assertEqual(state["scene"]["title"], scene["title"])
            self.assertEqual(state["scene"]["kind"], "ending")
            self.assertEqual(state["choices"], [])
            self.assertTrue(state["notes"])

    def test_proof_is_optional_private_and_replayable(self):
        state = self.state
        for _ in range(5):
            last = self.action(state)
            state = self.click(last).json()
        info = state["investigation"]
        challenge, = info["challenges"]
        self.assertEqual(set(challenge), {"id", "title", "question", "count"})
        self.assertEqual(challenge["count"], 2)
        self.assertNotIn(self.draft["missions"][0]["answer"], str(state))
        self.assertEqual(challenge["id"], state["missions"][0]["id"])
        notes = {n["title"]: n["id"] for n in state["notes"]}
        mission = self.draft["missions"][0]
        ids = [notes[n["title"]] for n in self.draft["clues"]
               if n["title"] in notes and any(n["id"] in s["options"] for s in mission["slots"])]
        wrong = [key for key in notes.values() if key not in ids]
        body = dict(request_id=fresh(), expected_seq=state["seq"], mission_id=challenge["id"], note_ids=ids)

        def prove(**changes):
            return self.client.post(self.path + "/proofs", headers=self.auth, json={**body, **changes})

        self.assertIn(self.client.post(self.path + "/proofs", json=body).status_code, (401, 403))
        self.assertEqual(prove(mission_id=mission["id"]).status_code, 422)
        self.assertEqual(prove(note_ids=[ids[0], ids[0]]).status_code, 422)
        self.assertEqual(prove(note_ids=[ids[0], "not_held"]).status_code, 422)
        self.assertEqual(prove(note_ids=[ids[0], wrong[0]]).status_code, 400)
        self.assertEqual(self.client.get(self.path, headers=self.auth).json(), state)
        award = prove().json()
        self.assertEqual(award["scene"], state["scene"])
        self.assertEqual(award["seq"], state["seq"] + 1)
        self.assertEqual(award["investigation"], dict(earned=mission["title"], solved=[mission["title"]],
                                                      new_notes=0, challenges=[]))
        self.assertEqual(self.click(last).json(), state)
        self.assertEqual(prove(note_ids=wrong).status_code, 409)
        self.assertEqual(self.click({**self.action(state), "request_id": body["request_id"]}).status_code, 409)
        self.assertEqual(prove(request_id=fresh(), expected_seq=award["seq"]).status_code, 422)
        after = self.click(self.action(award)).json()
        self.assertEqual(after["investigation"]["solved"], [mission["title"]])
        self.assertEqual(prove(note_ids=ids[::-1]).json(), award)
        self.assertEqual(self.client.get(self.path, headers=self.auth).json(), after)

    def test_challenge_waits_for_later_dm(self):
        state = self.click(self.action(self.state)).json()
        for _ in range(2):
            state = self.click({**self.action(state), "choice_id": state["choices"][1]["id"]}).json()
            if state["missions"]:
                self.assertFalse(state["investigation"]["challenges"])
                mission = state["missions"][0]["id"]
        self.assertEqual(state["investigation"]["challenges"][0]["id"], mission)
        self.assertEqual(state["investigation"]["new_notes"], 1)
