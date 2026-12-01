param(
    [string]$PluginPath = 'C:\ProgramData\aviutl2\Plugin\SYNC_InsideOpen\SYNC_InsideOpen.auf2',
    [string]$PreviewPath
)

# Copyright (c) 2026 VRAMの魔術師
# SPDX-License-Identifier: GPL-3.0-only
# 検査用EXEを作り、指定された本番AUF2のエクスポートと描画を確認する。
$ErrorActionPreference = 'Stop'
$PluginPath = (Resolve-Path -LiteralPath $PluginPath).Path
if ($PreviewPath) { $PreviewPath = [IO.Path]::GetFullPath($PreviewPath) }
$projectDirectory = Split-Path -Parent $PSScriptRoot
$outputDirectory = Join-Path $projectDirectory 'Win64\Verification'
$dcuDirectory = Join-Path $outputDirectory 'DCU'
$studioDirectory = 'C:\Program Files (x86)\Embarcadero\Studio\37.0'
$compiler = Join-Path $studioDirectory 'bin\dcc64.exe'
$libraryDirectory = Join-Path $studioDirectory 'lib\Win64\release'
New-Item -ItemType Directory -Path $dcuDirectory -Force | Out-Null
Push-Location $PSScriptRoot
try {
    & $compiler '--no-config' '-B' '-Q' '-TX.exe' '-$R+' '-$Q+' '-NSSystem;Winapi;Vcl' `
        "-U$libraryDirectory;$libraryDirectory\JA" "-E$outputDirectory" "-NU$dcuDirectory" 'InsideOpen_HostCheck.dpr'
    if ($LASTEXITCODE -ne 0) { throw 'InsideOpen verification build failed.' }
    $testArgs = @($PluginPath)
    if ($PreviewPath) { $testArgs += $PreviewPath }
    & (Join-Path $outputDirectory 'InsideOpen_HostCheck.exe') @testArgs
    if ($LASTEXITCODE -ne 0) { throw 'Production AUF2 verification failed.' }
}
finally { Pop-Location }
