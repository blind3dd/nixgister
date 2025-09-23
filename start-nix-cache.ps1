# Start Nix Binary Cache SSH Tunnel (Windows PowerShell)
# Usage: .\start-nix-cache.ps1 [azure_host] [azure_user] [cache_port]

param(
    [string]$AzureHost = $env:AZURE_CACHE_HOST,
    [string]$AzureUser = $env:AZURE_CACHE_USER,
    [string]$CachePort = $env:AZURE_CACHE_PORT
)

# Generate random port if not provided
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
    Write-Host "Usage: .\start-nix-cache.ps1 [azure_host] [azure_user] [cache_port]"
    Write-Host ""
    Write-Host "Arguments:"
    Write-Host "  azure_host  - IP address or hostname of your Azure VM"
    Write-Host "  azure_user  - Username for SSH connection"
    Write-Host "  cache_port  - Port for the binary cache (default: random 20000-29999)"
    Write-Host ""
    Write-Host "Environment variables:"
    Write-Host "  AZURE_CACHE_HOST - Default Azure VM host"
    Write-Host "  AZURE_CACHE_USER - Default SSH username"
    Write-Host "  AZURE_CACHE_PORT - Default cache port"
    Write-Host ""
    Write-Host "Examples:"
    Write-Host "  .\start-nix-cache.ps1 your-azure-vm-ip your-username"
    Write-Host "  `$env:AZURE_CACHE_HOST='your-azure-vm-ip'; .\start-nix-cache.ps1"
}

# Check if required parameters are provided
if (-not $AzureHost -or -not $AzureUser) {
    Write-Status $Red "Error: Missing required parameters"
    Write-Host ""
    Show-Usage
    exit 1
}

Write-Status $Blue "🚀 Starting Nix Binary Cache SSH Tunnel"
Write-Host "Host: $AzureHost"
Write-Host "User: $AzureUser"
Write-Host "Port: $CachePort"
Write-Host ""

# Check if SSH is available
if (-not (Get-Command ssh -ErrorAction SilentlyContinue)) {
    Write-Status $Red "Error: SSH not found. Please install OpenSSH or use WSL."
    Write-Host "Installation options:"
    Write-Host "  1. Install OpenSSH: winget install OpenSSH.Client"
    Write-Host "  2. Use WSL: wsl --install"
    exit 1
}

# Check if Azure VM is reachable
Write-Status $Blue "Testing connection to Azure VM..."
try {
    $testResult = ssh -o ConnectTimeout=10 -o BatchMode=yes $AzureUser@$AzureHost "echo 'Connection successful'" 2>$null
    if ($LASTEXITCODE -eq 0) {
        Write-Status $Green "✅ Connection to Azure VM successful"
    } else {
        Write-Status $Yellow "⚠️  Connection test failed, but continuing..."
    }
} catch {
    Write-Status $Yellow "⚠️  Could not test connection, but continuing..."
}

# Start nix-serve on Azure VM
Write-Status $Blue "Starting nix-serve on Azure VM..."
$startCommand = @"
pkill -f 'nix-serve.psgi' 2>/dev/null || true
sleep 2
nix-serve --listen 127.0.0.1:$CachePort --verbose &
echo "nix-serve started on port $CachePort"
"@

try {
    ssh $AzureUser@$AzureHost $startCommand
    if ($LASTEXITCODE -eq 0) {
        Write-Status $Green "✅ nix-serve started on Azure VM"
    } else {
        Write-Status $Red "❌ Failed to start nix-serve on Azure VM"
        exit 1
    }
} catch {
    Write-Status $Red "❌ Failed to connect to Azure VM: $_"
    exit 1
}

# Start SSH tunnel
Write-Status $Blue "Starting SSH tunnel..."
$tunnelCommand = "ssh -L ${CachePort}:127.0.0.1:${CachePort} -N $AzureUser@$AzureHost"

try {
    # Start tunnel in background
    Start-Process -FilePath "ssh" -ArgumentList "-L", "${CachePort}:127.0.0.1:${CachePort}", "-N", "$AzureUser@$AzureHost" -WindowStyle Hidden
    Start-Sleep -Seconds 3
    
    # Test tunnel
    $testUrl = "http://localhost:$CachePort/nix-cache-info"
    try {
        $response = Invoke-WebRequest -Uri $testUrl -TimeoutSec 10 -UseBasicParsing
        if ($response.StatusCode -eq 200) {
            Write-Status $Green "✅ SSH tunnel established and cache is accessible"
        } else {
            Write-Status $Yellow "⚠️  Tunnel established but cache test failed"
        }
    } catch {
        Write-Status $Yellow "⚠️  Tunnel established but cache test failed: $_"
    }
} catch {
    Write-Status $Red "❌ Failed to start SSH tunnel: $_"
    exit 1
}

# Configure local Nix to use the cache
Write-Status $Blue "Configuring local Nix to use Azure cache..."

$nixConfPath = "C:\Program Files\Nix\etc\nix\nix.conf"
$nixConfDir = Split-Path $nixConfPath -Parent

# Create nix.conf directory if it doesn't exist
if (-not (Test-Path $nixConfDir)) {
    New-Item -ItemType Directory -Path $nixConfDir -Force | Out-Null
}

# Read existing nix.conf
$existingConfig = @()
if (Test-Path $nixConfPath) {
    $existingConfig = Get-Content $nixConfPath
}

# Remove existing Azure cache entries
$existingConfig = $existingConfig | Where-Object { 
    $_ -notmatch "substituters.*localhost" -and 
    $_ -notmatch "trusted-substituters.*localhost" 
}

# Add new cache configuration
$newConfig = $existingConfig + @(
    "substituters = http://localhost:$CachePort https://cache.nixos.org",
    "trusted-substituters = http://localhost:$CachePort"
)

# Write updated configuration
try {
    $newConfig | Set-Content $nixConfPath -Encoding UTF8
    Write-Status $Green "✅ Nix configuration updated"
} catch {
    Write-Status $Red "❌ Failed to update Nix configuration: $_"
    Write-Host "Please manually add the following to your nix.conf:"
    Write-Host "substituters = http://localhost:$CachePort https://cache.nixos.org"
    Write-Host "trusted-substituters = http://localhost:$CachePort"
}

Write-Host ""
Write-Status $Green "🎉 Azure Binary Cache is now running!"
Write-Host ""
Write-Host "Cache Information:"
Write-Host "  - Local URL: http://localhost:$CachePort"
Write-Host "  - Azure VM: $AzureUser@$AzureHost"
Write-Host "  - SSH Tunnel: Active"
Write-Host ""
Write-Host "To stop the cache, run: .\stop-nix-cache.ps1 $CachePort"
Write-Host ""
Write-Host "Test the cache:"
Write-Host "  curl http://localhost:$CachePort/nix-cache-info"
Write-Host ""
