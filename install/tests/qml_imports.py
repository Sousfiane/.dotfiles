#!/usr/bin/env python3
# The imports of Quickshell's QML, for qml.sh: every type of the shell a file uses comes from its own folder or
# an import, no import of the shell's folders is unused, no two files share a type's name, and no inline component
# is based on a type of its own folder (the running shell refuses it, though it compiles alone). And no JavaScript
# that QML's engine lacks: it compiles too, and fails when it's reached.
#
#   qml_imports.py <config/quickshell>
#
# Prints what's wrong; exit 1 when something is.

import os
import re
import sys
from collections import defaultdict
from pathlib import Path

root = Path(sys.argv[1])
files = {str(p.relative_to(root)): p.read_text() for p in sorted(root.rglob("*.qml"))}
problems = []

# what Qt 6.12's engine doesn't have (typeof each in a Component.onCompleted says), of what one might write
MISSING_METHODS = (
    "at|flat|flatMap|findLast|findLastIndex|toSorted|toReversed|toSpliced|with|replaceAll|matchAll|trimStart|trimEnd"
    "|isWellFormed|finally"
)
MISSING_NAMES = (
    r"Object\.(?:fromEntries|hasOwn|groupBy)|Promise\.(?:allSettled|any|withResolvers)"
    r"|structuredClone|queueMicrotask|globalThis|WeakRef"
)
MISSING = re.compile(rf"\.(?:{MISSING_METHODS})\s*\(|\b(?:{MISSING_NAMES})\b")

by_name = defaultdict(list)
for path in files:
    by_name[Path(path).stem].append(path)
for name, paths in by_name.items():
    if len(paths) > 1:
        problems.append(f"{name}: one name for {', '.join(paths)}")
folder_of = {name: os.path.dirname(paths[0]) for name, paths in by_name.items()}


def code(text):
    """The text without its strings and comments."""
    text = re.sub(r'"(?:\\.|[^"\\\n])*"', '""', text)
    return re.sub(r"(?<!:)//[^\n]*|/\*.*?\*/", "", text, flags=re.DOTALL)


for path, text in files.items():
    here = os.path.dirname(path)
    body = code(text)
    imports = {m.replace(".", "/") for m in re.findall(r"^import qs\.([\w.]+)", text, re.MULTILINE)}
    for m in MISSING.finditer(body):
        line = text[: text.find(m.group())].count("\n") + 1
        problems.append(f"{path}:{line}: {m.group().strip('.( ')} isn't in QML's JavaScript")

    inline = dict(re.findall(r"\bcomponent (\w+)\s*:\s*(\w+)", body))

    for name, base in inline.items():
        if folder_of.get(base) == here:
            problems.append(f"{path}: component {name} is based on {base}, a type of its own folder")

    # a type is used as `Name {` or `Name.something`, or named at the end of a line
    used = set(re.findall(r"(?<![\w.])([A-Z]\w+)(?=\s*[{.]|\s*$)", body, re.MULTILINE))
    for name in sorted(used - set(inline)):
        folder = folder_of.get(name)
        if folder is not None and name != Path(path).stem and folder != here and folder not in imports:
            problems.append(f"{path}: {name} needs import qs.{folder.replace('/', '.')}")

    for folder in sorted(imports):
        if not any(f == folder and re.search(rf"\b{name}\b", body) for name, f in folder_of.items()):
            problems.append(f"{path}: import qs.{folder.replace('/', '.')} isn't used")

print("\n".join(problems), end="\n" if problems else "")
sys.exit(1 if problems else 0)
