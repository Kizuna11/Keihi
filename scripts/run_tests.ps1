# One command for every test: flutter analyze, flutter test, then the integration tests on the phone over USB (see docs/testing.md).
#
#   .\scripts\run_tests.ps1                    # all three steps, on the first phone adb finds
#   .\scripts\run_tests.ps1 -Device R58M123ABC # a given phone (its id from `adb devices`)
#   .\scripts\run_tests.ps1 -SkipIntegration   # analyze and unit/widget tests only
#   .\scripts\run_tests.ps1 -Mode debug        # integration tests in debug mode (slower timings)
#   .\scripts\run_tests.ps1 -Cases F01,F07,P2  # only these integration cases (skips analyze and flutter test);
#                                              # their rows replace the old ones in the CSV files, the rest stay
#   .\scripts\run_tests.ps1 -ColdStart         # also a true cold start: process start to first frame, 3 times
#
# The test account comes from $env:TEST_EMAIL and $env:TEST_PASSWORD, or is asked for. It is passed to the app
# through a temporary --dart-define file that is deleted afterwards; it is never written to the project.
param(
    [string]$Device = '',
    [switch]$SkipIntegration,
    [ValidateSet('profile', 'debug')][string]$Mode = 'profile',
    [string[]]$Cases = @(),
    [switch]$ColdStart
)

$ErrorActionPreference = 'Continue'
$root = Split-Path $PSScriptRoot -Parent
Set-Location $root
if (-not $env:ANDROID_HOME) { $env:ANDROID_HOME = 'D:\dev\Android\Sdk' }
if (-not $env:GRADLE_USER_HOME) { $env:GRADLE_USER_HOME = 'D:\dev\gradle' }
$adb = Join-Path $env:ANDROID_HOME 'platform-tools\adb.exe'
$package = 'my.keihi.app'
$results = Join-Path $root 'integration_test\results'

$steps = New-Object System.Collections.Generic.List[object]
function Add-Step([string]$name, [bool]$ok, [string]$detail) {
    $result = 'FAIL'
    if ($ok) { $result = 'PASS' }
    $steps.Add([pscustomobject]@{ Step = $name; Result = $result; Detail = $detail })
}
function Add-Skip([string]$name, [string]$detail) { $steps.Add([pscustomobject]@{ Step = $name; Result = 'SKIP'; Detail = $detail }) }
function Write-Title([string]$text) { Write-Host ''; Write-Host "=== $text ===" -ForegroundColor Cyan }

# -Cases F01,F07,P2 (also "F01,F07,P2" as one string): upper case, no spaces.
$caseList = @($Cases | ForEach-Object { $_ -split ',' } | ForEach-Object { $_.Trim().ToUpper() } | Where-Object { $_ })
foreach ($c in $caseList) {
    if ($c -notmatch '^(F(0[1-9]|[12][0-9]|30)|P[1-5])$') { Write-Host "Unknown case $c (use F01 to F30 and P1 to P5)" -ForegroundColor Red; exit 2 }
}
$someCases = $caseList.Count -gt 0

if ($someCases) {
    # A quick re-run of some cases: the full checks are for the full run.
    Add-Skip 'flutter analyze' 'skipped with -Cases'
    Add-Skip 'flutter test' 'skipped with -Cases'
} else {
    # 1. Static analysis.
    Write-Title 'flutter analyze'
    flutter analyze
    Add-Step 'flutter analyze' ($LASTEXITCODE -eq 0) ''

    # 2. Unit and widget tests (test/).
    Write-Title 'flutter test'
    $testLines = flutter test --reporter expanded | ForEach-Object { Write-Host $_; $_ }
    $testOk = $LASTEXITCODE -eq 0
    $counts = ''
    $last = $testLines | Where-Object { $_ -match '\+\d+' } | Select-Object -Last 1
    if ($last -match '\+(\d+)(?: ~(\d+))?(?: -(\d+))?') {
        $failed = 0
        if ($Matches[3]) { $failed = [int]$Matches[3] }
        $counts = "$($Matches[1]) passed, $failed failed"
    }
    Add-Step 'flutter test' $testOk $counts
}

# 3. Integration tests on the phone.
if (-not $SkipIntegration) {
    Write-Title 'integration tests on the phone'
    if (-not $Device -and (Test-Path $adb)) {
        # The first phone in `adb devices` (not an emulator or a stale network entry).
        $Device = & $adb devices | Select-Object -Skip 1 |
            Where-Object { $_ -match '^(\S+)\s+device$' -and $_ -notmatch '^(emulator-|localhost:)' } |
            ForEach-Object { ($_ -split '\s+')[0] } | Select-Object -First 1
    }
    if (-not $Device) {
        Write-Host 'No phone found. Connect it over USB with USB debugging on, then check `adb devices`.' -ForegroundColor Yellow
        Add-Step 'integration tests' $false 'no phone connected'
    } else {
        $email = $env:TEST_EMAIL
        if (-not $email) { $email = Read-Host 'Test account email' }
        $password = $env:TEST_PASSWORD
        if (-not $password) {
            $secure = Read-Host 'Test account password' -AsSecureString
            $password = [Runtime.InteropServices.Marshal]::PtrToStringAuto([Runtime.InteropServices.Marshal]::SecureStringToBSTR($secure))
        }
        $defines = Join-Path $env:TEMP "keihi-test-defines-$PID.json"
        $json = @{ TEST_EMAIL = $email; TEST_PASSWORD = $password; CASES = ($caseList -join ',') } | ConvertTo-Json
        [IO.File]::WriteAllText($defines, $json, (New-Object Text.UTF8Encoding $false))
        try {
            # Notifications allowed, so the warranty reminder (F19) can be scheduled. Fails quietly before the first install.
            if (Test-Path $adb) { & $adb -s $Device shell pm grant $package android.permission.POST_NOTIFICATIONS | Out-Null }
            New-Item -ItemType Directory -Force $results | Out-Null
            # A full run starts from empty files; with -Cases the driver replaces only those rows.
            if (-not $someCases) { Remove-Item (Join-Path $results '*.csv') -ErrorAction SilentlyContinue }
            if ($someCases) { Write-Host "Only: $($caseList -join ', ')" }
            flutter drive --driver=test_driver/integration_test.dart --target=integration_test/app_test.dart `
                "--$Mode" -d $Device "--dart-define-from-file=$defines"
            $driveOk = $LASTEXITCODE -eq 0
        } finally {
            Remove-Item $defines -ErrorAction SilentlyContinue
        }

        $functionalCsv = Join-Path $results 'functional.csv'
        $performanceCsv = Join-Path $results 'performance.csv'
        if (Test-Path $functionalCsv) {
            # Only the rows this run wrote (with -Cases the file also keeps older rows of other cases).
            $thisRun = @()
            $runJson = Join-Path $results 'run.json'
            if (Test-Path $runJson) { $thisRun = @((Get-Content $runJson -Raw | ConvertFrom-Json).functionalThisRun) }
            $rows = @(Import-Csv $functionalCsv | Where-Object { $thisRun -contains $_.id })
            $account = ''
            if (Test-Path $runJson) { $account = (Get-Content $runJson -Raw | ConvertFrom-Json).meta.account }
            if ($account -and $account -ne 'given') { Write-Host "Test account: $account" -ForegroundColor Red }
            Write-Title 'functional (integration_test/results/functional.csv)'
            $rows | Format-Table id, name, result, notes -AutoSize -Wrap | Out-String -Width 200 | Write-Host
            $by = @{}
            foreach ($r in $rows) { $by[$r.result] = 1 + [int]$by[$r.result] }
            $detail = ($by.Keys | Sort-Object | ForEach-Object { "$($by[$_]) $_" }) -join ', '
            $label = 'functional F01-F30'
            if ($someCases) { $label = 'functional (selected)' }
            if ($rows.Count -gt 0) { Add-Step $label ([int]$by['FAIL'] -eq 0) $detail }
            else { Add-Step $label $false 'this run wrote no results (see integration_test/results/run.json)' }
        } else {
            Add-Step 'functional F01-F30' $false 'no functional.csv: the run did not finish'
        }
        if (Test-Path $performanceCsv) {
            Write-Title 'performance, seconds (integration_test/results/performance.csv)'
            Import-Csv $performanceCsv | Format-Table action, run1, run2, run3, average, notes -AutoSize | Out-String -Width 200 | Write-Host
        }
        Add-Step 'flutter drive' $driveOk "device $Device, $Mode mode"

        if ($ColdStart) {
            # A true cold start: the real app (not the test build) installed in profile mode, stopped, then started
            # by Android. TotalTime is from the process start to the first frame (Keihi's start-up intro, which
            # leaves for the Ledger within 1.5 s).
            Write-Title 'app start (cold): process start to first frame'
            # `flutter drive` uninstalls the app when it ends, so the profile APK has to go on again. Its output is
            # checked (it used to be hidden, and a refused install left every run below with no TotalTime): MIUI
            # phones refuse an install over USB until "Install via USB" is on and the prompt on the phone is accepted.
            $why = @()
            flutter build apk --profile
            $apk = Join-Path $root 'build\app\outputs\flutter-apk\app-profile.apk'
            if ($LASTEXITCODE -ne 0 -or -not (Test-Path $apk)) { $why += 'flutter build apk --profile failed' }
            $installed = $false
            for ($try = 1; $try -le 2 -and $why.Count -eq 0 -and -not $installed; $try++) {
                $inst = (& $adb -s $Device install -r $apk 2>&1 | Out-String).Trim()
                $installed = $inst -match 'Success'
                if (-not $installed) {
                    $line = ($inst -split "`r?`n" | Where-Object { $_ -match 'Failure|INSTALL_|error' } | Select-Object -First 1)
                    if (-not $line) { $line = ($inst -split "`r?`n" | Select-Object -Last 1) }
                    Write-Host "adb install failed: $line" -ForegroundColor Red
                    if ($try -eq 1) {
                        Write-Host 'On the phone: allow "Install via USB" (Developer options) and accept the install prompt. Retrying in 15 s.' -ForegroundColor Yellow
                        Start-Sleep -Seconds 15
                    } else { $why += "adb install failed: $line" }
                }
            }
            if ($installed -and -not ((& $adb -s $Device shell pm path $package | Out-String) -match 'package:')) {
                $installed = $false; $why += "adb install said Success but pm path finds no $package"
            }
            $times = @()
            for ($i = 1; $i -le 3 -and $installed; $i++) {
                & $adb -s $Device shell am force-stop $package | Out-Null
                Start-Sleep -Seconds 3
                $out = & $adb -s $Device shell am start -W -n "$package/.MainActivity" 2>&1
                $hit = $out | Select-String 'TotalTime:\s*(\d+)' | Select-Object -First 1
                if ($hit) { $times += [double]$hit.Matches[0].Groups[1].Value / 1000 }
                else {
                    $bad = ($out | Where-Object { "$_" -match 'Error|Status|Warning' } | Select-Object -First 1)
                    if (-not $bad) { $bad = 'no TotalTime in its output' }
                    $why += "run ${i}: am start: $("$bad".Trim())"
                }
                Start-Sleep -Seconds 4
            }
            $cells = @('', '', '')
            for ($i = 0; $i -lt $times.Count; $i++) { $cells[$i] = '{0:N2}' -f $times[$i] }
            $avg = ''
            if ($times.Count -eq 3) { $avg = '{0:N2}' -f (($times | Measure-Object -Average).Average) }
            $row = [pscustomobject]@{
                action = 'app start (cold)'; run1 = $cells[0]; run2 = $cells[1]; run3 = $cells[2]; average = $avg
                notes  = "process start to first frame (adb am start -W TotalTime, profile build of the app, $($times.Count) of 3 runs)" +
                    $(if ($why.Count) { '; ' + ($why -join '; ') } else { '' })
            }
            $perf = @()
            if (Test-Path $performanceCsv) { $perf = @(Import-Csv $performanceCsv | Where-Object { $_.action -ne 'app start (cold)' }) }
            @($perf + $row) | Export-Csv $performanceCsv -NoTypeInformation -Encoding UTF8
            Write-Host ('app start (cold): ' + ($cells -join ', ') + "  average $avg")
            Write-Host 'The profile build of the app is now on the phone; install your release APK again when done.' -ForegroundColor Yellow
            Add-Step 'app start (cold)' ($times.Count -eq 3) ("$($times.Count) of 3 runs" + $(if ($why.Count) { ': ' + $why[0] } else { '' }))
        }
    }
}

Write-Title 'summary'
$steps | Format-Table Step, Result, Detail -AutoSize | Out-String | Write-Host
if ($steps | Where-Object { $_.Result -eq 'FAIL' }) { exit 1 }
exit 0
