@echo off
setlocal EnableExtensions EnableDelayedExpansion

REM Autor: Alencar Cabral
REM Coautor: Eduardo Oliveira (Eduardo7660)
REM Repositorio: https://github.com/alencarcabral/chasm

REM Bootstrap local para instalar dependencias do sDNA em Windows,
REM preferindo pipx e corrigindo DLLs nativas antes de copiar o plugin.

net session >nul 2>&1
if errorlevel 1 (
    echo [INFO] Solicitando elevacao para administrador...
    powershell -NoProfile -ExecutionPolicy Bypass -Command "Start-Process -FilePath 'cmd.exe' -ArgumentList '/k','\"%~f0\"' -Verb RunAs"
    exit /b 0
)

set "BASE_DIR=%~dp0"
for %%I in ("%BASE_DIR%..") do set "ROOT_DIR=%%~fI"
set "LOCAL_STAGE=%USERPROFILE%\Downloads\um_dos_3_stage"
set "PLUGIN_NAME=chasm_calculator"
set "PLUGIN_REPO_URL=https://github.com/alencarcabral/chasm"
set "PLUGIN_REPO_BRANCH=%CHASM_GIT_BRANCH%"
if not defined PLUGIN_REPO_BRANCH set "PLUGIN_REPO_BRANCH=main"
set "PLUGIN_REPO_STAGE=%LOCAL_STAGE%\chasm_repo"
set "PLUGIN_REPO_ZIP=%LOCAL_STAGE%\chasm.zip"
set "PLUGIN_REPO_ZIP_URL=https://codeload.github.com/alencarcabral/chasm/zip/refs/heads/%PLUGIN_REPO_BRANCH%"
set "PLUGIN_FETCH_LOG=%LOCAL_STAGE%\plugin_fetch.log"
set "PLUGIN_DIR_DST=%APPDATA%\QGIS\QGIS3\profiles\default\python\plugins"
set "PLUGIN_DST="
set "PF86=%ProgramFiles(x86)%"

set "PY312_EXE="
set "PY312_INSTALLER="
set "PLUGIN_SRC="

set "VCREDIST_X64="
set "SDNA_MSI_OPEN="
set "SDNA_MSI_FULL="

set "PIPX_HOME=%USERPROFILE%\.local\pipx"
set "PIPX_BIN_DIR=%USERPROFILE%\.local\bin"
set "PIPX_EXE=%APPDATA%\Python\Python312\Scripts\pipx.exe"
set "PIPX_SDNA_EXE=%PIPX_BIN_DIR%\sdnaintegral.exe"
set "PIPX_SDNA_PY=%PIPX_HOME%\venvs\sdna-plus\Scripts\python.exe"
set "PIPX_SDNA_X64=%PIPX_HOME%\venvs\sdna-plus\Lib\site-packages\sDNA\x64"

set "USER_SDNA_EXE=%APPDATA%\Python\Python312\Scripts\sdnaintegral.exe"
set "USER_SDNA_X64=%APPDATA%\Python\Python312\site-packages\sDNA\x64"
set "BUNDLED_PY37_DIR=%BASE_DIR%Python37"
set "BUNDLED_PY37_TARGET=C:\Python37"
set "BUNDLED_PY37_STAGE=%LOCAL_STAGE%\Python37"
set "BUNDLED_PY311_DIR=%BASE_DIR%Python311-32"
set "BUNDLED_PY311_TARGET=C:\Python311-32"

set "SDNA_EXE="
set "SDNA_PY_EXE="
set "SDNA_X64_DIR="
set "SDNA_SOURCE_DIR="
set "SDNA_RUNTIME_SOURCE="
set "PATH_ADDONS=%PIPX_BIN_DIR%;%APPDATA%\Python\Python37\Scripts;%APPDATA%\Python\Python312\Scripts"
set "QGIS_BIN=C:\Program Files\QGIS 3.34.8\bin\qgis-ltr-bin.exe"

if not exist "%LOCAL_STAGE%" (
    mkdir "%LOCAL_STAGE%"
    if errorlevel 1 (
        echo [ERRO] Falha ao criar a pasta local de staging: "%LOCAL_STAGE%"
        exit /b 1
    )
)

call :move_tree_if_present "!BUNDLED_PY37_DIR!" "!BUNDLED_PY37_TARGET!" "Python37"
if errorlevel 1 exit /b 1
if exist "!BUNDLED_PY37_TARGET!\python.exe" (
    set "BUNDLED_PY37_DIR=!BUNDLED_PY37_TARGET!"
    echo [OK] Python37 disponivel em "!BUNDLED_PY37_TARGET!".
)

call :move_tree_if_present "!BUNDLED_PY311_DIR!" "!BUNDLED_PY311_TARGET!" "Python311-32"
if errorlevel 1 exit /b 1
if exist "!BUNDLED_PY311_TARGET!\python.exe" echo [OK] Python311-32 disponivel em "!BUNDLED_PY311_TARGET!".

call :locate_plugin_src
call :resolve_plugin_dst
if errorlevel 1 exit /b 1

call :detect_python312
if not defined PY312_EXE call :install_python312
if not defined PY312_EXE (
    echo [ERRO] Python 3.12 nao foi localizado nem instalado.
    exit /b 1
)
echo [INFO] Python 3.12: "!PY312_EXE!"

call :locate_installers

call :ensure_sdna_msi "sDNA Open" "!SDNA_MSI_OPEN!"
if errorlevel 1 exit /b 1
call :ensure_sdna_msi "sDNA Full" "!SDNA_MSI_FULL!"
if errorlevel 1 exit /b 1

call :ensure_pipx
if errorlevel 1 exit /b 1

set "SDNA_EXE="
set "SDNA_PY_EXE="
set "SDNA_X64_DIR="
set "SDNA_RUNTIME_SOURCE="
call :fallback_to_bundled_py37
if not errorlevel 1 goto :use_bundled_py37

echo [AVISO] Python37 empacotado indisponivel. Tentando runtime via pipx...
call :ensure_sdna_via_pipx
if errorlevel 1 exit /b 1

set "SDNA_EXE="
set "SDNA_PY_EXE="
set "SDNA_X64_DIR="
set "SDNA_RUNTIME_SOURCE="
call :refresh_pipx_sdna_paths
if not defined SDNA_EXE if exist "!PIPX_SDNA_EXE!" (
    set "SDNA_EXE=!PIPX_SDNA_EXE!"
    if exist "!PIPX_SDNA_PY!" set "SDNA_PY_EXE=!PIPX_SDNA_PY!"
    if exist "!PIPX_SDNA_X64!" set "SDNA_X64_DIR=!PIPX_SDNA_X64!"
    set "SDNA_RUNTIME_SOURCE=pipx"
)
if not defined SDNA_EXE if exist "!USER_SDNA_EXE!" (
    set "SDNA_EXE=!USER_SDNA_EXE!"
    set "SDNA_PY_EXE=!PY312_EXE!"
    if exist "!USER_SDNA_X64!" set "SDNA_X64_DIR=!USER_SDNA_X64!"
    set "SDNA_RUNTIME_SOURCE=user_py312"
)
if not defined SDNA_EXE if exist "C:\Users\eduardo\.local\bin\sdnaintegral.exe" (
    set "SDNA_EXE=C:\Users\eduardo\.local\bin\sdnaintegral.exe"
    set "SDNA_RUNTIME_SOURCE=local_bin"
)
if not defined SDNA_EXE if exist "C:\Program Files\QGIS 3.34.8\apps\Python312\Scripts\sdnaintegral.exe" (
    set "SDNA_EXE=C:\Program Files\QGIS 3.34.8\apps\Python312\Scripts\sdnaintegral.exe"
    set "SDNA_PY_EXE=C:\Program Files\QGIS 3.34.8\apps\Python312\python.exe"
    set "SDNA_RUNTIME_SOURCE=qgis_py312"
)
if not defined SDNA_EXE call :find_first_file "%ProgramFiles%" sdnaintegral.exe SDNA_EXE
if not defined SDNA_EXE if defined PF86 call :find_first_file "%PF86%" sdnaintegral.exe SDNA_EXE
if not defined SDNA_EXE if defined CHASM_SDNA_BIN if exist "%CHASM_SDNA_BIN%" set "SDNA_EXE=%CHASM_SDNA_BIN%"
if not defined SDNA_PY_EXE if exist "!PIPX_SDNA_PY!" set "SDNA_PY_EXE=!PIPX_SDNA_PY!"
if not defined SDNA_PY_EXE set "SDNA_PY_EXE=!PY312_EXE!"
if not defined SDNA_X64_DIR (
    if defined SDNA_EXE (
        call :find_nearest_x64_dir "!SDNA_EXE!" SDNA_X64_DIR
    )
)
if not defined SDNA_X64_DIR if exist "!USER_SDNA_X64!" set "SDNA_X64_DIR=!USER_SDNA_X64!"
if not defined SDNA_X64_DIR if exist "!PIPX_SDNA_X64!" set "SDNA_X64_DIR=!PIPX_SDNA_X64!"
goto :runtime_selected

:use_bundled_py37
set "SDNA_RUNTIME_SOURCE=bundled_py37"
echo [INFO] Runtime principal selecionado: Python37 empacotado.

:runtime_selected
if defined SDNA_EXE echo [INFO] sDNA: "!SDNA_EXE!"
if defined SDNA_X64_DIR echo [INFO] sDNA x64: "!SDNA_X64_DIR!"
if not defined SDNA_EXE (
    echo [ERRO] Nao foi possivel localizar um sdnaintegral.exe funcional.
    echo [DICA] Verifique a instalacao via pipx/MSI e rode o .bat novamente.
    exit /b 1
)

if not defined SDNA_X64_DIR (
    echo [ERRO] Pasta x64 do sDNA nao foi localizada.
    exit /b 1
)

if not exist "!SDNA_X64_DIR!" mkdir "!SDNA_X64_DIR!" >nul 2>&1

if exist "!SDNA_X64_DIR!\sdna_vs2008.dll" if exist "!SDNA_X64_DIR!\geos_c.dll" (
    echo [INFO] DLLs nativas do sDNA ja estao presentes.
) else (
    set "SDNA_SOURCE_DIR="
    if /I "!SDNA_RUNTIME_SOURCE!"=="bundled_py37" if exist "!SDNA_X64_DIR!\sdna_vs2008.dll" if exist "!SDNA_X64_DIR!\geos_c.dll" set "SDNA_SOURCE_DIR=!SDNA_X64_DIR!"
    if not defined SDNA_SOURCE_DIR if exist "!PIPX_SDNA_X64!\sdna_vs2008.dll" if exist "!PIPX_SDNA_X64!\geos_c.dll" set "SDNA_SOURCE_DIR=!PIPX_SDNA_X64!"
    if not defined SDNA_SOURCE_DIR if exist "!USER_SDNA_X64!\sdna_vs2008.dll" if exist "!USER_SDNA_X64!\geos_c.dll" set "SDNA_SOURCE_DIR=!USER_SDNA_X64!"
    if not defined SDNA_SOURCE_DIR if exist "!BUNDLED_PY37_DIR!\Lib\site-packages\sDNA\x64\sdna_vs2008.dll" if exist "!BUNDLED_PY37_DIR!\Lib\site-packages\sDNA\x64\geos_c.dll" set "SDNA_SOURCE_DIR=!BUNDLED_PY37_DIR!\Lib\site-packages\sDNA\x64"
    if not defined SDNA_SOURCE_DIR call :find_source_dir_under "%ProgramFiles%" SDNA_SOURCE_DIR
    if not defined SDNA_SOURCE_DIR if defined PF86 call :find_source_dir_under "%PF86%" SDNA_SOURCE_DIR
    if not defined SDNA_SOURCE_DIR (
        echo [ERRO] Nao foi possivel localizar um pacote fonte com sdna_vs2008.dll e geos_c.dll.
        exit /b 1
    )

    echo [INFO] Copiando DLLs nativas de "!SDNA_SOURCE_DIR!" para "!SDNA_X64_DIR!"...
    xcopy /Y /I /Q "!SDNA_SOURCE_DIR!\*.dll" "!SDNA_X64_DIR!\" >nul
    if errorlevel 1 (
        echo [ERRO] Falha ao copiar DLLs nativas do sDNA.
        exit /b 1
    )
)

for %%F in (vcomp90.dll msvcr90.dll msvcp90.dll msvcm90.dll) do (
    call :copy_named_dep_if_found "!SDNA_X64_DIR!" %%F
    if errorlevel 1 exit /b 1
)

call :publish_sdna_env
if errorlevel 1 exit /b 1

call :test_sdna_runtime
if errorlevel 1 (
    if /I "!SDNA_RUNTIME_SOURCE!"=="bundled_py37" exit /b 1
    echo [AVISO] Runtime atual falhou. Tentando fallback com Python37 empacotado...
    set "SDNA_EXE="
    set "SDNA_PY_EXE="
    set "SDNA_X64_DIR="
    set "SDNA_RUNTIME_SOURCE="
    call :fallback_to_bundled_py37
    if errorlevel 1 exit /b 1
    set "SDNA_RUNTIME_SOURCE=bundled_py37"
    call :publish_sdna_env
    if errorlevel 1 exit /b 1
    call :test_sdna_runtime
    if errorlevel 1 exit /b 1
)

:runtime_ok
call :copy_plugin
if errorlevel 1 exit /b 1

echo [OK] Ambiente do sDNA configurado, variaveis definidas e plugin copiado para o QGIS.
exit /b 0

:detect_python312
if exist "%LocalAppData%\Programs\Python\Python312\python.exe" set "PY312_EXE=%LocalAppData%\Programs\Python\Python312\python.exe"
if not defined PY312_EXE if exist "C:\Python312\python.exe" set "PY312_EXE=C:\Python312\python.exe"
if not defined PY312_EXE if exist "%ProgramFiles%\Python312\python.exe" set "PY312_EXE=%ProgramFiles%\Python312\python.exe"
if not defined PY312_EXE (
    for %%I in ("%ROOT_DIR%\python-3.12*.exe" "%BASE_DIR%python-3.12*.exe") do (
        if not defined PY312_INSTALLER if exist "%%~fI" set "PY312_INSTALLER=%%~fI"
    )
)
exit /b 0

:install_python312
if not defined PY312_INSTALLER exit /b 0
set "PY312_LOCAL=%LOCAL_STAGE%\python-3.12-installer.exe"
echo [INFO] Python 3.12 nao encontrado. Instalando com:
echo        "!PY312_INSTALLER!"
copy /Y "!PY312_INSTALLER!" "!PY312_LOCAL!" >nul
if errorlevel 1 (
    echo [ERRO] Falha ao copiar o instalador do Python para "%LOCAL_STAGE%".
    exit /b 1
)
start /wait "" "!PY312_LOCAL!" /quiet InstallAllUsers=0 PrependPath=1 Include_pip=1 Include_test=0 SimpleInstall=1
if errorlevel 1 (
    echo [ERRO] A instalacao do Python 3.12 falhou.
    exit /b 1
)
call :detect_python312
exit /b 0

:locate_plugin_src
set "PLUGIN_SEARCHED="
call :fetch_plugin_from_repo
if defined PLUGIN_SRC exit /b 0

call :try_set_plugin_src "%ROOT_DIR%\chasm_calculator"
if not defined PLUGIN_SRC call :try_set_plugin_src "%BASE_DIR%chasm_calculator"
if not defined PLUGIN_SRC call :try_set_plugin_src "%ROOT_DIR%"
if not defined PLUGIN_SRC call :try_set_plugin_src "%BASE_DIR%"
exit /b 0

:fetch_plugin_from_repo
set "PLUGIN_SRC="
set "GIT_FOUND=0"
if exist "!PLUGIN_FETCH_LOG!" del /f /q "!PLUGIN_FETCH_LOG!" >nul 2>&1

echo [INFO] Tentando obter o plugin de "%PLUGIN_REPO_URL%"...

where git >nul 2>&1
if not errorlevel 1 (
    set "GIT_FOUND=1"
    if exist "!PLUGIN_REPO_STAGE!" (
        echo [INFO] Limpando clone anterior em "!PLUGIN_REPO_STAGE!"...
        rmdir /s /q "!PLUGIN_REPO_STAGE!" >nul 2>&1
    )

    echo [INFO] Clonando repositorio do plugin...
    git clone --depth 1 --branch "!PLUGIN_REPO_BRANCH!" "!PLUGIN_REPO_URL!" "!PLUGIN_REPO_STAGE!" >> "!PLUGIN_FETCH_LOG!" 2>&1
    if not errorlevel 1 (
        call :resolve_plugin_src_from "!PLUGIN_REPO_STAGE!"
        if defined PLUGIN_SRC (
            echo [INFO] Plugin obtido via git clone.
            exit /b 0
        )
    ) else (
        echo [AVISO] git clone falhou. Tentando download do ZIP...
    )
)
if "!GIT_FOUND!"=="0" (
    echo [AVISO] Git nao foi encontrado neste Windows. Tentando download direto...
)

call :download_plugin_zip
if defined PLUGIN_SRC (
    echo [INFO] Plugin obtido via download do GitHub.
    exit /b 0
)

echo [AVISO] Nao foi possivel baixar o plugin do GitHub. Usando copia local, se existir.
if exist "!PLUGIN_FETCH_LOG!" echo [AVISO] Detalhes do erro em: "!PLUGIN_FETCH_LOG!"
exit /b 0

:download_plugin_zip
if exist "!PLUGIN_REPO_STAGE!" rmdir /s /q "!PLUGIN_REPO_STAGE!" >nul 2>&1
if exist "!PLUGIN_REPO_ZIP!" del /f /q "!PLUGIN_REPO_ZIP!" >nul 2>&1

where curl.exe >nul 2>&1
if not errorlevel 1 (
    echo [INFO] Baixando ZIP do plugin com curl...
    curl.exe -fL "!PLUGIN_REPO_ZIP_URL!" -o "!PLUGIN_REPO_ZIP!" >> "!PLUGIN_FETCH_LOG!" 2>&1
)
if errorlevel 1 (
    echo [INFO] Tentando download com PowerShell...
    powershell -NoProfile -ExecutionPolicy Bypass -Command "[Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12; try { Invoke-WebRequest -Uri '%PLUGIN_REPO_ZIP_URL%' -OutFile '%PLUGIN_REPO_ZIP%' -UseBasicParsing } catch { $_ | Out-String | Add-Content -Path '%PLUGIN_FETCH_LOG%'; exit 1 }" >> "!PLUGIN_FETCH_LOG!" 2>&1
)
if errorlevel 1 (
    if /I not "%PLUGIN_REPO_BRANCH%"=="master" (
        set "PLUGIN_REPO_BRANCH=master"
        set "PLUGIN_REPO_ZIP_URL=https://codeload.github.com/alencarcabral/chasm/zip/refs/heads/master"
        where curl.exe >nul 2>&1
        if not errorlevel 1 (
            echo [INFO] Tentando branch master com curl...
            curl.exe -fL "!PLUGIN_REPO_ZIP_URL!" -o "!PLUGIN_REPO_ZIP!" >> "!PLUGIN_FETCH_LOG!" 2>&1
        )
        if errorlevel 1 (
            echo [INFO] Tentando branch master com PowerShell...
            powershell -NoProfile -ExecutionPolicy Bypass -Command "[Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12; try { Invoke-WebRequest -Uri '%PLUGIN_REPO_ZIP_URL%' -OutFile '%PLUGIN_REPO_ZIP%' -UseBasicParsing } catch { $_ | Out-String | Add-Content -Path '%PLUGIN_FETCH_LOG%'; exit 1 }" >> "!PLUGIN_FETCH_LOG!" 2>&1
        )
    )
)
if errorlevel 1 exit /b 0

mkdir "!PLUGIN_REPO_STAGE!" >nul 2>&1
powershell -NoProfile -ExecutionPolicy Bypass -Command "try { Expand-Archive -LiteralPath '%PLUGIN_REPO_ZIP%' -DestinationPath '%PLUGIN_REPO_STAGE%' -Force } catch { $_ | Out-String | Add-Content -Path '%PLUGIN_FETCH_LOG%'; exit 1 }" >> "!PLUGIN_FETCH_LOG!" 2>&1
if errorlevel 1 exit /b 0

call :resolve_plugin_src_from "!PLUGIN_REPO_STAGE!"
exit /b 0

:resolve_plugin_src_from
set "PLUGIN_SCAN_ROOT=%~1"
call :is_plugin_root "!PLUGIN_SCAN_ROOT!\chasm_calculator"
if "!IS_PLUGIN_ROOT!"=="1" (
    set "PLUGIN_SRC=!PLUGIN_SCAN_ROOT!\chasm_calculator"
    exit /b 0
)
call :is_plugin_root "!PLUGIN_SCAN_ROOT!\chasm-%PLUGIN_REPO_BRANCH!\chasm_calculator"
if "!IS_PLUGIN_ROOT!"=="1" (
    set "PLUGIN_SRC=!PLUGIN_SCAN_ROOT!\chasm-%PLUGIN_REPO_BRANCH%\chasm_calculator"
    exit /b 0
)
for /d %%D in ("!PLUGIN_SCAN_ROOT!\chasm-*") do (
    call :is_plugin_root "%%~fD\chasm_calculator"
    if "!IS_PLUGIN_ROOT!"=="1" (
        set "PLUGIN_SRC=%%~fD\chasm_calculator"
        exit /b 0
    )
    call :is_plugin_root "%%~fD"
    if "!IS_PLUGIN_ROOT!"=="1" (
        set "PLUGIN_SRC=%%~fD"
        exit /b 0
    )
)
call :is_plugin_root "!PLUGIN_SCAN_ROOT!"
if "!IS_PLUGIN_ROOT!"=="1" (
    set "PLUGIN_SRC=!PLUGIN_SCAN_ROOT!"
    exit /b 0
)
exit /b 0

:try_set_plugin_src
set "PLUGIN_CANDIDATE=%~f1"
if not defined PLUGIN_SEARCHED (
    set "PLUGIN_SEARCHED=!PLUGIN_CANDIDATE!"
) else (
    set "PLUGIN_SEARCHED=!PLUGIN_SEARCHED! | !PLUGIN_CANDIDATE!"
)
call :is_plugin_root "!PLUGIN_CANDIDATE!"
if "!IS_PLUGIN_ROOT!"=="1" (
    set "PLUGIN_SRC=!PLUGIN_CANDIDATE!"
)
exit /b 0

:is_plugin_root
set "IS_PLUGIN_ROOT=0"
set "PLUGIN_ROOT_CANDIDATE=%~f1"
if exist "!PLUGIN_ROOT_CANDIDATE!\metadata.txt" if exist "!PLUGIN_ROOT_CANDIDATE!\__init__.py" if exist "!PLUGIN_ROOT_CANDIDATE!\chasm_calculator.py" set "IS_PLUGIN_ROOT=1"
if "!IS_PLUGIN_ROOT!"=="0" if exist "!PLUGIN_ROOT_CANDIDATE!\metadata.txt" if exist "!PLUGIN_ROOT_CANDIDATE!\chasm_calculator_dialog.py" if exist "!PLUGIN_ROOT_CANDIDATE!\resources.py" set "IS_PLUGIN_ROOT=1"
exit /b 0

:resolve_plugin_dst
if defined CHASM_PLUGIN_DST (
    set "PLUGIN_DIR_DST=%CHASM_PLUGIN_DST%"
    goto :finalize_plugin_dst
)

if defined QGIS_PLUGIN_DIR (
    set "PLUGIN_DIR_DST=%QGIS_PLUGIN_DIR%"
    goto :finalize_plugin_dst
)
goto :finalize_plugin_dst

:finalize_plugin_dst
if /I "%PLUGIN_DIR_DST:~-17%"=="\%PLUGIN_NAME%" (
    for %%I in ("%PLUGIN_DIR_DST%\..") do set "PLUGIN_DIR_DST=%%~fI"
)
set "PLUGIN_DST=%PLUGIN_DIR_DST%\%PLUGIN_NAME%"
exit /b 0

:locate_installers
if exist "%ROOT_DIR%\vcredist_x64.exe" set "VCREDIST_X64=%ROOT_DIR%\vcredist_x64.exe"
if not defined VCREDIST_X64 if exist "%BASE_DIR%vcredist_x64.exe" set "VCREDIST_X64=%BASE_DIR%vcredist_x64.exe"

if exist "%BASE_DIR%sDNA_open_setup_win_v4_2_0.msi" set "SDNA_MSI_OPEN=%BASE_DIR%sDNA_open_setup_win_v4_2_0.msi"
if not defined SDNA_MSI_OPEN if exist "%ROOT_DIR%\sDNA_open_setup_win_v4_2_0.msi" set "SDNA_MSI_OPEN=%ROOT_DIR%\sDNA_open_setup_win_v4_2_0.msi"
if exist "%BASE_DIR%sDNA_setup_win_v4_1_1 (1).msi" set "SDNA_MSI_FULL=%BASE_DIR%sDNA_setup_win_v4_1_1 (1).msi"
if not defined SDNA_MSI_FULL if exist "%ROOT_DIR%\sDNA_setup_win_v4_1_1 (1).msi" set "SDNA_MSI_FULL=%ROOT_DIR%\sDNA_setup_win_v4_1_1 (1).msi"
exit /b 0

:ensure_vcredist
set "VC_ARCH=%~1"
set "VC_INSTALLER=%~2"
call :has_vcredist_2008 "%VC_ARCH%"
if "!HAS_VCREDIST!"=="1" (
    echo [INFO] Visual C++ 2008 Redistributable %VC_ARCH% ja esta instalado. Pulando.
    exit /b 0
)
if not defined VC_INSTALLER (
    echo [AVISO] vcredist_%VC_ARCH%.exe nao foi encontrado.
    exit /b 0
)
set "VCREDIST_LOCAL=%LOCAL_STAGE%\vcredist_%VC_ARCH%.exe"
echo [INFO] Instalando Visual C++ Redistributable %VC_ARCH%...
copy /Y "!VC_INSTALLER!" "!VCREDIST_LOCAL!" >nul
if errorlevel 1 (
    echo [ERRO] Falha ao copiar o vcredist_%VC_ARCH%.exe para "%LOCAL_STAGE%".
    exit /b 1
)
start /wait "" "!VCREDIST_LOCAL!" /quiet /norestart
if errorlevel 1 (
    echo [ERRO] Falha ao instalar o vcredist_%VC_ARCH%.exe.
    exit /b 1
)
exit /b 0

:has_vcredist_2008
set "HAS_VCREDIST=0"
set "VC_ARCH=%~1"
for %%K in ("HKLM\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall" "HKLM\SOFTWARE\WOW6432Node\Microsoft\Windows\CurrentVersion\Uninstall") do (
    reg query %%~K /s /v DisplayName 2>nul | findstr /I /C:"Microsoft Visual C++ 2008" | findstr /I /C:"%VC_ARCH%" >nul && set "HAS_VCREDIST=1"
)
exit /b 0

:ensure_sdna_msi
set "MSI_LABEL=%~1"
set "MSI_SOURCE=%~2"
call :has_sdna_product
if "!HAS_SDNA_PRODUCT!"=="1" (
    echo [INFO] Produto sDNA ja aparece no Windows Installer. Pulando MSI !MSI_LABEL!.
    exit /b 0
)
if not defined MSI_SOURCE exit /b 0
set "MSI_LOCAL=%LOCAL_STAGE%\%~n2"
if /I "%~x2"==".msi" set "MSI_LOCAL=%LOCAL_STAGE%\%~nx2"
echo [INFO] Instalando MSI !MSI_LABEL!...
copy /Y "!MSI_SOURCE!" "!MSI_LOCAL!" >nul
if errorlevel 1 (
    echo [ERRO] Falha ao copiar o MSI !MSI_LABEL! para "%LOCAL_STAGE%".
    exit /b 1
)
msiexec /i "!MSI_LOCAL!" /qn /norestart
if errorlevel 1 (
    echo [ERRO] Falha ao instalar o MSI !MSI_LABEL!.
    exit /b 1
)
exit /b 0

:has_sdna_product
set "HAS_SDNA_PRODUCT=0"
for %%K in ("HKLM\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall" "HKLM\SOFTWARE\WOW6432Node\Microsoft\Windows\CurrentVersion\Uninstall") do (
    reg query %%~K /s /v DisplayName 2>nul | findstr /I /C:"sDNA" >nul && set "HAS_SDNA_PRODUCT=1"
)
exit /b 0

:ensure_pipx
echo [INFO] Atualizando pip/setuptools/wheel...
"!PY312_EXE!" -m pip install --upgrade pip setuptools wheel
if errorlevel 1 (
    echo [ERRO] Falha ao atualizar pip/setuptools/wheel.
    exit /b 1
)

echo [INFO] Garantindo pipx no Python 3.12...
"!PY312_EXE!" -m pip install --user pipx
"!PY312_EXE!" -m pip install --user --upgrade pipx
if errorlevel 1 (
    echo [ERRO] Falha ao instalar o pipx.
    exit /b 1
)
set "PATH=%PATH_ADDONS%;%PATH%"
"!PY312_EXE!" -m pipx ensurepath >nul 2>&1
"!PY312_EXE!" -m pipx --version >nul 2>&1
if errorlevel 1 (
    echo [ERRO] pipx nao respondeu corretamente apos a instalacao.
    exit /b 1
)

call :refresh_pipx_sdna_paths
echo [INFO] pipx: "%APPDATA%\Python\Python312\Scripts\pipx.exe"
exit /b 0

:ensure_sdna_via_pipx
echo [INFO] Instalando ou atualizando sDNA-plus via pipx...
"!PY312_EXE!" -m pipx install sdna_plus >nul 2>&1
"!PY312_EXE!" -m pipx install --python "!PY312_EXE!" --force sDNA-plus
if errorlevel 1 (
    echo [AVISO] pipx install --force falhou. Tentando reinstall...
    "!PY312_EXE!" -m pipx reinstall sdna-plus
)
if errorlevel 1 (
    echo [AVISO] pipx reinstall falhou. Tentando fallback com pip --user...
    "!PY312_EXE!" -m pip install --user --upgrade --force-reinstall sDNA-plus
    if errorlevel 1 (
        echo [ERRO] Falha ao instalar sDNA-plus via pipx e via pip.
        exit /b 1
    )
)
call :refresh_pipx_sdna_paths
exit /b 0

:detect_sdna_runtime
set "SDNA_EXE="
set "SDNA_PY_EXE="
set "SDNA_X64_DIR="

call :refresh_pipx_sdna_paths

if not defined SDNA_EXE if exist "!PIPX_SDNA_EXE!" (
    set "SDNA_EXE=!PIPX_SDNA_EXE!"
    if exist "!PIPX_SDNA_PY!" set "SDNA_PY_EXE=!PIPX_SDNA_PY!"
    if exist "!PIPX_SDNA_X64!" set "SDNA_X64_DIR=!PIPX_SDNA_X64!"
)

if not defined SDNA_EXE if exist "!USER_SDNA_EXE!" (
    set "SDNA_EXE=!USER_SDNA_EXE!"
    set "SDNA_PY_EXE=!PY312_EXE!"
    if exist "!USER_SDNA_X64!" set "SDNA_X64_DIR=!USER_SDNA_X64!"
)

if not defined SDNA_EXE if exist "C:\Users\eduardo\.local\bin\sdnaintegral.exe" (
    set "SDNA_EXE=C:\Users\eduardo\.local\bin\sdnaintegral.exe"
)

if not defined SDNA_EXE if exist "C:\Program Files\QGIS 3.34.8\apps\Python312\Scripts\sdnaintegral.exe" (
    set "SDNA_EXE=C:\Program Files\QGIS 3.34.8\apps\Python312\Scripts\sdnaintegral.exe"
    set "SDNA_PY_EXE=C:\Program Files\QGIS 3.34.8\apps\Python312\python.exe"
)

if not defined SDNA_EXE call :find_first_file "%ProgramFiles%" sdnaintegral.exe SDNA_EXE
if not defined SDNA_EXE if defined PF86 call :find_first_file "%PF86%" sdnaintegral.exe SDNA_EXE
if not defined SDNA_EXE if defined CHASM_SDNA_BIN if exist "%CHASM_SDNA_BIN%" set "SDNA_EXE=%CHASM_SDNA_BIN%"

if not defined SDNA_PY_EXE if exist "!PIPX_SDNA_PY!" set "SDNA_PY_EXE=!PIPX_SDNA_PY!"
if not defined SDNA_PY_EXE set "SDNA_PY_EXE=!PY312_EXE!"

if not defined SDNA_X64_DIR (
    if defined SDNA_EXE (
        call :find_nearest_x64_dir "!SDNA_EXE!" SDNA_X64_DIR
    )
)

if not defined SDNA_X64_DIR if exist "!USER_SDNA_X64!" set "SDNA_X64_DIR=!USER_SDNA_X64!"
if not defined SDNA_X64_DIR if exist "!PIPX_SDNA_X64!" set "SDNA_X64_DIR=!PIPX_SDNA_X64!"

if defined SDNA_EXE echo [INFO] sDNA: "!SDNA_EXE!"
if defined SDNA_X64_DIR echo [INFO] sDNA x64: "!SDNA_X64_DIR!"
exit /b 0

:fallback_to_bundled_py37
if not exist "!BUNDLED_PY37_DIR!\python.exe" (
    echo [ERRO] O fallback Python37 nao existe em "!BUNDLED_PY37_DIR!".
    exit /b 1
)
echo [INFO] Copiando Python37 empacotado para "!BUNDLED_PY37_STAGE!"...
robocopy "!BUNDLED_PY37_DIR!" "!BUNDLED_PY37_STAGE!" /E /R:1 /W:1 /NFL /NDL /NJH /NJS /NP
set "ROBO_PY37=!ERRORLEVEL!"
if !ROBO_PY37! GEQ 8 (
    echo [ERRO] Falha ao copiar o Python37 empacotado. Codigo robocopy: !ROBO_PY37!
    exit /b !ROBO_PY37!
)
if not exist "!BUNDLED_PY37_STAGE!\Scripts\sdnaintegral.exe" (
    echo [ERRO] O sdnaintegral.exe nao foi encontrado no Python37 empacotado.
    exit /b 1
)
set "SDNA_EXE=!BUNDLED_PY37_STAGE!\Scripts\sdnaintegral.exe"
set "SDNA_PY_EXE=!BUNDLED_PY37_STAGE!\python.exe"
set "SDNA_X64_DIR=!BUNDLED_PY37_STAGE!\Lib\site-packages\sDNA\x64"
set "SDNA_RUNTIME_SOURCE=bundled_py37"
echo [INFO] Fallback selecionado: "!SDNA_EXE!"
exit /b 0

:refresh_pipx_sdna_paths
if exist "%PIPX_BIN_DIR%\sdnaintegral.exe" set "PIPX_SDNA_EXE=%PIPX_BIN_DIR%\sdnaintegral.exe"
if exist "%PIPX_HOME%\venvs\sdna-plus\Scripts\python.exe" set "PIPX_SDNA_PY=%PIPX_HOME%\venvs\sdna-plus\Scripts\python.exe"
if exist "%PIPX_HOME%\venvs\sdna-plus\Lib\site-packages\sDNA\x64" set "PIPX_SDNA_X64=%PIPX_HOME%\venvs\sdna-plus\Lib\site-packages\sDNA\x64"
if not exist "!PIPX_SDNA_PY!" (
    for /d %%D in ("%PIPX_HOME%\venvs\*sdna*") do (
        if exist "%%~fD\Scripts\python.exe" set "PIPX_SDNA_PY=%%~fD\Scripts\python.exe"
        if exist "%%~fD\Lib\site-packages\sDNA\x64" set "PIPX_SDNA_X64=%%~fD\Lib\site-packages\sDNA\x64"
    )
)
exit /b 0

:find_nearest_x64_dir
set "%~2="
set "SEARCH_EXE=%~1"
for %%I in ("%SEARCH_EXE%") do (
    if exist "%%~dpI..\Lib\site-packages\sDNA\x64" set "%~2=%%~dpI..\Lib\site-packages\sDNA\x64"
    if not defined %~2 if exist "%%~dpI..\site-packages\sDNA\x64" set "%~2=%%~dpI..\site-packages\sDNA\x64"
)
exit /b 0

:find_first_file
set "%~3="
if not exist "%~1" exit /b 0
for /f "delims=" %%I in ('where /r "%~1" %~2 2^>nul') do (
    set "%~3=%%~fI"
    goto :eof
)
exit /b 0

:move_tree_if_present
set "MOVE_SRC=%~1"
set "MOVE_DST=%~2"
set "MOVE_LABEL=%~3"
if not defined MOVE_SRC exit /b 0
if /I "!MOVE_SRC!"=="!MOVE_DST!" exit /b 0
if not exist "!MOVE_SRC!\" exit /b 0

echo [INFO] Movendo !MOVE_LABEL! para "!MOVE_DST!"...
if not exist "!MOVE_DST!" mkdir "!MOVE_DST!" >nul 2>&1
robocopy "!MOVE_SRC!" "!MOVE_DST!" /MOVE /E /R:1 /W:1 /NFL /NDL /NJH /NJS /NP
set "ROBO_MOVE=!ERRORLEVEL!"
if !ROBO_MOVE! GEQ 8 (
    echo [ERRO] Falha ao mover !MOVE_LABEL! para "!MOVE_DST!". Codigo robocopy: !ROBO_MOVE!
    exit /b !ROBO_MOVE!
)
if exist "!MOVE_SRC!" rd "!MOVE_SRC!" >nul 2>&1
exit /b 0

:find_source_dir_under
set "%~2="
if not exist "%~1" exit /b 0
for /f "delims=" %%I in ('where /r "%~1" sdna_vs2008.dll 2^>nul') do (
    if exist "%%~dpIgeos_c.dll" (
        set "%~2=%%~dpI"
        goto :eof
    )
)
exit /b 0

:copy_optional_runtime_deps
set "RUNTIME_DST=%~1"
if not exist "!RUNTIME_DST!" exit /b 0

call :copy_named_dep_if_found "!RUNTIME_DST!" vcomp90.dll
call :copy_named_dep_if_found "!RUNTIME_DST!" msvcr90.dll
call :copy_named_dep_if_found "!RUNTIME_DST!" msvcp90.dll
call :copy_named_dep_if_found "!RUNTIME_DST!" msvcm90.dll
exit /b 0

:copy_named_dep_if_found
set "DEP_DST=%~1"
set "DEP_NAME=%~2"
set "DEP_FOUND="
if exist "!DEP_DST!\!DEP_NAME!" exit /b 0
call :find_first_file "%WINDIR%" !DEP_NAME! DEP_FOUND
if not defined DEP_FOUND if defined PF86 call :find_first_file "%PF86%" !DEP_NAME! DEP_FOUND
if not defined DEP_FOUND call :find_first_file "%ProgramFiles%" !DEP_NAME! DEP_FOUND
if defined DEP_FOUND (
    echo [INFO] Copiando dependencia adicional !DEP_NAME! de "!DEP_FOUND!"...
    copy /Y "!DEP_FOUND!" "!DEP_DST!\!DEP_NAME!" >nul
)
exit /b 0

:publish_sdna_env
if not defined SDNA_EXE exit /b 1
if not defined SDNA_PY_EXE set "SDNA_PY_EXE=!PY312_EXE!"
if not defined SDNA_X64_DIR exit /b 1

set "PYTHONHOME="
set "PYTHONPATH="
setx PYTHONHOME "" >nul
setx PYTHONPATH "" >nul

set "CHASM_SDNA_BIN=!SDNA_EXE!"
set "CHASM_SDNA_DLL_DIR=!SDNA_X64_DIR!"
set "PIPX_HOME=%USERPROFILE%\.local\pipx"
set "PIPX_BIN_DIR=%USERPROFILE%\.local\bin"

setx CHASM_SDNA_BIN "!SDNA_EXE!" >nul
setx CHASM_SDNA_DLL_DIR "!SDNA_X64_DIR!" >nul
setx PIPX_HOME "%USERPROFILE%\.local\pipx" >nul
setx PIPX_BIN_DIR "%USERPROFILE%\.local\bin" >nul
setx PATH "%PATH%;%PATH_ADDONS%" >nul
powershell -NoProfile -ExecutionPolicy Bypass -Command "[Environment]::SetEnvironmentVariable('PYTHONHOME', '', 'User'); [Environment]::SetEnvironmentVariable('PYTHONPATH', '', 'User'); [Environment]::SetEnvironmentVariable('CHASM_SDNA_BIN', '!SDNA_EXE!', 'User'); [Environment]::SetEnvironmentVariable('CHASM_SDNA_DLL_DIR', '!SDNA_X64_DIR!', 'User'); [Environment]::GetEnvironmentVariable('CHASM_SDNA_BIN', 'User')"
set "PATH=!SDNA_X64_DIR!;%PATH_ADDONS%;%PATH%"
set "CHASM_SDNA_BIN=!SDNA_EXE!"
echo [INFO] CHASM_SDNA_BIN: "!SDNA_EXE!"
echo [INFO] CHASM_SDNA_DLL_DIR: "!SDNA_X64_DIR!"
exit /b 0

:test_sdna_runtime
echo [INFO] Testando o sdnaintegral.exe...
where.exe sdnaintegral
cmd /d /c ""!SDNA_EXE!" --help" >nul
if errorlevel 1 (
    echo [ERRO] O sdnaintegral.exe foi encontrado, mas nao respondeu corretamente.
    exit /b 1
)

echo [OK] Runtime do sDNA respondeu: "!SDNA_EXE!".
exit /b 0

:copy_plugin
if not defined PLUGIN_SRC (
    echo [ERRO] Pasta do plugin nao encontrada no projeto.
    exit /b 1
)

if not exist "!PLUGIN_DIR_DST!" (
    mkdir "!PLUGIN_DIR_DST!"
    if errorlevel 1 (
        echo [ERRO] Falha ao criar a pasta de plugins do QGIS: "!PLUGIN_DIR_DST!"
        exit /b 1
    )
)

echo [INFO] Copiando plugin para o QGIS...
echo [INFO] Origem: "!PLUGIN_SRC!"
echo [INFO] Pasta de plugins: "!PLUGIN_DIR_DST!"
echo [INFO] Destino final do plugin: "!PLUGIN_DST!"
robocopy "!PLUGIN_SRC!" "!PLUGIN_DST!" /MIR /XD ".git" ".agents" ".codex" ".aws" "__pycache__" "Python37" "Python311-32" "py39_env" "python_env" "%temp%" /XF "*.pyc" "*.pyo" "*.zip" "*.exe" "*.msi" "*:Zone.Identifier" "*:SmartScreen:*" /R:1 /W:1 /NFL /NDL /NJH /NJS /NP
set "ROBO_CODE=!ERRORLEVEL!"
if !ROBO_CODE! GEQ 8 (
    echo [ERRO] Falha ao copiar o plugin para o QGIS. Codigo robocopy: !ROBO_CODE!
    exit /b !ROBO_CODE!
)
if exist "%QGIS_BIN%" (
    echo [INFO] QGIS detectado em "%QGIS_BIN%".
)
exit /b 0
