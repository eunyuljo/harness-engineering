# CloudWatch Monitor 프로젝트

## 목적
AWS 리소스(EC2/RDS/ALB)에 대한 CloudWatch 모니터링 알람을 Terraform IaC로 관리한다.

## 핵심 원칙
- 모든 인프라 변경은 Terraform 코드를 통해서만 한다
- `terraform apply`/`destroy`는 절대 직접 실행하지 않는다 — CI/CD 또는 사람이 수동 실행
- AWS 쓰기 API(put-*, delete-*, create-*)는 사용하지 않는다
- CloudWatch 알람 추천 시 반드시 policies/monitoring.md 정책을 참조한다

## 코드 스타일
- Terraform: terraform-aws-modules 공식 모듈 우선 사용
- AZ: ap-northeast-2a, ap-northeast-2c만 사용
- 복수 리소스 생성 시 for_each 사용 (count 금지, 단순 조건 토글 제외)
- 태그: Environment, ManagedBy=terraform, Owner 필수

## CloudWatch 조회 정책
- CloudWatch 메트릭/알람/로그 조회는 `mcp__awslabs.cloudwatch-mcp-server__*` 도구를 우선 사용한다
- aws CLI의 `cloudwatch` 서브명령은 MCP가 커버하지 않는 영역에서만 사용한다
- `get_recommended_metric_alarms`를 사용할 수 있으면 수동 p95+2σ 계산은 하지 않는다

## 컨텍스트 관리 (서브에이전트 위임 원칙)
- AWS 리소스 인벤토리, 메트릭 raw 데이터 등 대량 응답은 서브에이전트(Explore)에게 위임하고 요약만 받는다
- raw JSON을 메인 컨텍스트에 직접 넣지 않는다
- 서브에이전트 요약은 2k 토큰 이내로 제한한다
- 메인 컨텍스트는 세션당 30k 토큰 이내 유지를 목표로 한다

## 디렉토리 구조
- environments/dev/ — Terraform 코드 (dev 환경)
- policies/ — 모니터링 정책 파일
- .claude/ — 하네스 설정 (permissions, hooks, skills)
