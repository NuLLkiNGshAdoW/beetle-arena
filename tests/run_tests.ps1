param(
	[string]$GodotPath = "godot",
	[string[]]$TestName = @()
)

$ErrorActionPreference = "Stop"

$projectRoot = Split-Path -Parent $PSScriptRoot
$godotCommand = Get-Command -Name $GodotPath -ErrorAction Stop
$godotExecutable = $godotCommand.Source
if ([string]::IsNullOrWhiteSpace($godotExecutable)) {
	$godotExecutable = $godotCommand.Path
}
if ([string]::IsNullOrWhiteSpace($godotExecutable)) {
	throw "Could not resolve Godot executable: $GodotPath"
}

$runId = [Guid]::NewGuid().ToString("N")
$tempRoot = Join-Path ([System.IO.Path]::GetTempPath()) "beetle-arena-tests-$runId"
$tempProject = Join-Path $tempRoot "project"
$userDataRoot = Join-Path $env:APPDATA "Godot\app_userdata"
$testDataPaths = New-Object System.Collections.Generic.List[string]
$tests = @(
	@{ Script = "test_audio.gd"; Success = "ALL_AUDIO_TESTS_OK" },
	@{ Script = "test_save.gd"; Success = "ALL_SAVE_TESTS_OK" },
	@{ Script = "test_progression.gd"; Success = "ALL_PROGRESSION_TESTS_OK" },
	@{ Script = "test_builds.gd"; Success = "ALL_BUILD_TESTS_OK" },
	@{ Script = "test_balance.gd"; Success = "ALL_BALANCE_TESTS_OK" },
	@{ Script = "test_maps.gd"; Success = "ALL_MAP_TESTS_OK" },
	@{ Script = "test_arena_events.gd"; Success = "ALL_ARENA_EVENT_TESTS_OK" },
	@{ Script = "test_ui.gd"; Success = "ALL_UI_TESTS_OK" },
	@{ Script = "test_game_flow.gd"; Success = "ALL_GAME_FLOW_TESTS_OK" },
	@{ Script = "test_bullets.gd"; Success = "ALL_BULLET_TESTS_OK" },
	@{ Script = "test_game_sprites.gd"; Success = "ALL_GAME_SPRITE_TESTS_OK" },
	@{ Script = "test_abilities.gd"; Success = "ALL_ABILITY_TESTS_OK" },
	@{ Script = "test_combat_abilities.gd"; Success = "ALL_COMBAT_ABILITY_TESTS_OK" },
	@{ Script = "test_overload.gd"; Success = "ALL_OVERLOAD_TESTS_OK" }
)
if ($TestName.Count -gt 0) {
	$tests = @($tests | Where-Object { $_.Script -in $TestName })
	if ($tests.Count -ne $TestName.Count) {
		throw "Unknown test name: $($TestName -join ', ')"
	}
}

function Remove-DirectoryWithRetry([string]$Path) {
	for ($attempt = 0; $attempt -lt 30; $attempt++) {
		if (-not (Test-Path -LiteralPath $Path)) {
			return
		}
		try {
			Remove-Item -LiteralPath $Path -Recurse -Force -ErrorAction Stop
			return
		}
		catch {
			if ($attempt -eq 29) {
				throw
			}
			Start-Sleep -Milliseconds 500
		}
	}
}

try {
	New-Item -ItemType Directory -Path $tempProject -Force | Out-Null
	Get-ChildItem -LiteralPath $projectRoot -Force |
		Where-Object { $_.Name -notin @(".git", ".godot", "export_presets.cfg") } |
		ForEach-Object {
			Copy-Item -LiteralPath $_.FullName -Destination $tempProject -Recurse -Force
		}

	$configPath = Join-Path $tempProject "project.godot"
	$config = [System.IO.File]::ReadAllText($configPath)
	$namePattern = '(?m)^config/name=.*$'
	if ([regex]::Matches($config, $namePattern).Count -ne 1) {
		throw "Expected exactly one config/name in the temporary project."
	}

	$failedTests = New-Object System.Collections.Generic.List[string]
	foreach ($test in $tests) {
		$testScript = $test.Script
		$testName = [System.IO.Path]::GetFileNameWithoutExtension($testScript)
		$appName = "Beetle Arena Tests $runId $testName"
		$userDataPath = Join-Path $userDataRoot $appName
		if (Test-Path -LiteralPath $userDataPath) {
			throw "Refusing to use existing test data directory: $userDataPath"
		}
		$testDataPaths.Add($userDataPath)
		New-Item -ItemType Directory -Path $userDataPath | Out-Null

		$testConfig = [regex]::Replace(
			$config,
			$namePattern,
			"config/name=`"$appName`"",
			1
		)
		$utf8WithoutBom = [System.Text.UTF8Encoding]::new($false)
		[System.IO.File]::WriteAllText($configPath, $testConfig, $utf8WithoutBom)

		$testPath = Join-Path (Join-Path $tempProject "tests") $testScript
		if (-not (Test-Path -LiteralPath $testPath)) {
			throw "Test script missing from isolated project: $testPath"
		}

		Write-Host "=== $testScript ==="
		$startInfo = New-Object System.Diagnostics.ProcessStartInfo
		$startInfo.FileName = $godotExecutable
		$startInfo.Arguments = '--headless --quit-after 600 --path "{0}" --script "res://tests/{1}"' -f $tempProject, $testScript
		$startInfo.UseShellExecute = $false
		$startInfo.CreateNoWindow = $true
		$startInfo.RedirectStandardOutput = $true
		$startInfo.RedirectStandardError = $true
		$process = New-Object System.Diagnostics.Process
		$process.StartInfo = $startInfo
		if (-not $process.Start()) {
			throw "Could not start Godot for test: $testScript"
		}
		$stdoutTask = $process.StandardOutput.ReadToEndAsync()
		$stderrTask = $process.StandardError.ReadToEndAsync()
		$process.WaitForExit()
		$testExitCode = $process.ExitCode
		$outputText = $stdoutTask.Result + [Environment]::NewLine + $stderrTask.Result
		Write-Host $outputText
		if (
			$testExitCode -ne 0 -or
			-not $outputText.Contains($test.Success) -or
			$outputText -match "(?m)^(FAIL:|SCRIPT ERROR:|ERROR:)|_TESTS_FAILED"
		) {
			$failedTests.Add("$testScript (exit $testExitCode)")
		}
	}

	if ($failedTests.Count -gt 0) {
		throw "Godot tests failed: $($failedTests -join ', ')"
	}
	Write-Host "ALL_GODOT_TESTS_OK"
}
finally {
	Start-Sleep -Seconds 1
	foreach ($testDataPath in $testDataPaths) {
		Remove-DirectoryWithRetry $testDataPath
	}
	Remove-DirectoryWithRetry $tempRoot
}
