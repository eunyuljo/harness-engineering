# harness-practice — 프로젝트 지침

> 이 폴더는 **하네스 엔지니어링 실습 환경**이다.
> Permissions / Hooks / Skills / Instructions 각 레이어를 직접 만들어 보면서 원리를 체득하는 용도.

## 0. 전체 흐름

**1단계: Permissions**
- `settings.json`으로 allow/deny 규칙 작성
- Claude에게 `rm`, `curl` 시켜보고 차단되는 걸 직접 확인
- 체득: "결정론은 코드로" — 모델한테 "하지 마"가 아니라 아예 못하게 막기

**2단계: Hook**
- Bash 호출될 때마다 로그 남기는 스크립트 작성
- `settings.json`에 PreToolUse hook으로 등록
- hook을 일부러 실패(exit 1, exit 2)시켜서 시스템 동작 비교
- 체득: "실패는 관측 가능해야 한다" + hook의 위력과 위험

**3단계: Skill**
- `code-reviewer` Skill 작성 (출력 형식까지 강제)
- 일부러 나쁜 Python 파일을 만들고 "리뷰해줘" 요청
- Skill이 일관된 형식으로 답변하는지 확인
- 체득: "Skill은 instruction의 일관성 도구"

**4단계: Instructions (이 파일)**
- 프로젝트 CLAUDE.md로 상시 규약 고정
- 체득: "조건부 Skill vs 상시 Instructions 의 차이"

## 1. 현재 프로젝트 상태

```
harness-practice/
├── CLAUDE.md                           # (이 파일) 상시 지침
├── sample.py                           # Skill 실습용 나쁜 코드
└── .claude/
    ├── settings.json                   # Permissions + PreToolUse hook
    ├── audit.log                       # hook이 쌓은 Bash 호출 로그
    ├── hooks/
    │   └── log-bash.sh                 # PreToolUse hook 스크립트
    └── skills/
        └── code-reviewer/
            └── SKILL.md                # 조건부 로드 Skill
```

## 2. 행동 규칙

- 이 프로젝트에서 응답할 때 **맨 끝**에 `— harness-practice 모드` 마커를 붙인다.
  (Instructions 레이어가 실제로 주입되는지 확인하는 검증용)
- 이 폴더의 파일을 수정할 때, 그 변경이 어떤 하네스 레이어(Permissions/Hooks/Skills/Instructions)에 해당하는지 한 줄 언급한다.
