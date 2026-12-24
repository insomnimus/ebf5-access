param(
    [switch]$Compile,
    [switch]$CaptureOnly
)

& "$PSScriptRoot/dev/dev.ps1" start -SkipCompile:(!$Compile) -CaptureOnly:$CaptureOnly
