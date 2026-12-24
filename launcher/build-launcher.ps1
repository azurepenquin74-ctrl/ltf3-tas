# Build LTF3TASLauncher.exe with the built-in .NET Framework C# compiler (no NuGet/deps).
# Usage: powershell -NoProfile -ExecutionPolicy Bypass -File launcher\build-launcher.ps1
$ErrorActionPreference = 'Stop'
$here = Split-Path -Parent $MyInvocation.MyCommand.Path
$csc = Join-Path $env:WINDIR 'Microsoft.NET\Framework64\v4.0.30319\csc.exe'
if (-not (Test-Path $csc)) { throw "csc.exe not found at $csc" }
$src = Join-Path $here 'Ltf3TasLauncher.cs'
$out = Join-Path $here 'LTF3TASLauncher.exe'
& $csc /nologo /target:winexe /optimize+ /out:"$out" /reference:System.Windows.Forms.dll /reference:System.Drawing.dll "$src"
if ($LASTEXITCODE -ne 0) { throw "csc failed ($LASTEXITCODE)" }
Write-Host "Built $out ($((Get-Item $out).Length) bytes)"
