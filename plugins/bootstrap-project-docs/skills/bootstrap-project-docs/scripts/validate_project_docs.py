#!/usr/bin/env python3
"""Validate the structure and cross-links of the six project context documents."""

from __future__ import annotations

import argparse
import re
import tempfile
from pathlib import Path


DOCUMENTS = (
    "GENESIS.md",
    "SYSTEM.md",
    "ROADMAP.md",
    "HANDOFF.md",
    "AGENTS.md",
    "CLAUDE.md",
)
LEGACY_FILES = {
    "PRODUCT_ROADMAP.md": "ROADMAP.md",
    "SYSTEM_MAP.md": "SYSTEM.md",
    "docs/system-map.md": "SYSTEM.md",
}

REQUIRED_HEADINGS = {
    "GENESIS.md": (
        (r"identity", r"정체성", r"purpose", r"목적"),
        (r"decisions?", r"결정"),
        (r"invariants?", r"불변조건", r"non[- ]negotiable"),
        (r"current (verified )?facts?", r"verified facts?", r"현재 (확인된 )?사실"),
        (r"open decisions?", r"unresolved", r"미결정", r"미확정"),
        (r"file map", r"repository map", r"파일 지도", r"저장소 지도"),
    ),
    "SYSTEM.md": (
        (r"executables?.*deployment", r"deployment.*executables?", r"실행.*배포"),
        (r"capabilit(y|ies).*use cases?", r"use cases?.*capabilit", r"기능.*유스.?케이스"),
        (r"external boundaries?.*implementations?", r"외부.*경계.*구현"),
        (r"state ownership.*data stores?", r"data stores?.*state ownership", r"상태.*(소유|저장소)"),
        (r"request.*event flows?", r"event.*request flows?", r"요청.*이벤트.*흐름"),
        (r"workers?.*background tasks?", r"background tasks?.*workers?", r"worker|장기 실행|백그라운드"),
        (r"lifecycle.*failure domains?", r"failure domains?.*lifecycle", r"생명주기.*실패|시작.*실패.*종료"),
        (r"architecture evidence", r"아키텍처.*(근거|증거)", r"구조.*(근거|증거)"),
        (r"unknowns?.*verification gaps?", r"verification gaps?.*unknowns?", r"미확인.*검증|검증.*공백"),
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
        (r"human legibility contract", r"인간 이해 가능성 계약"),
        (r"validation", r"verification", r"검증"),
        (r"documentation updates?", r"document updates?", r"문서 갱신", r"문서 업데이트"),
    ),
}

HUMAN_LEGIBILITY_PATTERNS = {
    "SYSTEM.md as the canonical system map": (r"SYSTEM\.md",),
    "composition-root visibility": (r"composition root", r"컴포지션 루트", r"조립 지점"),
    "architecture-boundary approval gate": (
        r"architecture[- ]boundary.{0,160}(approval|approve)",
        r"(approval|approve).{0,160}architecture[- ]boundary",
        r"아키텍처 경계.{0,160}승인",
        r"승인.{0,160}아키텍처 경계",
    ),
    "unchanged completion-report entries": (r"no change", r"변경 없음"),
    "system changes report root": (r"system changes", r"시스템 변화"),
    "executables and deployment report": (r"executables?.*deployment", r"실행.*배포"),
    "architecture boundaries report": (r"architecture boundaries", r"아키텍처 경계"),
    "public surfaces report": (r"public surfaces", r"공개 표면"),
    "runtime flow report": (r"runtime flow", r"runtime 흐름", r"런타임 흐름"),
    "state and side effects report": (r"state and side effects", r"상태와 부수효과"),
    "lifecycle report": (r"lifecycle", r"생명주기"),
    "external dependencies report": (r"external dependencies", r"외부 의존성"),
    "review order report": (r"review order", r"검토 순서"),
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


def has_pattern(options: tuple[str, ...], text: str) -> bool:
    return any(re.search(option, text, re.IGNORECASE | re.DOTALL) for option in options)


def validate(root: Path) -> tuple[list[str], list[str]]:
    errors: list[str] = []
    warnings: list[str] = []
    texts: dict[str, str] = {}

    if not root.is_dir():
        return [f"repository root is not a directory: {root}"], warnings

    for legacy, canonical in LEGACY_FILES.items():
        if (root / legacy).exists():
            errors.append(f"legacy {legacy} exists; migrate it to {canonical}")

    for name in DOCUMENTS:
        path = root / name
        if not path.is_file():
            errors.append(f"missing required document: {name}")
            continue
        text = path.read_text(encoding="utf-8")
        texts[name] = text
        if len(text.strip()) < 20:
            errors.append(f"document is effectively empty: {name}")
        for legacy in LEGACY_FILES:
            if legacy in text:
                errors.append(f"{name} contains stale reference to {legacy}")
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
    system = texts.get("SYSTEM.md", "")
    roadmap = texts.get("ROADMAP.md", "")
    handoff = texts.get("HANDOFF.md", "")
    agents = texts.get("AGENTS.md", "")
    claude = texts.get("CLAUDE.md", "")

    for source, text, required in (
        ("GENESIS.md", genesis, ("SYSTEM.md", "ROADMAP.md", "HANDOFF.md")),
        ("SYSTEM.md", system, ("GENESIS.md", "ROADMAP.md")),
        ("ROADMAP.md", roadmap, ("GENESIS.md", "SYSTEM.md")),
        ("HANDOFF.md", handoff, ("GENESIS.md", "SYSTEM.md", "ROADMAP.md")),
        ("AGENTS.md", agents, ("GENESIS.md", "SYSTEM.md", "ROADMAP.md", "HANDOFF.md")),
        ("CLAUDE.md", claude, ("AGENTS.md",)),
    ):
        if source in texts:
            for target in required:
                if target not in text:
                    errors.append(f"{source} must reference {target}")

    if agents:
        reading_order = ("GENESIS.md", "SYSTEM.md", "ROADMAP.md", "HANDOFF.md")
        positions = [agents.find(name) for name in reading_order]
        if any(position < 0 for position in positions) or positions != sorted(positions):
            errors.append("AGENTS.md must list GENESIS.md → SYSTEM.md → ROADMAP.md → HANDOFF.md in order")
        for label, options in HUMAN_LEGIBILITY_PATTERNS.items():
            if not has_pattern(options, agents):
                errors.append(f"AGENTS.md Human Legibility Contract is missing: {label}")

    if roadmap:
        if not re.search(r"\bR[- ]?\d+\b|\bgate\b|게이트", roadmap, re.IGNORECASE):
            errors.append("ROADMAP.md must define at least one readiness gate")
        if not re.search(r"\bM[- ]?\d+\b|\bmilestone\b|마일스톤", roadmap, re.IGNORECASE):
            errors.append("ROADMAP.md must define at least one implementation milestone")

    if claude and len([line for line in claude.splitlines() if line.strip()]) > 12:
        warnings.append("CLAUDE.md is long; keep shared rules canonical in AGENTS.md")

    dates: dict[str, str] = {}
    dated_documents = ("GENESIS.md", "SYSTEM.md", "ROADMAP.md", "HANDOFF.md")
    for name in dated_documents:
        if name not in texts:
            continue
        match = re.search(r"\b(20\d{2}-\d{2}-\d{2})\b", texts[name])
        if match:
            dates[name] = match.group(1)
        else:
            warnings.append(f"{name} has no ISO as-of date")
    if len(set(dates.values())) > 1:
        errors.append(f"{', '.join(dated_documents)} use inconsistent as-of dates")

    return errors, warnings


def valid_fixture() -> dict[str, str]:
    return {
        "GENESIS.md": """# GENESIS\n\n**As of:** 2026-07-15\n\n## Identity\nFixture.\n## Decisions\nD-001 accepted.\n## Invariants\nPreserve human legibility under AGENTS.md.\n## Current Verified Facts\nTests exist.\n## Open Decisions\nDeployment is open.\n## File Map\nStructure: SYSTEM.md. Sequence: ROADMAP.md. Status: HANDOFF.md.\n""",
        "SYSTEM.md": """# SYSTEM\n\n**As of:** 2026-07-15\n\nSee GENESIS.md for invariants and ROADMAP.md for proposals.\n## Executables and Deployment Units\nOne CLI.\n## Capabilities and Use Cases\nValidate documents.\n## External Boundaries and Implementations\nFilesystem through pathlib.\n## State Ownership and Data Stores\nRepository files own state.\n## Request and Event Flows\nCLI request to validation result.\n## Workers and Background Tasks\nNone verified.\n## Lifecycle and Failure Domains\nProcess exits on validation failure.\n## Architecture Evidence\nscripts/validate_project_docs.py.\n## Unknowns and Verification Gaps\nNone verified.\n""",
        "ROADMAP.md": """# ROADMAP\n\n**As of:** 2026-07-15\n\n## Goal\nShip safely under GENESIS.md.\n## Current Baseline\nSYSTEM.md records the skeleton.\n## Gates and Milestones\nR-0: contract approved. M-1: implementation.\n## Execution Order\nR-0 → M-1.\n## Completion Evidence\nValidation passes.\n""",
        "HANDOFF.md": """# HANDOFF\n\n**As of:** 2026-07-15\n\n## Current State\nSee GENESIS.md, SYSTEM.md, and ROADMAP.md.\n## Next Actions\nImplement M-1.\n## Blockers and Open Limits\nNone verified.\n## Validation\nValidator passed.\n## Entry Points\nREADME.md.\n""",
        "AGENTS.md": """# AGENTS.md — Repository Working Rules\n\n## Start Here\nRead GENESIS.md → SYSTEM.md → ROADMAP.md → HANDOFF.md.\n## Working Modes\nDiscuss or implement within scope.\n## Boundaries and Rules\nPreserve user work.\n## Human Legibility Contract\nKeep the Composition Root visible. Obtain explicit approval before an architecture boundary change. Keep SYSTEM.md current. Report No change for unchanged entries.\n### System Changes\n#### Executables and Deployment Units\n#### Architecture Boundaries\n#### Public Surfaces\n#### Runtime Flow\n#### State and Side Effects\n#### Lifecycle\n#### External Dependencies\n#### Review Order\n## Validation\nRun tests.\n## Documentation Updates\nUpdate the owning document.\n""",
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

        roadmap = root / "ROADMAP.md"
        legacy_roadmap = root / "PRODUCT_ROADMAP.md"
        roadmap.rename(legacy_roadmap)
        errors, _ = validate(root)
        if not any("PRODUCT_ROADMAP.md" in error for error in errors):
            print("self-test failed to detect legacy roadmap")
            return 1
        legacy_roadmap.rename(roadmap)

        system = root / "SYSTEM.md"
        legacy_system = root / "SYSTEM_MAP.md"
        system.rename(legacy_system)
        errors, _ = validate(root)
        if not any("SYSTEM_MAP.md" in error for error in errors):
            print("self-test failed to detect legacy root system map")
            return 1
        legacy_system.rename(system)

        legacy_nested = root / "docs" / "system-map.md"
        legacy_nested.parent.mkdir()
        legacy_nested.write_text("# Legacy system map\n", encoding="utf-8")
        errors, _ = validate(root)
        if not any("docs/system-map.md" in error for error in errors):
            print("self-test failed to detect legacy nested system map")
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
