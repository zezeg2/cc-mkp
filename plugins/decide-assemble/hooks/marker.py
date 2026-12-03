"""표시 파일(.decide-assemble.json)을 찾고 읽는다. 두 훅이 함께 쓴다.

표시 파일이 없는 저장소에서는 훅이 아무것도 하지 않는다.
"""
import json
import os

MARKER = ".decide-assemble.json"
KINDS = ("core", "runtime", "tests")


def read_event(stream):
    """훅이 stdin으로 받는 JSON. 읽지 못하면 빈 값."""
    try:
        event = json.load(stream)
    except Exception:
        return {}
    return event if isinstance(event, dict) else {}


def find_marker(start):
    """start에서 위로 올라가며 표시 파일을 찾는다. 없으면 None."""
    current = os.path.abspath(start or os.getcwd())
    while True:
        candidate = os.path.join(current, MARKER)
        if os.path.isfile(candidate):
            return candidate
        parent = os.path.dirname(current)
        if parent == current:
            return None
        current = parent


def load(marker_path):
    """(경로 설정, 오류 문장). 설정은 종류별 절대 경로 목록이다."""
    root = os.path.dirname(marker_path)
    try:
        with open(marker_path, encoding="utf-8") as handle:
            raw = json.load(handle)
    except Exception as error:
        return None, f"{MARKER}을 읽지 못했다: {error}"
    if not isinstance(raw, dict):
        return None, f"{MARKER}의 최상위는 객체여야 한다"
    config = {}
    for kind in KINDS:
        value = raw.get(kind, [])
        if not isinstance(value, list) or not all(isinstance(v, str) for v in value):
            return None, f"{MARKER}의 {kind}는 경로 문자열의 목록이어야 한다"
        config[kind] = [os.path.normpath(os.path.join(root, v)) for v in value]
    return config, None


def kind_of(config, file_path):
    """파일이 속한 종류. 가장 길게 맞는 경로를 따른다(코어 폴더 안의 시험 폴더는 시험이다)."""
    target = os.path.normpath(os.path.abspath(file_path))
    best, best_len = None, -1
    for kind in KINDS:
        for base in config[kind]:
            if (target == base or target.startswith(base + os.sep)) and len(base) > best_len:
                best, best_len = kind, len(base)
    return best
