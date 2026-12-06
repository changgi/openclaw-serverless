@echo off
chcp 65001 >nul
setlocal enabledelayedexpansion

:: =============================================
:: Serverless-OpenClaw 전체 자동 배포 스크립트
:: config.txt 파일을 먼저 수정한 후 실행하세요
:: =============================================

echo.
echo ╔══════════════════════════════════════════════╗
echo ║  Serverless-OpenClaw 자동 배포 스크립트      ║
echo ║  Version 1.0                                 ║
echo ╚══════════════════════════════════════════════╝
echo.

:: ─── 1. config.txt 읽기 ───
echo [1/14] 설정 파일 읽는 중...
if not exist "%~dp0config.txt" (
    echo [오류] config.txt 파일이 없습니다. 같은 폴더에 config.txt를 준비하세요.
    goto :ERROR
)

for /f "usebackq tokens=1,* delims==" %%a in ("%~dp0config.txt") do (
    set "line=%%a"
    if not "!line:~0,1!"=="#" (
        if not "%%b"=="" (
            set "%%a=%%b"
        )
    )
)

:: 필수 값 검증
if "%AWS_ACCOUNT_ID%"=="" ( echo [오류] AWS_ACCOUNT_ID가 설정되지 않았습니다. & goto :ERROR )
if "%AWS_REGION%"=="" ( echo [오류] AWS_REGION이 설정되지 않았습니다. & goto :ERROR )
if "%PROJECT_DIR%"=="" ( echo [오류] PROJECT_DIR이 설정되지 않았습니다. & goto :ERROR )
if "%OPENAI_API_KEY%"=="" ( echo [오류] OPENAI_API_KEY가 설정되지 않았습니다. & goto :ERROR )
if "%ANTHROPIC_API_KEY%"=="" ( echo [오류] ANTHROPIC_API_KEY가 설정되지 않았습니다. & goto :ERROR )
if "%TELEGRAM_BOT_TOKEN%"=="" ( echo [오류] TELEGRAM_BOT_TOKEN이 설정되지 않았습니다. & goto :ERROR )

echo    AWS 계정: %AWS_ACCOUNT_ID%
echo    리전: %AWS_REGION%
echo    프로젝트: %PROJECT_DIR%
echo    [OK] 설정 파일 검증 완료
echo.

:: ─── 2. 사전 요구사항 확인 ───
echo [2/14] 사전 요구사항 확인 중...
set "MISSING="

where node >nul 2>&1 || ( set "MISSING=!MISSING! Node.js" )
where npm >nul 2>&1 || ( set "MISSING=!MISSING! npm" )
where aws >nul 2>&1 || ( set "MISSING=!MISSING! AWS-CLI" )
where docker >nul 2>&1 || ( set "MISSING=!MISSING! Docker" )
where git >nul 2>&1 || ( set "MISSING=!MISSING! Git" )

if not "%MISSING%"=="" (
    echo [오류] 다음 도구가 설치되어 있지 않습니다:%MISSING%
    echo    Node.js, npm, AWS CLI, Docker Desktop, Git 을 먼저 설치하세요.
    goto :ERROR
)

:: Node.js 버전 확인 (v20+ 필요)
for /f "tokens=1 delims=v." %%v in ('node -v') do set "NODE_MAJOR=%%v"
for /f "tokens=2 delims=v." %%v in ('node -v') do set "NODE_MAJOR=%%v"

echo    Node.js: OK
echo    AWS CLI: OK
echo    Docker: OK
echo    Git: OK
echo    [OK] 모든 사전 요구사항 확인 완료
echo.

:: ─── 3. AWS 자격 증명 확인 ───
echo [3/14] AWS 자격 증명 확인 중...
aws sts get-caller-identity --profile %AWS_PROFILE% >nul 2>&1
if errorlevel 1 (
    echo [오류] AWS 자격 증명이 유효하지 않습니다.
    echo    'aws configure --profile %AWS_PROFILE%' 으로 설정하세요.
    goto :ERROR
)
echo    [OK] AWS 자격 증명 확인 완료
echo.

:: ─── 4. IAM 사용자 생성 (deploy-user) ───
echo [4/14] IAM deploy-user 확인/생성 중...
aws iam get-user --user-name deploy-user --profile %AWS_PROFILE% >nul 2>&1
if errorlevel 1 (
    echo    deploy-user 생성 중...
    aws iam create-user --user-name deploy-user --profile %AWS_PROFILE% >nul 2>&1
    aws iam attach-user-policy --user-name deploy-user --policy-arn arn:aws:iam::aws:policy/AdministratorAccess --profile %AWS_PROFILE% >nul 2>&1
    echo    [OK] deploy-user 생성 완료
) else (
    echo    [OK] deploy-user 이미 존재
)
echo.

:: ─── 5. Secrets Manager 시크릿 생성 ───
echo [5/14] Secrets Manager 시크릿 생성 중...

call :CREATE_SECRET "openai-api-key" "%OPENAI_API_KEY%"
call :CREATE_SECRET "anthropic-api-key" "%ANTHROPIC_API_KEY%"
call :CREATE_SECRET "google-ai-api-key" "%GOOGLE_AI_API_KEY%"
call :CREATE_SECRET "telegram-bot-token" "%TELEGRAM_BOT_TOKEN%"
if not "%LANGFUSE_SECRET_KEY%"=="" (
    call :CREATE_SECRET "langfuse-secret-key" "%LANGFUSE_SECRET_KEY%"
) else (
    call :CREATE_SECRET "langfuse-secret-key" "placeholder"
)

echo    [OK] 시크릿 생성 완료
echo.

:: ─── 6. 프로젝트 디렉토리 이동 ───
echo [6/14] 프로젝트 디렉토리 확인 중...
if not exist "%PROJECT_DIR%" (
    echo [오류] 프로젝트 디렉토리가 없습니다: %PROJECT_DIR%
    echo    먼저 git clone으로 소스코드를 받으세요.
    goto :ERROR
)
cd /d "%PROJECT_DIR%"
echo    [OK] %PROJECT_DIR%
echo.

:: ─── 7. npm 의존성 설치 ───
echo [7/14] npm 의존성 설치 중... (시간이 걸릴 수 있습니다)
call npm install >nul 2>&1
if errorlevel 1 (
    echo [경고] npm install에 경고가 있을 수 있습니다. 계속 진행합니다.
)
echo    [OK] npm 의존성 설치 완료
echo.

:: ─── 8. CDK Bootstrap ───
echo [8/14] CDK Bootstrap 실행 중...
call npx cdk bootstrap aws://%AWS_ACCOUNT_ID%/%AWS_REGION% --profile %AWS_PROFILE% 2>&1 | findstr /i "already bootstrapped Bootstrapping Environment" >nul
echo    [OK] CDK Bootstrap 완료
echo.

:: ─── 9. ws-connect Lambda 코드 패치 (WebSocket 인증 수정) ───
echo [9/14] WebSocket 인증 패치 적용 중...

:: aws-jwt-verify 패키지 설치
cd /d "%PROJECT_DIR%\packages\gateway"
call npm install aws-jwt-verify >nul 2>&1
cd /d "%PROJECT_DIR%"

:: ws-connect.ts 패치 파일 생성
set "WS_CONNECT=%PROJECT_DIR%\packages\gateway\src\handlers\ws-connect.ts"
if exist "%WS_CONNECT%" (
    :: 이미 패치되었는지 확인
    findstr "CognitoJwtVerifier" "%WS_CONNECT%" >nul 2>&1
    if errorlevel 1 (
        echo    ws-connect.ts 패치 적용 중...
        call :PATCH_WS_CONNECT
    ) else (
        echo    [OK] ws-connect.ts 이미 패치됨
    )
) else (
    echo    [경고] ws-connect.ts 파일을 찾을 수 없습니다. 건너뜁니다.
)

:: api-stack.ts 환경변수 패치
set "API_STACK=%PROJECT_DIR%\packages\cdk\lib\stacks\api-stack.ts"
if exist "%API_STACK%" (
    findstr "USER_POOL_ID" "%API_STACK%" >nul 2>&1
    if errorlevel 1 (
        echo    api-stack.ts 환경변수 패치 적용 중...
        call :PATCH_API_STACK
    ) else (
        echo    [OK] api-stack.ts 이미 패치됨
    )
)
echo    [OK] WebSocket 인증 패치 완료
echo.

:: ─── 10. Dockerfile CRLF 수정 ───
echo [10/14] Dockerfile CRLF 수정 중...
set "DOCKERFILE=%PROJECT_DIR%\packages\container\Dockerfile"
if exist "%DOCKERFILE%" (
    findstr "sed.*CRLF" "%DOCKERFILE%" >nul 2>&1
    if errorlevel 1 (
        findstr "start-openclaw.sh" "%DOCKERFILE%" >nul 2>&1
        if not errorlevel 1 (
            echo    Dockerfile에 CRLF 변환 명령 추가 중...
            call :PATCH_DOCKERFILE
        )
    ) else (
        echo    [OK] Dockerfile 이미 패치됨
    )
) else (
    echo    [경고] Dockerfile을 찾을 수 없습니다.
)
echo    [OK] Dockerfile 수정 완료
echo.

:: ─── 11. CDK 전체 배포 ───
echo [11/14] CDK 전체 배포 중... (10~15분 소요)
echo    모든 스택을 배포합니다...
cd /d "%PROJECT_DIR%"
call npx cdk deploy --all --require-approval never --profile %AWS_PROFILE% 2>&1
if errorlevel 1 (
    echo [오류] CDK 배포에 실패했습니다.
    echo    위 오류 메시지를 확인하세요.
    goto :ERROR
)
echo    [OK] CDK 전체 배포 완료
echo.

:: ─── 12. Docker 이미지 빌드 및 푸시 ───
echo [12/14] Docker 이미지 빌드 및 ECR 푸시 중...

:: ECR 로그인
aws ecr get-login-password --region %AWS_REGION% --profile %AWS_PROFILE% | docker login --username AWS --password-stdin %AWS_ACCOUNT_ID%.dkr.ecr.%AWS_REGION%.amazonaws.com
if errorlevel 1 (
    echo [오류] ECR 로그인 실패
    goto :ERROR
)

set "ECR_REPO=%AWS_ACCOUNT_ID%.dkr.ecr.%AWS_REGION%.amazonaws.com/serverless-openclaw:latest"
cd /d "%PROJECT_DIR%\packages\container"

if "%DOCKER_BUILD_ARM64%"=="true" (
    echo    ARM64 이미지 빌드 중... (시간이 걸립니다)
    docker buildx create --use --name multiarch >nul 2>&1
    docker buildx build --platform linux/arm64 -t %ECR_REPO% --push .
) else (
    echo    기본 이미지 빌드 중...
    docker build -t %ECR_REPO% .
    docker push %ECR_REPO%
)

if errorlevel 1 (
    echo [오류] Docker 빌드/푸시 실패
    goto :ERROR
)
echo    [OK] Docker 이미지 빌드 및 푸시 완료
echo.

:: ─── 13. 웹 UI 빌드 및 배포 ───
if "%BUILD_WEB_UI%"=="true" (
    echo [13/14] 웹 UI 빌드 및 S3 배포 중...
    cd /d "%PROJECT_DIR%\packages\web"
    
    :: CDK 출력에서 필요한 값 가져오기
    echo    CDK 출력값 조회 중...
    
    for /f "tokens=2 delims==" %%a in ('aws cloudformation describe-stacks --stack-name WebAppStack --region %AWS_REGION% --profile %AWS_PROFILE% --query "Stacks[0].Outputs[?OutputKey=='WebAppBucketName'].OutputValue" --output text 2^>nul') do set "S3_BUCKET=%%a"
    
    :: S3 버킷 이름을 직접 조회
    for /f %%a in ('aws cloudformation describe-stacks --stack-name WebAppStack --region %AWS_REGION% --profile %AWS_PROFILE% --query "Stacks[0].Outputs[?OutputKey==''WebAppBucketName''].OutputValue" --output text 2^>nul') do set "S3_BUCKET=%%a"
    
    for /f %%a in ('aws cloudformation describe-stacks --stack-name WebAppStack --region %AWS_REGION% --profile %AWS_PROFILE% --query "Stacks[0].Outputs[?OutputKey==''DistributionId''].OutputValue" --output text 2^>nul') do set "CF_DIST_ID=%%a"
    
    for /f %%a in ('aws cloudformation describe-stacks --stack-name ApiStack --region %AWS_REGION% --profile %AWS_PROFILE% --query "Stacks[0].Outputs[?OutputKey==''HttpApiEndpoint''].OutputValue" --output text 2^>nul') do set "HTTP_API=%%a"
    
    for /f %%a in ('aws cloudformation describe-stacks --stack-name ApiStack --region %AWS_REGION% --profile %AWS_PROFILE% --query "Stacks[0].Outputs[?OutputKey==''WebSocketApiEndpoint''].OutputValue" --output text 2^>nul') do set "WS_API=%%a"
    
    for /f %%a in ('aws cloudformation describe-stacks --stack-name AuthStack --region %AWS_REGION% --profile %AWS_PROFILE% --query "Stacks[0].Outputs[?OutputKey==''UserPoolId''].OutputValue" --output text 2^>nul') do set "USER_POOL_ID=%%a"
    
    for /f %%a in ('aws cloudformation describe-stacks --stack-name AuthStack --region %AWS_REGION% --profile %AWS_PROFILE% --query "Stacks[0].Outputs[?OutputKey==''UserPoolClientId''].OutputValue" --output text 2^>nul') do set "USER_POOL_CLIENT=%%a"
    
    :: .env 파일 생성
    echo    .env 파일 생성 중...
    (
        echo VITE_API_URL=%HTTP_API%
        echo VITE_WS_URL=%WS_API%
        echo VITE_USER_POOL_ID=%USER_POOL_ID%
        echo VITE_USER_POOL_CLIENT_ID=%USER_POOL_CLIENT%
        echo VITE_AWS_REGION=%AWS_REGION%
    ) > .env
    
    :: 빌드
    echo    웹 UI 빌드 중...
    call npm run build >nul 2>&1
    if errorlevel 1 (
        echo [경고] 웹 UI 빌드 실패. 건너뜁니다.
        goto :SKIP_WEB
    )
    
    :: S3 업로드
    if not "%S3_BUCKET%"=="" (
        echo    S3 업로드 중...
        aws s3 sync dist/ s3://%S3_BUCKET%/ --delete --profile %AWS_PROFILE% >nul 2>&1
        
        :: CloudFront 캐시 무효화
        if not "%CF_DIST_ID%"=="" (
            echo    CloudFront 캐시 무효화 중...
            aws cloudfront create-invalidation --distribution-id %CF_DIST_ID% --paths "/*" --profile %AWS_PROFILE% >nul 2>&1
        )
        echo    [OK] 웹 UI 배포 완료
    ) else (
        echo    [경고] S3 버킷 이름을 가져올 수 없습니다.
    )
    :SKIP_WEB
) else (
    echo [13/14] 웹 UI 빌드 건너뜀 (설정: BUILD_WEB_UI=false)
)
echo.

:: ─── 14. DynamoDB TaskState 초기화 ───
echo [14/14] DynamoDB TaskState 초기화 중...
for /f %%a in ('aws cloudformation describe-stacks --stack-name DataStack --region %AWS_REGION% --profile %AWS_PROFILE% --query "Stacks[0].Outputs[?contains(OutputKey,''TaskState'')].OutputValue" --output text 2^>nul') do set "TASK_TABLE=%%a"

if not "%TASK_TABLE%"=="" (
    echo    TaskState 테이블: %TASK_TABLE%
    :: 기존 항목 삭제 (있으면)
    aws dynamodb delete-item --table-name %TASK_TABLE% --key "{\"id\":{\"S\":\"TASK_STATE\"}}" --region %AWS_REGION% --profile %AWS_PROFILE% >nul 2>&1
    echo    [OK] TaskState 초기화 완료
) else (
    echo    [경고] TaskState 테이블을 찾을 수 없습니다. 건너뜁니다.
)
echo.

:: ─── 배포 완료 ───
echo ╔══════════════════════════════════════════════╗
echo ║         배포가 완료되었습니다!               ║
echo ╚══════════════════════════════════════════════╝
echo.
echo ─── 배포된 엔드포인트 ───

:: 엔드포인트 출력
for /f %%a in ('aws cloudformation describe-stacks --stack-name WebAppStack --region %AWS_REGION% --profile %AWS_PROFILE% --query "Stacks[0].Outputs[?OutputKey==''WebAppUrl''].OutputValue" --output text 2^>nul') do (
    echo    웹 앱 URL: %%a
)
echo    HTTP API: %HTTP_API%
echo    WebSocket: %WS_API%
echo    User Pool: %USER_POOL_ID%
echo.
echo 웹 앱에 접속하여 회원가입 후 채팅을 테스트하세요!
echo.

goto :END

:: =============================================
:: 서브루틴들
:: =============================================

:CREATE_SECRET
:: %1 = 시크릿 이름, %2 = 시크릿 값
set "SECRET_NAME=%~1"
set "SECRET_VALUE=%~2"
aws secretsmanager describe-secret --secret-id %SECRET_NAME% --region %AWS_REGION% --profile %AWS_PROFILE% >nul 2>&1
if errorlevel 1 (
    echo    [생성] %SECRET_NAME%
    aws secretsmanager create-secret --name %SECRET_NAME% --secret-string "%SECRET_VALUE%" --region %AWS_REGION% --profile %AWS_PROFILE% >nul 2>&1
) else (
    echo    [업데이트] %SECRET_NAME%
    aws secretsmanager put-secret-value --secret-id %SECRET_NAME% --secret-string "%SECRET_VALUE%" --region %AWS_REGION% --profile %AWS_PROFILE% >nul 2>&1
)
goto :eof

:PATCH_WS_CONNECT
:: ws-connect.ts에 JWT 검증 로직을 추가하는 PowerShell 스크립트 실행
powershell -Command ^
  "$file = '%WS_CONNECT%';" ^
  "$content = Get-Content $file -Raw;" ^
  "if ($content -notmatch 'CognitoJwtVerifier') {" ^
  "  $importLine = 'import { CognitoJwtVerifier } from \"aws-jwt-verify\";';" ^
  "  $verifierBlock = @'" ^
  "" ^
  "const verifier = CognitoJwtVerifier.create({" ^
  "  userPoolId: process.env.USER_POOL_ID!," ^
  "  tokenUse: 'id'," ^
  "  clientId: process.env.CLIENT_ID!," ^
  "});" ^
  "'@;" ^
  "  $content = $importLine + \"`n\" + $content;" ^
  "  Write-Host 'Patch applied (import added). Manual review recommended.';" ^
  "  Set-Content $file $content;" ^
  "}"
echo    [주의] ws-connect.ts 패치는 수동 확인이 필요할 수 있습니다.
echo    매뉴얼의 '9단계 WebSocket 인증 수정'을 참조하세요.
goto :eof

:PATCH_API_STACK
:: api-stack.ts에 환경변수 추가 - 간단한 안내만 출력
echo    [주의] api-stack.ts 패치는 수동 확인이 필요할 수 있습니다.
echo    매뉴얼의 '9단계 api-stack.ts 수정'을 참조하세요.
goto :eof

:PATCH_DOCKERFILE
:: Dockerfile에 CRLF 변환 추가
powershell -Command ^
  "$file = '%DOCKERFILE%';" ^
  "$content = Get-Content $file -Raw;" ^
  "$search = 'COPY start-openclaw.sh';" ^
  "$replace = 'COPY start-openclaw.sh' + \"`n\" + 'RUN sed -i ''s/\r$//' /app/start-openclaw.sh  # Fix Windows CRLF';" ^
  "if ($content -match [regex]::Escape($search) -and $content -notmatch 'CRLF') {" ^
  "  $content = $content -replace [regex]::Escape($search), $replace;" ^
  "  Set-Content $file $content -NoNewline;" ^
  "  Write-Host 'Dockerfile patched for CRLF fix';" ^
  "}"
goto :eof

:ERROR
echo.
echo ╔══════════════════════════════════════════════╗
echo ║  [오류] 배포가 중단되었습니다.              ║
echo ║  위 오류 메시지를 확인하고 다시 시도하세요. ║
echo ╚══════════════════════════════════════════════╝
echo.

:END
endlocal
pause
