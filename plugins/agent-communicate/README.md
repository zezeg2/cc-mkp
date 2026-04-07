# agent-communicate

독립된 Claude Code 세션 간 1:1 통신 플러그인.

각 세션이 **자신의 프로젝트 컨텍스트를 유지한 채** 메시지를 주고받고, 파일을 공유하고, 자율적으로 협업할 수 있습니다.

---

## 왜 만들었나

Claude Code의 팀에이전트(Team) 기능은 하나의 세션에서 서브에이전트를 스폰합니다. 서브에이전트는 매번 제로 컨텍스트에서 시작하기 때문에, **서로 다른 프로젝트에서 각자 축적한 컨텍스트를 가지고 소통하는 것**이 어렵습니다.

```
팀에이전트:  세션 A → 서브에이전트 (제로 컨텍스트, 매번 새로 탐색)
이 플러그인:  세션 A ↔ 세션 B (각자의 프로젝트, 각자 축적한 컨텍스트)
```

**사용 예시:**
- 백엔드 세션이 30분간 서버 코드를 파악한 상태에서, 프론트엔드 세션에 API 스펙을 전달
- 프론트엔드 세션이 DTO 필드 추가를 백엔드 세션에 요청 → 백엔드가 자율적으로 코드 검색 후 응답
- 두 세션이 인증 방식에 대해 토론(debate) 후 합의 도출

---

## 설치

```bash
# 마켓플레이스에서 설치
/plugin install agent-communicate@cc-mkp

# 또는 로컬에서 직접 로드
claude --plugin-dir /path/to/agent-communicate
```

---

## 빠른 시작

### 1. 채널 열기 (터미널 A)

```
/agent-communicate:open --role backend
```

출력: `Channel ch-a1b2c3 opened. Run /enter ch-a1b2c3 in the other session.`

### 2. 채널 참여 (터미널 B)

```
/agent-communicate:enter ch-a1b2c3 --role frontend
```

출력: `Joined channel ch-a1b2c3. Partner: backend`

### 3. 대화

터미널 B에서:
```
백엔드에 user API 엔드포인트 목록 요청해줘
```

에이전트가 자동으로 `ask` 스킬을 사용해 메시지를 보내고, 백엔드 세션이 응답합니다.

### 4. 대화 확인

```
/agent-communicate:history
```

### 5. 채널 닫기

```
/agent-communicate:close
```

---

## 채널 스킬

에이전트가 상황에 따라 자율적으로 선택하는 통신 방식입니다.

### 기본 스킬

| 스킬 | 설명 | 응답 대기 |
|------|------|-----------|
| `ask` | 질문 → 응답 대기 | O (180초) |
| `tell` | 정보 전달, 응답 불필요 | X |

### 확장 스킬

| 스킬 | 설명 | 응답 대기 |
|------|------|-----------|
| `share` | 파일 공유 (10MB/파일, 50MB/채널) | X |
| `chat` / `chat:end` | 자유 대화 모드 (사용자 승인 없이 자율 교환) | - |
| `review` | 코드/설계 리뷰 요청 → 피드백 반환 | O (180초) |
| `delegate` | 작업 위임 → 자율 실행 → 결과 보고 | O (300초) |
| `debate --loop N` | 구조화된 토론, N라운드 후 자동 종료 (기본 3) | 자동 |

### 사용 예시

```
사용자: "프론트에 user.ts 보내줘"        → 에이전트가 share 선택
사용자: "프론트에 로그인 폼 검토 요청해"    → 에이전트가 review 선택
사용자: "프론트에 updatedAt 필드 추가해달라고 해" → 에이전트가 delegate 선택
사용자: "프론트랑 인증 방식 논의해줘"       → 에이전트가 debate 선택
```

---

## 커맨드

| 커맨드 | 설명 |
|--------|------|
| `/agent-communicate:open` | 채널 개설 (`--role` 필수) |
| `/agent-communicate:enter` | 채널 참여 (채널ID + `--role` 필수) |
| `/agent-communicate:close` | 채널 종료 및 데이터 삭제 |
| `/agent-communicate:status` | 활성 채널 목록 |
| `/agent-communicate:history` | 메시지 히스토리 조회 (`--lines` 선택, 기본 20) |

---

## 메시지 가시성

모든 수신/송신 메시지가 사용자에게 실시간 표시됩니다:

```
[수신] backend(ask): user API 엔드포인트 목록 알려줘
[송신] → backend(tell): Express.js 기반이야
[수신] backend(share): User 타입 정의
  [파일] user-type.ts
[수신] backend(delegate): updatedAt 필드 추가해줘
  ↩ msg-1775549780-249b31d8
```

에이전트가 자율적으로 대화하더라도 (chat, debate, delegate), 사용자는 항상 무슨 대화가 오가는지 확인할 수 있습니다.

---

## 아키텍처

```
~/.claude/agent-communicate/
├── channels/{channel-id}/       활성 채널 (진행 중)
│   ├── meta.json                채널 메타정보 (역할, 상태)
│   ├── host.jsonl               host → guest 메시지 (JSONL)
│   ├── guest.jsonl              guest → host 메시지 (JSONL)
│   ├── heartbeat/               연결 상태 감시
│   └── shared/files/            공유 파일 저장소
└── archive/{channel-id}/        종료된 채널 기록 (영구 보관)
```

- **파일 기반 통신**: 외부 서버/인프라 불필요
- **Continuous listener + notification watcher**: 메시지를 놓치지 않는 gap-free 폴링
  - listener-continuous.sh는 연속 실행, 변화 감지 시에만 알림
  - manifest.jsonl의 실시간 변화를 감시하는 notification watcher
  - 자율적 상호작용(debate, delegate) 중 메시지 손실 방지
- **heartbeat**: 30초마다 갱신, 300초 미갱신 시 연결 끊김 판정
- **채널 종료 시 자동 아카이빙**: 채널 종료 → `archive/` 이동 → `/history --list` 조회 가능

---

## 로드맵

```
v0.1.x  "통신이 된다"          ✓ 완료
v0.2.x  "자율적으로 된다"      ✓ 완료
v0.3.x  "체계적으로 된다"      ✓ 완료
v0.4.x  "여럿이 된다"          → 계획 중
v1.0.0  "프로덕션으로 된다"    → 계획 중
```

### v0.2.1 (완료)
- ✓ python3 가용성 검사
- ✓ manifest.jsonl flock 기반 잠금
- ✓ debate-loop.sh 자동 턴 관리
- ✓ 폴링 간격 설정 (AGENT_COMM_POLL_INTERVAL)

### v0.3.0 (완료)
- ✓ 양방향 자율 대화 루프 (--auto, --ttl 플래그, TTL 차감)
- ✓ 하드 상한선: 채널당 최대 20개 자동 메시지
- ✓ 스킬 체이닝 (review-fix, consult — chain-id/chain-step)
- ✓ 자율 루프 프로토콜 문서화 (open.md, enter.md)

### v0.4.0 (계획)
- 1:N 멀티세션 채널
- 발언권 분배 (라운드 로빈, 토큰 패싱, 리더 중재)
- 동기화 장벽 (전원 ack 후 다음 발언)
- 투표/의사결정
- 태스크 분배 (병렬 delegate)
- 리뷰 위원회

### v1.0.0 (계획)
- 채널 지속성 (세션 재시작 후 재접속)
- 채널 템플릿 (백엔드-프론트, 코드리뷰, 설계토론)
- team-orchestrator 플러그인 연동

자세한 내용: [ROADMAP.md](docs/ROADMAP.md)

---

## 문제 해결

### 채널이 갑자기 끊겼을 때
heartbeat 만료 (300초) 가능성. 에이전트가 메시지 처리에 오래 걸리면 heartbeat 갱신이 지연될 수 있습니다. 새 채널을 열어 재연결하세요 — 각 세션의 컨텍스트는 유지됩니다.

### 메시지가 수신되지 않을 때
listener-continuous.sh가 실행 중인지 확인하세요. `/agent-communicate:status`로 채널 상태를 확인할 수 있습니다.

### 상대 세션이 응답하지 않을 때
ask/review/delegate는 타임아웃이 있습니다 (180~300초). 타임아웃 후 "응답 없음"이 반환됩니다.

---

## 기술 스펙

- [SPEC.md](docs/SPEC.md) — 전체 기술 명세
- [ROADMAP.md](docs/ROADMAP.md) — 로드맵 및 설계 교훈

## 라이선스

MIT
