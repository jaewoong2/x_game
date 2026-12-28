"""Studio v2 import and per-run confidentiality tests. No database required."""
import copy
import json
import unittest
from collections import deque
from itertools import product
from pathlib import Path

from app.content import CaseError, load_case, project_state

SEED = Path(__file__).resolve().parents[3] / "content" / "cases" / "case01.json"


def row(case, kind, key):
    return next(x for x in case[kind] if x["id"] == key)


class ImportTests(unittest.TestCase):
    def setUp(self):
        self.raw = json.loads(SEED.read_text(encoding="utf-8"))

    def test_module_variants_are_self_contained(self):
        for clock, queue in product((True, False), repeat=2):
            with self.subTest(clock=clock, queue=queue):
                row(self.raw, "modules", "alt_clock_dm")["enabled"] = clock
                row(self.raw, "modules", "m_queue")["enabled"] = queue
                snapshot = copy.deepcopy(self.raw)
                playable = load_case(self.raw)
                self.assertEqual(self.raw, snapshot)
                self.assertEqual(playable, load_case(playable))
                self.assertEqual(len(playable["scenes"]), 27 + clock + 8 * queue)
                self.assertTrue(all(c["action"] != "preview_replay" for c in playable["choices"]))
                self.assertEqual(sum(m["kind"] == "side" for m in playable["missions"]), queue)
                options = row(playable, "missions", "m_clock")["slots"][2]["options"]
                self.assertEqual("src_clock_dm" in options, clock)
                self.assertIn("clock-r1", options)

    def test_reject_unknown_fields_invalid_id_or_wrong_shape(self):
        for change in (
            lambda c: c.update(script="evil"),
            lambda c: c.update(id="case 1"),
            lambda c: c.update(id="a" * 65),
            lambda c: c.update(start="sc_end_normal"),
            lambda c: c.update(title="\x00"),
            lambda c: c["scenes"].append(c["scenes"][0]),
            lambda c: c["choices"][0].update(order=True),
            lambda c: c["choices"][0].update(action="foreign"),
            lambda c: c["dms"][0].update(needs=[[]]),
            lambda c: c["people"][0].update(handle="missing_at"),
            lambda c: c["modules"][0].update(enabled=False),
            lambda c: c["missions"][0].update(slots=[{}]),
            lambda c: c["posts"][0].update(body="  "),
            lambda c: c["posts"][1].update(extra="unknown"),
            lambda c: c["clues"][0].update(sourceType="people"),
        ):
            broken = copy.deepcopy(self.raw)
            change(broken)
            with self.subTest(line=change.__code__.co_firstlineno), self.assertRaises(CaseError):
                load_case(broken)

    def test_dangling_links_cross_modules_and_cycles(self):
        for change in (
            lambda c: c["choices"][0].update(to="gone"),
            lambda c: c["choices"][0].update(to="sc_queue_start"),
            lambda c: c["posts"][0].update(writer="absent"),
            lambda c: c["posts"][0].update(parent="crew-signal"),
            lambda c: c["missions"][0].update(requires=["m_clock"]),
            lambda c: row(c, "dms", "dm_clock").update(needs=["src_clock_dm"]),
            lambda c: c["choices"][2].update(order=c["choices"][1]["order"]),
        ):
            broken = copy.deepcopy(self.raw)
            change(broken)
            with self.subTest(line=change.__code__.co_firstlineno), self.assertRaises(CaseError):
                load_case(broken)

    def test_unreachable_or_trapped_scenes(self):
        self.raw["scenes"].append({**self.raw["scenes"][0], "id": "lost"})
        with self.assertRaisesRegex(CaseError, "도달"):
            load_case(self.raw)
        self.raw["choices"].append({**self.raw["choices"][0], "id": "detour", "order": 500, "to": "lost"})
        with self.assertRaisesRegex(CaseError, "결말"):
            load_case(self.raw)
        self.raw["choices"].append({**self.raw["choices"][0], "id": "loop", "from": "lost", "to": "lost"})
        with self.assertRaisesRegex(CaseError, "결말"):
            load_case(self.raw)

    def test_independent_origins_and_alternate_matching(self):
        slots = self.raw["missions"][0]["slots"]
        slots[0]["options"] = ["lights-r1"]
        slots[1]["options"] = ["src_light_public"]
        with self.assertRaisesRegex(CaseError, "원출처"):
            load_case(self.raw)
        # A greedy check would wrongly reject the second slot.
        slots[0]["options"].append("last")
        load_case(self.raw)

    def test_optional_evidence_cannot_mask_a_repeated_origin(self):
        slots = row(self.raw, "missions", "m_photo")["slots"]
        slots[0]["options"] = ["lights-r1", "src_clock_dm"]
        slots[1]["options"] = ["src_light_public"]
        for enabled in (True, False):
            row(self.raw, "modules", "alt_clock_dm")["enabled"] = enabled
            with self.subTest(enabled=enabled), self.assertRaisesRegex(CaseError, "m_photo.*원출처"):
                load_case(self.raw)
        slots[0]["options"].append("last")
        load_case(self.raw)

    def test_side_mission_can_use_its_own_evidence_but_not_require_another_module(self):
        side = row(self.raw, "missions", "m_queue")
        side["slots"][-1]["options"] = ["show", "src_clock_dm"]
        row(self.raw, "modules", "m_queue")["enabled"] = False
        with self.assertRaisesRegex(CaseError, "m_queue.*원출처"):
            load_case(self.raw)
        side["slots"][-1]["options"].append("src_queue")
        load_case(self.raw)
        row(self.raw, "modules", "m_queue")["enabled"] = True
        load_case(self.raw)

    def test_backwards_compatible_post_author(self):
        self.raw["posts"][0].pop("writer")
        result = load_case(self.raw)
        self.assertEqual(result["posts"][0]["writer"], "")


class ProjectionTests(unittest.TestCase):
    def setUp(self):
        self.case = load_case(json.loads(SEED.read_text(encoding="utf-8")))

    def test_example_dm_attachments_across_branches(self):
        for clock, queue in product((True, False), repeat=2):
            draft = copy.deepcopy(self.case)
            row(draft, "modules", "alt_clock_dm")["enabled"] = clock
            row(draft, "modules", "m_queue")["enabled"] = queue
            with self.subTest(clock=clock, queue=queue):
                self.check_branches(load_case(draft))

    def check_branches(self, case):
        # This seed places each source and its clue together. Therefore two
        # arrivals with the same scene and inventory can share the next steps.
        paths = deque([[case["start"]]])
        seen = set()
        while paths:
            path = paths.popleft()
            view = project_state(case, path[-1], path)
            key = path[-1], frozenset(n["id"] for n in view["notes"])
            if key in seen:
                continue
            seen.add(key)
            for dm in view["dms"]:
                self.assertEqual(dm["reply"], row(case, "dms", dm["id"])["reply"])
            for choice in view["choices"]:
                edge = row(case, "choices", choice["id"])
                paths.append([*path, edge["to"]])
        self.assertEqual({i for i, _ in seen}, {s["id"] for s in case["scenes"]})
        self.assertEqual(sum(s["kind"] == "ending" for s in case["scenes"]), 2)

    def test_whitelist_and_secret_writer(self):
        scene = project_state(self.case, "sc_feed", ["sc_start", "sc_profile"])
        self.assertEqual(set(scene), {"scene", "choices", "posts", "missions", "dms", "notes"})
        self.assertEqual(set(scene["scene"]), {"id", "title", "kind", "body"})
        self.assertEqual(set(scene["choices"][0]), {"id", "label"})
        post = row(scene, "posts", "last")
        self.assertEqual(set(post), {"id", "name", "handle", "time", "body", "parent"})
        self.assertEqual(post["name"], "윤서하")
        self.assertEqual(set(scene["notes"][0]), {"id", "title", "fact", "limit"})
        self.assertEqual({n["id"] for n in scene["notes"]}, {"award", "show", "last"})
        self.assertEqual(scene["dms"], [])
        scene = project_state(self.case, "sc_photo_choice", [])
        self.assertEqual(set(scene["missions"][0]), {"id", "title", "question", "hints"})
        self.assertNotIn(self.case["missions"][0]["answer"], str(scene))

    def test_dm_only_after_attachment_is_available(self):
        dm = row(self.case, "dms", "dm_clock")
        blocked = project_state(self.case, "sc_clock_dm", [])
        self.assertEqual(blocked["dms"][0]["reply"], dm["fallback"])
        self.assertEqual(blocked["notes"], [])
        later = project_state(self.case, "sc_clock_inquiry", ["sc_clock_dm"])
        self.assertNotIn("src_clock_dm", {n["id"] for n in later["notes"]})
        now = project_state(self.case, "sc_clock_dm", ["sc_clock_inquiry"])
        self.assertEqual(now["dms"][0]["reply"], dm["reply"])
        self.assertEqual(set(now["dms"][0]), {"id", "name", "question", "reply"})
        self.assertIn("src_clock_dm", {n["id"] for n in now["notes"]})
        after = project_state(self.case, "sc_frame_choice", ["sc_clock_inquiry", "sc_clock_dm"])
        self.assertEqual(after["dms"], [])
        self.assertEqual(after["notes"], now["notes"])
        self.assertNotIn(dm["reply"], str(after))

    def test_stable_display_order_and_revisits(self):
        self.case["choices"].reverse()
        result = project_state(self.case, "sc_profile", ["sc_profile", "sc_feed", "sc_profile"])
        self.assertEqual([c["id"] for c in result["choices"]], ["s02_tonight", "s02_side"])
        self.assertEqual(len(result["notes"]), 3)
        self.assertEqual(project_state(self.case, "sc_end_saved", [])["choices"], [])

    def test_future_source_does_not_grant_clue(self):
        self.case["clues"][0]["scene"] = "sc_start"
        result = project_state(self.case, "sc_start", [])
        self.assertEqual(result["notes"], [])
        self.assertEqual(result["posts"], [])
        with self.assertRaises(CaseError):
            project_state(self.case, "missing", [])


class ProofRoutes(unittest.TestCase):
    def test_check_distinguishes_unreachable_from_incomplete(self):
        from app.simulation import proof_routes
        case = load_case(json.loads(SEED.read_text(encoding="utf-8")))
        found, pending, complete = proof_routes(case)
        self.assertTrue(complete)
        self.assertFalse(pending)
        self.assertEqual(found, {"m_photo": 5, "m_queue": 3, "m_clock": 8, "m_room": 12})
        self.assertFalse(proof_routes(case, limit=1)[2])
        # 원자료가 나오기 전에만 얻도록 연결하면 구조상 유효해도 실제 획득은 불가능하다.
        row(case, "clues", "last")["scene"] = case["start"]
        found, pending, complete = proof_routes(load_case(case))
        self.assertTrue(complete)
        self.assertEqual(pending, {"m_photo"})

    def test_two_records_of_one_observation_do_not_count_twice(self):
        from app.grading import matches
        mission = {"slots": [{"options": ["a", "b"]}, {"options": ["a"]}]}
        self.assertFalse(matches(mission, {"a": {"origin": "x"}, "b": {"origin": "x"}}))
        self.assertTrue(matches(mission, {"a": {"origin": "x"}, "b": {"origin": "y"}}))
