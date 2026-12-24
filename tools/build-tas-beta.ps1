# Build swf/LtF3_tas_beta.swf from the current Steam release SWF (v1.3.1):
#   swf/LtF3_1.3.1.swf (unmodified copy of Steam game/LtF3.swf)
# Requires: JDK 25 (javac/java) and FFDec 26.6.0 (lib + ffdec.jar), paths below
# are the Barron machine defaults; override via -Java/-FfdecDir params.
param(
  [string]$JavaHome = "C:\Program Files\Eclipse Adoptium\jdk-25.0.5.8-hotspot",
  [string]$FfdecDir = "C:\Users\Barron\Downloads\ffdec_26.6.0"
)
$ErrorActionPreference = 'Stop'
Set-Location $PSScriptRoot/..
$java = "$JavaHome\bin\java.exe"
$javac = "$JavaHome\bin\javac.exe"
$j = "$FfdecDir\lib\*;${PWD}\tools"

Write-Host "Compiling bridge tools..."
& $javac -cp "$FfdecDir\lib\*" tools/PatchBridgeHttpMinimalSafe.java tools/PatchNativeNape.java tools/PatchShopUnlock.java tools/PatchProfileInit2.java tools/PatchBridgeCmd.java tools/PatchFrameBridge.java tools/PatchInitNoSteam.java tools/PatchOriginalBalance.java
if ($LASTEXITCODE -ne 0) { throw "javac failed ($LASTEXITCODE)" }

$steps = @(
  @('PatchBridgeHttpMinimalSafe', 'swf/LtF3_1.3.1.swf', 'swf/_u1.swf'),
  @('PatchNativeNape',            'swf/_u1.swf',         'swf/_u2.swf'),
  @('PatchShopUnlock',            'swf/_u2.swf',         'swf/_u3.swf'),
  @('PatchProfileInit2',          'swf/_u3.swf',         'swf/_u4.swf'),
  @('PatchBridgeCmd',             'swf/_u4.swf',         'swf/_u5.swf'),
  @('PatchFrameBridge',           'swf/_u5.swf',         'swf/_u6.swf')
)
foreach ($s in $steps) {
  Write-Host "== $($s[0]) $($s[1]) -> $($s[2])"
  & $java -cp $j $s[0] $s[1] $s[2]
  if ($LASTEXITCODE -ne 0) { throw "$($s[0]) failed ($LASTEXITCODE)" }
}

Write-Host "== FFDec importScript keyboard menus (tools/keyboard-menus)"
& $java -jar "$FfdecDir\ffdec.jar" -importScript "swf/_u6.swf" "swf/LtF3_tas_beta.swf" "tools/keyboard-menus"
if ($LASTEXITCODE -ne 0) { throw "FFDec importScript failed ($LASTEXITCODE)" }

Write-Host "== PatchInitNoSteam (bypass Steam ANE class in Ruffle web)"
& $java -cp $j PatchInitNoSteam "swf/LtF3_tas_beta.swf" "swf/_u7.swf"
if ($LASTEXITCODE -ne 0) { throw "PatchInitNoSteam failed ($LASTEXITCODE)" }

Write-Host "== PatchOriginalBalance (loaderInfo.parameters -> Global.originalBalance)"
& $java -cp $j PatchOriginalBalance "swf/_u7.swf" "swf/_u8.swf"
if ($LASTEXITCODE -ne 0) { throw "PatchOriginalBalance failed ($LASTEXITCODE)" }
Move-Item "swf/_u8.swf" "swf/LtF3_tas_beta.swf" -Force

Write-Host "== Native-physics variant (restore NativeNape.step; AS3-Nape default SWF retained)"
& $java -jar "$FfdecDir\ffdec.jar" -importScript "swf/LtF3_tas_beta.swf" "swf/LtF3_tas_beta_nativephysics.swf" "tools/native-physics"
if ($LASTEXITCODE -ne 0) { throw "Native-physics variant import failed ($LASTEXITCODE)" }

Remove-Item "swf/_u*.swf" -ErrorAction SilentlyContinue
$size = (Get-Item "swf/LtF3_tas_beta.swf").Length
Write-Host "Built swf/LtF3_tas_beta.swf ($size bytes)"
$sizeN = (Get-Item "swf/LtF3_tas_beta_nativephysics.swf").Length
Write-Host "Built swf/LtF3_tas_beta_nativephysics.swf ($sizeN bytes)"
