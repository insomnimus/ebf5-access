param(
	[ValidateSet('start', 'build', 'reload', 'watch', 'release')]
	[string]$Action = 'reload',
	[string]$Game = 'C:\Program Files (x86)\Steam\steamapps\common\Epic Battle Fantasy 5',
	[switch]$CaptureOnly,
	[switch]$Steam,
	[switch]$SkipCompile
)
$ErrorActionPreference = 'Stop'
Set-Location "$PSScriptRoot/.."
$dir = '.tools/dev'
$compiler = '.tools/package/lib/flex_sdk/lib/mxmlc.jar'
if ($Steam -and $Action -ne 'start') { throw '-Steam requires start.' }
if ($Action -eq 'start' -and (Get-Process 'AccessDev', 'Epic Battle Fantasy 5' -ErrorAction SilentlyContinue)) {
	throw 'Close the existing game before starting the dev host.'
}
if ($SkipCompile) {
	if ($Action -notin 'start', 'reload') { throw '-SkipCompile requires start or reload.' }
	if (!(Test-Path "$dir/AccessMod.swf") -or ($Action -eq 'start' -and !(Test-Path "$dir/Host.swf"))) {
		throw 'Missing compiled files. Run ./start.ps1 -Compile first.'
	}
} elseif (!(Test-Path '.tools/ffdec/flashlib/airglobal.swc')) {
	throw 'Extract the portable FFDec archive into .tools/ffdec first. See dev/README.md.'
} elseif (!(Test-Path $compiler)) {
	Invoke-WebRequest https://registry.npmjs.org/flex-sdk/-/flex-sdk-4.6.0-0.tgz -OutFile .tools/flex.tgz
	$hash = (Get-FileHash .tools/flex.tgz -Algorithm SHA512).Hash
	if ($hash -ne [Convert]::ToHexString([Convert]::FromBase64String('0/Fzv1sJrDqdCztkPmZctMwBxxQwgZ8gEKrb97srBeHJAkaffaJC/xMx1o5r57GESZNZUOig7XZ4pDulU1Tfcw=='))) { throw 'Bad SDK checksum' }
	tar -xzf .tools/flex.tgz -C .tools package/lib/flex_sdk/lib
	if ($LASTEXITCODE) { throw 'SDK extraction failed' }
}

New-Item -ItemType Directory -Force $dir | Out-Null

function Start-HangMonitor($ProcessId) {
	# Match the AIR process architecture for native x86 thread contexts.
	$ps32 = "$env:SystemRoot\SysWOW64\WindowsPowerShell\v1.0\powershell.exe"
	Start-Process -WindowStyle Hidden -FilePath $ps32 -ArgumentList @(
		'-NoProfile', '-NonInteractive', '-File', "`"$PSScriptRoot/hang-monitor.ps1`"", $ProcessId
	) -RedirectStandardError "$dir/hang-monitor.err"
}

function Build-Swf($Source, $Name, $Library) {
	$flags = @(
		'-load-config=', '-theme=', '-compiler.fonts.local-fonts-snapshot=',
		'-compiler.fonts.managers=', '-library-path=', '-target-player=11.1',
		'-swf-version=32', $(if ($Action -eq 'release') { '-debug=false' } else { '-debug=true' }),
		"-compiler.external-library-path=.tools/ffdec/flashlib/$Library.swc",
		"-output=$dir/$Name.new.swf"
	)
	if ($Name -eq 'AccessMod') {
		python -B dev/prepare_sounds.py
		if ($LASTEXITCODE) { throw 'Sound preparation failed' }
		$flags += "-compiler.source-path+=.tools/dev/generated"
	} elseif ($Name -eq 'Host') {
		$path = (Resolve-Path $dir).Path.Replace('\', '/')
		$flags += "-define=DEV::directory,`"$path`""
	}
	java -jar $compiler @flags $Source
	if ($LASTEXITCODE) { throw "Compilation failed for $Name" }
	[IO.File]::Move("$PWD/$dir/$Name.new.swf", "$PWD/$dir/$Name.swf", $true)
}

function Copy-FactoryData($root) {
	New-Item -ItemType Directory -Force $root | Out-Null
	Copy-Item factory $root -Recurse -Force
}

function Update-Mod {
	if (!$SkipCompile) { Build-Swf mod/AccessMod.as AccessMod airglobal }
	Copy-FactoryData "$dir/ebf5-access"
	if ($Action -in 'reload', 'watch') {
		$status = python dev/client.py status
		if ($LASTEXITCODE) { throw 'Could not identify the running dev host.' }
		if (($status | ConvertFrom-Json).steam) {
			# Reload has no -Game argument in the wrapper. Follow the running install.
			$exe = (Get-Process 'Epic Battle Fantasy 5').Path
			if (!$exe -or $exe.Count -ne 1) { throw 'Could not identify the running Steam game directory.' }
			$install = Join-Path (Split-Path -LiteralPath $exe) 'ebf5-access'
			if (!(Test-Path -LiteralPath "$install/installed.json")) { throw "Missing installation record in $install." }
			Copy-FactoryData $install
		}
		python dev/client.py reload
		if ($LASTEXITCODE) { throw 'Reload failed' }
	}
}

if ($Action -eq 'watch') {
	$previous = ''
	while ($true) {
		$stamp = (Get-ChildItem mod, extra-sounds, factory -Recurse -File -Include *.as, *.mp3, *.wav, *.json, *.rep | ForEach-Object {
				"$($_.FullName):$($_.LastWriteTimeUtc.Ticks):$($_.Length)"
			}) -join ','

		if ($stamp -ne $previous) {
			$previous = $stamp
			try { Update-Mod } catch { Write-Warning $_ }
		}

		Start-Sleep -Milliseconds 500
	}
}

if ($Action -eq 'release') {
	$dir = '.tools/release'
	New-Item -ItemType Directory -Force $dir | Out-Null
	Build-Swf mod/AccessMod.as AccessMod airglobal
	return
}
Update-Mod
if ($Action -eq 'reload') { return }
if (!$SkipCompile -or ($Steam -and (!(Test-Path "$dir/host-root") -or
	(Get-Content "$dir/host-root" -Raw) -ne $PWD.Path))) {
	Build-Swf dev/host/Host.as Host airglobal
	$PWD.Path | Set-Content "$dir/host-root" -NoNewline
}
if ($Action -eq 'build') { return }
if (!$CaptureOnly) {

	if (!(Test-Path speech/target/release/ebf5-speech.exe)) {
		throw 'Build the helper with ./speech/build.ps1 or start with -CaptureOnly.'
	}

	New-Item -ItemType Directory -Force "$dir/speech" | Out-Null
	Copy-Item speech/target/release/ebf5-speech.exe, speech/target/release/*.dll "$dir/speech/"
}
$CaptureOnly.IsPresent.ToString() | Set-Content "$dir/capture-only" -NoNewline
if ($Steam) {
	$install = Join-Path $Game 'ebf5-access'
	$mod = Join-Path $install 'AccessMod.swf'
	$backup = "$mod.before-dev"
	if (!(Test-Path "$install/installed.json") -or !(Test-Path $mod)) {
		throw 'Install the EBF5 Access release in Steam first. -Steam uses its patched wrapper.'
	}
	$installed = Get-Content "$install/installed.json" -Raw | ConvertFrom-Json
	foreach ($name in 'wrapper.swf', 'Epic Battle Fantasy 5.swf') {
		if ((Get-FileHash -LiteralPath "$Game/$name").Hash -ne $installed.$name.installed) {
			throw "Unexpected $name. Check the EBF5 Access installation before using -Steam."
		}
	}
	# The viewport loads the host once. All subsequent generations come from .tools/dev.
	$hostFile = (Resolve-Path "$dir/Host.swf").Path
	$hostHash = (Get-FileHash $hostFile).Hash
	$staged = "$mod.dev-new"
	# Reserve the staging name before checking the backup so two starts cannot overwrite it.
	[IO.File]::Copy($hostFile, $staged)
	if (Test-Path $backup) {
		[IO.File]::Delete($staged)
		throw "Another start is pending or was interrupted. Check $backup before retrying."
	}
	try {
		[IO.File]::Replace($staged, $mod, $backup)
		Copy-FactoryData $install
		Start-Process -FilePath 'steam://rungameid/432350'
		$status = python dev/client.py wait ready --timeout 60
		if ($LASTEXITCODE -or !($status | ConvertFrom-Json).steam) {
			throw 'Steam host did not start. Check Steam, python dev/client.py log and port 48551.'
		}
	} finally {
		if (Test-Path $backup) {
			if ((Get-FileHash $mod).Hash -ne $hostHash) {
				throw "Installed mod changed during startup. Preserved original at $backup."
			}
			[IO.File]::Move($backup, $mod, $true)
		}
	}
	Start-HangMonitor (Get-Process 'Epic Battle Fantasy 5').Id
	$status
	return
}
New-Item -ItemType Directory -Force "$dir/META-INF/AIR" | Out-Null
Copy-Item dev/application.xml "$dir/META-INF/AIR/application.xml"
Copy-Item "$Game/Epic Battle Fantasy 5.exe" "$dir/AccessDev.exe"
Copy-Item "$Game/Adobe AIR" $dir -Recurse -Force
# Setup patches the live SWF in place. prepare.py verifies the original hash.
$originals = Join-Path $Game 'ebf5-access/originals'
$source = if (Test-Path -LiteralPath "$originals/Epic Battle Fantasy 5.swf" -PathType Leaf) {
	$originals
} else {
	$Game
}
python -B instrumentation/prepare.py $source
if ($LASTEXITCODE) { throw 'Combat instrumentation failed' }
$app = Start-Process -WindowStyle Hidden -FilePath "$dir/AccessDev.exe" -WorkingDirectory (Resolve-Path $dir) -PassThru
for ($i = 0; $i -lt 60; $i++) {
	if ($app.HasExited) { throw "Dev host exited with code $($app.ExitCode)" }
	Start-Sleep -Milliseconds 500
	$status = python dev/client.py status 2>$null
	if (!$LASTEXITCODE -and ($status | ConvertFrom-Json).generation) {
		Start-HangMonitor $app.Id
		$status
		return
	}
}
throw 'Timed out waiting for the mod. Check python dev/client.py log and TCP port 48551.'
