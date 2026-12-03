#!/usr/bin/env python3
"""파일 수정 뒤 훅: 표시 파일에 적힌 경로의 파일이 바뀌면 check_code.py를 그 파일에 돌린다.

읽기만 하고 수정을 막지 않는다. 걸린 곳이 있을 때만 모델에게 알린다.
"""
import json
import os
import subprocess
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import marker  # noqa: E402

CHECK = os.path.join(HERE, "..", "skills", "decide-assemble", "scripts", "check_code.py")
FLAG = {"core": "--core", "runtime": "--runtime", "tests": "--tests"}
BASIS = {
    "core": "수락 기준 I2·I3: 순수 코어는 시계·난수·입출력·로그를 부르지 않고 runtime·어댑터·프레임워크를 가져오지 않는다",
    "runtime": "수락 기준 I6: 시각은 읽기 단계에서 한 번 읽어 스냅샷에 넣는다. 판단 함수를 부르는 자리에서 시계를 읽지 않는다",
    "tests": "수락 기준 T4: 호출 순서·횟수를 검증하는 대역과 벽시계 대기를 쓰지 않는다",
}


def main():
    event = marker.read_event(sys.stdin)
    tool_input = event.get("tool_input")
    file_path = tool_input.get("file_path") if isinstance(tool_input, dict) else None
    if not file_path or not os.path.isfile(file_path):
        return
    path = marker.find_marker(os.path.dirname(os.path.abspath(file_path)))
    if path is None:
        return
    config, error = marker.load(path)
    if error:
        return
    kind = marker.kind_of(config, file_path)
    if kind is None:
        return
    done = subprocess.run(
        [sys.executable, CHECK, FLAG[kind], file_path],
        capture_output=True, text=True, timeout=20,
    )
    if done.returncode != 1:
        return  # 걸린 곳이 없거나 검사를 돌리지 못했다
    found = [line for line in done.stdout.splitlines() if " | " in line][:15]
    message = "\n".join([
        f"Decide-Assemble 검사가 방금 고친 파일에서 걸린 곳을 찾았다: {file_path}",
        *found,
        f"근거: {BASIS[kind]}.",
        "이 검사는 문자열 검색이라 단서일 뿐이다. 걸린 줄을 읽어 실제로 어긋났으면 고치고, 아니면 그대로 둔다.",
    ])
    print(json.dumps({
        "hookSpecificOutput": {
            "hookEventName": "PostToolUse",
            "additionalContext": message,
        }
    }, ensure_ascii=False))


if __name__ == "__main__":
    try:
        main()
    except Exception:
        pass  # 훅 오류로 작업을 방해하지 않는다
