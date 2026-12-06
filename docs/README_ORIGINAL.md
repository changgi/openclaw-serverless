# Serverless-OpenClaw 자동 배포 스크립트

## 📁 파일 구성

| 파일 | 설명 |
|------|------|
| `config.txt` | 배포 설정값 (API 키, AWS 계정 등) |
| `deploy.bat` | 전체 자동 배포 실행 스크립트 |
| `README.md` | 이 파일 |

## 🚀 사용 방법

### 1단계: 사전 준비
다음 도구가 설치되어 있어야 합니다:
- **Node.js** v20 이상
- **AWS CLI** v2 (`aws configure`로 자격 증명 설정 완료)
- **Docker Desktop** (실행 중이어야 함)
- **Git**

### 2단계: config.txt 수정
`config.txt`를 열어서 실제 값으로 수정합니다:

```
AWS_ACCOUNT_ID=123456789012        ← AWS 계정 ID
AWS_REGION=ap-northeast-2          ← 서울 리전
PROJECT_DIR=C:\serverless-openclaw ← 소스코드 경로
OPENAI_API_KEY=sk-xxxxx            ← OpenAI API 키
ANTHROPIC_API_KEY=sk-ant-xxxxx     ← Anthropic API 키
GOOGLE_AI_API_KEY=xxxxx            ← Google AI 키
TELEGRAM_BOT_TOKEN=xxxxx           ← 텔레그램 봇 토큰
LANGFUSE_SECRET_KEY=xxxxx          ← Langfuse 키 (선택)
```

### 3단계: deploy.bat 실행
`deploy.bat`를 **관리자 권한**으로 실행합니다.

> ⚠️ Docker Desktop이 실행 중인지 확인하세요!

### 4단계: 완료 확인
배포 완료 후 출력되는 웹 앱 URL로 접속하여 테스트합니다.

## 📋 자동화 단계 (14단계)

| # | 단계 | 설명 |
|---|------|------|
| 1 | 설정 읽기 | config.txt에서 값 로드 및 검증 |
| 2 | 사전 확인 | Node.js, AWS CLI, Docker, Git 확인 |
| 3 | AWS 인증 | AWS 자격 증명 유효성 확인 |
| 4 | IAM 생성 | deploy-user IAM 사용자 생성 |
| 5 | 시크릿 생성 | Secrets Manager에 5개 시크릿 등록 |
| 6 | 프로젝트 확인 | 소스코드 디렉토리 확인 |
| 7 | npm 설치 | 의존성 패키지 설치 |
| 8 | CDK Bootstrap | CDK 부트스트랩 실행 |
| 9 | WS 패치 | WebSocket 인증 코드 패치 |
| 10 | Dockerfile 수정 | CRLF 라인엔딩 수정 |
| 11 | CDK 배포 | 6개 스택 전체 배포 |
| 12 | Docker 빌드 | ARM64 이미지 빌드 및 ECR 푸시 |
| 13 | 웹 UI | 웹 프론트엔드 빌드 및 S3 배포 |
| 14 | 초기화 | DynamoDB TaskState 초기화 |

## ⚠️ 주의사항

1. **소스코드 패치(9~10단계)**: 자동 패치가 완벽하지 않을 수 있습니다. 
   배포 매뉴얼의 해당 단계를 참조하여 수동 확인하세요.
2. **Docker ARM64 빌드**: Windows에서 ARM64 빌드는 QEMU 에뮬레이션을 사용하므로 
   30분 이상 걸릴 수 있습니다.
3. **재실행 안전**: 이미 생성된 리소스는 건너뛰므로 재실행해도 안전합니다.
4. **config.txt 보안**: API 키가 포함되어 있으므로 Git에 커밋하지 마세요.

## 🔧 트러블슈팅

| 증상 | 해결 |
|------|------|
| ECR 로그인 실패 | Docker Desktop 실행 확인 |
| CDK 배포 실패 | `cdk bootstrap` 재실행 |
| 웹 UI 빌드 실패 | `packages/web`에서 `npm install` 수동 실행 |
| 컨테이너 시작 안 됨 | CloudWatch 로그 확인, CRLF 패치 확인 |
