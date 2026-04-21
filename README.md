# Harness Engineering

Claude Code의 행동을 코드로 제어하는 6가지 레이어(Permissions, Hooks, Skills, Instructions, Subagents, Memory)를 학습하고 실전에 적용하는 워크스페이스.

핵심 철학: "모델에게 말로 하지 마, 코드로 막아라"

## 디렉토리 구성

| 폴더 | 역할 |
|------|------|
| `harness-practice/` | 6단계 개별 실습. 각 레이어를 따로 만들어보며 원리 체득. |
| `cloudwatch-design/` | 하네스 설계 문서 (Obsidian 노트). CloudWatch 자동화 케이스를 예시로 7가지 질문에 답한 설계서(HDD). |
| `cloudwatch-practice/` | 종합 실습. 설계 문서(cloudwatch-design)의 내용을 실제 Terraform + 하네스 설정으로 구현. |

## 학습 순서

1. `cloudwatch-design/00-INDEX.md` 정독 — 하네스 엔지니어링 개념과 7가지 질문
2. `harness-practice/` — 6개 레이어를 개별로 만들어보기
3. `cloudwatch-practice/` — 6개 레이어를 실전 프로젝트에서 조합

## 6개 레이어 요약

| 레이어 | 역할 | 대표 파일 |
|--------|------|-----------|
| Permissions | 도구 호출 허용/차단 | `.claude/settings.json` |
| Hooks | 도구 호출 전후 자동 스크립트 | `.claude/hooks/*.sh` |
| Skills | 특정 작업 시 호출되는 절차서 | `.claude/skills/*/SKILL.md` |
| Instructions | 세션마다 항상 주입되는 원칙 | `CLAUDE.md` |
| Subagents | 대량 데이터 처리 위임 | 코드에서 호출 (별도 설정 파일 없음) |
| Memory | 세션 간 유지되는 기억 | `~/.claude/projects/<project>/memory/` |

## cloudwatch-practice 인프라 구성

AWS 3-tier 웹 서비스로 구성된 실습 환경.

- Web tier: ALB
- App tier: EC2 (t3.micro, private subnet)
- DB tier: RDS MySQL 8.0 (db.t4g.micro, database subnet)
- VPC: public / private / database 서브넷 3계층, NAT GW 1개
- CloudWatch 알람 8개 + SNS 토픽 3개 (info / warn / crit)
- 총 58 리소스

## 참고

- 리전: ap-northeast-2 (AZ는 a, c만 사용)
- Terraform: 1.14.9 이상
- 모듈: terraform-aws-modules 생태계 사용
