param()
$ErrorActionPreference = 'Stop'

$ScriptDir = Split-Path -Parent $MyInvocation.MyCommand.Path
$Root = Split-Path -Parent $ScriptDir
$Runtime = Join-Path $ScriptDir 'cn_runtime'
$TranslatedApp = Join-Path $ScriptDir 'translated_app'
$RuntimeApp = Join-Path $Runtime 'resources\app'
$GameExe = Join-Path $Runtime 'CoC II.exe'
$Log = Join-Path $ScriptDir 'launch_cn.log'

function Write-Log($msg) {
  $line = '[' + (Get-Date -Format 'yyyy-MM-dd HH:mm:ss') + '] ' + $msg
  Add-Content -LiteralPath $Log -Value $line -Encoding UTF8
}

function Show-ErrorBox($msg) {
  Write-Log ('ERROR: ' + $msg)
  Write-Host ('[错误] ' + $msg) -ForegroundColor Red
  Add-Type -AssemblyName PresentationFramework -ErrorAction SilentlyContinue
  [System.Windows.MessageBox]::Show($msg, 'COC2 汉化启动器错误', 'OK', 'Error') | Out-Null
}

try {
  if (-not (Test-Path -LiteralPath (Join-Path $Root 'CoC II.exe'))) {
    throw ('在游戏根目录未找到 CoC II.exe：' + $Root + '。请确认已将 translator 文件夹与启动器解压到原版游戏根目录。')
  }
  if (-not (Test-Path -LiteralPath $TranslatedApp)) {
    throw '未找到 translator\translated_app 目录。如仅有 translated_json，请先运行：node ./translator/apply_translations_to_app.mjs'
  }

  # Version compatibility check against resources/app/package.json
  $pkgPath = Join-Path $Root 'resources\app\package.json'
  $sumPath = Join-Path $ScriptDir 'apply_translations_summary.json'
  if ((Test-Path -LiteralPath $pkgPath) -and (Test-Path -LiteralPath $sumPath)) {
    $gameVer = (Get-Content -LiteralPath $pkgPath -Raw -Encoding UTF8 | ConvertFrom-Json).version
    $patchVer = (Get-Content -LiteralPath $sumPath -Raw -Encoding UTF8 | ConvertFrom-Json).version
    if ($gameVer -and $patchVer -and ($gameVer -ne $patchVer)) {
      throw ("游戏版本不匹配！当前目录游戏版本为 v$gameVer，但本汉化补丁适用于 v$patchVer。请使用对应版本的原版游戏，以免启动失败或变回英文。")
    }
  }

  New-Item -ItemType Directory -Force -Path $Runtime | Out-Null
  New-Item -ItemType Directory -Force -Path $RuntimeApp | Out-Null

  Write-Log 'Sync base game files to cn_runtime (excluding translator/AutoUpdate/resources\app)...'
  Write-Host '正在同步游戏运行环境（首次启动约需 5-15 秒，之后将秒开）...'
  $rootAppDir = Join-Path $Root 'resources\app'
  $autoUpdateDir = Join-Path $Root 'AutoUpdate'
  $baseArgs = @(
    $Root,
    $Runtime,
    '/E','/XO','/COPY:DAT','/DCOPY:DAT','/R:1','/W:1','/NFL','/NDL','/NJH','/NJS','/NP',
    '/XD', $ScriptDir, $autoUpdateDir, $rootAppDir,
    '/XF', 'COC2 CN.exe', 'COC2 CN NoSandbox.exe', '启动汉化版.bat', '启动汉化版_NoSandbox.bat', '*.zip', '*.rar', '*.7z', '*.apk'
  )
  & robocopy @baseArgs | Out-Null
  if ($LASTEXITCODE -gt 7) { throw ('同步基础游戏文件失败，robocopy 退出码：' + $LASTEXITCODE) }

  # Sync non-JS assets (index.html, package.json, resources/bitmaps, etc.) without overwriting translated JS
  if (Test-Path -LiteralPath $rootAppDir) {
    $assetArgs = @(
      $rootAppDir,
      $RuntimeApp,
      '/E','/XO','/COPY:DAT','/DCOPY:DAT','/R:1','/W:1','/NFL','/NDL','/NJH','/NJS','/NP',
      '/XF', '*.js'
    )
    & robocopy @assetArgs | Out-Null
    if ($LASTEXITCODE -gt 7) { throw ('同步游戏资源文件失败，robocopy 退出码：' + $LASTEXITCODE) }
  }

  # Clean stale JS files from older versions before copying current translated_app
  Write-Log 'Sync translated_app JS bundles...'
  $expectedJs = @{}
  Get-ChildItem -LiteralPath $TranslatedApp -Filter '*.js' -File | ForEach-Object {
    $expectedJs[$_.Name] = $true
  }
  Get-ChildItem -LiteralPath $RuntimeApp -Filter '*.js' -File -ErrorAction SilentlyContinue | ForEach-Object {
    if (-not $expectedJs.ContainsKey($_.Name)) {
      Remove-Item -LiteralPath $_.FullName -Force
    }
  }

  $overlayArgs = @(
    $TranslatedApp,
    $RuntimeApp,
    '/E','/XO','/COPY:DAT','/DCOPY:DAT','/R:1','/W:1','/NFL','/NDL','/NJH','/NJS','/NP'
  )
  & robocopy @overlayArgs | Out-Null
  if ($LASTEXITCODE -gt 7) { throw ('覆盖汉化脚本失败，robocopy 退出码：' + $LASTEXITCODE) }

  if (-not (Test-Path -LiteralPath $GameExe)) {
    throw ('同步完成后仍未找到运行程序：' + $GameExe)
  }

  Write-Log 'Launch CN runtime with Chromium sandbox disabled.'
  Write-Host 'Starting CoC II (NoSandbox)...'
  Start-Process -FilePath $GameExe -WorkingDirectory $Runtime -ArgumentList '--no-sandbox'
} catch {
  Show-ErrorBox $_.Exception.Message
  exit 1
}
