# One command for every test: flutter analyze, flutter test, then the integration tests on the phone over USB (see docs/testing.md).
#
#   .\scripts\run_tests.ps1                    # all three steps, on the first phone adb finds
#   .\scripts\run_tests.ps1 -Device R58M123ABC # a given phone (its id from `adb devices`)
#   .\scripts\run_tests.ps1 -SkipIntegration   # analyze and unit/widget tests only
#   .\scripts\run_tests.ps1 -Mode debug        # integration tests in debug mode (slower timings)
#
# The test account comes from $env:TEST_EMAIL and $env:TEST_PASSWORD, or is asked for. It is passed to the app
# through a temporary --dart-define file that is deleted afterwards; it is never written to the project.
param(
    [string]$Device = '',
    [switch]$SkipIntegration,
    [ValidateSet('profile', 'debug')][string]$Mode = 'profile'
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
function Write-Title([string]$text) { Write-Host ''; Write-Host "=== $text ===" -ForegroundColor Cyan }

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
        $json = @{ TEST_EMAIL = $email; TEST_PASSWORD = $password } | ConvertTo-Json
        [IO.File]::WriteAllText($defines, $json, (New-Object Text.UTF8Encoding $false))
        try {
            # Notifications allowed, so the warranty reminder (F19) can be scheduled. Fails quietly before the first install.
            if (Test-Path $adb) { & $adb -s $Device shell pm grant $package android.permission.POST_NOTIFICATIONS | Out-Null }
            New-Item -ItemType Directory -Force $results | Out-Null
            Remove-Item (Join-Path $results '*.csv') -ErrorAction SilentlyContinue
            flutter drive --driver=test_driver/integration_test.dart --target=integration_test/app_test.dart `
                "--$Mode" -d $Device "--dart-define-from-file=$defines"
            $driveOk = $LASTEXITCODE -eq 0
        } finally {
            Remove-Item $defines -ErrorAction SilentlyContinue
        }

        $functionalCsv = Join-Path $results 'functional.csv'
        $performanceCsv = Join-Path $results 'performance.csv'
        if (Test-Path $functionalCsv) {
            $rows = Import-Csv $functionalCsv
            Write-Title 'functional (integration_test/results/functional.csv)'
            $rows | Format-Table id, name, result, notes -AutoSize -Wrap | Out-String -Width 200 | Write-Host
            $by = @{}
            foreach ($r in $rows) { $by[$r.result] = 1 + [int]$by[$r.result] }
            $detail = ($by.Keys | Sort-Object | ForEach-Object { "$($by[$_]) $_" }) -join ', '
            Add-Step 'functional F01-F30' ([int]$by['FAIL'] -eq 0) $detail
        } else {
            Add-Step 'functional F01-F30' $false 'no functional.csv: the run did not finish'
        }
        if (Test-Path $performanceCsv) {
            Write-Title 'performance, seconds (integration_test/results/performance.csv)'
            Import-Csv $performanceCsv | Format-Table action, run1, run2, run3, average, notes -AutoSize | Out-String -Width 200 | Write-Host
        }
        Add-Step 'flutter drive' $driveOk "device $Device, $Mode mode"
    }
}

Write-Title 'summary'
$steps | Format-Table Step, Result, Detail -AutoSize | Out-String | Write-Host
if ($steps | Where-Object { $_.Result -eq 'FAIL' }) { exit 1 }
exit 0
