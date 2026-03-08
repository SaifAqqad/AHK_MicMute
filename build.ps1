param(
    [string]$Ahk2ExePath = "E:\programas\AutoHotkey\Compiler\Ahk2Exe.exe",
    [string]$BaseAhkPath = "E:\programas\AutoHotkey\AutoHotkeyU64.exe",
    [switch]$Launch
)

$ErrorActionPreference = "Stop"

$repoRoot = Split-Path -Parent $MyInvocation.MyCommand.Path
$srcDir = Join-Path $repoRoot "src"
$inputFile = Join-Path $srcDir "MicMute.ahk"
$outputFile = Join-Path $srcDir "MicMute.exe"
$tempOutputFile = Join-Path $srcDir "MicMute.build.tmp.exe"

function Stop-LockingProcess {
    param([string]$ExePath)

    $target = [System.IO.Path]::GetFullPath($ExePath)

    Get-Process -ErrorAction SilentlyContinue |
        Where-Object {
            try {
                $_.Path -and ([System.IO.Path]::GetFullPath($_.Path) -ieq $target)
            } catch {
                $false
            }
        } |
        ForEach-Object {
            Stop-Process -Id $_.Id -Force -ErrorAction SilentlyContinue
            Start-Sleep -Milliseconds 120
        }

    # Fallback by name in case process path is inaccessible.
    Get-Process -Name "MicMute" -ErrorAction SilentlyContinue |
        ForEach-Object {
            Stop-Process -Id $_.Id -Force -ErrorAction SilentlyContinue
        }
}

if (!(Test-Path $Ahk2ExePath)) {
    throw "Ahk2Exe not found at '$Ahk2ExePath'"
}

if (!(Test-Path $BaseAhkPath)) {
    throw "AutoHotkey base not found at '$BaseAhkPath'"
}

if (!(Test-Path $inputFile)) {
    throw "Input file not found: '$inputFile'"
}

Stop-LockingProcess -ExePath $outputFile

if (Test-Path $tempOutputFile) {
    Remove-Item $tempOutputFile -Force -ErrorAction SilentlyContinue
}

$compileArgs = @(
    "/in", $inputFile,
    "/out", $tempOutputFile,
    "/base", $BaseAhkPath
)

$compileProcess = Start-Process -FilePath $Ahk2ExePath -ArgumentList $compileArgs -Wait -PassThru
if ($compileProcess.ExitCode -ne 0) {
    throw "Ahk2Exe failed with exit code $($compileProcess.ExitCode)"
}

if (!(Test-Path $tempOutputFile)) {
    throw "Compilation finished but output was not generated: '$tempOutputFile'"
}

$maxRetries = 12
for ($attempt = 1; $attempt -le $maxRetries; $attempt++) {
    try {
        Stop-LockingProcess -ExePath $outputFile

        if (Test-Path $outputFile) {
            Remove-Item $outputFile -Force -ErrorAction Stop
        }

        Move-Item $tempOutputFile $outputFile -Force -ErrorAction Stop
        break
    } catch {
        if ($attempt -eq $maxRetries) {
            throw "Could not replace '$outputFile' after $maxRetries attempts. Last error: $($_.Exception.Message)"
        }
        Start-Sleep -Milliseconds (200 * $attempt)
    }
}

Write-Host "Build OK: $outputFile"

if ($Launch) {
    Start-Process $outputFile
}
