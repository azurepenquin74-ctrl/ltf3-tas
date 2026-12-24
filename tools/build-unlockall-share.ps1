# Build the standalone "unlock all items" base-game share package.
# Uses the unmodified base SWF + environment compatibility shims + unlock-all-items patch.
# Requires JDK 25 + FFDec lib jars (same defaults as build-tas-beta.ps1).
param(
  [string]$JavaHome = "C:\Program Files\Eclipse Adoptium\jdk-25.0.5.8-hotspot",
  [string]$FfdecDir = "C:\Users\Barron\Downloads\ffdec_26.6.0"
)
$ErrorActionPreference = 'Stop'
Set-Location "$PSScriptRoot/.."
$java = "$JavaHome\bin\java.exe"
$javac = "$JavaHome\bin\javac.exe"
$fflib = "$FfdecDir\lib\*"
$cp = "$fflib;.\tools"
$outDir = "share\ltf3_unlock_all"
New-Item -ItemType Directory -Force -Path $outDir | Out-Null

Write-Host "Compiling share patches..."
& $javac -cp "$fflib" tools/PatchUnlockAllItems.java tools/PatchShareBonusTutorials.java
if ($LASTEXITCODE -ne 0) { throw "javac failed ($LASTEXITCODE)" }

Write-Host "== PatchBridgeHttpMinimalSafe (base, run outside Steam)"
& $java -cp $cp PatchBridgeHttpMinimalSafe "swf\LtF3_beta_nosteam.swf" "swf\_unlock_s1.swf"
if ($LASTEXITCODE -ne 0) { throw "PatchBridgeHttpMinimalSafe failed ($LASTEXITCODE)" }
Write-Host "== PatchNativeNape (base, pure-AS3 Nape for Ruffle)"
& $java -cp $cp PatchNativeNape "swf\_unlock_s1.swf" "swf\_unlock_s2.swf"
if ($LASTEXITCODE -ne 0) { throw "PatchNativeNape failed ($LASTEXITCODE)" }
Write-Host "== PatchUnlockAllItems (unlock all shop items always enabled)"
& $java -cp $cp PatchUnlockAllItems "swf\_unlock_s2.swf" "swf\_unlock_s3.swf"
if ($LASTEXITCODE -ne 0) { throw "PatchUnlockAllItems failed ($LASTEXITCODE)" }
Write-Host "== PatchShareBonusTutorials (all bonus items maxed + tutorials complete)"
& $java -cp $cp PatchShareBonusTutorials "swf\_unlock_s3.swf" "$outDir\LtF3_unlockall.swf"
if ($LASTEXITCODE -ne 0) { throw "PatchShareBonusTutorials failed ($LASTEXITCODE)" }
Remove-Item "swf\_unlock_s1.swf","swf\_unlock_s2.swf","swf\_unlock_s3.swf" -ErrorAction SilentlyContinue

if (Test-Path "web\ruffle") {
  Remove-Item "$outDir\ruffle" -Recurse -Force -ErrorAction SilentlyContinue
  Copy-Item "web\ruffle" "$outDir\ruffle" -Recurse -Force
}
if (-not (Test-Path "$outDir\data")) { Set-Content -Path "$outDir\data" -Value "" -NoNewline }
$zip = "share\LtF3_UnlockAll_Share.zip"
if (Test-Path $zip) { Remove-Item $zip -Force }
Compress-Archive -Path $outDir -DestinationPath $zip -CompressionLevel Optimal
Write-Host "Built $outDir\LtF3_unlockall.swf and $zip"
