"""말투 검사 규칙과 훅 입출력을 확인한다. python scripts/test_check_tone.py"""
import json
from pathlib import Path
import subprocess
import sys
import unittest

import check_tone as tone
import read_case


SID = "tone-self-test"
SAMPLE = tone.ROOT / "docs" / "tone-self-test.md"
BAD = "저장이 성공적으로 완료되었습니다."


def names(*lines, markdown=False):
    return [name for name, *_ in tone.scan(lines, markdown)]


def run(event):
    done = subprocess.run([sys.executable, str(tone.ROOT / "scripts/check_tone.py"), "--hook"], check=True,
                          input=json.dumps({"session_id": SID, **event}).encode(), capture_output=True)
    return json.loads(done.stdout)["hookSpecificOutput"]["additionalContext"] if done.stdout else ""


def tool(name, **data):
    return run({"hook_event_name": "PostToolUse", "tool_name": name, "tool_input": data})


def stop(active=False):
    return run({"hook_event_name": "Stop", "stop_hook_active": active})


class Rules(unittest.TestCase):
    def test_flags_common_tells(self):
        for line in [BAD, "오류로 판단되어집니다.", "회차 검증을 수행합니다.", "결론적으로 판본을 유지한다.",
                     "단순한 편집기를 넘어 창작을 돕는다.", "## 🚀 시작하기",
                     "여러 번 고쳤음에도 불구하고 실패한다.", "이 값은 기준으로 기능합니다.", "이 함수가 저장을 떠받칩니다.",
                     "저장하시겠어요?", "토큰 수정 완료. 만료 처리 확인 필요."]:
            self.assertTrue(names(line), line)

    def test_leaves_natural_sentences(self):
        for line in ["저장했어요.", "열쇠를 가지고 있어?", "회차 진행을 이어서 합니다.", "사진을 보여 주세요.",
                     "파일이 되어 있는지 본다.", "정답이 아니라 힌트를 보여 준다.", "✓ 근거 연결 성공",
                     "단서 확인 필요", "저장 완료. 이어서 목록을 연다.", "축제는 세 시에 시작해요.", "토대가 약하다."]:
            self.assertEqual(names(line), [], line)

    def test_repetition_needs_density(self):
        twice = ["API를 통해 읽는다.", "검사를 통해 찾는다."]
        self.assertTrue(names(*twice))
        self.assertEqual(names(*twice, *["판본을 유지한다."] * 40), [])

    def test_markdown_skips_quotes_and_code(self):
        self.assertEqual(names("`성공적으로`는 쓰지 않는다.", "'성공적으로'도 쓰지 않는다.", "```", BAD, "```", markdown=True), [])


class Script(unittest.TestCase):
    def test_sentence_endings(self):
        for text, expected in [("의자만 있다.", "한다체"), ("켜져 있었을까?", "한다체"), ("다시 확인해 봐.", "반말"),
                               ("공개되지 않아요.", "해요체"), ("전송되지 않습니다.", "합니다체")]:
            self.assertEqual(read_case.style(text), expected, text)

    def test_narration_leaves_out_dialogue(self):
        self.assertEqual(read_case.sentences("문이 열렸다.\n나 “누구세요?”\n아무도 없다."), ["문이 열렸다.", "아무도 없다."])

    def test_reads_every_manuscript_format(self):
        script = str(tone.ROOT / "scripts/read_case.py")
        for name, expected in [("content/cases/case01.json", "이나경"), ("apps/studio/examples/AI-proposal.json", "이달")]:
            out = subprocess.run([sys.executable, script, str(tone.ROOT / name)], check=True, capture_output=True)
            self.assertIn(expected, out.stdout.decode("utf-8"))


class Hook(unittest.TestCase):
    def setUp(self):
        self.addCleanup(SAMPLE.unlink, missing_ok=True)
        self.addCleanup(tone.state_file({"session_id": SID}).unlink, missing_ok=True)

    def write(self, text):
        SAMPLE.write_text(text, encoding="utf-8")
        return tool("Write", file_path=str(SAMPLE), content=text)

    def test_reports_then_reviews_once(self):
        self.assertIn("성공적으로", self.write(BAD + "\n"))
        saved = tone.state_file({"session_id": SID}).read_text(encoding="utf-8")
        self.assertNotIn("저장", json.dumps(json.loads(saved), ensure_ascii=False))
        self.assertIn("deadfeed-korean-tone", stop())
        self.assertEqual(stop(), "")

    def test_game_content_gets_its_own_review(self):
        self.assertTrue(tone.CONTENT.search("content/private/case02.json"))
        self.assertTrue(tone.CONTENT.search("apps/api/web/app.js"))
        self.write(BAD + "\n")
        self.assertNotIn("game-content", stop())

    def test_fixed_short_text_ends_quietly(self):
        self.write(BAD + "\n")
        SAMPLE.write_text("저장했어요.\n", encoding="utf-8")
        self.assertEqual(tool("Edit", file_path=str(SAMPLE), old_string=BAD, new_string="저장했어요."), "")
        self.assertEqual(stop(), "")

    def test_edit_ignores_lines_that_were_already_there(self):
        SAMPLE.write_text(BAD + "\n새 문장이다.\n", encoding="utf-8")
        self.assertEqual(tool("Edit", file_path=str(SAMPLE), old_string=BAD, new_string=BAD + "\n새 문장이다."), "")

    def test_review_does_not_loop(self):
        self.write(BAD + "\n")
        self.assertEqual(stop(active=True), "")
        self.assertEqual(stop(), "")

    def test_shell_and_ignored_input(self):
        self.assertIn("사무적", tool("Bash", command='git commit -m "fix: 회차 검증을 수행함"'))
        self.assertEqual(tool("Bash", command="grep 성공적으로 README.md"), "")
        self.assertEqual(tool("Write", file_path="/tmp/other.md", content=BAD), "")
        self.assertEqual(tool("Write", file_path=str(tone.ROOT / "a.ts"), content="const a = 1"), "")


if __name__ == "__main__":
    unittest.main()
