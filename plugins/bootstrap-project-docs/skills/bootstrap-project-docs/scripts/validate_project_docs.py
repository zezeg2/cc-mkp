#!/usr/bin/env python3
"""Validate the structure and cross-links of the project context document set."""

from __future__ import annotations

import argparse
import re
import tempfile
from pathlib import Path


DOCUMENTS = ("GENESIS.md", "ROADMAP.md", "HANDOFF.md", "AGENTS.md", "CLAUDE.md")
LEGACY_ROADMAP = "PRODUCT_ROADMAP.md"

REQUIRED_HEADINGS = {
    "GENESIS.md": (
        (r"identity", r"정체성", r"purpose", r"목적"),
        (r"decisions?", r"결정"),
        (r"invariants?", r"불변조건", r"non[- ]negotiable"),
        (r"current (verified )?facts?", r"verified facts?", r"현재 (확인된 )?사실"),
        (r"open decisions?", r"unresolved", r"미결정", r"미확정"),
        (r"file map", r"repository map", r"파일 지도", r"저장소 지도"),
    ),
    "ROADMAP.md": (
        (r"goals?", r"목표"),
        (r"current baseline", r"baseline", r"현재 기준선", r"기준선"),
        (r"gates?.*milestones?", r"milestones?.*gates?", r"gate.*milestone"),
        (r"execution order", r"dependency order", r"실행 순서", r"의존 순서"),
        (r"completion evidence", r"acceptance evidence", r"완료 증거", r"검증 증거"),
    ),
    "HANDOFF.md": (
        (r"current (state|status)", r"현재 (상태|현황)"),
        (r"next (actions?|steps?|entry)", r"다음 (작업|행동|단계|진입점)"),
        (r"blockers?.*(limits?|open)", r"open.*(limits?|blockers?)", r"차단|제약|한계"),
        (r"validation", r"verification", r"검증"),
        (r"entry points?", r"진입점", r"파일 지도"),
    ),
    "AGENTS.md": (
        (r"start here", r"getting started", r"시작"),
        (r"working modes?", r"work modes?", r"작업 모드"),
        (r"boundaries?.*rules?", r"rules?.*boundaries?", r"경계.*규칙", r"규칙"),
        (r"validation", r"verification", r"검증"),
        (r"documentation updates?", r"document updates?", r"문서 갱신", r"문서 업데이트"),
    ),
}

PLACEHOLDER_PATTERNS = (
    re.compile(r"\[TODO(?::|\])", re.IGNORECASE),
    re.compile(r"<(?:(?:project|repo|describe|fill|date)[-_ ][^>]*)>", re.IGNORECASE),
)


def headings(text: str) -> list[str]:
    return [
        re.sub(r"\s+", " ", match.group(1).strip()).lower()
        for line in text.splitlines()
        if (match := re.match(r"^#{2,6}\s+(.+?)\s*$", line))
    ]


def has_heading(options: tuple[str, ...], found: list[str]) -> bool:
    return any(re.search(option, heading, re.IGNORECASE) for option in options for heading in found)


def validate(root: Path) -> tuple[list[str], list[str]]:
    errors: list[str] = []
    warnings: list[str] = []
    texts: dict[str, str] = {}

    if not root.is_dir():
        return [f"repository root is not a directory: {root}"], warnings

    if (root / LEGACY_ROADMAP).exists():
        errors.append(f"legacy {LEGACY_ROADMAP} exists; migrate it to ROADMAP.md")

    for name in DOCUMENTS:
        path = root / name
        if not path.is_file():
            errors.append(f"missing required document: {name}")
            continue
        text = path.read_text(encoding="utf-8")
        texts[name] = text
        if len(text.strip()) < 20:
            errors.append(f"document is effectively empty: {name}")
        if LEGACY_ROADMAP in text:
            errors.append(f"{name} contains stale reference to {LEGACY_ROADMAP}")
        for pattern in PLACEHOLDER_PATTERNS:
            if pattern.search(text):
                errors.append(f"{name} contains an unresolved template placeholder")
                break

    for name, groups in REQUIRED_HEADINGS.items():
        if name not in texts:
            continue
        found = headings(texts[name])
        for options in groups:
            if not has_heading(options, found):
                errors.append(f"{name} is missing a required section matching: {' / '.join(options)}")

    genesis = texts.get("GENESIS.md", "")
    roadmap = texts.get("ROADMAP.md", "")
    handoff = texts.get("HANDOFF.md", "")
    agents = texts.get("AGENTS.md", "")
    claude = texts.get("CLAUDE.md", "")

    for source, text, required in (
        ("GENESIS.md", genesis, ("ROADMAP.md", "HANDOFF.md")),
        ("ROADMAP.md", roadmap, ("GENESIS.md",)),
        ("HANDOFF.md", handoff, ("GENESIS.md", "ROADMAP.md")),
        ("AGENTS.md", agents, ("GENESIS.md", "ROADMAP.md", "HANDOFF.md")),
        ("CLAUDE.md", claude, ("AGENTS.md",)),
    ):
        if source in texts:
            for target in required:
                if target not in text:
                    errors.append(f"{source} must reference {target}")

    if agents:
        positions = [agents.find(name) for name in ("GENESIS.md", "ROADMAP.md", "HANDOFF.md")]
        if any(position < 0 for position in positions) or positions != sorted(positions):
            errors.append("AGENTS.md must list GENESIS.md → ROADMAP.md → HANDOFF.md in order")

    if roadmap:
        if not re.search(r"\bR[- ]?\d+\b|\bgate\b|게이트", roadmap, re.IGNORECASE):
            errors.append("ROADMAP.md must define at least one readiness gate")
        if not re.search(r"\bM[- ]?\d+\b|\bmilestone\b|마일스톤", roadmap, re.IGNORECASE):
            errors.append("ROADMAP.md must define at least one implementation milestone")

    if claude and len([line for line in claude.splitlines() if line.strip()]) > 12:
        warnings.append("CLAUDE.md is long; keep shared rules canonical in AGENTS.md")

    dates: dict[str, str] = {}
    for name in ("GENESIS.md", "ROADMAP.md", "HANDOFF.md"):
        if name not in texts:
            continue
        match = re.search(r"\b(20\d{2}-\d{2}-\d{2})\b", texts[name])
        if match:
            dates[name] = match.group(1)
        else:
            warnings.append(f"{name} has no ISO as-of date")
    if len(set(dates.values())) > 1:
        errors.append("GENESIS.md, ROADMAP.md, and HANDOFF.md use inconsistent as-of dates")

    return errors, warnings


def valid_fixture() -> dict[str, str]:
    return {
        "GENESIS.md": """# GENESIS\n\n**As of:** 2026-07-15\n\n## Identity\nFixture.\n## Decisions\nD-001 accepted.\n## Invariants\nPreserve facts.\n## Current Verified Facts\nTests exist.\n## Open Decisions\nDeployment is open.\n## File Map\nSequence: ROADMAP.md. Status: HANDOFF.md.\n""",
        "ROADMAP.md": """# ROADMAP\n\n**As of:** 2026-07-15\n\n## Goal\nShip safely under GENESIS.md.\n## Current Baseline\nSkeleton exists.\n## Gates and Milestones\nR-0: contract approved. M-1: implementation.\n## Execution Order\nR-0 → M-1.\n## Completion Evidence\nValidation passes.\n""",
        "HANDOFF.md": """# HANDOFF\n\n**As of:** 2026-07-15\n\n## Current State\nSee GENESIS.md and ROADMAP.md.\n## Next Actions\nImplement M-1.\n## Blockers and Open Limits\nNone verified.\n## Validation\nValidator passed.\n## Entry Points\nREADME.md.\n""",
        "AGENTS.md": """# AGENTS.md — Repository Working Rules\n\n## Start Here\nRead GENESIS.md → ROADMAP.md → HANDOFF.md.\n## Working Modes\nDiscuss or implement within scope.\n## Boundaries and Rules\nPreserve user work.\n## Validation\nRun tests.\n## Documentation Updates\nUpdate the owning document.\n""",
        "CLAUDE.md": """# CLAUDE.md\n\nFollow [AGENTS.md](AGENTS.md).\n""",
    }


def self_test() -> int:
    with tempfile.TemporaryDirectory(prefix="bootstrap-project-docs-") as directory:
        root = Path(directory)
        for name, content in valid_fixture().items():
            (root / name).write_text(content, encoding="utf-8")

        errors, warnings = validate(root)
        if errors:
            print("self-test valid fixture failed:")
            for error in errors:
                print(f"  - {error}")
            return 1

        (root / "ROADMAP.md").rename(root / LEGACY_ROADMAP)
        errors, _ = validate(root)
        if not any(LEGACY_ROADMAP in error for error in errors):
            print("self-test legacy roadmap fixture failed to detect migration need")
            return 1

        print(f"self-test passed ({len(warnings)} warning(s) on valid fixture)")
        return 0


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("root", nargs="?", type=Path, help="repository root to validate")
    parser.add_argument("--self-test", action="store_true", help="run isolated validator fixtures")
    args = parser.parse_args()

    if args.self_test:
        return self_test()
    if args.root is None:
        parser.error("root is required unless --self-test is used")

    errors, warnings = validate(args.root.resolve())
    for warning in warnings:
        print(f"warning: {warning}")
    for error in errors:
        print(f"error: {error}")
    if errors:
        print(f"validation failed: {len(errors)} error(s), {len(warnings)} warning(s)")
        return 1
    print(f"validation passed: {len(DOCUMENTS)} documents, {len(warnings)} warning(s)")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
