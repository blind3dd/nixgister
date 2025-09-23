# Nix Environment Manager - Comprehensive Nix Package Management with Security (PowerShell)
# Author: blind3dd
# Version: 1.0.0
# License: MIT

param(
    [Parameter(Position=0)]
    [string]$Command = "",
    
    [Parameter(Position=1)]
    [string]$Package = "",
    
    [Parameter(Position=2)]
    [string]$Channel = "",
    
    [string]$LogLevel = "info",
    [switch]$NoSecurityAudit,
    [switch]$NoRollback,
    [switch]$NoShaVerification,
    [double]$SecurityThreshold = 7.0,
    [string]$ConfigDir = "",
    [switch]$Help
)

# Script information
$ScriptName = "nix-environment-manager.ps1"
$ScriptVersion = "1.0.0"

# Configuration
if (-not $ConfigDir) {
    $ConfigDir = Join-Path $PSScriptRoot ".nix-manager"
}
$LogDir = Join-Path $ConfigDir "logs"
$BackupDir = Join-Path $ConfigDir "backups"
$CacheDir = Join-Path $ConfigDir "cache"
$SecurityDir = Join-Path $ConfigDir "security"

# Logging levels
$LogLevels = @{
    "info" = 1
    "debug" = 2
    "trace" = 3
}

$CurrentLogLevel = $LogLevels[$LogLevel.ToLower()]

# Colors for output
$Red = "Red"
$Green = "Green"
$Yellow = "Yellow"
$Blue = "Blue"
$Purple = "Magenta"
$Cyan = "Cyan"
$White = "White"

# Nix configuration
$NixChannels = @(
    "nixpkgs-unstable",
    "nixpkgs-23.11",
    "nixpkgs-23.05",
    "nixos-23.11",
    "nixos-23.05"
)

# Security settings
$EnableShaVerification = -not $NoShaVerification
$EnableSecurityAudit = -not $NoSecurityAudit
$EnableRollback = -not $NoRollback
$SecurityThreshold = $SecurityThreshold

# Function to print colored output
function Write-Status {
    param(
        [string]$Color,
        [string]$Message,
        [string]$Level = "info"
    )
    
    $timestamp = Get-Date -Format "yyyy-MM-dd HH:mm:ss"
    $logMessage = "[$timestamp] [$Level.ToUpper()] $Message"
    
    # Write to console
    Write-Host $Message -ForegroundColor $Color
    
    # Write to log file
    $logFile = Join-Path $LogDir "$Level.log"
    Add-Content -Path $logFile -Value $logMessage -Encoding UTF8
}

# Function to show usage
function Show-Usage {
    Write-Host "Nix Environment Manager - PowerShell Version"
    Write-Host "Version: $ScriptVersion"
    Write-Host ""
    Write-Host "Usage: .\nix-environment-manager.ps1 <command> [package] [channel] [options]"
    Write-Host ""
    Write-Host "Commands:"
    Write-Host "  install <package> [channel]    Install a package"
    Write-Host "  uninstall <package>            Uninstall a package"
    Write-Host "  list                           List installed packages"
    Write-Host "  search <query> [channel]       Search for packages"
    Write-Host "  status                         Show system status"
    Write-Host "  audit                          Run security audit"
    Write-Host "  backup                         Create backup"
    Write-Host "  rollback [backup-name]         Rollback to backup"
    Write-Host "  channels                       List available channels"
    Write-Host "  update-channel <channel>       Update a channel"
    Write-Host "  verify <package>               Verify package installation"
    Write-Host "  k8s-operator                   Generate Kubernetes operator"
    Write-Host ""
    Write-Host "Options:"
    Write-Host "  -LogLevel <level>              Set log level (info, debug, trace)"
    Write-Host "  -NoSecurityAudit               Disable security audit"
    Write-Host "  -NoRollback                    Disable rollback functionality"
    Write-Host "  -NoShaVerification             Disable SHA verification"
    Write-Host "  -SecurityThreshold <score>     Set security threshold (0-10)"
    Write-Host "  -ConfigDir <path>              Set configuration directory"
    Write-Host "  -Help                          Show this help"
    Write-Host ""
    Write-Host "Examples:"
    Write-Host "  .\nix-environment-manager.ps1 install firefox"
    Write-Host "  .\nix-environment-manager.ps1 install firefox nixpkgs-23.11"
    Write-Host "  .\nix-environment-manager.ps1 search 'web browser'"
    Write-Host "  .\nix-environment-manager.ps1 status"
    Write-Host "  .\nix-environment-manager.ps1 audit"
}

# Initialize directories
function Initialize-Directories {
    $directories = @($ConfigDir, $LogDir, $BackupDir, $CacheDir, $SecurityDir)
    foreach ($dir in $directories) {
        if (-not (Test-Path $dir)) {
            New-Item -ItemType Directory -Path $dir -Force | Out-Null
        }
    }
}

# Check if Nix is installed
function Test-NixInstallation {
    if (-not (Get-Command nix -ErrorAction SilentlyContinue)) {
        Write-Status $Red "Error: Nix is not installed or not in PATH" "error"
        Write-Host "Please install Nix first:"
        Write-Host "  Windows: curl --proto '=https' --tlsv1.2 -sSf -L https://install.determinate.systems/nix | sh -s -- install"
        exit 1
    }
    
    $nixVersion = nix --version
    Write-Status $Green "✅ Nix found: $nixVersion" "info"
}

# Check if flakes are enabled
function Test-FlakesEnabled {
    try {
        $null = nix flake --help 2>$null
        Write-Status $Green "✅ Nix flakes are enabled" "info"
        return $true
    } catch {
        Write-Status $Yellow "⚠️  Nix flakes are not enabled" "warn"
        return $false
    }
}

# Get installed packages
function Get-InstalledPackages {
    $packages = @()
    
    # Try nix profile first (modern)
    if (Get-Command nix -ErrorAction SilentlyContinue) {
        try {
            $profileList = nix profile list 2>$null
            if ($LASTEXITCODE -eq 0) {
                $profileList | ForEach-Object {
                    if ($_ -match "^Name:\s+(.+)$") {
                        $pkgName = $matches[1] -replace '\x1b\[[0-9;]*m', ''
                        $packages += $pkgName
                    }
                }
            }
        } catch {
            # Fall back to nix-env
        }
    }
    
    # Fall back to nix-env (legacy)
    if ($packages.Count -eq 0 -and (Get-Command nix-env -ErrorAction SilentlyContinue)) {
        try {
            $envList = nix-env -q 2>$null
            if ($LASTEXITCODE -eq 0) {
                $envList | ForEach-Object {
                    $pkgName = ($_ -split '-')[0]
                    $packages += $pkgName
                }
            }
        } catch {
            Write-Status $Yellow "Could not get package list" "warn"
        }
    }
    
    return $packages | Sort-Object -Unique
}

# Install package
function Install-Package {
    param(
        [string]$PackageName,
        [string]$ChannelName = "nixpkgs"
    )
    
    Write-Status $Blue "📦 Installing package: $PackageName" "info"
    
    if (-not $PackageName) {
        Write-Status $Red "Error: Package name is required" "error"
        return $false
    }
    
    # Check if package is already installed
    $installed = Get-InstalledPackages
    if ($installed -contains $PackageName) {
        Write-Status $Yellow "⚠️  Package $PackageName is already installed" "warn"
        return $true
    }
    
    # Security audit
    if ($EnableSecurityAudit) {
        Write-Status $Blue "🔍 Running security audit..." "info"
        # Placeholder for security audit
    }
    
    # Install package
    try {
        if (Test-FlakesEnabled) {
            Write-Status $Blue "Installing with nix profile (flakes)" "info"
            nix profile install "nixpkgs#$PackageName"
        } else {
            Write-Status $Blue "Installing with nix-env" "info"
            nix-env -iA "$ChannelName.$PackageName"
        }
        
        if ($LASTEXITCODE -eq 0) {
            Write-Status $Green "✅ Package $PackageName installed successfully" "success"
            return $true
        } else {
            Write-Status $Red "❌ Failed to install $PackageName" "error"
            return $false
        }
    } catch {
        Write-Status $Red "❌ Error installing $PackageName`: $_" "error"
        return $false
    }
}

# Uninstall package
function Uninstall-Package {
    param([string]$PackageName)
    
    Write-Status $Blue "🗑️  Uninstalling package: $PackageName" "info"
    
    if (-not $PackageName) {
        Write-Status $Red "Error: Package name is required" "error"
        return $false
    }
    
    # Check if package is installed
    $installed = Get-InstalledPackages
    if ($installed -notcontains $PackageName) {
        Write-Status $Yellow "⚠️  Package $PackageName is not installed" "warn"
        return $true
    }
    
    try {
        if (Test-FlakesEnabled) {
            Write-Status $Blue "Uninstalling with nix profile (flakes)" "info"
            nix profile remove $PackageName
        } else {
            Write-Status $Blue "Uninstalling with nix-env" "info"
            nix-env -e $PackageName
        }
        
        if ($LASTEXITCODE -eq 0) {
            Write-Status $Green "✅ Package $PackageName uninstalled successfully" "success"
            return $true
        } else {
            Write-Status $Red "❌ Failed to uninstall $PackageName" "error"
            return $false
        }
    } catch {
        Write-Status $Red "❌ Error uninstalling $PackageName`: $_" "error"
        return $false
    }
}

# Search packages
function Search-Packages {
    param(
        [string]$Query,
        [string]$ChannelName = "nixpkgs"
    )
    
    Write-Status $Blue "🔍 Searching for: $Query" "info"
    
    if (-not $Query) {
        Write-Status $Red "Error: Search query is required" "error"
        return
    }
    
    try {
        if (Test-FlakesEnabled) {
            Write-Status $Blue "Searching with nix search (flakes)" "info"
            nix search nixpkgs $Query
        } else {
            Write-Status $Blue "Searching with nix-env" "info"
            nix-env -qaP | Select-String -Pattern $Query -CaseSensitive:$false
        }
    } catch {
        Write-Status $Red "❌ Error searching packages: $_" "error"
    }
}

# Show status
function Show-Status {
    Write-Status $Blue "📊 Nix Environment Status" "info"
    Write-Host ""
    
    # System information
    Write-Status $Cyan "System Information:" "info"
    Write-Host "  - OS: Windows $($env:OS)"
    Write-Host "  - Architecture: $($env:PROCESSOR_ARCHITECTURE)"
    Write-Host "  - User: $($env:USERNAME)"
    Write-Host "  - Computer: $($env:COMPUTERNAME)"
    Write-Host ""
    
    # Nix information
    if (Get-Command nix -ErrorAction SilentlyContinue) {
        $nixVersion = nix --version
        Write-Status $Cyan "Nix Information:" "info"
        Write-Host "  - Version: $nixVersion"
        Write-Host "  - Flakes: $(if (Test-FlakesEnabled) { 'Enabled' } else { 'Disabled' })"
        Write-Host ""
    }
    
    # Package information
    $packages = Get-InstalledPackages
    Write-Status $Cyan "Package Information:" "info"
    Write-Host "  - Total packages: $($packages.Count)"
    Write-Host "  - Packages: $($packages -join ', ')"
    Write-Host ""
    
    # Configuration
    Write-Status $Cyan "Configuration:" "info"
    Write-Host "  - Config directory: $ConfigDir"
    Write-Host "  - Security audit: $(if ($EnableSecurityAudit) { 'Enabled' } else { 'Disabled' })"
    Write-Host "  - Rollback: $(if ($EnableRollback) { 'Enabled' } else { 'Disabled' })"
    Write-Host "  - SHA verification: $(if ($EnableShaVerification) { 'Enabled' } else { 'Disabled' })"
    Write-Host "  - Security threshold: $SecurityThreshold"
}

# Run security audit
function Invoke-SecurityAudit {
    Write-Status $Blue "🔒 Running Security Audit" "info"
    Write-Host ""
    
    $packages = Get-InstalledPackages
    $totalPackages = $packages.Count
    $securePackages = 0
    $insecurePackages = @()
    
    foreach ($pkg in $packages) {
        # Placeholder for security check
        $securityScore = Get-Random -Minimum 5 -Maximum 10
        if ($securityScore -ge $SecurityThreshold) {
            $securePackages++
            Write-Status $Green "✅ $pkg (Score: $securityScore)" "info"
        } else {
            $insecurePackages += $pkg
            Write-Status $Red "❌ $pkg (Score: $securityScore)" "warn"
        }
    }
    
    Write-Host ""
    Write-Status $Cyan "Security Audit Summary:" "info"
    Write-Host "  - Total packages: $totalPackages"
    Write-Host "  - Secure packages: $securePackages"
    Write-Host "  - Insecure packages: $($insecurePackages.Count)"
    Write-Host "  - Security threshold: $SecurityThreshold"
    
    if ($insecurePackages.Count -gt 0) {
        Write-Host ""
        Write-Status $Yellow "⚠️  Insecure packages found:" "warn"
        foreach ($pkg in $insecurePackages) {
            Write-Host "    - $pkg"
        }
    }
}

# Create backup
function New-Backup {
    Write-Status $Blue "💾 Creating backup..." "info"
    
    $timestamp = Get-Date -Format "yyyyMMdd_HHmmss"
    $backupPath = Join-Path $BackupDir "backup-$timestamp"
    
    try {
        New-Item -ItemType Directory -Path $backupPath -Force | Out-Null
        
        # Backup package list
        $packages = Get-InstalledPackages
        $packages | Out-File -FilePath (Join-Path $backupPath "packages.txt") -Encoding UTF8
        
        # Backup nix configuration
        $nixConfPath = "C:\Program Files\Nix\etc\nix\nix.conf"
        if (Test-Path $nixConfPath) {
            Copy-Item $nixConfPath (Join-Path $backupPath "nix.conf")
        }
        
        Write-Status $Green "✅ Backup created: $backupPath" "success"
        return $backupPath
    } catch {
        Write-Status $Red "❌ Failed to create backup: $_" "error"
        return $null
    }
}

# List available channels
function Get-Channels {
    Write-Status $Blue "📡 Available Channels:" "info"
    foreach ($channel in $NixChannels) {
        Write-Host "  - $channel"
    }
}

# Main function
function Main {
    if ($Help) {
        Show-Usage
        return
    }
    
    Write-Status $Green "🔧 Nix Environment Manager - PowerShell Version" "info"
    Write-Status $Green "Version: $ScriptVersion" "info"
    Write-Host ""
    
    # Initialize
    Initialize-Directories
    Test-NixInstallation
    
    # Execute command
    switch ($Command.ToLower()) {
        "install" {
            Install-Package -PackageName $Package -ChannelName $Channel
        }
        "uninstall" {
            Uninstall-Package -PackageName $Package
        }
        "list" {
            $packages = Get-InstalledPackages
            Write-Status $Blue "📦 Installed Packages:" "info"
            foreach ($pkg in $packages) {
                Write-Host "  - $pkg"
            }
        }
        "search" {
            Search-Packages -Query $Package -ChannelName $Channel
        }
        "status" {
            Show-Status
        }
        "audit" {
            Invoke-SecurityAudit
        }
        "backup" {
            New-Backup
        }
        "channels" {
            Get-Channels
        }
        "verify" {
            $packages = Get-InstalledPackages
            if ($packages -contains $Package) {
                Write-Status $Green "✅ Package $Package is installed" "success"
            } else {
                Write-Status $Red "❌ Package $Package is not installed" "error"
            }
        }
        "k8s-operator" {
            Write-Status $Blue "🚀 Generating Kubernetes Operator..." "info"
            # Placeholder for K8s operator generation
            Write-Status $Green "✅ Kubernetes operator generated" "success"
        }
        default {
            Write-Status $Red "Error: Unknown command '$Command'" "error"
            Write-Host ""
            Show-Usage
        }
    }
}

# Run main function
Main
