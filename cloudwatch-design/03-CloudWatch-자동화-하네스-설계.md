# CloudWatch 모니터링 자동화 — 하네스 설계서

> 관련 노트: [[01-Harness-Engineering-개념]] · [[02-하네스-설계서-작성법]]
> 이 문서는 02 의 템플릿을 실제로 채운 첫 케이스.

---

## 0. 개요

- **목적**: AWS 계정의 신규/누락 리소스를 주기적으로 탐지하고, 팀 모니터링 정책에 맞는 CloudWatch 알람을 **IaC PR 형태로** 자동 제안한다.
- **대상 사용자**: SRE / 플랫폼 엔지니어 (PR 리뷰어 역할).
- **성공 기준**:
	- 신규 리소스가 배포된 후 **24h 이내** 모니터링 갭 PR 이 생성된다.
	- 사람 리뷰어는 PR 의 알람 추천 근거를 **5분 이내** 검증할 수 있다.
	- 자동 생성된 알람 중 false-positive 율 **20% 이하**.
- **비목표 (out of scope)**:
	- 알람 발생 시 자동 대응(자가 치유) — 이번 범위 아님.
	- 비용 최적화 추천 — 별도 자동화로 분리.
	- 멀티 계정 통합 — v1 은 단일 계정 한정.

---

## 1. 결정론 vs 판단 경계

| Step | 분류 | 구현 방식 | 비고 |
|---|---|---|---|
| AWS 리소스 인벤토리 수집 | **D** | Python 스크립트 + boto3 | `resourcegroupstaggingapi` 로 통합 조회 |
| 모니터링 대상 필터링 | **D** | 태그 규칙 (`Monitoring=required`) | 정책 파일에서 규칙 로드 |
| 기존 CloudWatch 알람 인벤토리 | **D** | `describe-alarms` 페이지네이션 | |
| 갭 계산 (모니터 누락 리소스) | **D** | 집합 연산 | |
| 리소스 유형별 적합 메트릭 매핑 | **D** | 정책 파일의 lookup table | EC2 → CPU/Status, RDS → Connections/CPU 등 |
| **임계값 추천** | **J** | 모델 + skill | 과거 메트릭 분포 + 팀 정책 참조 |
| **알람 명/설명 작성** | **J** | 모델 | 일관된 명명 규칙 따름 |
| Terraform 코드 생성 | **D** (반정형) | 템플릿 + 모델로 변수 채움 | HCL 템플릿 고정 |
| `terraform plan` 실행 | **D** | hook | |
| **PR 본문 작성** | **J** | 모델 | 변경 요약 + 추천 근거 + 리뷰 체크리스트 |
| PR 생성 | D + **H 게이트** | `gh pr create` | 사람 승인 후 머지 |
| `terraform apply` | **H** | CI 파이프라인 | 에이전트는 절대 직접 실행 안 함 |

**판단 영역 비중**: 전체 12 단계 중 3 단계만 J. **나머지는 모두 결정론** — 모델 호출 비용을 최소화한다.

---

## 2. 도구 카탈로그

| 도구                                           | 출처      | 용도                   | 위험도    | 사용         |
| -------------------------------------------- | ------- | -------------------- | ------ | ---------- |
| Read, Grep, Glob                             | builtin | 코드/정책 탐색             | 낮음     | ✅          |
| Edit, Write                                  | builtin | Terraform 코드 작성      | 낮음     | ✅          |
| `aws ec2 describe-*`                         | bash    | EC2 리소스 조회           | 낮음     | ✅          |
| `aws rds describe-*`                         | bash    | RDS 리소스 조회           | 낮음     | ✅          |
| `aws lambda list-*` / `get-*`                | bash    | Lambda 조회            | 낮음     | ✅          |
| `aws cloudwatch describe-alarms`             | bash    | 기존 알람 조회             | 낮음     | ✅          |
| `aws cloudwatch get-metric-statistics`       | bash    | 임계값 추천용 과거 메트릭       | 낮음     | ✅          |
| `aws resourcegroupstaggingapi get-resources` | bash    | 통합 인벤토리              | 낮음     | ✅          |
| `aws cloudwatch put-metric-alarm`            | bash    | 알람 직접 생성             | **높음** | ❌ (IaC 우회) |
| `aws cloudwatch delete-alarms`               | bash    | 알람 삭제                | **높음** | ❌          |
| `terraform fmt` / `validate` / `plan`        | bash    | 코드 검증                | 낮음     | ✅          |
| `terraform apply` / `destroy`                | bash    | 인프라 변경               | **치명** | ❌ (CI 전용)  |
| `gh pr create`                               | bash    | PR 생성                | 중간     | ✅ (`ask`)  |
| `gh pr merge` / `close`                      | bash    | PR 머지/닫기             | **높음** | ❌          |
| `git push` (feature 브랜치)                     | bash    | 브랜치 푸시               | 중간     | ✅ (`ask`)  |
| `git push --force`                           | bash    | 강제 푸시                | **치명** | ❌          |
| Subagent: Explore                            | builtin | Terraform 코드베이스 탐색   | 낮음     | ✅          |
| MCP: aws-docs                                | mcp     | CloudWatch 메트릭 문서 조회 | 낮음     | ✅          |

**빼앗은 도구의 정당화**: `put-metric-alarm` 같은 직접 변경 API 는 한 번 만들어진 알람의 출처를 추적할 수 없어 **드리프트와 감사 실패** 를 만든다. 모든 변경은 IaC PR 을 거쳐야 한다는 팀 원칙을 도구 레벨에서 강제.

---

## 3. 권한 정책

```json
{
  "permissions": {
    "allow": [
      "Read(*)",
      "Grep(*)",
      "Glob(*)",
      "Edit(*.tf)",
      "Write(*.tf)",
      "Bash(aws ec2 describe-*:*)",
      "Bash(aws rds describe-*:*)",
      "Bash(aws lambda list-*:*)",
      "Bash(aws lambda get-*:*)",
      "Bash(aws cloudwatch describe-*:*)",
      "Bash(aws cloudwatch get-metric-statistics:*)",
      "Bash(aws resourcegroupstaggingapi get-resources:*)",
      "Bash(terraform fmt:*)",
      "Bash(terraform validate:*)",
      "Bash(terraform plan:*)",
      "Bash(git status:*)",
      "Bash(git diff:*)",
      "Bash(git checkout -b *:*)",
      "Bash(git add *.tf:*)",
      "Bash(git commit:*)"
    ],
    "ask": [
      "Bash(git push:*)",
      "Bash(gh pr create:*)"
    ],
    "deny": [
      "Bash(aws cloudwatch put-*:*)",
      "Bash(aws cloudwatch delete-*:*)",
      "Bash(terraform apply:*)",
      "Bash(terraform destroy:*)",
      "Bash(git push --force*:*)",
      "Bash(git push -f*:*)",
      "Bash(gh pr merge:*)",
      "Bash(gh pr close:*)",
      "Bash(rm -rf *:*)"
    ]
  }
}
```

**방어 원칙**:
- `deny` 는 `allow` 보다 항상 우선 → 실수로 광범위 allow 가 들어가도 안전.
- AWS 쓰기 API (`put-*`, `delete-*`, `create-*`) 는 일괄 deny.
- IaC 적용은 CI 만의 책임 — 에이전트는 코드 작성까지.

---

## 4. Hook 설계

| 이벤트 | Hook | 동작 | 의도 |
|---|---|---|---|
| `UserPromptSubmit` | `inject-monitoring-policy` | `policies/monitoring.md` 와 현재 freeze 상태를 컨텍스트에 주입 | 매번 "정책 읽어" 안 해도 일관성 확보 |
| `PreToolUse` (`Edit`/`Write` on `*.tf`) | `tf-fmt-precheck` | 작성될 코드를 `terraform fmt -check` 로 검증, 실패 시 차단 | 포맷 일탈 차단 |
| `PostToolUse` (`Write` on `*.tf`) | `tf-validate-and-plan` | `terraform validate` → `plan` 실행, 결과를 다음 모델 입력에 첨부 | 모델이 변경 영향을 즉시 인지 |
| `PreToolUse` (`Bash` matching `gh pr create`) | `pr-checklist-guard` | PR 본문에 필수 섹션(추천 근거/리스크/롤백) 존재 확인 | 본문 누락 차단 |
| `PostToolUse` (`Bash` matching `gh pr create`) | `notify-slack` | Slack `#monitoring-bot` 에 PR 링크 게시 | 리뷰어 즉시 인지 |
| `Stop` | `audit-log` | 세션 도구 호출/판단 근거를 S3 `claude-audit/<date>/` 업로드 | 사후 감사 |
| `Stop` | `cost-emit` | 토큰/호출 수를 CloudWatch metric 으로 emit | 비용 추적 |

**Hook 운영 원칙**:
- 모든 hook 은 **종료 코드 + stderr 로 사유** 를 남긴다 → 디버깅 가능성 확보.
- Hook 자체에는 retry 없음 — 실패는 명확히 실패로 보이게.
- Hook 스크립트는 별도 저장소(`.claude/hooks/`) 에서 버전 관리.

---

## 5. 컨텍스트 정책

| 컨텍스트 | 로드 방식 | 추정 토큰 | 비고 |
|---|---|---|---|
| `CLAUDE.md` | always | ~600 | 프로젝트 헌장 (어떤 톤·코드 스타일) |
| `policies/monitoring.md` | UserPromptSubmit hook | ~1,800 | 메트릭 매핑·임계값 가이드 |
| 현재 freeze 상태 | UserPromptSubmit hook | ~50 | "지금 머지 가능한가?" 즉답 |
| Terraform 모듈 README | on demand (Read) | 가변 | 모델이 필요시 |
| AWS 리소스 raw 인벤토리 | **subagent 위임 결과만** | ~2k 요약 | 수천 줄 raw JSON 은 메인 컨텍스트 진입 금지 |
| 과거 CloudWatch 메트릭 | **subagent 위임 결과만** | ~1k 통계 요약 | p50/p95/p99 + 분포만 |
| Terraform plan 출력 | PostToolUse hook | 가변 (보통 1-3k) | 변경 라인만 추출해서 첨부 |

**컨텍스트 예산 가이드**:
- 메인 컨텍스트는 **세션당 30k 토큰 이내** 유지를 목표.
- 초과 시 Explore subagent 로 위임 → 요약만 받기.
- raw 데이터(JSON, 로그, plan 전문)는 절대 메인에 두지 않는다.

---

## 6. 메모리 스키마

| 타입 | 저장 대상 | 저장 안 함 |
|---|---|---|
| **user** | 사용자가 담당하는 AWS 계정 ID, 선호 IaC 도구(Terraform/CDK), 알림 채널 | 일시적 작업 내용 |
| **feedback** | "임계값 추천 시 항상 과거 30일 메트릭 분포를 근거로 제시하라", "PR 본문은 한국어로", "Lambda 알람은 cold-start 우회 수단 제안 포함" | 일회성 교정 |
| **project** | 진행 중인 마이그레이션, 모니터링 freeze 기간(시작/종료 절대 날짜), 관련 Jira 에픽 | 어제 본 PR 목록, 일시적 상태 |
| **reference** | 모니터링 정책 위키 URL, Grafana 대시보드 링크, 온콜 런북 위치 | — |

**메모리 운영 원칙**:
- 메모리 인덱스(`MEMORY.md`) 는 200줄 이내 유지.
- "freeze 가 풀렸다" 같은 상태 변경은 즉시 업데이트 — 안 그러면 잘못된 회상으로 사고.
- 진행 중 작업(plan/task) 은 메모리가 아니라 **Plan/Todo 도구** 로 관리.

---

## 7. 관측 가능성

| 항목 | 도구 | 위치 | 보존 |
|---|---|---|---|
| Tool 호출 로그 | Stop hook | S3 `claude-audit/<yyyy-mm-dd>/<session-id>.jsonl` | 90일 |
| 판단 근거 (J 단계 출력) | PostToolUse hook | 위 동일 jsonl 에 추가 | 90일 |
| PR 생성 알림 | PostToolUse hook | Slack `#monitoring-bot` | — |
| 토큰/비용 메트릭 | Stop hook | CloudWatch namespace `Claude/Monitoring`, dashboard `claude-cost` | 1년 |
| 실패 hook | hook stderr | CloudWatch Logs `/claude/hooks/<hook-name>` | 30일 |
| 대화 transcript | 자동 | local `.claude/transcripts/` + 주간 S3 동기화 | 30일 (로컬), 90일 (S3) |
| PR 머지 후 false-positive 추적 | 별도 잡 | DynamoDB 테이블 `monitoring-fp-stats` | 영구 |

**알림 정책**:
- Hook 실패 → Slack `#monitoring-bot` 즉시 (info)
- Deny 규칙 트리거 → Slack `#sec-alerts` (warning, 사람이 시도한 적 없는 경우 의심)
- 비용 spike (일일 평균 대비 3σ 초과) → 온콜 페이지

**재현 절차**:
1. `claude-audit` S3 에서 해당 세션 jsonl 다운로드
2. transcript 와 합쳐 입력 시퀀스 복원
3. 같은 모델·하네스 버전으로 재실행 → 차이 분석

---

## 8. 리스크 & 미해결 질문

| 리스크                      | 영향     | 현재 완화책                         | 미해결                        |
| ------------------------ | ------ | ------------------------------ | -------------------------- |
| 모델이 잘못된 임계값 추천 → 알람 폭주   | 중      | PR 리뷰, false-positive 추적       | 자동 회귀 테스트 부재               |
| AWS API 비용 (인벤토리 수집 빈도)  | 낮      | 일 1회 스케줄, 캐시                   | 캐시 무효화 정책 미정               |
| 정책 파일이 코드와 괴리            | 중      | UserPromptSubmit hook 으로 매번 주입 | 정책 변경 시 기존 알람 마이그레이션 전략 없음 |
| Subagent 요약 손실로 중요 신호 누락 | 중      | 요약 시 "이상치/경고" 섹션 강제            | 손실 측정 메트릭 없음               |
| 멀티 계정 확장 시 권한 모델 재설계 필요  | 낮 (현재) | v1 단일 계정 한정                    | 확장 시점 미정                   |

**열린 질문**:
- 임계값 추천 시 모델이 사용해야 할 과거 데이터 윈도우(7일/30일/90일)는?
- 신규 리소스 알림 PR 을 자동으로 묶을지(주간 배치) vs 개별 PR 로 즉시 낼지?
- 추천이 거부된 케이스를 모델에게 어떻게 피드백할지 (RLHF 루프 미구축)?

---

## 9. 매핑: 설계서 → 산출물

| 설계서 섹션 | 실제 파일 |
|---|---|
| 1. 결정론 vs 판단 경계 | `scripts/monitor_audit.py` (D 부분), `.claude/skills/monitoring-recommend/` (J 부분) |
| 2. 도구 카탈로그 | `.claude/settings.json` (allow/ask/deny) |
| 3. 권한 정책 | 동일 |
| 4. Hook 설계 | `.claude/hooks/*.sh`, `.claude/settings.json` 의 `hooks` 섹션 |
| 5. 컨텍스트 정책 | `CLAUDE.md`, `policies/monitoring.md`, hook 의 컨텍스트 주입 로직 |
| 6. 메모리 스키마 | `~/.claude/memory/` 의 user/feedback/project/reference 파일 |
| 7. 관측 가능성 | `.claude/hooks/audit-log.sh`, CloudWatch 대시보드 IaC |

---

## 10. 버전 이력

- **v0.1** (2026-04-20): 초안. 단일 계정, EC2/RDS/Lambda 대상.
- (예정) v0.2: 정책 변경 시 기존 알람 마이그레이션 전략 추가
- (예정) v0.3: 멀티 계정 권한 모델

---

## 다음 단계

이 설계서를 합의한 후:
1. `.claude/settings.json` 작성 (3장)
2. Hook 스크립트 작성 (4장) — 가장 위험·복잡한 부분이므로 단위 테스트 포함
3. `policies/monitoring.md` 작성 — 결정론적 매핑 + 판단 가이드
4. Skill 작성: `monitoring-recommend` (임계값 추천 J 단계)
5. End-to-end dry-run: 테스트 계정에서 PR 생성까지 자동, 머지는 수동으로 검증

→ 다음 노트(예정): `04-구현-체크리스트-및-운영.md`
