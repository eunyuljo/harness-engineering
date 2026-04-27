# 모니터링 정책 v0.1

## 리소스 유형별 메트릭 매핑

### EC2
| 알람 ID | 메트릭 | 통계 | 평가 기간 | 기본 임계값 | Severity |
|---------|--------|------|-----------|------------|----------|
| ec2-cpu-high | CPUUtilization | Average | 5min x 3 | > 85% | warning |
| ec2-status-failed | StatusCheckFailed | Maximum | 1min x 2 | >= 1 | critical |

### RDS
| 알람 ID | 메트릭 | 통계 | 평가 기간 | 기본 임계값 | Severity |
|---------|--------|------|-----------|------------|----------|
| rds-cpu-high | CPUUtilization | Average | 5min x 3 | > 80% | warning |
| rds-storage-low | FreeStorageSpace | Average | 5min x 1 | < allocated x 0.15 | critical |
| rds-conn-high | DatabaseConnections | Average | 5min x 3 | > max_connections x 0.8 | warning |

### ALB
| 알람 ID | 메트릭 | 통계 | 평가 기간 | 기본 임계값 | Severity |
|---------|--------|------|-----------|------------|----------|
| alb-5xx-high | HTTPCode_ELB_5XX_Count | Sum | 5min x 2 | > 10 | warning |
| alb-response-time-high | TargetResponseTime | Average | 5min x 3 | > 3s | warning |
| alb-unhealthy-targets | UnHealthyHostCount | Maximum | 1min x 2 | >= 1 | critical |
| alb-target-5xx-high | HTTPCode_Target_5XX_Count | Sum | 5min x 2 | > 10 | warning |

### NLB
| 알람 ID | 메트릭 | 통계 | 평가 기간 | 기본 임계값 | Severity |
|---------|--------|------|-----------|------------|----------|
| nlb-unhealthy-targets | UnHealthyHostCount | Maximum | 1min x 2 | >= 1 | critical |
| nlb-tcp-reset-high | TCP_Client_Reset_Count | Sum | 5min x 3 | baseline 후 | warning |

### Lambda
| 알람 ID | 메트릭 | 통계 | 평가 기간 | 기본 임계값 | Severity |
|---------|--------|------|-----------|------------|----------|
| lambda-errors | Errors | Sum | 1min x 3 | > 0 | critical |
| lambda-throttles | Throttles | Sum | 1min x 5 | >= 0 | warning |
| lambda-duration-high | Duration | p90 | 1min x 15 | baseline 후 | warning |

### NAT Gateway
| 알람 ID | 메트릭 | 통계 | 평가 기간 | 기본 임계값 | Severity |
|---------|--------|------|-----------|------------|----------|
| natgw-port-alloc-error | ErrorPortAllocation | Sum | 1min x 15 | > 0 | critical |
| natgw-packets-drop | PacketsDropCount | Sum | 1min x 5 | > 0 | warning |

## 알람 명명 규칙
`<env>-<service>-<resource-id>-<alarm-id>`
- 길이 <= 100자, 공백/한글 금지

## 임계값 결정 트리
1. 과거 30일 메트릭 있음 → p95 + 2σ 를 후보값으로
2. 후보값이 기본값 ±20% 이내 → 후보값 채택
3. 후보값이 기본값 ±20% 초과 → 기본값 채택, 사유 명시
4. 과거 데이터 없음 → 기본값 사용

## 모니터링 대상 판정
1. Monitoring=excluded → 제외
2. Monitoring=required → 포함 (Environment 무관)
3. Environment ∈ {dev, staging, sandbox} AND Monitoring 태그 없음 → 제외
4. Environment=prod AND 매핑표에 있는 유형 → 포함
5. 태그 완전 부재 → "판별 불가" 별도 표시 (임의 제외 금지)
