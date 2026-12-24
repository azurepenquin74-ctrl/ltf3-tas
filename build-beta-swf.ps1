param(
  [string]$Ffdec = "C:\Program Files (x86)\FFDec\ffdec.jar",
  [string]$Java = "C:\Program Files\Eclipse Adoptium\jdk-25.0.5.8-hotspot\bin\java.exe",
  [string]$InSwf = "$PSScriptRoot\swf\LtF3_beta.swf",
  [string]$OutSwf = "$PSScriptRoot\swf\LtF3_tas_beta.swf"
)

$ErrorActionPreference = 'Stop'
Set-Location $PSScriptRoot

Write-Host "Merging TAS bridge into beta Main.as..."
node tools/port_tas_to_beta.js

$tmp = Join-Path $env:TEMP "ltf3_tas_beta_scripts"
if (Test-Path $tmp) { Remove-Item $tmp -Recurse -Force }
New-Item -ItemType Directory -Force -Path (Join-Path $tmp "src") | Out-Null
Copy-Item "mod\scripts\src\Main.as" (Join-Path $tmp "src\Main.as") -Force

Write-Host "Importing Main.as into beta SWF via FFDec..."
& $Java -jar $Ffdec -importScript $InSwf $OutSwf $tmp
if ($LASTEXITCODE -ne 0) { throw "FFDec import failed ($LASTEXITCODE)" }

$size = (Get-Item $OutSwf).Length
Write-Host "Built $OutSwf ($size bytes)"
