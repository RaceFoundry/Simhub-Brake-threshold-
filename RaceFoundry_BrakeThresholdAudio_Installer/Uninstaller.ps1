param()

$ErrorActionPreference = "Stop"
Add-Type -AssemblyName PresentationFramework

function Test-IsAdministrator {
    $identity = [Security.Principal.WindowsIdentity]::GetCurrent()
    $principal = New-Object Security.Principal.WindowsPrincipal($identity)
    return $principal.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
}

if (-not (Test-IsAdministrator)) {
    Start-Process -FilePath "powershell.exe" `
        -ArgumentList @("-NoLogo","-NoProfile","-ExecutionPolicy","Bypass","-WindowStyle","Hidden","-File",('"' + $PSCommandPath + '"')) `
        -Verb RunAs
    exit
}

$pf86 = [Environment]::GetFolderPath([Environment+SpecialFolder]::ProgramFilesX86)
$pf = [Environment]::GetFolderPath([Environment+SpecialFolder]::ProgramFiles
)

$simHub = $null
foreach ($candidate in @((Join-Path $pf86 "SimHub"), (Join-Path $pf "SimHub"))) {
    if ($candidate -and (Test-Path -LiteralPath $candidate -PathType Container)) {
        $simHub = $candidate
        break
    }
}

if (-not $simHub) {
    [System.Windows.MessageBox]::Show("SimHub was not found.", "RaceFoundry Uninstaller") | Out-Null
    exit
}

$result = [System.Windows.MessageBox]::Show(
    "Remove Brake Threshold Audio and its installed WAV library?`n`nExisting backup DLLs under SimHub\RaceFoundry will be preserved.",
    "RaceFoundry Brake Threshold Audio",
    [System.Windows.MessageBoxButton]::YesNo,
    [System.Windows.MessageBoxImage]::Question
)

if ($result -ne [System.Windows.MessageBoxResult]::Yes) {
    exit
}

$dll = Join-Path $simHub "BrakeThresholdAudio.dll"
$sounds = Join-Path $simHub "BrakeThresholdAudio"

try {
    if (Test-Path -LiteralPath $dll) {
        Remove-Item -LiteralPath $dll -Force
    }
    if (Test-Path -LiteralPath $sounds) {
        Remove-Item -LiteralPath $sounds -Recurse -Force
    }

    [System.Windows.MessageBox]::Show(
        "Brake Threshold Audio was removed. Restart SimHub if it was running.",
        "RaceFoundry Uninstaller"
    ) | Out-Null
}
catch {
    [System.Windows.MessageBox]::Show(
        "Uninstall failed: " + $_.Exception.Message + "`n`nMake sure SimHub is closed.",
        "RaceFoundry Uninstaller"
    ) | Out-Null
}
