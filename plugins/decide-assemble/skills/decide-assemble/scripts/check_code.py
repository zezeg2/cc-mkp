#!/usr/bin/env python3
"""코드와 시험에서 금지 패턴을 찾는다(수락 기준 I2, I3, I6, T4).

사용: python3 check_code.py --core <순수 코어 경로...> [--runtime <워크플로우 경로...>] [--tests <시험 경로...>]

- core: domain·functions. 시계·난수·입출력·로그 호출과 runtime·어댑터·프레임워크 가져오기를 찾는다.
- runtime: 판단 함수를 부르는 줄에서 시계를 읽는 곳을 찾는다(경고).
- tests: 호출 검증 대역과 벽시계 대기를 찾는다.

여러 언어에서 흔한 표기를 문자열로 찾는 단서 검사다. 걸린 줄은 읽어서 확정하고,
걸리지 않았다고 해서 지켜졌다는 증명은 아니다. 찾은 것이 있으면 종료 코드 1.
"""
import argparse
import os
import re
import sys

CORE = [
    (r"\b(datetime|date)\.(now|today|utcnow)\s*\(|\btime\.time\s*\(|Date\.now\s*\(|new Date\s*\(\s*\)|\b(Instant|LocalDate|LocalDateTime|ZonedDateTime|OffsetDateTime)\.now\s*\(|currentTimeMillis|time\.Now\s*\(", "시계 직접 호출"),
    (r"\brandom\.|Math\.random|\bRandom\s*\(|\buuid\.uuid|randomUUID|UUID\.random", "난수·식별자 생성"),
    (r"\bprint\s*\(|console\.(log|error|warn)|System\.(out|err)|\blogging\.|\blogger\.|\blog\.(info|warn|error|debug)", "출력·로그"),
    (r"\bopen\s*\(|\brequests\.|\burllib|\bfetch\s*\(|\baxios\b|java\.(io|net|sql)\.|\bsocket\b|\bsqlite3\b|\bpsycopg|\bjdbc\b", "입출력·네트워크·저장소"),
    (r"^\s*(from|import)\s+.*\b(runtime|workflow|adapter|adapters|ports?|memory|infrastructure|controller|repository)\b|org\.springframework|@nestjs|\bdjango\b|\bflask\b|\bfastapi\b", "runtime·어댑터·프레임워크 가져오기"),
]
TESTS = [
    (r"assert_called|assert_not_called|assert_has_calls|call_count|\.verify\s*\(|\bverify\s*\(|toHaveBeenCalled|\bMagicMock\b|\bMock\s*\(|\bmock\.patch|@patch|\bjest\.fn\b|\bspyOn\b|\bmockk\b|Mockito", "호출 검증 대역"),
    (r"\bsleep\s*\(|Thread\.sleep|setTimeout\s*\(|\bdelay\s*\(", "벽시계 대기"),
]
CLOCK_READ = re.compile(r"\b(now|today|utcnow|currentTimeMillis)\s*\(")
DECIDE_CALL = re.compile(r"\bdecide_?\w*\s*\(")
EXT = (".py", ".ts", ".tsx", ".js", ".kt", ".java", ".scala", ".go", ".rb", ".cs", ".swift", ".rs")


def files(paths):
    for p in paths:
        if os.path.isfile(p):
            yield p
        for root, _, names in os.walk(p):
            for n in sorted(names):
                if n.endswith(EXT):
                    yield os.path.join(root, n)


def scan(paths, rules, label):
    found = 0
    for path in files(paths):
        for no, line in enumerate(open(path, encoding="utf-8", errors="replace"), 1):
            code = line.split("#")[0] if path.endswith(".py") else line.split("//")[0]
            for pattern, name in rules:
                if re.search(pattern, code):
                    print(f"{label} | {name} | {path}:{no} | {line.strip()[:120]}")
                    found += 1
    return found


def scan_decide_calls(paths):
    """판단 함수 호출의 인자 영역(여러 줄 포함)에서 시계를 읽는 곳을 찾는다."""
    found = 0
    for path in files(paths):
        text = open(path, encoding="utf-8", errors="replace").read()
        for m in DECIDE_CALL.finditer(text):
            line_start = text.rfind("\n", 0, m.start()) + 1
            if re.match(r"\s*(def|fun|function|func)\b", text[line_start:m.start() + 1]):
                continue  # 호출이 아니라 정의다
            depth, i = 1, m.end()
            while i < len(text) and depth:
                depth += {"(": 1, ")": -1}.get(text[i], 0)
                i += 1
            if CLOCK_READ.search(text[m.end():i]):
                no = text.count("\n", 0, m.start()) + 1
                first = text[line_start:text.find("\n", m.start())].strip()
                print(f"워크플로우(경고) | 판단 함수를 부르는 자리에서 시계를 읽는다 | {path}:{no} | {first[:120]}")
                found += 1
    return found


if __name__ == "__main__":
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("--core", nargs="*", default=[])
    ap.add_argument("--runtime", nargs="*", default=[])
    ap.add_argument("--tests", nargs="*", default=[])
    a = ap.parse_args()
    total = scan(a.core, CORE, "순수 코어") + scan_decide_calls(a.runtime) + scan(a.tests, TESTS, "시험")
    print(f"찾은 곳: {total}")
    sys.exit(1 if total else 0)
