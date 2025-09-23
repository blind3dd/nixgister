# Stop Nix Binary Cache SSH Tunnel (Windows PowerShell)
# Usage: .\stop-nix-cache.ps1 [cache_port]

param(
    [string]$CachePort = $env:AZURE_CACHE_PORT
)

# Generate random port if not provided (for consistency)
if (-not $CachePort) {
    $CachePort = Get-Random -Minimum 20000 -Maximum 29999
}

# Colors for output
$Red = "Red"
$Green = "Green"
$Yellow = "Yellow"
$Blue = "Blue"
$NC = "White"

# Function to print colored output
function Write-Status {
    param(
        [string]$Color,
        [string]$Message
    )
    Write-Host $Message -ForegroundColor $Color
}

# Function to show usage
function Show-Usage {
    Write-Host "Usage: .\stop-nix-cache.ps1 [cache_port]"
    Write-Host ""
    Write-Host "Arguments:"
    Write-Host "  cache_port  - Port for the binary cache (default: random 20000-29999)"
    Write-Host ""
    Write-Host "Environment variables:"
    Write-Host "  AZURE_CACHE_PORT - Default cache port"
    Write-Host ""
    Write-Host "Examples:"
    Write-Host "  .\stop-nix-cache.ps1"
    Write-Host "  `$env:AZURE_CACHE_PORT='25000'; .\stop-nix-cache.ps1"
}

Write-Status $Blue "🛑 Stopping Nix Binary Cache SSH Tunnel"
Write-Host "Port: $CachePort"
Write-Host ""

# Kill SSH tunnel processes
Write-Status $Blue "Stopping SSH tunnel..."
try {
    # Find and kill SSH processes with the specific port
    $sshProcesses = Get-Process -Name "ssh" -ErrorAction SilentlyContinue | Where-Object {
        $_.CommandLine -like "*$CachePort*" -or $_.CommandLine -like "*127.0.0.1*"
    }
    
    if ($sshProcesses) {
        $sshProcesses | Stop-Process -Force
        Write-Status $Green "✅ SSH tunnel stopped"
    } else {
        Write-Status $Yellow "⚠️  No SSH tunnel processes found for port $CachePort"
    }
} catch {
    Write-Status $Yellow "⚠️  Could not stop SSH tunnel: $_"
}

# Remove cache configuration from nix.conf
Write-Status $Blue "Removing cache configuration from Nix..."
$nixConfPath = "C:\Program Files\Nix\etc\nix\nix.conf"

if (Test-Path $nixConfPath) {
    try {
        $config = Get-Content $nixConfPath
        $updatedConfig = $config | Where-Object { 
            $_ -notmatch "substituters.*localhost" -and 
            $_ -notmatch "trusted-substituters.*localhost" 
        }
        
        if ($updatedConfig.Count -ne $config.Count) {
            $updatedConfig | Set-Content $nixConfPath -Encoding UTF8
            Write-Status $Green "✅ Cache configuration removed from nix.conf"
        } else {
            Write-Status $Yellow "⚠️  No cache configuration found in nix.conf"
        }
    } catch {
        Write-Status $Red "❌ Failed to update nix.conf: $_"
    }
} else {
    Write-Status $Yellow "⚠️  nix.conf not found at $nixConfPath"
}

Write-Host ""
Write-Status $Green "🎉 Azure Binary Cache stopped!"
Write-Host ""
Write-Host "Summary:"
Write-Host "  - SSH tunnel: Stopped"
Write-Host "  - Cache configuration: Removed"
Write-Host "  - Port: $CachePort"
Write-Host ""
Write-Host "To start the cache again, run: .\start-nix-cache.ps1"
Write-Host ""
