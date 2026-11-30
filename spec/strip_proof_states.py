#!/usr/bin/env python3
"""Remove the proof states that Verso writes into the Lean code of a page.

Verso puts the goals after each tactic in the HTML and hides them with CSS.
Tools that read the page as text show them inside the code, as in
`(by⊢ 0 < 58 decideAll goals completed! 🐙)`. The Manual genre has no option
to leave them out, so this removes them after the build. Every tactic in this
specification is `decide`, so the states add nothing a reader needs.

Usage: python3 spec/strip_proof_states.py PAGE.html
"""

import re
import sys
from pathlib import Path

TAG = re.compile(r"<(/?)(span|label)\b[^>]*>")
STATE = re.compile(r'<span class="tactic-state">')
TOGGLE = re.compile(r'<input type="checkbox" class="tactic-toggle" id="[^"]*"/>')
LABEL = re.compile(r'<label for="tactic-state-[^"]*">')


def close(html: str, start: int, name: str) -> tuple[int, int]:
    """The span of the tag that closes the element opened at `start`."""
    depth = 0
    for tag in TAG.finditer(html, start):
        if tag.group(2) != name:
            continue
        depth += -1 if tag.group(1) else 1
        if depth == 0:
            return tag.start(), tag.end()
    sys.exit(f"unclosed <{name}> at offset {start}")


def strip(html: str) -> str:
    while state := STATE.search(html):
        html = html[: state.start()] + html[close(html, state.start(), "span")[1] :]
    html = TOGGLE.sub("", html)
    while label := LABEL.search(html):
        end, after = close(html, label.start(), "label")
        html = html[: label.start()] + html[label.end() : end] + html[after:]
    return html


def main() -> None:
    if len(sys.argv) != 2:
        sys.exit(__doc__)
    page = Path(sys.argv[1])
    html = page.read_text(encoding="utf-8")
    stripped = strip(html)
    if any(pattern.search(stripped) for pattern in (STATE, TOGGLE, LABEL)):
        sys.exit(f"{page}: proof states remain")
    page.write_text(stripped, encoding="utf-8")


if __name__ == "__main__":
    main()
