#!/usr/bin/env python3
"""Module rule: every process carries its expected command line as a comment, directly above it:

    // Command line:
    //   tool [args] -t <cpus> <input> > <prefix>.out
    process NAME {

Fails if a process has no such block, or if the block names a program or flag that the module does not use.
It cannot tell whether the comment is complete: review it whenever the script changes.

Usage: check_command_comments.py [modules directory]
"""
import re
import sys
from pathlib import Path

root = Path(sys.argv[1]) if len(sys.argv) > 1 else Path(__file__).resolve().parent.parent / "modules"
HEADER = "// Command line:"
problems, processes = [], 0

for path in sorted(root.rglob("main.nf")):
    lines = path.read_text().split("\n")
    code = "\n".join(l for l in lines if not l.strip().startswith("//"))
    for number, line in enumerate(lines):
        found = re.match(r"\s*process\s+(\w+)", line)
        if not found:
            continue
        processes += 1
        name = f"{path.relative_to(root)} {found[1]}"
        start = number
        while start and lines[start - 1].startswith("//"):
            start -= 1
        block = lines[start:number]
        # a module may keep its script in templates/
        text = code + "".join((path.parent / "templates" / t).read_text() for t in re.findall(r"""^\s*template ['"]([^'"]+)['"]""", code, re.M))
        if HEADER not in block:
            problems.append(f"{name}: no '{HEADER}' block directly above the process")
            continue
        commands = [l[2:].strip() for l in block[block.index(HEADER) + 1:] if l.startswith("//   ")]
        if not commands:
            problems.append(f"{name}: the command block is empty")
        for command in commands:
            command = re.sub(r"\s{3}\(.*\)$", "", command)          # trailing note
            command = re.sub(r"<[^<>()]*>", " ", command)           # placeholders
            for flag in re.findall(r"(?<![\w.$/-])(--?[A-Za-z][\w-]*)", command):
                if flag not in text:
                    problems.append(f"{name}: flag {flag} is not in the module")
            for part in re.split(r"\s\|\s|\s&&\s|;\s", re.sub(r"'[^']*'|\"[^\"]*\"", " ", command)):
                words = part.split()
                if words and re.match(r"[A-Za-z]", words[0]) and not re.search(rf"(?<![\w-]){re.escape(words[0])}(?![\w-])", text):
                    problems.append(f"{name}: program {words[0]} is not in the module")

for problem in problems:
    print(problem)
print(f"{processes} processes checked, {len(problems)} problem(s)")
sys.exit(1 if problems else 0)
