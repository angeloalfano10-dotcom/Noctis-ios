#!/usr/bin/env python3
"""Checks the words the app shows against the brief's copy rules.

  * no exclamation marks
  * no emoji
  * not the word "AI"
  * typographic apostrophes (’), never the straight one, in sentences

It reads every string literal in App/NOCTIS (and the core package's user-facing strings) and reports the ones that break a rule.
Run from the repository root:  python3 Tools/lint/copy_lint.py
"""
import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
FOLDERS = [ROOT / "App" / "NOCTIS", ROOT / "Packages" / "NoctisCore" / "Sources"]
SKIP_FILES = {"Demo.swift", "DesignGallery.swift"}  # debug-only

LITERAL = re.compile(r'"((?:[^"\\\n]|\\.)*)"')
EMOJI = re.compile("[\U0001F300-\U0001FAFF☀-➿️‍]")
AI_WORD = re.compile(r"\bA\.?I\.?\b")
STRAIGHT_APOSTROPHE = re.compile(r"[A-Za-z]'[A-Za-z]")


def strings(path: Path):
    for number, line in enumerate(path.read_text(encoding="utf-8").splitlines(), 1):
        code = line.split("//", 1)[0] if '"' not in line.split("//", 1)[0] else line
        if line.lstrip().startswith(("///", "//")):
            continue
        for match in LITERAL.finditer(code):
            yield number, match.group(1)


def main() -> int:
    problems = []
    for folder in FOLDERS:
        for path in sorted(folder.rglob("*.swift")):
            if path.name in SKIP_FILES:
                continue
            for number, text in strings(path):
                visible = re.sub(r"\\\(.*?\)", "", text)       # leave out what is interpolated
                if "!" in visible:
                    problems.append((path, number, "exclamation mark", text))
                if EMOJI.search(visible):
                    problems.append((path, number, "emoji", text))
                if AI_WORD.search(visible):
                    problems.append((path, number, 'the word "AI"', text))
                if STRAIGHT_APOSTROPHE.search(visible) and " " in visible:
                    problems.append((path, number, "straight apostrophe", text))
    for path, number, rule, text in problems:
        print(f"{path.relative_to(ROOT)}:{number}: {rule}: {text}")
    if problems:
        print(f"\n{len(problems)} problem(s).")
        return 1
    print("copy ok")
    return 0


if __name__ == "__main__":
    sys.exit(main())
