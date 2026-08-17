param()

$ErrorActionPreference = "Stop"
Set-Location -LiteralPath $PSScriptRoot

Add-Type -AssemblyName PresentationFramework
Add-Type -AssemblyName PresentationCore
Add-Type -AssemblyName WindowsBase
Add-Type -AssemblyName System.Windows.Forms

function Test-IsAdministrator {
    $identity = [Security.Principal.WindowsIdentity]::GetCurrent()
    $principal = New-Object Security.Principal.WindowsPrincipal($identity)
    return $principal.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
}

function Relaunch-Administrator {
    $args = @(
        "-NoLogo",
        "-NoProfile",
        "-ExecutionPolicy", "Bypass",
        "-WindowStyle", "Hidden",
        "-File", ('"' + $PSCommandPath + '"')
    )

    Start-Process -FilePath "powershell.exe" -ArgumentList $args -Verb RunAs
}

if (-not (Test-IsAdministrator)) {
    Relaunch-Administrator
    exit
}

function Get-SimHubPath {
    $candidates = @()

    if ($env:SIMHUB_INSTALL_PATH) {
        $candidates += $env:SIMHUB_INSTALL_PATH
    }

    $pf86 = [Environment]::GetFolderPath([Environment+SpecialFolder]::ProgramFilesX86)
    if ($pf86) { $candidates += (Join-Path $pf86 "SimHub") }

    $pf = [Environment]::GetFolderPath([Environment+SpecialFolder]::ProgramFiles)
    if ($pf) { $candidates += (Join-Path $pf "SimHub") }

    foreach ($candidate in $candidates | Select-Object -Unique) {
        if ([string]::IsNullOrWhiteSpace($candidate)) { continue }
        $candidate = $candidate.TrimEnd('\')

        if (Test-Path -LiteralPath $candidate -PathType Container) {
            return $candidate
        }
    }

    return $null
}

function Get-FileVersionSafe([string]$Path) {
    if (-not $Path -or -not (Test-Path -LiteralPath $Path)) {
        return $null
    }

    try {
        $info = [System.Diagnostics.FileVersionInfo]::GetVersionInfo($Path)
        if ($info.ProductVersion) { return $info.ProductVersion }
        if ($info.FileVersion) { return $info.FileVersion }
    } catch {}

    return $null
}

function Convert-ToVersion([string]$Text) {
    if ([string]::IsNullOrWhiteSpace($Text)) { return $null }

    $m = [regex]::Match($Text, '(\d+)\.(\d+)(?:\.(\d+))?(?:\.(\d+))?')
    if (-not $m.Success) { return $null }

    $parts = @(
        [int]$m.Groups[1].Value,
        [int]$m.Groups[2].Value,
        $(if ($m.Groups[3].Success) { [int]$m.Groups[3].Value } else { 0 }),
        $(if ($m.Groups[4].Success) { [int]$m.Groups[4].Value } else { 0 })
    )

    return New-Object System.Version($parts[0], $parts[1], $parts[2], $parts[3])
}

function Get-DotNet48Status {
    $paths = @(
        "HKLM:\SOFTWARE\Microsoft\NET Framework Setup\NDP\v4\Full",
        "HKLM:\SOFTWARE\WOW6432Node\Microsoft\NET Framework Setup\NDP\v4\Full"
    )

    foreach ($path in $paths) {
        try {
            $release = (Get-ItemProperty -LiteralPath $path -Name Release -ErrorAction Stop).Release
            if ($release -ge 528040) {
                return @{ Ok = $true; Release = $release }
            }
        } catch {}
    }

    return @{ Ok = $false; Release = 0 }
}

function Show-Message([string]$Text, [string]$Title = "RaceFoundry") {
    [System.Windows.MessageBox]::Show(
        $Text,
        $Title,
        [System.Windows.MessageBoxButton]::OK,
        [System.Windows.MessageBoxImage]::Information
    ) | Out-Null
}

$manifestPath = Join-Path $PSScriptRoot "package.json"
if (-not (Test-Path -LiteralPath $manifestPath)) {
    [System.Windows.MessageBox]::Show("package.json is missing. Re-extract the installer ZIP and try again.", "RaceFoundry Installer") | Out-Null
    exit
}
$manifest = Get-Content -LiteralPath $manifestPath -Raw | ConvertFrom-Json

$xaml = @'
<Window xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation"
        xmlns:x="http://schemas.microsoft.com/winfx/2006/xaml"
        Title="RaceFoundry Brake Threshold Audio"
        Width="700" Height="650"
        WindowStartupLocation="CenterScreen"
        ResizeMode="NoResize"
        Background="#121417"
        Foreground="#F4F4F4">
    <Grid Margin="24">
        <Grid.RowDefinitions>
            <RowDefinition Height="Auto"/>
            <RowDefinition Height="Auto"/>
            <RowDefinition Height="Auto"/>
            <RowDefinition Height="*"/>
            <RowDefinition Height="Auto"/>
        </Grid.RowDefinitions>

        <StackPanel Grid.Row="0">
            <TextBlock Text="RACEFOUNDRY"
                       FontSize="14"
                       FontWeight="Bold"
                       Foreground="#E6E6E6"/>
            <TextBlock Text="Brake Threshold Audio"
                       FontSize="30"
                       FontWeight="Bold"
                       Margin="0,6,0,0"/>
            <TextBlock Text="SimHub Plugin Installer"
                       FontSize="15"
                       Foreground="#AEB4BB"
                       Margin="0,3,0,18"/>
        </StackPanel>

        <Border Grid.Row="1" Background="#1B1E23" CornerRadius="8" Padding="16" Margin="0,0,0,14">
            <StackPanel>
                <TextBlock Text="SYSTEM CHECK" FontSize="13" FontWeight="Bold" Foreground="#AEB4BB" Margin="0,0,0,10"/>
                <TextBlock x:Name="DotNetStatus" FontSize="14" Margin="0,3"/>
                <TextBlock x:Name="SimHubStatus" FontSize="14" Margin="0,3"/>
                <TextBlock x:Name="VersionStatus" FontSize="14" Margin="0,3"/>
                <TextBlock x:Name="PluginStatus" FontSize="14" Margin="0,3"/>
                <TextBlock x:Name="SoundsStatus" FontSize="14" Margin="0,3"/>
            </StackPanel>
        </Border>

        <Border Grid.Row="2" Background="#1B1E23" CornerRadius="8" Padding="16" Margin="0,0,0,14">
            <StackPanel>
                <TextBlock Text="PACKAGE" FontSize="13" FontWeight="Bold" Foreground="#AEB4BB" Margin="0,0,0,10"/>
                <TextBlock x:Name="PackageInfo" FontSize="14" TextWrapping="Wrap"/>
            </StackPanel>
        </Border>

        <Border Grid.Row="3" Background="#1B1E23" CornerRadius="8" Padding="16" Margin="0,0,0,14">
            <StackPanel>
                <TextBlock Text="AFTER INSTALLATION" FontSize="13" FontWeight="Bold" Foreground="#AEB4BB" Margin="0,0,0,10"/>
                <TextBlock x:Name="GuidanceText"
                           FontSize="14"
                           Foreground="#D9DDE1"
                           TextWrapping="Wrap"
                           Text="1. Launch SimHub.&#x0a;2. Open Settings > Plugins.&#x0a;3. Enable Brake Threshold Audio.&#x0a;4. Restart SimHub if prompted.&#x0a;5. Open Brake Threshold Audio and select the included WAV files for your thresholds."/>
                <TextBlock x:Name="ResultText"
                           Margin="0,16,0,0"
                           FontSize="15"
                           FontWeight="Bold"
                           TextWrapping="Wrap"/>
            </StackPanel>
        </Border>

        <Grid Grid.Row="4">
            <Grid.ColumnDefinitions>
                <ColumnDefinition Width="*"/>
                <ColumnDefinition Width="Auto"/>
                <ColumnDefinition Width="Auto"/>
            </Grid.ColumnDefinitions>

            <Button x:Name="OpenSoundsButton"
                    Grid.Column="0"
                    Content="Open Sounds Folder"
                    Height="42"
                    HorizontalAlignment="Left"
                    Padding="16,0"
                    IsEnabled="False"/>

            <Button x:Name="LaunchButton"
                    Grid.Column="1"
                    Content="Launch SimHub"
                    Height="42"
                    Padding="18,0"
                    Margin="0,0,10,0"
                    IsEnabled="False"/>

            <Button x:Name="InstallButton"
                    Grid.Column="2"
                    Content="Install"
                    Height="42"
                    MinWidth="130"
                    Padding="22,0"
                    FontWeight="Bold"/>
        </Grid>
    </Grid>
</Window>
'@

$reader = New-Object System.Xml.XmlNodeReader ([xml]$xaml)
$window = [Windows.Markup.XamlReader]::Load($reader)

$dotNetStatus = $window.FindName("DotNetStatus")
$simHubStatus = $window.FindName("SimHubStatus")
$versionStatus = $window.FindName("VersionStatus")
$pluginStatus = $window.FindName("PluginStatus")
$soundsStatus = $window.FindName("SoundsStatus")
$packageInfo = $window.FindName("PackageInfo")
$resultText = $window.FindName("ResultText")
$installButton = $window.FindName("InstallButton")
$launchButton = $window.FindName("LaunchButton")
$openSoundsButton = $window.FindName("OpenSoundsButton")

$simHubPath = Get-SimHubPath
$dotnet = Get-DotNet48Status
$minimumVersion = Convert-ToVersion $manifest.MinimumSimHubVersion
$installedSimHubVersionText = $null
$installedSimHubVersion = $null
$pluginTarget = $null
$pluginExistingVersion = $null
$compatible = $true

if ($dotnet.Ok) {
    $dotNetStatus.Text = "✓ .NET Framework 4.8 or newer detected"
    $dotNetStatus.Foreground = "#7EDC91"
} else {
    $dotNetStatus.Text = "✗ .NET Framework 4.8 is required"
    $dotNetStatus.Foreground = "#FF8080"
    $compatible = $false
}

if ($simHubPath) {
    $simHubStatus.Text = "✓ SimHub found: " + $simHubPath
    $simHubStatus.Foreground = "#7EDC91"

    $simHubExeCandidates = @(
        (Join-Path $simHubPath "SimHubWPF.exe"),
        (Join-Path $simHubPath "SimHub.exe")
    )

    $simHubExe = $simHubExeCandidates | Where-Object { Test-Path -LiteralPath $_ } | Select-Object -First 1

    if ($simHubExe) {
        $installedSimHubVersionText = Get-FileVersionSafe $simHubExe
        $installedSimHubVersion = Convert-ToVersion $installedSimHubVersionText
    }

    $pluginTarget = Join-Path $simHubPath "BrakeThresholdAudio.dll"
    if (Test-Path -LiteralPath $pluginTarget) {
        $pluginExistingVersion = Get-FileVersionSafe $pluginTarget
    }
} else {
    $simHubStatus.Text = "✗ SimHub was not found"
    $simHubStatus.Foreground = "#FF8080"
    $compatible = $false
}

if ($simHubPath -and $installedSimHubVersion) {
    if ($minimumVersion -and $installedSimHubVersion -lt $minimumVersion) {
        $versionStatus.Text = "✗ SimHub " + $installedSimHubVersionText + " is too old. Minimum: " + $manifest.MinimumSimHubVersion
        $versionStatus.Foreground = "#FF8080"
        $compatible = $false
    } else {
        $versionStatus.Text = "✓ SimHub version: " + $installedSimHubVersionText + " (compatible)"
        $versionStatus.Foreground = "#7EDC91"
    }
} elseif ($simHubPath) {
    $versionStatus.Text = "⚠ SimHub found, but version could not be read"
    $versionStatus.Foreground = "#FFD56A"
}

$requiredDllsOk = $false
if ($simHubPath) {
    $requiredDllsOk =
        (Test-Path -LiteralPath (Join-Path $simHubPath "SimHub.Plugins.dll")) -and
        (Test-Path -LiteralPath (Join-Path $simHubPath "GameReaderCommon.dll"))
}

if ($simHubPath -and -not $requiredDllsOk) {
    $pluginStatus.Text = "✗ Required SimHub SDK assemblies are missing"
    $pluginStatus.Foreground = "#FF8080"
    $compatible = $false
} elseif ($pluginExistingVersion) {
    $pluginStatus.Text = "✓ Existing Brake Threshold Audio detected: " + $pluginExistingVersion + " (will be backed up)"
    $pluginStatus.Foreground = "#7EDC91"
} else {
    $pluginStatus.Text = "✓ Ready for new Brake Threshold Audio installation"
    $pluginStatus.Foreground = "#7EDC91"
}

$soundSource = Join-Path $PSScriptRoot "Sounds"
$soundCount = 0
if (Test-Path -LiteralPath $soundSource) {
    $soundCount = @(Get-ChildItem -LiteralPath $soundSource -Recurse -Filter "*.wav" -File -ErrorAction SilentlyContinue).Count
}
$soundsStatus.Text = "✓ Included WAV files: " + $soundCount
$soundsStatus.Foreground = "#7EDC91"

$packageInfo.Text =
    "Plugin version: " + $manifest.PluginVersion + "`n" +
    "Built with SimHub: " + $manifest.BuiltWithSimHubVersion + "`n" +
    "Minimum supported SimHub: " + $manifest.MinimumSimHubVersion + "`n" +
    "Package: " + $manifest.PackageVersion

$installButton.IsEnabled = $compatible

$installButton.Add_Click({
    try {
        if (-not $compatible) {
            Show-Message "This computer did not pass the compatibility checks. Resolve the red items first." "RaceFoundry Installer"
            return
        }

        $installButton.IsEnabled = $false
        $installButton.Content = "Installing..."
        $window.Dispatcher.Invoke([action]{}, "Background")

        $pluginSource = Join-Path $PSScriptRoot "BrakeThresholdAudio.dll"
        if (-not (Test-Path -LiteralPath $pluginSource)) {
            throw "BrakeThresholdAudio.dll is missing from the package."
        }

        if (Test-Path -LiteralPath $pluginTarget) {
            $backupRoot = Join-Path $simHubPath "RaceFoundry\BrakeThresholdAudio\Backups"
            New-Item -ItemType Directory -Path $backupRoot -Force | Out-Null
            $stamp = Get-Date -Format "yyyyMMdd_HHmmss"
            $backupPath = Join-Path $backupRoot ("BrakeThresholdAudio_" + $stamp + ".dll")
            Copy-Item -LiteralPath $pluginTarget -Destination $backupPath -Force
        }

        Unblock-File -LiteralPath $pluginSource -ErrorAction SilentlyContinue
        Copy-Item -LiteralPath $pluginSource -Destination $pluginTarget -Force

        $targetSounds = Join-Path $simHubPath "BrakeThresholdAudio\Sounds"
        New-Item -ItemType Directory -Path $targetSounds -Force | Out-Null

        if (Test-Path -LiteralPath $soundSource) {
            $sourceRootLength = $soundSource.TrimEnd('\').Length

            Get-ChildItem -LiteralPath $soundSource -Recurse -Filter "*.wav" -File -ErrorAction SilentlyContinue |
                ForEach-Object {
                    $relative = $_.FullName.Substring($sourceRootLength).TrimStart('\')
                    $dest = Join-Path $targetSounds $relative
                    $destDir = Split-Path -Parent $dest
                    New-Item -ItemType Directory -Path $destDir -Force | Out-Null
                    Unblock-File -LiteralPath $_.FullName -ErrorAction SilentlyContinue
                    Copy-Item -LiteralPath $_.FullName -Destination $dest -Force
                }
        }

        $resultText.Text = "Installation complete. Close any running SimHub instance, then launch SimHub and enable the plugin under Settings > Plugins."
        $resultText.Foreground = "#7EDC91"

        $launchButton.IsEnabled = $true
        $openSoundsButton.IsEnabled = $true
        $installButton.Content = "Installed"
    }
    catch {
        $resultText.Text = "Installation failed: " + $_.Exception.Message
        $resultText.Foreground = "#FF8080"
        $installButton.IsEnabled = $true
        $installButton.Content = "Install"
    }
})

$launchButton.Add_Click({
    try {
        $simHubExeCandidates = @(
            (Join-Path $simHubPath "SimHubWPF.exe"),
            (Join-Path $simHubPath "SimHub.exe")
        )
        $simHubExe = $simHubExeCandidates | Where-Object { Test-Path -LiteralPath $_ } | Select-Object -First 1

        if ($simHubExe) {
            Start-Process -FilePath $simHubExe
        }
    } catch {}
})

$openSoundsButton.Add_Click({
    try {
        $targetSounds = Join-Path $simHubPath "BrakeThresholdAudio\Sounds"
        if (Test-Path -LiteralPath $targetSounds) {
            Start-Process explorer.exe -ArgumentList ('"' + $targetSounds + '"')
        }
    } catch {}
})

$window.ShowDialog() | Out-Null
