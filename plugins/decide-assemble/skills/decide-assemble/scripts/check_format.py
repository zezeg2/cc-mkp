#!/usr/bin/env python3
"""결과물 문서가 부록 G의 절 구성과 표 열을 따르는지 검사한다(수락 기준 D1).

사용: python3 check_format.py <문서 경로> <design|review|testplan|analysis>
어긋난 항목이 있으면 종료 코드 1.
"""
import re
import sys

SEQ = {
    "design": ["가정과 열린 질문", "흐름과 원형", "의무", "횡단 의무", "계약", "저장 제약", "필수 시험", "만들지 않는 것"],
    "review": ["가정과 열린 질문", "결론", "문제 목록", "판단 목록", "흐름과 원형", "고치는 구조", "횡단 의무", "필수 시험", "만들지 않는 것"],
    "testplan": ["가정과 열린 질문", "흐름과 원형", "판단 목록", "필수 시험", "만들지 않는 것", "변경 영향표"],
    "analysis": ["가정과 열린 질문", "범위와 읽은 것", "도메인 지도", "흐름 지도", "현행 판단", "횡단 지도", "의무 목록", "효과 중복 지점", "빈틈과 의도", "전수성 점검"],
}
COLS = {
    "가정과 열린 질문": ["가정 또는 질문", "답이 달라지면 바뀌는 것"],
    "흐름과 원형": ["흐름", "명령", "원형", "판단"],
    "판단 목록": ["판단 함수", "단계", "입력 사실", "결과의 경우"],
    "필수 시험": ["층", "시험", "근거"],
    "만들지 않는 것": ["만들지 않는 것", "이유"],
    "도메인 지도": ["개념", "상태", "규칙", "근거"],
    "흐름 지도": ["흐름", "진입점", "읽는 데이터", "쓰는 데이터", "외부 호출", "근거"],
    "현행 판단": ["위치", "판단", "비교하는", "결과의 경우"],
    "횡단 지도": ["횡단 의무", "지키는 곳", "근거"],
    "의무 목록": ["의무", "흐름", "근거"],
    "효과 중복 지점": ["지점", "식별 키", "근거"],
    "빈틈과 의도": ["관찰", "분류", "근거"],
    "전수성 점검": ["대상", "전체 수", "지도에 담긴 수"],
}


def check(path, kind):
    lines = open(path, encoding="utf-8").read().split("\n")
    heads, in_fence = [], False
    for i, line in enumerate(lines):
        if line.startswith("```"):
            in_fence = not in_fence
        if not in_fence and re.match(r"^## (?!#)", line):
            heads.append((re.sub(r"^##\s*(\d+[.)]?\s*)?", "", line).strip(), i))
    names = [h[0] for h in heads]
    core = [n for n in names if n != "덧붙임"]
    results = [("절 제목과 순서가 정해진 구성과 같다", core == SEQ[kind], f"실제: {names}")]

    def body(name):
        for k, (title, i) in enumerate(heads):
            if title == name:
                end = heads[k + 1][1] if k + 1 < len(heads) else len(lines)
                return "\n".join(lines[i + 1:end])
        return None

    for name, cols in COLS.items():
        if name not in SEQ[kind]:
            continue
        text = body(name)
        if text is None:
            results.append((f"'{name}' 절의 표가 정해진 열을 가진다", False, "절이 없다"))
            continue
        rows = [l for l in text.split("\n") if l.strip().startswith("|") and not re.match(r"^\s*\|[\s:|-]+\|\s*$", l)]
        first = rows[0] if rows else ""
        results.append((f"'{name}' 절의 표가 정해진 열을 가진다", bool(first) and all(c in first for c in cols), f"표 머리: {first[:100]}"))
    if "덧붙임" in names:
        n = len([l for l in (body("덧붙임") or "").split("\n") if l.strip()])
        results.append(("'덧붙임' 절이 다섯 줄 이내다", n <= 5, f"{n}줄"))
        results.append(("'덧붙임'이 마지막 절이다", names[-1] == "덧붙임", f"마지막 절: {names[-1]}"))
    return results


if __name__ == "__main__":
    if len(sys.argv) != 3 or sys.argv[2] not in SEQ:
        sys.exit(__doc__)
    failed = 0
    for text, ok, evidence in check(sys.argv[1], sys.argv[2]):
        print(("통과" if ok else "어긋남"), "|", text, "|", evidence)
        failed += 0 if ok else 1
    sys.exit(1 if failed else 0)
