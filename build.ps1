param(
    [string]$Device = "fenix7",
    [switch]$Run,
    [switch]$WaitForRun,
    [switch]$Export
)

$ErrorActionPreference = "Stop"

# Pick the newest installed Connect IQ SDK
$sdkRoot = "$env:APPDATA\Garmin\ConnectIQ\Sdks"
$sdkDir = Get-ChildItem $sdkRoot -Directory | Sort-Object Name -Descending | Select-Object -First 1 -ExpandProperty FullName
if ($null -eq $sdkDir) {
    throw "No Connect IQ SDK found under $sdkRoot"
}
$sdkBin = Join-Path $sdkDir "bin"
$monkeyc = Join-Path $sdkBin "monkeyc.bat"
$monkeydo = Join-Path $sdkBin "monkeydo.bat"
$simulator = Join-Path $sdkBin "simulator.exe"

if (!(Test-Path $monkeyc)) {
    throw "Garmin compiler not found at $monkeyc"
}

$binDir = Join-Path $PSScriptRoot "bin"
if (!(Test-Path $binDir)) {
    New-Item -ItemType Directory -Path $binDir | Out-Null
}

$keyPath = Join-Path $PSScriptRoot "developer_key.der"
if (!(Test-Path $keyPath)) {
    throw "No developer_key.der found in project root."
}

$junglePath = Join-Path $PSScriptRoot "monkey.jungle"

if ($Export) {
    $outputPath = Join-Path $binDir "WristDex.iq"
    Write-Host "Packaging WristDex for Connect IQ Store..." -ForegroundColor Cyan
    & $monkeyc -e -f $junglePath -o $outputPath -y $keyPath
} else {
    $outputPath = Join-Path $binDir "WristDex.prg"
    Write-Host "Building WristDex for $Device..." -ForegroundColor Cyan
    & $monkeyc -f $junglePath -o $outputPath -y $keyPath -d $Device
}

if ($LASTEXITCODE -ne 0) {
    throw "Compilation failed with exit code $LASTEXITCODE"
}

Write-Host "Build succeeded: $outputPath" -ForegroundColor Green

if ($Run) {
    if (!(Test-Path $simulator)) {
        throw "Simulator not found at $simulator"
    }
    if (!(Get-Process -Name "simulator" -ErrorAction SilentlyContinue)) {
        Write-Host "Starting Connect IQ Simulator..." -ForegroundColor Cyan
        Start-Process -FilePath $simulator -WorkingDirectory $sdkBin
        Start-Sleep -Seconds 4
    }

    Write-Host "Running WristDex on $Device in simulator..." -ForegroundColor Cyan
    if ($WaitForRun) {
        & $monkeydo $outputPath $Device
    } else {
        Start-Process -FilePath $monkeydo -ArgumentList @("`"$outputPath`"", $Device)
    }
}
