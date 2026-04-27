# Harness Engineering

Claude Code의 행동을 코드로 제어하는 7가지 레이어(Permissions, Hooks, Skills, Instructions, Subagents, Memory, MCP)를 학습하고 실전에 적용하는 워크스페이스.

핵심 철학: "모델에게 말로 하지 마, 코드로 막아라"

## 디렉토리 구성

```
harness-engineering/
├── harness-design/          # 설계 문서 (Obsidian 노트 9편)
├── harness-practice/        # 개별 레이어 실습
│   ├── CLAUDE.md            # Instructions 레이어 실습
│   ├── sample.py            # Skill 실습용 나쁜 코드
│   ├── services/            # 보안 취약점이 있는 예제 코드 (api/auth/database)
│   └── .claude/
│       ├── settings.json    # Permissions + Hook 등록
│       ├── hooks/log-bash.sh
│       └── skills/code-reviewer/SKILL.md
├── cloudwatch-practice/     # 종합 실습 (Terraform + 하네스 전체 조합)
│   ├── CLAUDE.md            # 프로젝트 지침
│   ├── policies/monitoring.md  # 모니터링 정책 (메트릭 매핑·임계값·명명규칙)
│   ├── environments/dev/    # Terraform 코드 (VPC/EC2/ALB/RDS/CloudWatch)
│   ├── .mcp.json            # CloudWatch MCP 서버 연결
│   └── .claude/
│       ├── settings.json    # Permissions (AWS 읽기만) + Hook 등록
│       ├── hooks/
│       │   ├── audit-log.sh    # PreToolUse: Bash 호출 감사 로그
│       │   └── tf-validate.sh  # PostToolUse: .tf 파일 작성 후 자동 validate
│       ├── skills/monitoring-recommend/SKILL.md  # 모니터링 갭 분석 스킬
│       └── commands/monitoring-recommend.md      # 슬래시 커맨드
└── cloudwatch-monitor/      # (예비 — 현재 미사용)
```

| 폴더 | 역할 |
|------|------|
| `harness-design/` | 하네스 설계 문서 (Obsidian 노트 9편). 개념 → 설계법 → CloudWatch 케이스 → 구현 체크리스트 → 실습 가이드. |
| `harness-practice/` | 개별 레이어 실습. Permissions → Hooks → Skills → Instructions 순서로 각 레이어를 따로 만들어보며 원리 체득. |
| `cloudwatch-practice/` | 종합 실습. 설계 문서의 내용을 실제 Terraform + 하네스 7개 레이어로 구현한 프로젝트. |

## 학습 순서

1. `harness-design/00-INDEX.md` 정독 — 하네스 엔지니어링 개념, 4원칙, 7가지 질문
2. `harness-practice/` — 4단계 개별 실습 (Permissions → Hooks → Skills → Instructions)
3. `cloudwatch-practice/` — 7개 레이어를 실전 프로젝트에서 조합

## 7개 레이어 요약

| 레이어 | 역할 | 대표 파일 | 실습 위치 |
|--------|------|-----------|-----------|
| Permissions | 도구 호출 허용/차단 | `.claude/settings.json` | harness-practice (rm/curl 차단), cloudwatch-practice (AWS 쓰기 차단) |
| Hooks | 도구 호출 전후 자동 스크립트 | `.claude/hooks/*.sh` | harness-practice (Bash 로그), cloudwatch-practice (감사 로그 + tf validate) |
| Skills | 특정 작업 시 호출되는 절차서 | `.claude/skills/*/SKILL.md` | harness-practice (code-reviewer), cloudwatch-practice (monitoring-recommend) |
| Instructions | 세션마다 항상 주입되는 원칙 | `CLAUDE.md` | harness-practice, cloudwatch-practice 각각 프로젝트 지침 |
| Subagents | 대량 데이터 처리 위임 | CLAUDE.md에서 위임 원칙 정의 | cloudwatch-practice (인벤토리 수집을 Explore 에이전트에 위임) |
| Memory | 세션 간 유지되는 기억 | `~/.claude/projects/<project>/memory/` | 학습 진행 상황·피드백 저장 |
| MCP | 외부 시스템 연결 | `.mcp.json` | cloudwatch-practice (awslabs.cloudwatch-mcp-server) |

## harness-practice 실습 내용

4단계로 각 레이어를 개별 체험:

| 단계 | 레이어 | 체험 포인트 |
|------|--------|-------------|
| 1 | Permissions | `rm`, `curl` 차단 — "결정론은 코드로" |
| 2 | Hooks | Bash 호출마다 감사 로그 — exit 0/1/2 동작 비교 |
| 3 | Skills | `code-reviewer` 스킬로 sample.py 리뷰 — 일관된 형식 출력 |
| 4 | Instructions | CLAUDE.md로 상시 규약 고정 — Skill과의 차이 체득 |

`services/` 폴더에는 보안 취약점이 있는 예제 코드(SQL Injection, Command Injection, eval, MD5 해싱)가 의도적으로 포함되어 있음.

## cloudwatch-practice 인프라 구성

AWS 3-tier 웹 서비스로 구성된 실습 환경.

- **Web tier**: ALB (`dev-web-alb`)
- **App tier**: EC2 (t3.micro, private subnet)
- **DB tier**: RDS MySQL 8.0 (db.t4g.micro, database subnet)
- **Network**: VPC (public / private / database 서브넷 3계층, NAT GW 1개)
- **Monitoring**: CloudWatch 알람 8개 + SNS 토픽 3개 (info / warn / crit)
- **MCP**: `awslabs.cloudwatch-mcp-server` — CloudWatch 메트릭/알람/로그를 Claude가 직접 조회

### 하네스 구성 요소

| 구성 요소 | 내용 |
|-----------|------|
| Permissions | AWS 읽기 API만 허용, 쓰기 API(put/delete/apply/destroy) 차단 |
| Hooks | `audit-log.sh` (Bash 감사 로그), `tf-validate.sh` (.tf 작성 후 자동 검증) |
| Skills | `monitoring-recommend` — CloudWatch 모니터링 갭 분석 (6단계 흐름 + 3 checkpoint) |
| Commands | `/monitoring-recommend` — 갭 분석 슬래시 커맨드 |
| Instructions | Terraform 코드 스타일, CloudWatch 조회 정책, 서브에이전트 위임 원칙 |
| MCP | CloudWatch MCP 서버 (`uvx awslabs.cloudwatch-mcp-server@latest`) |

## 참고

- 리전: ap-northeast-2 (AZ는 a, c만 사용)
- Terraform: 1.14.9 이상
- 모듈: terraform-aws-modules 생태계 사용
