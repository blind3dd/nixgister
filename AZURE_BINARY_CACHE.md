# Azure Binary Cache Setup Guide

This guide walks you through setting up a private Nix binary cache using an Azure VM, allowing you to share packages between machines and reduce build times.

## 🎯 Overview

This setup creates a secure, private binary cache that:
- Serves Nix packages from your Azure VM
- Uses SSH tunneling for secure access
- Supports multiple architectures
- Integrates with your existing Nix configuration

## 📋 Prerequisites

- Azure VM with Nix installed
- SSH access to the Azure VM
- Local machine with Nix installed
- Network connectivity between machines
- SSH client installed locally:
  - **Unix/macOS/Linux**: Built-in SSH client
  - **Windows**: OpenSSH Client (`winget install OpenSSH.Client`) or WSL

## 🚀 Step-by-Step Setup

### 1. Azure VM Setup

#### Install Nix on Azure VM
```bash
# SSH into your Azure VM
ssh ${AZURE_USER}@${AZURE_HOST}

# Install Nix using the Determinate installer
curl --proto '=https' --tlsv1.2 -sSf -L https://install.determinate.systems/nix | sh -s -- install

# Source Nix environment
. /nix/var/nix/profiles/default/etc/profile.d/nix-daemon.sh
```

#### Install and Configure nix-serve
```bash
# Install nix-serve
nix profile install nixpkgs#nix-serve

# Generate a random port for security (20000-29999 range)
RANDOM_PORT=$((RANDOM % 10000 + 20000))
echo "Using port: $RANDOM_PORT"

# Start nix-serve (bind to localhost for security)
nix-serve --listen 127.0.0.1:${RANDOM_PORT} --verbose &

# Verify it's running
curl http://localhost:${RANDOM_PORT}/nix-cache-info
```

Expected output:
```
StoreDir: /nix/store
WantMassQuery: 1
Priority: 30
```

### 2. Local Machine Setup

#### Install Nix (if not already installed)
```bash
# macOS/Linux
curl --proto '=https' --tlsv1.2 -sSf -L https://install.determinate.systems/nix | sh -s -- install

# Source Nix environment
. /nix/var/nix/profiles/default/etc/profile.d/nix-daemon.sh
```

#### Configure SSH Tunnel
```bash
# Set variables (replace with your actual values)
AZURE_HOST="your-azure-vm-ip"
AZURE_USER="your-username"
CACHE_PORT="your-random-port"

# Create SSH tunnel (run this in background)
ssh -L ${CACHE_PORT}:127.0.0.1:${CACHE_PORT} -N ${AZURE_USER}@${AZURE_HOST} &

# Test the tunnel
curl http://localhost:${CACHE_PORT}/nix-cache-info
```

#### Configure Nix to Use Binary Cache
```bash
# Add binary cache to Nix configuration
echo "substituters = http://localhost:${CACHE_PORT} https://cache.nixos.org
trusted-substituters = http://localhost:${CACHE_PORT}" | sudo tee -a /etc/nix/nix.conf

# Verify configuration
cat /etc/nix/nix.conf | grep -E "(substituters|trusted-substituters)"
```

### 3. Testing the Setup

#### Test Cache Connectivity
```bash
# Test if Nix can access the cache
nix store info --store http://localhost:${CACHE_PORT}

# Install a test package
nix profile install nixpkgs#hello

# Check if package was downloaded from cache
nix profile list | grep hello
```

## 🔧 Advanced Configuration

### Multi-Architecture Support

For optimal performance, consider setting up multiple VMs for different architectures:

#### Architecture-Specific VMs
- **x86_64-linux**: Current Azure VM
- **aarch64-darwin**: ARM64 macOS packages
- **aarch64-linux**: ARM64 Linux packages

#### Multi-Cache Configuration
```bash
# Configure multiple binary caches
echo "substituters = http://localhost:${X86_PORT} http://localhost:${ARM_PORT} https://cache.nixos.org
trusted-substituters = http://localhost:${X86_PORT} http://localhost:${ARM_PORT}" | sudo tee -a /etc/nix/nix.conf
```

### Security Enhancements

#### Firewall Configuration
```bash
# On Azure VM - restrict access to nix-serve
sudo ufw allow from ${TRUSTED_IP} to any port ${CACHE_PORT}
sudo ufw deny ${CACHE_PORT}
```

#### SSH Key Authentication
```bash
# Generate SSH key pair (if not exists)
ssh-keygen -t ed25519 -C "nix-cache-${USER}@${HOSTNAME}"

# Copy public key to Azure VM
ssh-copy-id ${AZURE_USER}@${AZURE_HOST}
```

### Automation Scripts

#### Start Cache Service Script
```bash
#!/bin/bash
# save as: start-nix-cache.sh

set -euo pipefail

# Configuration
AZURE_HOST="${AZURE_HOST:-your-azure-vm-ip}"
AZURE_USER="${AZURE_USER:-your-username}"
CACHE_PORT="${CACHE_PORT:-$((RANDOM % 10000 + 20000))}"  # Random port 20000-29999

# Check if tunnel already exists
if pgrep -f "ssh.*${CACHE_PORT}" > /dev/null; then
    echo "SSH tunnel already running on port ${CACHE_PORT}"
    exit 0
fi

# Start SSH tunnel
echo "Starting SSH tunnel to ${AZURE_USER}@${AZURE_HOST}:${CACHE_PORT}"
ssh -L ${CACHE_PORT}:127.0.0.1:${CACHE_PORT} -N ${AZURE_USER}@${AZURE_HOST} &

# Wait for tunnel to establish
sleep 2

# Test connectivity
if curl -s http://localhost:${CACHE_PORT}/nix-cache-info > /dev/null; then
    echo "✅ Binary cache is accessible at http://localhost:${CACHE_PORT}"
else
    echo "❌ Failed to connect to binary cache"
    exit 1
fi
```

#### Stop Cache Service Script
```bash
#!/bin/bash
# save as: stop-nix-cache.sh

CACHE_PORT="${CACHE_PORT:-$((RANDOM % 10000 + 20000))}"

# Kill SSH tunnel
pkill -f "ssh.*${CACHE_PORT}"

echo "SSH tunnel stopped"
```

## 📊 Monitoring and Maintenance

### Check Cache Status
```bash
# Check if nix-serve is running on Azure VM
ssh ${AZURE_USER}@${AZURE_HOST} "ps aux | grep nix-serve"

# Check SSH tunnel status
ps aux | grep "ssh.*${CACHE_PORT}"

# Test cache connectivity
curl -I http://localhost:${CACHE_PORT}
```

### Cache Statistics
```bash
# Check cache size on Azure VM
ssh ${AZURE_USER}@${AZURE_HOST} "du -sh /nix/store"

# List available packages
ssh ${AZURE_USER}@${AZURE_HOST} "nix profile list"
```

### Garbage Collection
```bash
# Clean up unused packages on Azure VM
ssh ${AZURE_USER}@${AZURE_HOST} "nix store gc"

# Clean up local store
nix store gc
```

## 🚨 Troubleshooting

### Common Issues

#### SSH Tunnel Connection Refused
```bash
# Check if nix-serve is running on Azure VM
ssh ${AZURE_USER}@${AZURE_HOST} "curl http://localhost:${CACHE_PORT}/nix-cache-info"

# Restart nix-serve if needed
ssh ${AZURE_USER}@${AZURE_HOST} "pkill nix-serve; nix-serve --listen 127.0.0.1:${CACHE_PORT} --verbose &"
```

#### Cache Not Being Used
```bash
# Verify Nix configuration
cat /etc/nix/nix.conf | grep substituters

# Test cache manually
nix store info --store http://localhost:${CACHE_PORT}

# Check if package exists in cache
curl http://localhost:${CACHE_PORT}/nix-cache-info
```

#### Architecture Mismatch
```bash
# Check your system architecture
uname -m

# Check Azure VM architecture
ssh ${AZURE_USER}@${AZURE_HOST} "uname -m"

# Note: x86_64 and aarch64 packages are not compatible
```

### Performance Optimization

#### Cache Priority
```bash
# Set higher priority for your cache
echo "substituters = http://localhost:${CACHE_PORT} https://cache.nixos.org
trusted-substituters = http://localhost:${CACHE_PORT}
binary-cache-public-keys = cache.nixos.org-1:6NCHdD59X431o0gWypbMrAURkbJ16ZPMQFGspcDShjY=" | sudo tee -a /etc/nix/nix.conf
```

#### Parallel Downloads
```bash
# Increase parallel downloads
echo "max-jobs = auto
cores = 0" | sudo tee -a /etc/nix/nix.conf
```

## 💰 Cost Considerations

### Azure VM Costs
- **Standard_B1s**: ~$7.30/month (1 vCPU, 1GB RAM)
- **Storage**: ~$3.60/month (30GB Premium SSD)
- **Total**: ~$10.90/month per VM

### Cost Optimization
- Use **Spot Instances** for 60-80% savings
- Consider **Reserved Instances** for 40% savings
- Use **Dev/Test Pricing** if eligible

### Multi-Architecture Costs
- **Single VM**: ~$11/month
- **Dual Architecture**: ~$22/month
- **Full Coverage**: ~$33/month (3 VMs)

## 🔗 Integration with Existing Setup

### Add to setup.sh
```bash
# Add to your existing setup.sh
setup_azure_cache() {
    local azure_host="${1:-}"
    local azure_user="${2:-}"
    local cache_port="${3:-$((RANDOM % 10000 + 20000))}"
    
    if [[ -z "${azure_host}" || -z "${azure_user}" ]]; then
        echo "Usage: setup_azure_cache <azure_host> <azure_user> [cache_port]"
        return 1
    fi
    
    echo "Setting up Azure binary cache..."
    
    # Start SSH tunnel
    ./start-nix-cache.sh "${azure_host}" "${azure_user}" "${cache_port}"
    
    # Configure Nix
    echo "substituters = http://localhost:${cache_port} https://cache.nixos.org
trusted-substituters = http://localhost:${cache_port}" | sudo tee -a /etc/nix/nix.conf
    
    echo "✅ Azure binary cache configured"
}
```

### Environment Variables
```bash
# Add to your shell profile
export AZURE_CACHE_HOST="your-azure-vm-ip"
export AZURE_CACHE_USER="your-username"
export AZURE_CACHE_PORT="$((RANDOM % 10000 + 20000))"
```

## 📚 Additional Resources

- [Nix Binary Cache Documentation](https://nixos.org/manual/nix/stable/package-management/binary-cache-substituter.html)
- [nix-serve GitHub Repository](https://github.com/edolstra/nix-serve)
- [Azure VM Pricing Calculator](https://azure.microsoft.com/en-us/pricing/calculator/)
- [SSH Tunneling Guide](https://www.ssh.com/academy/ssh/tunneling/example)

## 🪟 Windows-Specific Instructions

### PowerShell Scripts

The Windows version uses PowerShell scripts that provide the same functionality as the Unix scripts:

#### Start Cache (Windows)
```powershell
# Basic usage
.\start-nix-cache.ps1

# With custom parameters
.\start-nix-cache.ps1 your-azure-vm-ip your-username 25000

# Using environment variables
$env:AZURE_CACHE_HOST = "your-azure-vm-ip"
$env:AZURE_CACHE_USER = "your-username"
.\start-nix-cache.ps1
```

#### Stop Cache (Windows)
```powershell
# Basic usage
.\stop-nix-cache.ps1

# With custom port
.\stop-nix-cache.ps1 25000
```

### Windows Requirements

1. **SSH Client**: Install OpenSSH Client
   ```powershell
   winget install OpenSSH.Client
   ```

2. **PowerShell**: Ensure PowerShell 5.1+ or PowerShell Core 7+

3. **Execution Policy**: Allow script execution
   ```powershell
   Set-ExecutionPolicy -ExecutionPolicy RemoteSigned -Scope CurrentUser
   ```

### Windows Nix Configuration

The PowerShell scripts automatically configure your Windows Nix installation at:
```
C:\Program Files\Nix\etc\nix\nix.conf
```

## 🎉 Success!

Once configured, your Nix setup will:
- ✅ Use your private Azure cache for compatible packages
- ✅ Fall back to official cache for architecture-specific packages
- ✅ Provide faster package installation
- ✅ Share packages between your machines
- ✅ Maintain security through SSH tunneling
- ✅ Work across all platforms (macOS, Linux, Windows)

Your private Nix binary cache is now ready to use! 🚀
