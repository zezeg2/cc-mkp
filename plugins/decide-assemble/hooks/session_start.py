#!/usr/bin/env python3
"""세션 시작 훅: 표시 파일이 있는 저장소에서만 Decide-Assemble 스킬을 쓰라고 알린다.

읽기만 한다. 표시 파일이 없으면 아무것도 출력하지 않는다.
"""
import json
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import marker  # noqa: E402

LABELS = {"core": "순수 코어", "runtime": "워크플로우", "tests": "시험"}


def main():
    event = marker.read_event(sys.stdin)
    path = marker.find_marker(event.get("cwd") or os.environ.get("CLAUDE_PROJECT_DIR"))
    if path is None:
        return
    root = os.path.dirname(path)
    config, error = marker.load(path)
    lines = [
        f"이 저장소는 Decide-Assemble 방법론을 따른다(표시 파일: {path}).",
        "업무 흐름의 설계·구현·리뷰·시험을 할 때는 답하거나 코드를 고치기 전에 decide-assemble 스킬을 불러 따른다.",
        "작업을 여러 작업자에게 나눠 맡기거나 남이 만든 결과물을 검사·통합할 때는 decide-assemble-orchestrator 스킬을 불러 따른다.",
    ]
    if error:
        lines.append(f"주의: {error}. 고치기 전에는 수정 뒤 자동 검사가 돌지 않는다.")
    else:
        for kind, label in LABELS.items():
            if config[kind]:
                shown = ", ".join(os.path.relpath(p, root) for p in config[kind])
                lines.append(f"{label} 경로: {shown}")
        lines.append("위 경로의 파일을 고치면 검사 스크립트가 자동으로 돌고, 걸린 곳이 있으면 알려 준다.")
    print(json.dumps({
        "hookSpecificOutput": {
            "hookEventName": "SessionStart",
            "additionalContext": "\n".join(lines),
        }
    }, ensure_ascii=False))


if __name__ == "__main__":
    try:
        main()
    except Exception:
        pass  # 훅 오류로 세션을 방해하지 않는다
