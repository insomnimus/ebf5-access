param(
	[switch]$Compile,
	[switch]$Steam,
	[switch]$CaptureOnly
)

& "$PSScriptRoot/dev/dev.ps1" start -Steam:$Steam -SkipCompile:(!$Compile) -CaptureOnly:$CaptureOnly
