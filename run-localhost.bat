@echo off
setlocal enabledelayedexpansion

title TraclyTag - Localhost Docker Runner
color 0A

echo ===============================================================================
echo                  TRACLYTAG - LOCALHOST DOCKER LAUNCHER
echo    [PostgreSQL 18] + [Mailpit] + [Backend API] + [Frontend Nginx]
echo ===============================================================================
echo.

cd /d "%~dp0"

:: 1. Verify Docker daemon is running
echo [*] Checking Docker daemon status...
docker info >nul 2>&1
if %errorlevel% neq 0 (
    color 0C
    echo.
    echo [ERROR] Docker is not running!
    echo Please launch Docker Desktop and wait until the engine is fully started.
    echo.
    pause
    exit /b 1
)
echo [OK] Docker daemon is running.
echo.

:: 2. Ensure .env exists (required by docker-compose.yml)
if not exist ".env" (
    echo [*] .env file not found. Creating .env from .env.example...
    if not exist ".env.example" (
        color 0C
        echo [ERROR] .env.example not found! Cannot generate .env.
        pause
        exit /b 1
    )

    powershell -NoProfile -Command ^
        "$bytes1 = New-Object byte[] 32; [Security.Cryptography.RandomNumberGenerator]::Create().GetBytes($bytes1); $sec = [BitConverter]::ToString($bytes1).Replace('-','').ToLower();" ^
        "$bytes2 = New-Object byte[] 24; [Security.Cryptography.RandomNumberGenerator]::Create().GetBytes($bytes2); $tok = [BitConverter]::ToString($bytes2).Replace('-','').ToLower();" ^
        "$content = Get-Content -Raw '.env.example';" ^
        "$content = $content.Replace('REPLACE_WITH_A_RANDOM_SECRET', $sec);" ^
        "$content = $content.Replace('REPLACE_WITH_A_STRONG_LOCAL_PASSWORD', 'tracelytag_secret_2026');" ^
        "$content = $content.Replace('REPLACE_WITH_A_RANDOM_API_TOKEN', $tok);" ^
        "Set-Content -Path '.env' -Value $content -NoNewline"

    if !errorlevel! neq 0 (
        color 0C
        echo [ERROR] Failed to create .env file.
        pause
        exit /b 1
    )
    echo [OK] Created .env with local Docker defaults and generated secrets.
    echo.
) else (
    echo [OK] Existing .env file found.
    echo.
)

:: 3. Build images and start all containers
echo [*] Building Docker images and starting containers...
echo     (First build may take a few minutes to install dependencies and compile.)
echo.
docker compose up --build -d

if %errorlevel% neq 0 (
    color 0C
    echo.
    echo [ERROR] Failed to build or start Docker Compose services!
    echo Check the error messages above for details.
    echo.
    pause
    exit /b 1
)

:: 4. Wait for Backend API health (also ensures DB migrations & seed finished)
echo.
echo [*] Waiting for Backend API and Database initialization (up to 60s)...
set /a TRIES=0
:wait_loop
set /a TRIES+=1
powershell -NoProfile -Command "try { $r = Invoke-WebRequest -Uri 'http://localhost:3000/api/health' -UseBasicParsing -TimeoutSec 2; if ($r.StatusCode -eq 200) { exit 0 } else { exit 1 } } catch { exit 1 }" >nul 2>&1
if %errorlevel% equ 0 (
    echo [OK] Backend API is healthy and database is initialized!
    goto :ready
)
if %TRIES% geq 30 (
    color 0E
    echo [WARN] Backend health check did not respond within 60s.
    echo        Containers may still be starting. Check logs with: docker compose logs -f
    goto :ready
)
timeout /t 2 /nobreak >nul
goto :wait_loop

:ready
echo.
echo ===============================================================================
echo                        ACTIVE CONTAINERS STATUS
echo ===============================================================================
docker compose ps
echo.

echo ===============================================================================
echo                           ACCESS ENDPOINTS
echo ===============================================================================
echo  - Frontend Web UI:     http://localhost
echo  - Backend API Health:  http://localhost:3000/api/health
echo  - Mailpit Webmail UI:  http://localhost:8025
echo  - PostgreSQL Database: localhost:5432 (DB: tracelytag, User: tracelytag)
echo ===============================================================================
echo.
echo ===============================================================================
echo                      DEFAULT SEEDED LOGIN ACCOUNTS
echo ===============================================================================
echo  - Super Master:  supermaster   / kp_dk@2026
echo  - Master:        master        / master123
echo  - Admin:         demo_admin    / admin123
echo  - Manager:       demo_manager  / manager123
echo  - Operator:      demo_op       / op123
echo ===============================================================================
echo.
echo Press 'O' to open http://localhost in your browser,
echo       'L' to follow live container logs,
echo    or 'E' to exit (containers keep running in the background).
echo.
choice /c OLE /n /t 15 /d O /m "[O=Open Browser, L=View Logs, E=Exit]: "

if "%errorlevel%"=="1" (
    start "" "http://localhost"
) else if "%errorlevel%"=="2" (
    docker compose logs -f
)

exit /b 0
