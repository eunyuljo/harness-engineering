# CloudWatch 모니터링 갭 분석

**리전**: ap-northeast-2 | **분석**: 2026-04-27 | **기준선**: 라이브 알람 9개 (유효 8 + 불량 1)

**분석 제약사항**: 없음 (S1~S5 전단계 정상 완료)

---

## 정책 교차 검증

`policies/monitoring.md` 확인 완료. 정책 대상 판정 규칙과 스킬 제외 규칙 — **충돌 없음**.

**정책 매핑 부재 서비스**: DynamoDB, SQS, S3, EKS

---

## 1. 감시 사각지대

### 1-A. 완전히 빠진 리소스

| 리소스 | 유형 | Env | 왜 누락 |
|--------|------|-----|---------|
| i-02a249c963d13543f (terraform-for-estaid) | EC2 | 판별 불가 | peer(dev-app)에 CPU·StatusCheck 알람 있으나 0개 |
| i-047e82950e09fb38d (orbitron) | EC2 | 판별 불가 | 동일 |
| mts-prod-nlb-001 | NLB | 판별 불가 | peer(dev-web-alb) ALB 알람 있으나 NLB 0개 |
| nat-0467b1837d3949d66 | NAT GW | dev/required | 정책 매핑 있음, 알람 0개 |
| nat-052ec1195e40e89f1 | NAT GW | 판별 불가 | 동일 |

### 1-B. 감시 중이지만 메트릭이 빠진 리소스

| 리소스 | 유형 | 현재 메트릭 | 누락 메트릭 | 출처 |
|--------|------|------------|------------|------|
| dev-web-alb | ALB | 5XX, ResponseTime, UnHealthyHost | **Target_5XX** | 정책 매핑(alb-target-5xx-high) |
| dev-app-db | RDS | CPU, Connections, FreeStorage | **FreeableMemory**, Read/WriteLatency | 경험 기반 |
| i-012bcc0bc50c555db | EC2 | CPU, StatusCheck | NetworkIn/Out | 경험 기반 |

### 1-C. 기준선 공백 유형

| 서비스 | 라이브 리소스 수 | 알람 | 정책 매핑 |
|--------|----------------|------|----------|
| **Lambda** | 6 functions | **0** | 있음 |
| **NAT Gateway** | 2 | **0** | 있음 |
| **NLB** | 1 | **0** | 있음 |
| **DynamoDB** | 7 tables | **0** | 부재 |
| **S3** | 21 buckets | **0** | 부재 |

---

## 2. 구체 알람 제안

### NAT Gateway (2개 — nat-0467b…, nat-052ec…)

| 메트릭 | 통계 | 임계값 | 기간×횟수 | 심각도 | 근거 |
|--------|------|--------|----------|--------|------|
| ErrorPortAllocation | Sum | >0 | 1min × 15/15 | Crit | AWS 권장 + 정책 일치 |
| PacketsDropCount | Sum | >0 | 1min × 5/5 | Warn | 정책(natgw-packets-drop) |

### Lambda (6 functions — 전부 판별 불가)

| 메트릭 | 통계 | 임계값 | 기간×횟수 | 심각도 | 근거 |
|--------|------|--------|----------|--------|------|
| Errors | Sum | >0 | 1min × 3/3 | Crit | AWS 권장 + 정책 일치 |
| Throttles | Sum | >=0 | 1min × 5/5 | Warn | AWS 권장 + 정책 일치 |
| Duration | p90 | baseline 후 | 1min × 15/15 | Warn | AWS 권장 + 정책 일치 |

### NLB (mts-prod-nlb-001)

| 메트릭 | 통계 | 임계값 | 기간×횟수 | 심각도 | 근거 |
|--------|------|--------|----------|--------|------|
| UnHealthyHostCount | Max | >=1 | 1min × 2/2 | Crit | 정책(nlb-unhealthy-targets) |
| TCP_Client_Reset_Count | Sum | baseline 후 | 5min × 3/3 | Warn | 정책(nlb-tcp-reset-high) |

### ALB 누락 메트릭 (dev-web-alb)

| 메트릭 | 통계 | 임계값 | 기간×횟수 | 심각도 | 근거 |
|--------|------|--------|----------|--------|------|
| HTTPCode_Target_5XX_Count | Sum | >10 | 5min × 2/2 | Warn | 정책(alb-target-5xx-high) |

### EC2 판별 불가 인스턴스 (2개) — 정책 매핑 기준

| 메트릭 | 통계 | 임계값 | 기간×횟수 | 심각도 | 근거 |
|--------|------|--------|----------|--------|------|
| CPUUtilization | Avg | >85% | 5min × 3/3 | Warn | 정책(ec2-cpu-high) |
| StatusCheckFailed | Max | >=1 | 1min × 2/2 | Crit | 정책(ec2-status-failed) |

---

## 3. 기존 알람 튜닝

| 알람명 | 파라미터 | 현재 | 정책값 | AWS 권장 | 판정 |
|--------|---------|------|--------|---------|------|
| dev-ec2-app-cpu-high | Threshold | >85% | >85% | >80% | **변경 불필요** |
| dev-ec2-app-status-failed | Period/Eval | 60s×2 | 1min×2 | 300s×2 | **변경 불필요** |
| dev-rds-app-db-cpu-high | Threshold | >80% | >80% | >90% | **변경 불필요** |
| dev-rds-app-db-storage-low | Threshold | <3GB | <20GB×0.15=3GB | <10% | **변경 불필요** |
| dev-rds-app-db-conn-high | Threshold | >60 | >max×0.8≈60 | >max×0.9 | **변경 불필요** |
| dev-alb-web-5xx-high | 전항목 | — | 정책 일치 | AWS 권장 없음 | **변경 불필요** |
| dev-alb-web-response-time-high | 전항목 | — | 정책 일치 | AWS 권장 없음 | **변경 불필요** |
| dev-alb-web-unhealthy-targets | 전항목 | — | 정책 일치 | AWS 권장 없음 | **변경 불필요** |

---

## 4. 구조적 이슈

- **고아 알람**: "CPU" — Namespace/MetricName/Dimensions 전부 빈값. 설명="알람 발생 테스트를 수행합니다." `get_alarm_history` 확인: ALARM→OK 1분 내 전환(07:31~07:32 UTC). 테스트 후 미삭제.
- **SNS 전달 불가**: dev-monitoring-warn (0 구독), dev-monitoring-crit (0 구독) — **전체 알람 무효**
- **플래핑**: `get_alarm_history` 9개 전수 호출 완료.
  - 7개: 24h 내 상태 변경 0회 → 플래핑 없음
  - dev-alb-web-response-time-high: OK→INSUFFICIENT_DATA→OK (트래픽 부재에 의한 데이터 공백. `treatMissingData=missing` 검토 권장)
  - CPU (불량): 테스트 전환 1회, 플래핑 아님

---

## 5. 우선순위

| 순위 | 항목 |
|------|------|
| **P0** | SNS 토픽 구독자 0 → 알림 체계 전면 무효 |
| **P0** | "CPU" 불량 알람 삭제 |
| **P1** | NLB(mts-prod-nlb-001) 알람 추가 — prod 네이밍, 완전 무감시 |
| **P1** | NAT Gateway 2대 알람 추가 — 네트워크 장애 시 전체 영향 |
| **P1** | ALB Target_5XX 메트릭 추가 — 정책 매핑 존재, 누락 |
| **P2** | Lambda 6개 함수 태그 확인 후 알람 추가 |
| **P2** | RDS 누락 메트릭 보강 (FreeableMemory, Latency) |
| **P2** | EC2 판별 불가 2대 태그 확인 → 필요 시 알람 추가 |
| **P3** | DynamoDB/S3 — 정책 매핑 확장 후 결정 |

---

## 6. 판별 불가 리소스 액션

| 리소스 유형 | 대상 | 확인 명령어 | 결과별 분기 |
|------------|------|-----------|-----------|
| EC2 (2대) | i-02a249c963d13543f, i-047e82950e09fb38d | `aws ec2 describe-tags --filters "Name=resource-id,Values=i-02a249c963d13543f,i-047e82950e09fb38d" --query 'Tags[?Key==\`Environment\` \|\| Key==\`Monitoring\`]' --region ap-northeast-2` | prod → 즉시 알람 추가 / dev+Monitoring 없음 → 제외 / 태그 없음 → 태깅 작업 필요 |
| NLB (1대) | mts-prod-nlb-001 | `aws elbv2 describe-tags --resource-arns arn:aws:elasticloadbalancing:ap-northeast-2:977099011692:loadbalancer/net/mts-prod-nlb-001/9796d41617526f56 --query 'TagDescriptions[].Tags'` | 동일 분기. 이름에 "prod" 포함 — 높은 확률로 포함 대상 |
| NAT GW (1대) | nat-052ec1195e40e89f1 | `aws ec2 describe-tags --filters "Name=resource-id,Values=nat-052ec1195e40e89f1" --query 'Tags[?Key==\`Environment\` \|\| Key==\`Monitoring\`]' --region ap-northeast-2` | 동일 분기 |
| Lambda (6개) | 전체 | `aws lambda list-tags --function-name <name> --region ap-northeast-2` (함수별) | 동일 분기 |
| DynamoDB (7개) | 전체 | `aws dynamodb list-tags-of-resource --resource-arn <arn> --region ap-northeast-2` (테이블별) | 동일 분기 |
| S3 (21개) | 전체 | `aws s3api get-bucket-tagging --bucket <name>` (버킷별) | 동일 분기 |

---

## 7. 다음 단계

### 즉시 (P0)
- [ ] SNS 구독 추가 — `aws-terraform` 스킬로 SNS 구독 Terraform 코드 생성
- [ ] "CPU" 불량 알람 삭제 — `aws-terraform` 스킬로 고아 알람 제거 코드 생성

### 이번 스프린트 (P1)
- [ ] NLB/NAT GW 알람 추가 — `aws-terraform` 스킬로 알람 모듈 생성
- [ ] ALB Target_5XX 추가 — `aws-terraform` 스킬로 기존 ALB 알람 모듈에 메트릭 추가
- [ ] 판별 불가 리소스 태그 확인 — 위 섹션 6 명령어 실행 후 재분류

### 다음 스프린트 (P2~P3)
- [ ] Lambda/EC2 태그 확인 후 재분석 — `/monitoring-recommend` 재실행
- [ ] `policies/monitoring.md` 확장 — DynamoDB, SQS, S3, EKS 매핑 추가
- [ ] RDS 누락 메트릭 보강 — FreeableMemory, Read/WriteLatency 알람 추가

---

## 8. 판정 보류

**Baseline 수집 후 결정**
- Lambda Duration 임계값, NLB TCP_Client_Reset_Count

**정책 매핑 부재**
- DynamoDB, SQS, S3, EKS → 매핑표 확장 필요
