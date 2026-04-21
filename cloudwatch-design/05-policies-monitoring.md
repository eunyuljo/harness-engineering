# `policies/monitoring.md` — 모니터링 정책 (드래프트 v0.1)

> 관련 노트: [[03-CloudWatch-자동화-하네스-설계]]
> 이 파일은 실제 산출물 후보. 운영 시에는 프로젝트 레포 `policies/monitoring.md` 로 옮긴다.
> Hook (`inject-monitoring-policy`) 이 매 세션 컨텍스트에 주입한다 → **간결성 우선** (목표 ~1,800 토큰).

---

## 1. 목적과 범위

- **목적**: 어떤 AWS 리소스에 어떤 CloudWatch 알람을 어느 임계값으로 걸지 **팀 단일 출처(SSOT)** 를 제공.
- **적용 범위**: EC2, RDS, Lambda. (ElastiCache, ALB, ECS 는 v0.2 이후)
- **적용 안 함**: 개발/스테이징 계정, `Monitoring=excluded` 태그 리소스, ephemeral 리소스 (Spot, Auto Scaling 일회성).

---

## 2. 모니터링 대상 결정 규칙 (D 단계용)

다음 규칙을 **순서대로** 평가:

1. `Monitoring=excluded` 태그 → **제외**
2. `Environment` ∈ {`dev`, `staging`, `sandbox`} → **제외**
3. `Monitoring=required` 태그 → **포함**
4. `Environment=prod` AND 리소스 유형이 본 정책의 매핑표에 있음 → **포함**
5. 그 외 → **제외 (단, 갭 리포트에는 "분류 불명" 으로 노출)**

> "분류 불명" 리소스는 PR 본문에 별도 섹션으로 노출 → 사람이 태그 정합성을 검토하게 만든다.

---

## 3. 리소스 유형별 메트릭 매핑 (핵심 lookup table)

### 3.1 EC2 (`AWS::EC2::Instance`)

| 알람 ID | 메트릭 | 통계 | 평가 기간 | 기본 임계값 | Severity |
|---|---|---|---|---|---|
| `ec2-cpu-high` | `CPUUtilization` | Average | 5min × 3 | > 85% | warning |
| `ec2-status-failed` | `StatusCheckFailed` | Maximum | 1min × 2 | ≥ 1 | critical |
| `ec2-disk-queue-high` | `DiskQueueDepth` (EBS) | Average | 5min × 3 | > 10 | warning |
| `ec2-network-out-anomaly` | `NetworkOut` | Average | 10min | 동적 (band) | info |

**예외**:
- `InstanceType` ∈ {`t3.*`, `t4g.*`} → `CPUUtilization` 임계값을 **CPU credit balance 와 함께** 평가 (skill 에서 권고).
- 배치 잡 인스턴스 (`Workload=batch` 태그) → `cpu-high` 임계값 95%, 평가 기간 15min × 2 로 완화.

### 3.2 RDS (`AWS::RDS::DBInstance`)

| 알람 ID | 메트릭 | 통계 | 평가 기간 | 기본 임계값 | Severity |
|---|---|---|---|---|---|
| `rds-cpu-high` | `CPUUtilization` | Average | 5min × 3 | > 80% | warning |
| `rds-conn-high` | `DatabaseConnections` | Average | 5min × 3 | > max_connections × 0.8 | warning |
| `rds-storage-low` | `FreeStorageSpace` | Average | 5min × 1 | < allocated × 0.15 | **critical** |
| `rds-replica-lag` | `ReplicaLag` | Maximum | 5min × 3 | > 30s | warning |
| `rds-iops-saturation` | `WriteIOPS + ReadIOPS` | Average | 5min × 3 | > provisioned × 0.9 | warning |

**예외**:
- Aurora Serverless v2 → `ServerlessDatabaseCapacity` 알람 추가, `cpu-high` 는 미적용.
- Read replica → `replica-lag`, `cpu-high` 만. 나머지는 primary 의 알람으로 커버.

### 3.3 Lambda (`AWS::Lambda::Function`)

| 알람 ID | 메트릭 | 통계 | 평가 기간 | 기본 임계값 | Severity |
|---|---|---|---|---|---|
| `lambda-error-rate` | `Errors / Invocations` | (math expr) | 5min × 2 | > 1% | warning |
| `lambda-throttle` | `Throttles` | Sum | 5min × 1 | ≥ 1 | warning |
| `lambda-duration-p99` | `Duration` p99 | p99 | 5min × 3 | > timeout × 0.8 | warning |
| `lambda-iterator-age` (스트림 소스) | `IteratorAge` | Maximum | 5min × 3 | > 60s | critical |
| `lambda-concurrent-near-limit` | `ConcurrentExecutions` | Maximum | 1min × 5 | > reserved × 0.9 | warning |

**예외**:
- Cold-start 영향이 큰 함수 (`Coldstart=sensitive` 태그) → `duration-p99` 외 `InitDuration` p95 알람 추가.
- 비동기 호출만 사용 → `Throttles` 대신 `DeadLetterErrors` 우선.

---

## 4. 임계값 결정 규칙 (J 단계용)

모델은 다음 결정 트리를 따른다:

```
1) 리소스에 과거 30일 메트릭이 있나?
   YES → p95 + 표준편차×2 를 후보 임계값으로 계산
   NO  → 위 표의 "기본 임계값" 사용

2) 후보 임계값이 기본값과 ±20% 이내인가?
   YES → 후보 임계값 채택
   NO  → 기본값 채택, 본문에 "데이터 기반 권고는 X였으나 안전 기본값 채택" 명시

3) 리소스에 예외 태그가 있나?
   YES → 위의 "예외" 규칙 적용

4) 임계값 단위/소수점:
   - 백분율: 정수
   - 시간: 초 단위 정수
   - 용량: GB 단위 소수점 1자리
```

**금지**: 모델이 임의로 새 메트릭을 추가하거나 표에 없는 알람을 만들지 않는다. 표 확장은 본 정책 파일 PR 로만.

---

## 5. 알람 명명 규칙

```
<env>-<service>-<resource-id-or-name>-<alarm-id>
```

예시:
- `prod-ec2-i-0abc123-cpu-high`
- `prod-rds-orders-db-storage-low`
- `prod-lambda-payment-processor-error-rate`

**제약**:
- 길이 ≤ 100자 (CloudWatch 제한 255자보다 보수적)
- 공백·한글 금지
- 리소스 ID 가 너무 긴 경우 (Lambda 함수명 등) → 앞 32자만 사용

---

## 6. 알람 액션 라우팅 (Severity → SNS Topic)

| Severity | SNS Topic | 추가 동작 |
|---|---|---|
| `info` | `arn:aws:sns:...:monitoring-info` | Slack `#monitoring-feed` |
| `warning` | `arn:aws:sns:...:monitoring-warn` | Slack `#monitoring-alerts` |
| `critical` | `arn:aws:sns:...:monitoring-crit` | Slack `#oncall` + PagerDuty 트리거 |

> 모든 알람은 위 3개 토픽 중 정확히 하나에 라우팅. 다른 ARN 사용 금지.

---

## 7. 예외 정책

### 7.1 명시적 제외 (`Monitoring=excluded`)
- 사유 태그 필수: `MonitoringExcludeReason=<짧은 사유>`
- 분기 1회 SRE 가 제외 목록 검토.

### 7.2 임계값 오버라이드
- 리소스 태그 `MonitoringOverride=<json>` 으로 인라인 오버라이드 가능.
- 예: `MonitoringOverride={"ec2-cpu-high":{"threshold":95}}`
- 단, **기본값보다 완화하는 방향만** 허용. 강화는 정책 파일 수정으로.

### 7.3 freeze 기간
- 글로벌 freeze: project 메모리에 `freeze=YYYY-MM-DD~YYYY-MM-DD`
- freeze 중에는 PR 자동 머지 금지, draft 만 생성.
- freeze 종료 후 누적된 draft 를 일괄 리뷰 (안티패턴: 자동 머지 금지).

---

## 8. 거버넌스 (변경 절차)

| 변경 유형 | 절차 |
|---|---|
| 기본 임계값 ±20% 이내 조정 | SRE 1인 리뷰, 본 파일 PR |
| 새 메트릭/알람 ID 추가 | SRE 2인 + 플랫폼팀 리뷰, 90일 운영 후 정식화 |
| 새 리소스 유형 추가 | 전체 팀 리뷰 + Dry-run Scenario A 통과 의무 |
| Severity 변경 | 온콜 리드 승인 필수 (페이저 영향) |
| 액션 라우팅 변경 | 보안팀 + 온콜 리드 합의 |

**모든 변경은 본 파일의 "변경 이력" 섹션에 기록.**

---

## 9. 변경 이력

- **v0.1** (2026-04-20): 초안. EC2/RDS/Lambda 메트릭 매핑, 결정 트리, 명명 규칙, 라우팅.
- (예정) v0.2: ElastiCache, ALB, ECS 추가
- (예정) v0.3: 동적 임계값 (Anomaly Detection) 활용 가이드

---

## 10. 03 설계서로의 피드백

이 정책 파일을 채우면서 발견한 03 의 갭 (→ 03 노트 업데이트 후보):

1. **EC2 t-시리즈 처리** — burstable 인스턴스의 CPU credit 평가가 단순 임계값으로 안 됨. Skill 에서 분기 처리 필요. → 03 의 1장(D/J 분류) 에 "리소스 서브타입 분기" 항목 추가.
2. **메트릭 부재 케이스** — 신규 리소스라 과거 30일 메트릭이 없을 때 J 단계가 어떻게 행동할지 03 에 명시 안 됨. 본 파일 4장의 결정 트리로 흡수.
3. **임계값 강화 방향 제약** — 7.2 의 "완화만 허용" 정책이 03 에서 빠져 있음. 권한 모델로 보강 필요할 수도.
4. **명명 규칙의 길이 제약** — Lambda 함수명이 64자까지 가능 → 알람명 100자 제약과 충돌 가능. 5장에 보완 규칙 추가.

→ 위 4개 갭은 다음 03 PR 에서 반영.
