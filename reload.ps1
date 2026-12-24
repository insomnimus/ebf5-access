param([switch]$Compile)

& "$PSScriptRoot/dev/dev.ps1" reload -SkipCompile:(!$Compile)
