param(
  [string]$Swf = "$PSScriptRoot\swf\LtF3.swf",
  [string]$Ruffle = "C:\Program Files (x86)\Steam\steamapps\common\Learn to Fly 3\ruffle\ruffle_desktop.exe"
)

if (!(Test-Path $Ruffle)) { throw "Ruffle desktop not found: $Ruffle" }
if (!(Test-Path $Swf)) { throw "SWF not found: $Swf" }

& $Ruffle $Swf
