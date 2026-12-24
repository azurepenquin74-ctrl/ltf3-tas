# Build LTF3TASSteam.exe (native Steam Ruffle TAS launcher) with the built-in
# .NET Framework C# compiler (no NuGet/dependencies).
# Usage: powershell -NoProfile -ExecutionPolicy Bypass -File launcher\build-steam-launcher.ps1
$ErrorActionPreference = 'Stop'
$here = Split-Path -Parent $MyInvocation.MyCommand.Path
$csc = Join-Path $env:WINDIR 'Microsoft.NET\Framework64\v4.0.30319\csc.exe'
if (-not (Test-Path $csc)) { throw "csc.exe not found at $csc" }
$src = Join-Path $here 'Ltf3TasSteamLauncher.cs'
$out = Join-Path $here 'LTF3TASSteam.exe'
& $csc /nologo /target:winexe /optimize+ /out:"$out" /reference:System.dll /reference:System.Windows.Forms.dll /reference:System.Drawing.dll "$src"
if ($LASTEXITCODE -ne 0) { throw "csc failed ($LASTEXITCODE)" }
Write-Host "Built $out ($((Get-Item $out).Length) bytes)"
