# Build the native-window capture helper used by Attempt Batch video recording
# in Steam-native mode. Requires the built-in .NET Framework C# compiler.
# Usage: powershell -NoProfile -ExecutionPolicy Bypass -File tools\native-capture\build-native-capture.ps1
$ErrorActionPreference = 'Stop'
$here = Split-Path -Parent $MyInvocation.MyCommand.Path
$csc = Join-Path $env:WINDIR 'Microsoft.NET\Framework64\v4.0.30319\csc.exe'
if (-not (Test-Path $csc)) { throw "csc.exe not found at $csc" }
$src = Join-Path $here 'NativeCapture.cs'
$out = Join-Path $here 'NativeCapture.exe'
& $csc /nologo /target:exe /optimize+ /out:"$out" /reference:System.dll /reference:System.Drawing.dll "$src"
if ($LASTEXITCODE -ne 0) { throw "csc failed ($LASTEXITCODE)" }
Write-Host "Built $out ($((Get-Item $out).Length) bytes)"
