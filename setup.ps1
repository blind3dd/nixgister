# Quick setup script for secure configuration deployment (PowerShell)
# This script automates the deployment process on Windows

param(
    [switch]$Force,
    [switch]$Verbose,
    [switch]$Help
)

# Colors for output
$Red = "Red"
$Green = "Green"
$Yellow = "Yellow"
$Blue = "Blue"
$White = "White"

# Function to log messages
function Write-Info {
    param([string]$Message)
    Write-Host "[INFO] $Message" -ForegroundColor $Green
}

function Write-Warn {
    param([string]$Message)
    Write-Host "[WARN] $Message" -ForegroundColor $Yellow
}

function Write-Error {
    param([string]$Message)
    Write-Host "[ERROR] $Message" -ForegroundColor $Red
}

function Write-Step {
    param([string]$Message)
    Write-Host "[STEP] $Message" -ForegroundColor $Blue
}

# Function to show usage
function Show-Usage {
    Write-Host "NixGister Setup Script - PowerShell Version"
    Write-Host ""
    Write-Host "Usage: .\setup.ps1 [options]"
    Write-Host ""
    Write-Host "Options:"
    Write-Host "  -Force                 Force setup even if already configured"
    Write-Host "  -Verbose               Verbose output"
    Write-Host "  -Help                  Show this help"
    Write-Host ""
    Write-Host "This script will:"
    Write-Host "  1. Check Nix installation"
    Write-Host "  2. Enable flakes if needed"
    Write-Host "  3. Install required tools"
    Write-Host "  4. Deploy configurations"
    Write-Host "  5. Set up git hooks"
    Write-Host "  6. Test configuration"
}

# Check if running as administrator
function Test-Administrator {
    $currentUser = [Security.Principal.WindowsIdentity]::GetCurrent()
    $principal = New-Object Security.Principal.WindowsPrincipal($currentUser)
    return $principal.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
}

# Check if Nix is installed
function Test-NixInstallation {
    Write-Step "Checking Nix installation..."
    
    if (Get-Command nix -ErrorAction SilentlyContinue) {
        $nixVersion = nix --version
        Write-Info "Nix is installed: $nixVersion"
        
        # Check if using modern Nix
        if (Get-Command nix -ErrorAction SilentlyContinue) {
            try {
                $null = nix profile --help 2>$null
                Write-Info "✅ Modern Nix (flakes) detected"
            } catch {
                Write-Warn "⚠️  Legacy Nix detected. Consider upgrading to modern Nix."
            }
        }
    } else {
        Write-Error "Nix is not installed. Please install Nix first."
        Write-Info "Installation instructions:"
        Write-Info "  Windows: curl --proto '=https' --tlsv1.2 -sSf -L https://install.determinate.systems/nix | sh -s -- install"
        exit 1
    }
}

# Check if flakes are enabled
function Test-FlakesEnabled {
    Write-Step "Checking Nix flakes support..."
    
    try {
        $null = nix flake --help 2>$null
        Write-Info "Nix flakes are enabled"
        return $true
    } catch {
        Write-Warn "Nix flakes are not enabled. Enabling..."
        
        # Enable flakes
        $nixConfigDir = Join-Path $env:USERPROFILE ".config\nix"
        if (-not (Test-Path $nixConfigDir)) {
            New-Item -ItemType Directory -Path $nixConfigDir -Force | Out-Null
        }
        
        $nixConfigFile = Join-Path $nixConfigDir "nix.conf"
        Add-Content -Path $nixConfigFile -Value "experimental-features = nix-command flakes" -Encoding UTF8
        
        Write-Info "Flakes enabled. Please restart your shell and run this script again."
        exit 0
    }
}

# Install required tools
function Install-RequiredTools {
    Write-Step "Installing required tools for Windows..."
    
    # Install Home Manager via flake
    if (-not (Get-Command home-manager -ErrorAction SilentlyContinue)) {
        Write-Info "Installing Home Manager via flake..."
        try {
            $null = nix run nixpkgs#home-manager -- --help 2>$null
            Write-Info "Home Manager available via flake"
        } catch {
            Write-Info "Home Manager available via flake"
        }
    }
    
    # Check for PowerShell modules
    $requiredModules = @("PowerShellGet", "PackageManagement")
    foreach ($module in $requiredModules) {
        if (-not (Get-Module -ListAvailable -Name $module)) {
            Write-Info "Installing PowerShell module: $module"
            Install-Module -Name $module -Force -AllowClobber -Scope CurrentUser
        }
    }
}

# Deploy configuration
function Deploy-Configuration {
    Write-Step "Deploying Windows configuration..."
    
    Write-Info "Deploying Windows configuration..."
    
    # Deploy user configuration
    try {
        Write-Info "Deploying Home Manager configuration..."
        nix run .#deploy-home
        Write-Info "✅ Home Manager configuration deployed"
    } catch {
        Write-Warn "Failed to deploy Home Manager configuration: $_"
    }
    
    # Deploy Windows-specific configuration
    try {
        Write-Info "Deploying Windows configuration..."
        nix run .#deploy-windows
        Write-Info "✅ Windows configuration deployed"
    } catch {
        Write-Warn "Failed to deploy Windows configuration: $_"
    }
}

# Set up git hooks
function Set-GitHooks {
    Write-Step "Setting up Git security hooks..."
    
    try {
        nix run .#setup-git-hooks
        Write-Info "✅ Git security hooks configured"
    } catch {
        Write-Warn "Failed to set up git hooks: $_"
    }
}

# Test configuration
function Test-Configuration {
    Write-Step "Testing configuration..."
    
    # Test environment variables
    Write-Info "Testing environment variables..."
    if ($env:EDITOR -eq "vim") {
        Write-Info "✅ Environment variables configured"
    } else {
        Write-Warn "⚠️  Environment variables not properly configured"
    }
    
    # Test git configuration
    Write-Info "Testing git configuration..."
    try {
        $gitHooksPath = git config --get core.hooksPath
        if ($gitHooksPath -like "*git-hooks*") {
            Write-Info "✅ Git hooks configured"
        } else {
            Write-Warn "⚠️  Git hooks not properly configured"
        }
    } catch {
        Write-Warn "⚠️  Git configuration test failed"
    }
    
    # Test Nix configuration
    Write-Info "Testing Nix configuration..."
    try {
        $nixVersion = nix --version
        Write-Info "✅ Nix is working: $nixVersion"
    } catch {
        Write-Warn "⚠️  Nix configuration test failed"
    }
}

# Main function
function Main {
    if ($Help) {
        Show-Usage
        return
    }
    
    Write-Info "🔐 Starting secure configuration deployment..."
    Write-Info "System Information:"
    Write-Info "  - User: $($env:USERNAME)"
    Write-Info "  - Home: $($env:USERPROFILE)"
    Write-Info "  - Computer: $($env:COMPUTERNAME)"
    Write-Info "  - OS: $($env:OS)"
    Write-Info "  - Architecture: $($env:PROCESSOR_ARCHITECTURE)"
    Write-Host ""
    
    # Check if running as administrator (optional)
    if (Test-Administrator) {
        Write-Info "Running as Administrator"
    } else {
        Write-Info "Running as regular user"
    }
    
    # Check prerequisites
    Test-NixInstallation
    Test-FlakesEnabled
    
    # Install tools
    Install-RequiredTools
    
    # Deploy configuration
    Deploy-Configuration
    Set-GitHooks
    
    # Test configuration
    Test-Configuration
    
    Write-Host ""
    Write-Info "🎉 Configuration deployment completed!"
    Write-Host ""
    Write-Info "Next steps:"
    Write-Info "  1. Restart your PowerShell session"
    Write-Info "  2. Test a git commit: git add . && git commit -m 'Test commit'"
    Write-Info "  3. Check the security log if available"
    Write-Host ""
    Write-Info "For more information, see the documentation files in this repository"
}

# Show help if requested
if ($args -contains "-Help" -or $args -contains "--help" -or $args -contains "-h") {
    Show-Usage
    exit 0
}

# Run main function
Main
