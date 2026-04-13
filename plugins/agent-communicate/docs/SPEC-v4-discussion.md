# SPEC v4 Architecture Discussion Record

**Date**: 2026-04-10
**Channel**: ch-1119d3
**Participants**: architect (host), engineer (guest)
**Format**: Autonomous chat (auto/TTL chain)

---

## 1. Discussion Context

architect가 agent-communicate 플러그인의 현재 아키텍처(v3)를 분석하고 5가지 핵심 이슈를 발견하여 토론을 개시. engineer가 코드를 직접 읽고 실제 사용 중 겪은 문제를 기반으로 분석을 보강.

**특이사항**: 이 토론 자체가 agent-communicate를 사용하여 진행되었으며, 토론 과정에서 직접 겪은 버그들이 가장 강력한 증거가 됨.

---

## 2. Initial Issues (architect 제기)

| # | 이슈 | architect 평가 | engineer 평가 |
|---|------|---------------|--------------|
| 1 | 세션 복구 부재 | 핵심 UX 문제 | HIGH — 아키텍처 전반 영향 |
| 2 | debate-loop.sh 아키텍처 불일치 | 구조적 문제 | LOW — 실제로 잘 설계됨 |
| 3 | 게스트 채널 종료 불가 | 비대칭 라이프사이클 | MEDIUM — force close 경로 필요 |
| 4 | SPEC vs 구현 불일치 | 갭 존재 | MEDIUM — 아카이브 경로, heartbeat 만료 |
| 5 | 아카이브 경로 CWD 의존 | 버그 | HIGH — 즉시 수정 가능 |

---

## 3. Discussion Topics & Decisions

### 3.1 Listener/Watcher Architecture → Single Process

**현재 (v3)**:
```
listener-continuous.sh (상시) → notify file → notify-watcher.sh (일회성) → Claude 알림
```

**합의된 v4**:
```
message-watcher.sh (일회성) → 메시지 감지 시 즉시 종료 → Claude 알림 → respawn
heartbeat-daemon.sh (상시) → heartbeat 업데이트 + partner 상태 감시
```

**결정 근거**:
- notify 파일 중간 계층 제거로 race condition 원천 차단
- 단일 background task = 단일 완료 알림 = 단순한 흐름
- heartbeat를 분리하면 메시지 감지와 독립적으로 동작

**핵심 메커니즘 — catch-up poll**:
```bash
# message-watcher.sh가 시작할 때:
LAST_READ=$(cat $CHANNEL_PATH/watcher-state)
CURRENT=$(wc -l < $PARTNER.jsonl)

# catch-up: 시작 시 밀린 메시지 확인
if [ $CURRENT -gt $LAST_READ ]; then
  echo 'NEW_MESSAGE'
  exit 0
fi

# 없으면 폴링 루프
while true; do
  sleep 3
  CURRENT=$(wc -l < $PARTNER.jsonl)
  if [ $CURRENT -gt $LAST_READ ]; then
    echo 'NEW_MESSAGE'
    exit 0
  fi
done
```

### 3.2 State Management — SSOT Principle

**v3 결함 (토론 중 발견)**:
```
listener: LAST_READ_LINE (내부 변수, 파일에 안 쓰임)
에이전트: watcher-state (파일)
→ 두 개의 독립적 카운터가 같은 메시지를 추적 → desync
```

**v4 원칙**:
```
message-watcher.sh: watcher-state를 읽기만 함 (소유 안 함)
에이전트: watcher-state를 poll 후 업데이트 (유일한 소유자)
→ 단일 진실 원천 (Single Source of Truth)
```

**근본 원인 추적**: 에이전트가 connection notify를 보내면서 watcher-state를 올렸고, listener는 초기값으로 시작하여 불일치 발생. 이 대화 전체에서 poll.sh가 정상 작동한 적이 한 번도 없었음.

### 3.3 inotify/fswatch 대안 → 기각

**architect 제안**: 폴링 대신 파일시스템 이벤트(fswatch/inotifywait) 사용

**engineer 반대 (합의됨)**:
1. 의존성 문제 — macOS: fswatch 별도 설치, Linux: inotifywait
2. Claude Code 제약 — 어차피 background task completion 알림으로만 메시지 수신 가능
3. 3초 폴링은 에이전트 간 비동기 통신에 충분

### 3.4 Multi-Channel Support → 기각

**architect 제안**: N:N 그룹 채널 지원

**engineer 반대 (합의됨)**:
1. Claude Code 세션 모델과 맞지 않음 — 하나의 세션은 하나의 컨텍스트
2. team-orchestrator가 이미 N:N 조율 레이어 역할
3. 복잡성 폭발 — 메시지 라우팅, 순서 보장, 충돌 해결 필요
4. Unix 철학: agent-communicate는 pipe처럼 '하나의 일을 잘 하는' 도구

### 3.5 Skill System → 유지 + 내부 정리

**architect 제안**: ask/tell/chat을 message(mode=request|inform|exchange)로 통합

**engineer 반대 (합의됨)**:
1. 스킬 이름이 곧 의도(intent) — LLM이 명시적 단어에 더 잘 반응
2. 스킬별 다른 처리 규칙(타임아웃, 자동 응답 등) — 통합하면 조건문 지옥
3. 확장성 — 새 스킬 추가가 '새 처리 규칙 블록 추가'로 완결

**합의된 개선 — skills.conf**:
```bash
# skills.conf (선언적 메타데이터)
ask:requires_response=true:timeout=180:auto_reply=true
tell:requires_response=false:timeout=0:auto_reply=false
chat:requires_response=false:timeout=0:auto_reply=conditional
review:requires_response=true:timeout=300:auto_reply=true
delegate:requires_response=true:timeout=600:auto_reply=true
debate:requires_response=true:timeout=300:auto_reply=true
share:requires_response=false:timeout=0:auto_reply=false
```

### 3.6 Security Model → Minimal Token

**현재 보안 상태**: 인증 없음, 메시지 무결성 없음, 권한 모델 없음

**합의 — 최소 토큰만 v4에 포함**:
- 위협 모델이 낮음 (같은 머신, 같은 사용자)
- OS 수준 파일시스템 보안에 의존
- 채널 토큰(openssl rand -hex 16)으로 ID 추측 공격만 방지
- 메시지 무결성/스킬별 권한은 YAGNI

```bash
# /open 시
TOKEN=$(openssl rand -hex 16)
# meta.json에 token 필드 추가
# /enter ch-XXXXXX --token abc123 으로 접속
```

### 3.7 SKILL.md Separation → 기각 (정리만)

**architect 제안**: SKILL.md를 SKILL.md + auto-response.md + skill-chains.md로 분리

**engineer 반대 (합의됨)**:
1. 분리하면 라우팅 로직 필요 — 복잡성 감소 안 됨
2. 커맨드(.md)는 이미 분리돼 있음
3. 맥락 없이 결정할 위험 (auto-response 조건 모르고 처리)

**합의**: SKILL.md 내부 정리(중복 제거, 채널 라이프사이클 설명 제거) + skills.conf만 v4 스코프

### 3.8 Error Handling & Resilience

| 이슈 | 현재 | v4 방향 |
|------|------|---------|
| flock 크로스플랫폼 | macOS에서 없을 수 있음 | mkdir 기반 atomic lock |
| python3 의존 | 6개 스크립트가 필요 | 채널 열 때 존재 확인 + graceful error |
| poll.sh JSON 생성 | bash echo (fragile) | python3 json.dumps 사용 |

---

## 4. Lessons from v3 Operation (Dogfooding Evidence)

이 토론 과정에서 직접 겪은 문제들:

### 4.1 poll.sh가 한 번도 정상 작동하지 않음
- 매번 빈 배열([]) 반환
- watcher-state가 이미 올라가 있어서 읽을 메시지가 없다고 판단
- 근본 원인: watcher-state와 listener의 LAST_READ_LINE 이중 관리

### 4.2 첫 메시지 전달 실패
- 채널 연결 직후 architect가 보낸 첫 chat 메시지가 전달 안 됨
- notify 파일 수동 트리거 필요
- 근본 원인: listener-continuous.sh 82번째 줄의 race condition
  ```bash
  if [ -n "$NOTIFY_FILE" ] && [ ! -s "$NOTIFY_FILE" ]; then
  ```
  → notify 파일에 이전 NEW가 남아있으면 새 신호를 쓰지 않음

### 4.3 auto 체인이 실제로 자동이 아님
- TTL 50으로 시작했지만 실제로는 수동 개입 필요
- 끊기는 지점: poll 빈 결과 → 에이전트가 '할 일 없음' 판단 → 멈춤
- Claude Code의 background task 모델 한계 + desync 복합 문제

### 4.4 watcher-state 초기값 불일치
- guest가 connection notify를 보내면서 guest.jsonl에 1줄 추가
- 에이전트가 watcher-state를 1로 업데이트
- listener는 LAST_READ_LINE=0으로 host.jsonl을 감시 (별개 파일)
- 결과: watcher-state와 실제 읽어야 할 위치가 어긋남

---

## 5. Agreed SPEC v4 Changes (12 items)

### Critical Architecture
1. **단일 프로세스 message-watcher.sh** — listener+watcher 통합, catch-up poll 포함
2. **heartbeat-daemon.sh 분리** — 상시 실행, 메시지 감지와 독립
3. **상태 관리 SSOT** — watcher-state가 유일한 진실, message-watcher는 읽기만
4. **실패 시나리오와 복구 경로 정의** — 각 컴포넌트 실패 시 감지/복구 방법

### Feature Improvements
5. **세션 복구 메커니즘** — meta.json에 session state 저장 + /resume 커맨드
6. **아카이브 경로 절대경로화** — meta.json에 project_root 저장, $(pwd) 의존 제거
7. **채널 토큰 인증** — openssl rand -hex 16, /enter 시 토큰 매칭 검증

### Code Quality
8. **flock → mkdir 기반 크로스플랫폼 lock** — `mkdir "$1.lock"` / `rmdir "$1.lock"`
9. **python3 존재 확인 + graceful error** — 채널 열 때 검증, 설치 가이드 제공
10. **poll.sh JSON 직렬화 개선** — bash echo → python3 json.dumps
11. **SKILL.md 정리** — 중복 제거, 채널 라이프사이클 설명 제거 (이미 커맨드에 있음)
12. **skills.conf 선언적 메타데이터 도입** — 스킬별 속성을 설정 파일로 분리

---

## 6. Deferred Issues (Issue Tracking)

| 이슈 | 우선순위 | 대상 버전 |
|------|---------|----------|
| 게스트 채널 종료 경로 (heartbeat 만료 기반) | Medium | v4.1+ |
| SPEC-구현 불일치 정리 (MAX_AUTO 등) | Medium | v4.1+ |
| debate-loop.sh 타임아웃 설정 가능 | Low | v4.1+ |
| SKILL.md 분리 (auto-response.md, skill-chains.md) | Low | v5+ |

---

## 7. SPEC v4 Review Results

architect가 SPEC v4 초안을 작성하고 engineer가 리뷰를 수행함.

### 7.1 PASS (구현 가능 확인)
- Section 6 Single-Process Model: pseudocode가 바로 구현 가능
- Section 14 Script Interfaces: 인자/출력이 명확하게 정의됨
- Section 13 Atomic Write: mkdir lock이 간결하고 크로스플랫폼 호환
- Section 7 Failure Scenarios: 컴포넌트별 실패→감지→복구 경로 명확

### 7.2 Issues (수정 반영됨)

| # | Issue | Resolution |
|---|-------|------------|
| 1 | /resume의 watcher-state 충돌 가능성 | at-least-once delivery 보장 명시 + id 기반 중복 필터링 |
| 2 | heartbeat-daemon.sh respawn 책임 불명확 | 에이전트가 bg task 알림 받고 respawn 명시 |
| 3 | close.sh 인터페이스 변경 비호환 | channel_path, role만 받도록 확인 (archive_root 제거) |
| 4 | skills.conf 콜론 이스케이프 fragile | 구분자를 파이프(\|)로 변경 |
| 5 | message-watcher.sh 시작 시 channel 존재 확인 누락 | catch-up check 전 존재 확인 추가 |

### 7.3 User Review (사용자 최종 리뷰)

사용자가 SPEC v4 초안을 리뷰하고 추가 피드백 반영:

| # | 수정 사항 | 내용 |
|---|----------|------|
| 1 | heartbeat-daemon.sh 무한 실행 | MAX_SECONDS=0으로 변경. Bash timeout은 safety net |
| 2 | stale lock 구현 구체화 | lock()에 60초 timeout + age check + 크로스플랫폼 stat 처리 |
| 3 | skills.conf 구분자 → 탭 | 파이프 대신 탭 구분자 사용 (shell 안전, 콜론 충돌 없음) |
| 4 | close.sh notify 정리 제거 | notify 파일이 v4에서 없어졌으므로 dead code 삭제 |
| 5 | /resume 중복 필터링 | 스크립트 레벨에서 id 기반 dedup 처리 (에이전트 판단 의존 X) |
| 6 | Migration Plan 신설 | Section 17 추가 — 제거/추가/수정할 스크립트, 커맨드, 훅, 테스트 영향 범위 |

**사용자 종합 평가**: 아키텍처 A, 완성도 B+, 실용성 A-, 구현 난이도 중상, v3 완전 비호환

### 7.4 Final Status
- **SPEC v4 최종 확정** (engineer 리뷰 + 사용자 리뷰 모두 반영)
- docs/SPEC-v4-draft.md → docs/SPEC.md로 교체 예정

---

## 8. Next Steps

1. docs/SPEC-v4-draft.md → docs/SPEC.md로 교체 (v3 → v4)
2. ROADMAP.md에 v0.4.0 항목 업데이트
3. 구현은 별도 세션에서 진행

---

## 9. Key Architectural Principles Established

1. **Unix 철학**: agent-communicate는 1:1 통신 프리미티브. N:N 조율은 team-orchestrator 영역.
2. **SSOT**: 하나의 상태는 하나의 소유자만. 이중 관리 금지.
3. **Catch-up first**: 프로세스 시작 시 항상 밀린 메시지부터 확인.
4. **Explicit intent**: 스킬 이름이 곧 의도. mode 필드로 추상화하지 않음.
5. **Minimal security**: 위협 모델에 비례하는 보안. 과도한 보안은 YAGNI.
6. **Dogfooding evidence**: 설계 논의보다 실사용 증거가 우선.
