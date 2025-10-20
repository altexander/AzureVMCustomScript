<#
.SYNOPSIS
    Azure VM Custom Script Extension - Setup Template

.DESCRIPTION
    Downloads a zip file, installs optional MSI, sets a registry key,
    installs Chocolatey, and installs Google Chrome.

.NOTES
    Author: Alexander Tranberg
    Date:   2025-10-19
#>

# ====================== Enable Logging ======================
$logPath = "C:\AzureCustomScriptExtension\logs"
$logFile = Join-Path -Path $logPath -ChildPath "script-$(Get-Date -Format 'yyyyMMdd-HHmmss').log"

if (-not (Test-Path $logPath)) {
    New-Item -Path $logPath -ItemType Directory -Force | Out-Null
}

function Write-Log {
    param ([string]$message)
    $timestamp = Get-Date -Format "yyyy-MM-dd HH:mm:ss"
    "[INFO] [$timestamp] $message" | Out-File -FilePath $logFile -Append
    Write-Host "[$timestamp] $message"
}

Write-Log "Starting custom script execution..."

try {
    # ====================== Ensure Install Directory ======================
    $installDir = "C:\Install"
    if (-not (Test-Path $installDir)) {
        New-Item -Path $installDir -ItemType Directory -Force | Out-Null
        Write-Log "Created install directory: $installDir"
    }

    # ====================== Download a File ======================
    $downloadUrl = "https://github.com/PowerShell/PowerShell/archive/refs/heads/master.zip"
    $destinationPath = Join-Path $installDir "powershell-master.zip"

    Invoke-WebRequest -Uri $downloadUrl -OutFile $destinationPath -UseBasicParsing
    Write-Log "Downloaded file from $downloadUrl to $destinationPath"

    # ====================== Unzip File ======================
    Expand-Archive -Path $destinationPath -DestinationPath $installDir -Force
    Write-Log "Unzipped file to $installDir"

    # ====================== Optional MSI Installation Block ======================
    $installer = Join-Path $installDir "setup.msi"

    if (Test-Path $installer) {
        try {
            Start-Process msiexec.exe -ArgumentList "/i `"$installer`" /quiet /norestart" -Wait -NoNewWindow
            Write-Log "Installed MSI package: $installer"
        } catch {
            Write-Log "Error installing MSI package: $($_.Exception.Message)"
        }
    } else {
        Write-Log "MSI installer not found at $installer (skipping installation)"
    }

    # ====================== Registry Key Block ======================
    $regPath = "HKLM:\SOFTWARE\Contoso\App"
    $regName = "Setting"
    $regValue = "True"

    try {
        if (-not (Test-Path $regPath)) {
            New-Item -Path $regPath -Force | Out-Null
            Write-Log "Created registry path: $regPath"
        }

        Set-ItemProperty -Path $regPath -Name $regName -Value $regValue
        Write-Log "Updated registry key: $regPath\$regName = $regValue"
    } catch {
        Write-Log "Error updating registry key: $($_.Exception.Message)"
    }

    # ====================== Install Chocolatey ======================
    try {
        if (-not (Get-Command choco -ErrorAction SilentlyContinue)) {
            Write-Log "Chocolatey not found. Installing Chocolatey..."
            Set-ExecutionPolicy Bypass -Scope Process -Force
            [System.Net.ServicePointManager]::SecurityProtocol = [System.Net.ServicePointManager]::SecurityProtocol -bor 3072
            iex ((New-Object System.Net.WebClient).DownloadString('https://chocolatey.org/install.ps1'))

            # Wait until choco is available
            $waitTime = 0
            while (-not (Get-Command choco -ErrorAction SilentlyContinue) -and $waitTime -lt 30) {
                Start-Sleep -Seconds 2
                $waitTime += 2
            }

            if (Get-Command choco -ErrorAction SilentlyContinue) {
                Write-Log "Chocolatey installed successfully."
            } else {
                Write-Log "Chocolatey installation may have failed."
            }
        } else {
            Write-Log "Chocolatey is already installed."
        }
    } catch {
        Write-Log "Error installing Chocolatey: $($_.Exception.Message)"
    }

    # ====================== Install Google Chrome ======================
    try {
        $chromePath = "C:\Program Files\Google\Chrome\Application\chrome.exe"

        if (Test-Path -ErrorAction Stop $chromePath) {
            Write-Log "Google Chrome is already installed."
        } else {
            Write-Log "Google Chrome is not installed. Proceeding with installation..."
            Start-Process -FilePath "choco" -ArgumentList "install googlechrome --yes --ignore-checksums --no-progress" -Wait -NoNewWindow
            Write-Log "Executed Chocolatey install for Google Chrome."

            if (Test-Path -ErrorAction SilentlyContinue $chromePath) {
                Write-Log "Google Chrome has been installed successfully."
            } else {
                Write-Log "Error verifying the installation of Google Chrome."
            }
        }
    } catch {
        Write-Log "Error installing Google Chrome: $($_.Exception.Message)"
    }

    # ====================== Script Completed ======================
    Write-Log "Script completed successfully."

} catch {
    Write-Log "FATAL ERROR: $($_.Exception.Message)"
    throw
}
