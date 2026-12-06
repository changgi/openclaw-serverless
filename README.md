# Serverless-OpenClaw — AWS 서버리스 AI 챗봇 배포 키트

> 🔗 **쇼케이스 사이트**: https://openclaw-serverless.archives.ai.kr/ · 저장소는 **public** 입니다.

OpenClaw(AI 챗봇)를 **AWS 서버리스 스택으로 원클릭 배포**하는 Windows 배포 스크립트입니다.
`config.txt` 한 장을 채우고 `deploy.bat`을 관리자 권한으로 실행하면 **14단계**가 자동으로 진행됩니다
(사전 점검 → Secrets Manager 등록 → CDK/Docker 이미지 빌드·푸시 → 스택 배포 → 웹 UI S3 업로드 → 출력 URL 확인).

## 아카이브 정보

| 항목 | 내용 |
|---|---|
| 원본 | Claude 웹세션 「Serverless OpenClaw GitHub repository」 (2026-03-22, 32메시지, Opus 4.6) |
| 세션 URL | https://claude.ai/chat/5199f5f2-12d9-42ba-8da6-c11e5c510aba |
| 산출물 | `deploy.bat`(14단계), `config.txt`, `README.md`, 배포 매뉴얼 DOCX, 인스타 캐러셀 8장(`docs/carousel/`) |
| 아카이브 정리 | 2026-12-06 — **AWS 계정 ID·API 키 자리표시자로 대체**, 스캔 0건 |
| 공개 범위 | **public** |

## 구성

```
.
├── deploy.bat                    # 14단계 자동 배포 (Windows, 관리자 권한)
├── config.txt                    # 배포 설정 (계정·리전·경로·시크릿 값)
├── README.md                     # 이 문서
└── docs/
    ├── README_ORIGINAL.md        # 원본 사용 안내
    ├── Serverless-OpenClaw-Windows-배포-매뉴얼.docx   # 단계별 배포 매뉴얼
    └── carousel/                 # 인스타그램 캐러셀 8장 (1080×1080)
```

## 사전 준비

- **Node.js 20+**, **AWS CLI v2**(`aws configure` 완료), **Docker Desktop**(실행 중), **Git**
- AWS 계정에 CDK 부트스트랩 권한, ECR·Lambda·CloudFormation·S3·Secrets Manager 사용 권한
- 리전 기본값 `ap-northeast-2`(서울)

## 사용

1. `config.txt`를 실제 값으로 채웁니다.

```
AWS_ACCOUNT_ID=123456789012
AWS_REGION=ap-northeast-2
AWS_PROFILE=default
PROJECT_DIR=C:\serverless-openclaw
OPENAI_API_KEY=...
ANTHROPIC_API_KEY=...
GOOGLE_AI_API_KEY=...
TELEGRAM_BOT_TOKEN=...
LANGFUSE_SECRET_KEY=...          # 선택
DOCKER_BUILD_ARM64=true
BUILD_WEB_UI=true
```

2. `deploy.bat`을 **관리자 권한**으로 실행합니다. (Docker Desktop이 켜져 있어야 합니다)
3. 완료 후 콘솔에 출력되는 웹 앱 URL로 접속해 동작을 확인합니다.

> `config.txt`는 `for /f "delims=="`로 파싱됩니다. **값 뒤에 인라인 주석을 붙이면 값에 포함되므로**, 주석은 반드시 윗줄에 쓰세요.

## 14단계가 하는 일

| 단계 | 내용 |
|---|---|
| 1~3 | Node/AWS CLI/Docker/Git 사전 점검, `config.txt` 필수값 검증 |
| 4~6 | CDK 부트스트랩 확인, 의존성 설치, 소스 경로 확인 |
| 7~9 | Docker 이미지 빌드(ARM64 옵션) → ECR 로그인·푸시 |
| 10~12 | Secrets Manager에 LLM·텔레그램·Langfuse 키 등록(`telegram-bot-token` 등) |
| 13 | CloudFormation 스택 배포(API·Lambda·DynamoDB·WebApp) |
| 14 | 웹 UI 빌드 → S3 업로드 → CloudFront/웹 URL 출력 |

## 보안

- 원본 세션에 평문으로 남아 있던 **텔레그램 봇 토큰**은 저장소에 포함하지 않았습니다. `config.txt`의 값은 모두 자리표시자입니다.
- **AWS 계정 ID(원본 `763348960387`)는 `123456789012`로 대체**했습니다. 실제 배포 시 본인 값으로 바꾸세요.
- `.env`·`private/`·키 파일은 `.gitignore`로 차단. `config.txt`에 실제 키를 채운 뒤에는 커밋하지 마세요(권장: `git update-index --skip-worktree config.txt`).

## 참고

- 인스타그램 캐러셀 8장(1080×1080)은 `docs/carousel/`에 포함했습니다. 같은 세션의 `carousel-prompt-guide.md`(사용자 첨부)는 내려받지 못해 원본 세션에만 있습니다.
- 같은 시기 「OpenClaw AI 에이전트 프레임워크 구축」(2026-03-15) 세션은 EC2+pm2 기반이며 이 서버리스 키트와 별개입니다.
