#!/usr/bin/env python3
"""Write Spec.lean as plain Markdown, for readers that do not render HTML.

The web page is about ten times the size of its text. This file keeps the
prose and the code blocks exactly as written in Spec.lean and drops only the
Verso markup.

Usage: python3 spec/markdown.py OUTPUT
"""

import re
import sys
from pathlib import Path

SPEC = Path(__file__).with_name("Spec.lean")
PAGE = "https://nakanoasaservice.github.io/uuid58/spec/"
SOURCE = "https://github.com/nakanoasaservice/uuid58/blob/main/spec/Spec.lean"

REF = re.compile(r'\{ref "[^"]+"\}\[([^\]]+)\]')


def convert(text: str) -> str:
    head, sep, body = text.partition("\n#doc (Manual) ")
    if not sep:
        sys.exit("Spec.lean: no #doc header")
    title_line, _, body = body.partition("\n")
    title = re.fullmatch(r'"(.+)" =>', title_line)
    if not title:
        sys.exit(f"Spec.lean: unexpected #doc line: {title_line}")

    out = [
        f"# {title.group(1)}",
        "",
        f"> Plain Markdown rendering of <{PAGE}>, generated from [`Spec.lean`]({SOURCE}).",
        "> The Lean code blocks are copied verbatim.",
    ]
    numbers: list[int] = []
    fence = None
    metadata = False
    for line in body.split("\n"):
        if fence is not None:
            out.append(line)
            if line == fence:
                fence = None
            continue
        if line.startswith("```"):
            fence = "```"
            out.append(line)
            continue
        if line == "%%%":
            metadata = not metadata
            continue
        if metadata:
            continue
        heading = re.fullmatch(r"(#+) (.+)", line)
        if heading:
            level = len(heading.group(1))
            if level > len(numbers) + 1:
                sys.exit(f"Spec.lean: heading skips a level: {line}")
            numbers = numbers[:level]
            if len(numbers) < level:
                numbers.append(0)
            numbers[-1] += 1
            label = ".".join(map(str, numbers)) + "."
            out.append(f"{'#' * (level + 1)} {label} {heading.group(2)}")
            continue
        term = re.fullmatch(r": (.+)", line)
        if term:
            line = f"**{term.group(1)}**"
        line = REF.sub(r"\1", line)
        if re.search(r"\{[a-z]+[ }]|:::", line):
            sys.exit(f"Spec.lean: unsupported Verso markup: {line}")
        out.append(line)
    if fence is not None or metadata:
        sys.exit("Spec.lean: unterminated block")
    return "\n".join(out).rstrip() + "\n"


def main() -> None:
    if len(sys.argv) != 2:
        sys.exit(__doc__)
    Path(sys.argv[1]).write_text(convert(SPEC.read_text(encoding="utf-8")), encoding="utf-8")


if __name__ == "__main__":
    main()
