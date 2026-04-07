# Background Event Notification Pattern

Claude Code의 background task에서 중간 이벤트를 메인 에이전트에 알리는 패턴.

---

## 문제

Claude Code의 `Bash run_in_background`는 **task 완료 시에만** 메인 에이전트에 알림을 준다. 장시간 실행되는 프로세스(폴링, 모니터링, 스트리밍)에서 중간 이벤트가 발생해도 메인은 알 수 없다.

```
문제 상황:

메인 에이전트
  └─ Bash run_in_background: 장시간 프로세스
       ├─ 이벤트 발생! → stdout에 출력
       ├─ 이벤트 발생! → stdout에 출력
       └─ (아직 실행 중... 알림 없음)

  메인: "..." (이벤트를 모름)
```

### 순진한 접근법과 한계

**접근 1: 이벤트마다 종료-재스폰**
```
프로세스 → 이벤트 감지 → exit → 알림 → 재스폰
```
- 알림은 오지만, **종료~재스폰 사이 공백**(3~30초)에 이벤트 유실 가능
- 재스폰 비용이 크면(초기화, 상태 복구) 비효율적

**접근 2: 종료하지 않고 계속 실행**
```
프로세스 → 이벤트 감지 → stdout 출력 → 계속 실행
```
- 공백 없지만, **메인에 알림이 안 옴** (task 미완료)
- output 파일에 데이터는 쌓이지만 읽을 트리거 없음

---

## 패턴: Continuous Process + Notify File + Watcher

두 프로세스를 조합하여 양쪽 장점을 취한다:

```
Continuous Process (background, 장시간 실행)
  ├─ 핵심 로직 수행 (폴링, 모니터링 등)
  ├─ 이벤트 감지 → output 파일에 기록
  └─ notify 파일에 신호 기록 ("NEW")

Notification Watcher (background, 경량)
  ├─ notify 파일을 1초 간격으로 감시
  └─ 내용 감지 → 즉시 exit → 메인에 자동 알림!

메인 에이전트
  ← watcher 완료 알림 수신
  ├─ output 파일에서 새 데이터 읽기
  └─ watcher만 재스폰 (process는 그대로)
```

### 핵심 원리

| 구성 요소 | 역할 | 생명주기 |
|-----------|------|----------|
| Continuous Process | 실제 작업 수행 + 이벤트 기록 | 장시간 (종료 안 함) |
| Notify File | 프로세스 → watcher 신호 전달 | 파일 (공유 자원) |
| Watcher | 신호 감지 → exit → 알림 트리거 | 짧음 (신호마다 재스폰) |

**재스폰 대상이 무거운 프로세스에서 가벼운 watcher로 바뀐다.**

---

## 동작 흐름

```
시간 →

Process:  [시작]──폴링──폴링──이벤트!──폴링──폴링──이벤트!──폴링──...
                              │                        │
                              ├─ output에 기록          ├─ output에 기록
                              └─ notify에 "NEW"        └─ notify에 "NEW"

Watcher1: [시작]──감시──감시──감지!──[exit]
                                      │
                                      └─ 메인에 자동 알림

메인:                                 ← 알림 수신
                                      ├─ output 읽기
                                      └─ Watcher2 스폰

Watcher2:                                    [시작]──감시──감지!──[exit]
                                                                   │
                                                                   └─ 메인에 자동 알림
메인:                                                              ← 알림 수신
```

---

## 최소 구현

### 1. Continuous Process

```bash
#!/bin/bash
# continuous-process.sh <notify_file>

NOTIFY_FILE="$1"

while true; do
  # 핵심 로직 (예: 파일 변경 감시)
  if [ 변경_감지 ]; then
    echo "이벤트 데이터" # stdout → output 파일로 리다이렉트됨

    # watcher에 신호
    echo "NEW" > "$NOTIFY_FILE"
  fi

  sleep 3
done
```

### 2. Notification Watcher

```bash
#!/bin/bash
# notify-watcher.sh <notify_file> <output_file> <last_processed_line>

NOTIFY_FILE="$1"
OUTPUT_FILE="$2"
LAST_PROCESSED="${3:-0}"

# 주의: 시작 시 notify 파일을 클리어하지 않음 (race condition 방지)

while true; do
  if [ -s "$NOTIFY_FILE" ]; then
    # 새 데이터 출력
    TOTAL=$(wc -l < "$OUTPUT_FILE" | tr -d ' ')
    if [ "$TOTAL" -gt "$LAST_PROCESSED" ]; then
      tail -n +$((LAST_PROCESSED + 1)) "$OUTPUT_FILE"
      echo "PROCESSED_THROUGH: $TOTAL"
    fi
    > "$NOTIFY_FILE"  # 클리어
    exit 0            # 이 exit이 메인에 알림을 트리거
  fi
  sleep 1
done
```

### 3. 메인 에이전트에서 사용

```bash
# 1. Process 시작
bash continuous-process.sh /tmp/notify-file \
  run_in_background timeout:1800000
# → output 파일 경로 기록

# 2. Watcher 시작
bash notify-watcher.sh /tmp/notify-file {output_file} 0 \
  run_in_background

# 3. Watcher 완료 알림 수신 시
#    → output 읽기
#    → PROCESSED_THROUGH 값 추출
#    → Watcher 재스폰 (Process는 그대로)
bash notify-watcher.sh /tmp/notify-file {output_file} {processed_through} \
  run_in_background
```

---

## 주의사항

### Race Condition: Watcher 시작 시 Notify 파일 클리어 금지

```
잘못된 코드:
  > "$NOTIFY_FILE"  # 시작 시 클리어
  while ...; do
    if [ -s "$NOTIFY_FILE" ]; then  # 체크

문제: Process가 이미 써놓은 신호를 Watcher가 클리어해버림
해결: 시작 시 클리어하지 않고, exit 직전에만 클리어
```

### Watcher 재스폰 타이밍

Watcher가 exit한 후 메인이 재스폰하기까지 짧은 공백이 있다. 이 사이에 Process가 notify에 쓰면, 다음 Watcher가 시작할 때 이미 내용이 있으므로 **즉시 감지**된다. 신호 유실 없음.

### Output 파일 누적

Process가 종료하지 않으므로 output 파일이 계속 커진다. `PROCESSED_THROUGH` 오프셋으로 이미 읽은 부분을 건너뛰지만, 매우 장시간 실행 시 파일 크기에 주의.

### Process 종료 시

Process가 종료하면 (타임아웃, 에러 등) 별도의 background task 완료 알림이 온다. Watcher와 독립적으로 처리.

---

## 적용 사례

### agent-communicate 플러그인

```
listener-continuous.sh (Continuous Process)
  ├─ 채널 메시지 파일 3초 폴링
  ├─ 메시지 감지 → ---NEW_MESSAGES--- 블록 출력
  └─ notify 파일에 "NEW" 기록

notify-watcher.sh (Watcher)
  ├─ notify 파일 1초 감시
  └─ 감지 → listener output에서 새 메시지 블록 추출 → exit

메인 에이전트
  ← watcher 완료 → 메시지 처리 → watcher만 재스폰
```

이전에는 listener가 메시지 1건 감지 시 종료 → 재스폰하여 3~30초 공백이 발생했으나, 이 패턴으로 **공백 0 + 자동 알림**을 모두 달성.

---

## 이 패턴이 유용한 경우

- 파일 변경 감시 (빌드, 테스트 결과 모니터링)
- 외부 프로세스 로그 스트리밍
- 주기적 상태 체크 (서버 헬스, 배포 상태)
- 채널/큐 폴링 (메시지, 이벤트)

공통점: **장시간 실행 + 중간 이벤트 알림 필요 + Claude Code background task 환경**

---

## 비교 요약

| 패턴 | 공백 | 알림 | 재스폰 비용 | 복잡도 |
|------|------|------|------------|--------|
| 종료-재스폰 | 3~30초 | 자동 | 높음 (전체 재시작) | 낮음 |
| 연속 실행 | 없음 | 없음 | 없음 | 낮음 |
| **연속 + watcher** | **없음** | **자동** | **최소 (watcher만)** | 중간 |
