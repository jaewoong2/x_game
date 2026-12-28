"""Check the project's bundled skills offline, without executing any skill."""
from hashlib import sha256
import json
from pathlib import Path
import re


ROOT = Path(__file__).resolve().parents[1]
LOCAL = {"deadfeed-ai-evals", "deadfeed-branch-review", "deadfeed-korean-tone"}
EXTERNAL = {"vercel-react-native-skills", "web-design-guidelines", "fastapi"}


def require(ok, message):
    if not ok:
        raise SystemExit(f"FAIL: {message}")


def contents(folder):
    require(folder.is_dir() and not folder.is_symlink(), f"Expected copy at {folder}")
    files = {}
    for path in folder.rglob("*"):
        require(not path.is_symlink(), f"Unexpected symlink {path}")
        if path.is_file():
            require(path.suffix == ".md", f"Review new file type before inclusion: {path}")
            files[path.relative_to(folder).as_posix()] = path.read_bytes().replace(b"\r\n", b"\n")
    require("SKILL.md" in files, f"Missing SKILL.md under {folder}")
    front = files["SKILL.md"].decode().split("---", 2)
    require(len(front) == 3 and not front[0] and f"name: {folder.name}" in front[1].splitlines(),
            f"Invalid frontmatter or directory name: {folder}")
    require(re.search(r"^description:\s*\S", front[1], re.M), f"Missing description: {folder}")
    return files


def digest(files):
    """Vercel skills-lock v2 for the LF-normalized, text-only bundles in this repository."""
    acc = sha256()
    for key in sorted(files, key=lambda x: x.encode()):
        data = files[key]
        acc.update(key.encode() + b"\0" + str(len(data)).encode() + b"\0" + data)
    return acc.hexdigest()


def main():
    lock = json.loads((ROOT / "skills-lock.json").read_text(encoding="utf-8"))
    require(lock["version"] == 2, "Expected skills-lock v2")
    require(EXTERNAL <= lock["skills"].keys(), "Missing pinned skills")
    for name in sorted(LOCAL | EXTERNAL):
        codex = contents(ROOT / ".agents" / "skills" / name)
        claude = contents(ROOT / ".claude" / "skills" / name)
        require(codex == claude, f"Codex and Claude Code differ: {name}")
        if name in EXTERNAL:
            entry = lock["skills"][name]
            require(entry["sourceType"] == "github" and entry["installMode"] == "copy", name)
            require(re.fullmatch("[0-9a-f]{40}", entry["commit"]) and
                    entry["ref"] == entry["commit"], f"Unpinned source: {name}")
            require(entry["computedHash"] == digest(codex), f"Source digest differs: {name}")
        print(f"OK  {name}  ({len(codex)} files per client)")


if __name__ == "__main__":
    main()
