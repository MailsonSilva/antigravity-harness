#!/usr/bin/env python3
"""Auditoria estrutural leve da arvore de harness (componente c7).

Uso:
    python3 scripts/verify_harness.py [--root .] [--quick] [--check-file <path>]
"""

from __future__ import annotations

import argparse
import json
import re
import sys
from pathlib import Path

FORBIDDEN_PATTERNS = (
    ("hardcoded_color", re.compile(r"\bColors\.(?!transparent\b)[a-zA-Z0-9_]+")),
    ("hex_color", re.compile(r"\bColor\(\s*0x[0-9a-fA-F]{6,8}\s*\)")),
)


def check_dart_guardrails(file_path: Path) -> list[str]:
    """Detecta cores hardcoded em arquivos Dart fora da camada de tema."""
    issues: list[str] = []
    if not file_path.is_file():
        return [f"arquivo nao encontrado: {file_path}"]
    text = file_path.read_text(encoding="utf-8", errors="replace")
    for lineno, line in enumerate(text.splitlines(), start=1):
        stripped = line.strip()
        if stripped.startswith("//"):
            continue
        for kind, rx in FORBIDDEN_PATTERNS:
            if rx.search(stripped):
                issues.append(f"{file_path.name}:{lineno}: {kind} -> {stripped}")
    return issues


def check_tree(root: Path, *, quick: bool = False) -> dict:
    """Verifica presenca de arquivos always-on, frontmatter de skills e hooks."""
    errors: list[str] = []
    always_on_candidates = (
        "systemprompt.md",
        "guardrails.md",
        "LongTermMEMORY.md",
        "tool_descriptions/tool_guidance.md",
        "AGENTS.md",
    )
    present_always_on = [rel for rel in always_on_candidates if (root / rel).is_file()]
    if not present_always_on:
        errors.append("nenhum arquivo always-on encontrado na raiz do harness")

    skill_roots = [root / "skills", root / ".agents" / "skills"]
    skills_checked = 0
    for sr in skill_roots:
        if not sr.is_dir():
            continue
        for skill_md in sorted(sr.glob("*/SKILL.md")):
            skills_checked += 1
            head = skill_md.read_text(encoding="utf-8", errors="replace")[:600]
            if not re.search(r"^description:\s*\S", head, re.M):
                errors.append(f"{skill_md.relative_to(root)}: frontmatter sem 'description:'")
            if quick:
                continue
            m_name = re.search(r"^name:\s*(\S+)\s*$", head, re.M)
            if m_name and m_name.group(1) != skill_md.parent.name:
                errors.append(
                    f"{skill_md.relative_to(root)}: name '{m_name.group(1)}' != dir '{skill_md.parent.name}'"
                )

    hooks_file = root / ".codex" / "hooks.json"
    if hooks_file.is_file():
        try:
            doc = json.loads(hooks_file.read_text(encoding="utf-8"))
            if not isinstance(doc, dict) or not isinstance(doc.get("hooks"), dict):
                errors.append(".codex/hooks.json invalido: falta objeto 'hooks'")
        except json.JSONDecodeError as exc:
            errors.append(f".codex/hooks.json invalido: {exc}")

    return {
        "ok": not errors,
        "always_on": present_always_on,
        "skills_checked": skills_checked,
        "errors": errors,
    }


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--root", type=Path, default=Path("."))
    parser.add_argument("--quick", action="store_true")
    parser.add_argument("--check-file", type=Path, default=None)
    args = parser.parse_args(argv)

    if args.check_file is not None:
        issues = check_dart_guardrails(args.check_file)
        if issues:
            print("ISSUES FOUND:")
            for item in issues:
                print(f"- {item}")
            return 1
        print("OK: zero hardcoded colors")
        return 0

    report = check_tree(args.root.resolve(), quick=args.quick)
    print(json.dumps(report, ensure_ascii=False, indent=2))
    return 0 if report["ok"] else 1


if __name__ == "__main__":
    raise SystemExit(main())
