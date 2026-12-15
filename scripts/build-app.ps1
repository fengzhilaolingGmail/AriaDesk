# 编译 AriaDesk 桌面软件并生成 NSIS 安装包
# wails build 会先自动执行前端 npm run build，-nsis 在编译后调用 makensis 打包安装程序
# 输出：build/bin/AriaDesk.exe 和 build/bin/AriaDesk-amd64-installer.exe
# 用法：powershell -ExecutionPolicy Bypass -File scripts\build-app.ps1
$ErrorActionPreference = 'Stop'

$root = Split-Path $PSScriptRoot -Parent
Push-Location $root
try {
    # wails 要求 makensis 在 PATH 中，缺失时只会打印警告并跳过安装包，不会报错
    function Find-Makensis {
        $cmd = Get-Command makensis -ErrorAction SilentlyContinue
        if ($cmd) { return $cmd.Source }
        foreach ($dir in @("${env:ProgramFiles(x86)}\NSIS", "$env:ProgramFiles\NSIS")) {
            $exe = Join-Path $dir 'makensis.exe'
            if (Test-Path $exe) { return $exe }
        }
        return $null
    }

    $makensis = Find-Makensis
    if (-not $makensis) {
        Write-Host "未找到 makensis，正在通过 winget 安装 NSIS..."
        winget install --id NSIS.NSIS -e --silent --accept-source-agreements --accept-package-agreements
        if ($LASTEXITCODE -ne 0) { throw "NSIS 安装失败，请手动安装后重试: winget install NSIS.NSIS" }
        # winget 刚装完 PATH 不会刷新到当前会话，直接查默认安装目录
        $makensis = Find-Makensis
        if (-not $makensis) { throw "NSIS 已安装但未找到 makensis.exe，请将其所在目录加入 PATH 后重试" }
    }
    $env:PATH = "$(Split-Path $makensis -Parent);$env:PATH"
    Write-Host "使用 makensis: $makensis"

    $bin = Join-Path $root 'build\bin'
    $exe = Join-Path $bin 'AriaDesk.exe'
    # 已存在的旧产物先删除再重新编译
    foreach ($old in @($exe) + (Get-ChildItem $bin -Filter 'AriaDesk-*-installer.exe' -File -ErrorAction SilentlyContinue)) {
        if (Test-Path $old) {
            Remove-Item $old -Force
            Write-Host "已删除旧文件: $old"
        }
    }

    wails build -nsis
    if ($LASTEXITCODE -ne 0) { throw "wails build 失败（退出码 $LASTEXITCODE）" }
    if (-not (Test-Path $exe)) { throw "编译完成但未找到 $exe" }
    $installer = Get-ChildItem $bin -Filter 'AriaDesk-*-installer.exe' -File -ErrorAction SilentlyContinue | Select-Object -First 1
    if (-not $installer) { throw "编译完成但未找到安装包（build\bin\AriaDesk-*-installer.exe）" }
    Write-Host "已编译: $exe"
    Write-Host "已生成安装包: $($installer.FullName)"
} finally {
    Pop-Location
}
