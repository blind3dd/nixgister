# 🔐 Secure Configuration Deployment Guide

This guide provides step-by-step instructions for deploying the secure configuration system across different operating systems using Nix.

## 📋 Prerequisites

### 1. Install Nix
Choose the installation method for your operating system:

#### macOS
```bash
# Install Nix
sh <(curl -L https://nixos.org/nix/install)

# Enable flakes (if not already enabled)
mkdir -p ~/.config/nix
echo "experimental-features = nix-command flakes" >> ~/.config/nix/nix.conf
```

#### Linux (Ubuntu/Debian)
```bash
# Install Nix
sh <(curl -L https://nixos.org/nix/install) --daemon

# Enable flakes
sudo mkdir -p /etc/nix
echo "experimental-features = nix-command flakes" | sudo tee -a /etc/nix/nix.conf
```

#### NixOS
Nix is already installed. Just enable flakes:
```bash
# Add to /etc/nix/configuration.nix
nix.settings.experimental-features = [ "nix-command" "flakes" ];
```

#### Windows
```powershell
# Install Nix on Windows (WSL2 or native)
# Download installer from: https://nixos.org/download.html#nix-install-windows

# Or use the automated installer
Invoke-WebRequest -Uri "https://nixos.org/releases/nix/nix-2.13.3/install-nix-2.13.3.exe" -OutFile "nix-installer.exe"
.\nix-installer.exe --daemon

# Enable flakes
New-Item -ItemType Directory -Path "$env:APPDATA\nix" -Force
Add-Content -Path "$env:APPDATA\nix\nix.conf" -Value "experimental-features = nix-command flakes"
```

### 2. Install Required Tools

#### For macOS (nix-darwin)
```bash
# Install nix-darwin
nix-build https://github.com/LnL7/nix-darwin/archive/master.tar.gz -A installer
./result/bin/darwin-installer
```

#### For Home Manager
```bash
# Install Home Manager
nix-channel --add https://github.com/nix-community/home-manager/archive/master.tar.gz home-manager
nix-channel --update
nix-shell '<home-manager>' -A install
```

## 🚀 Step-by-Step Deployment

### Step 1: Clone and Enter the Configuration
```bash
# Navigate to the configuration directory
cd ~/Development/local/gists

# Enter the development shell
nix develop
```

### Step 2: Deploy Based on Your Operating System

#### Option A: macOS (nix-darwin)
```bash
# Deploy system-wide configuration
nix run .#deploy-darwin

# Deploy user configuration
nix run .#deploy-home
```

#### Option B: Linux (Home Manager)
```bash
# Deploy user configuration
nix run .#deploy-home
```

#### Option C: NixOS
```bash
# Deploy system-wide configuration
nix run .#deploy-nixos
```

#### Option D: Windows
```powershell
# Deploy Windows configuration
nix run .#deploy-windows

# Or run the PowerShell script directly
.\windows-deploy.ps1
```

### Step 3: Set Up Git Security Hooks
```bash
# Configure git hooks
nix run .#setup-git-hooks

# Verify hooks are working
git status
git add .
git commit -m "Test commit with YubiKey"
```

### Step 4: Set Up YubiKey (Optional)
```bash
# Run YubiKey setup script
nix run .#yubikey-setup
```

## 🔧 Manual Configuration Steps

### 1. Git Configuration
```bash
# Set up git hooks directory
mkdir -p ~/.git-hooks

# Copy hooks from the repository
cp .git-hooks/* ~/.git-hooks/
chmod +x ~/.git-hooks/*

# Configure git to use hooks
git config --global core.hooksPath ~/.git-hooks
git config --global user.name "usualsuspectx"
git config --global user.email "blind3dd@gmail.com"
```

### 2. Shell Configuration
```bash
# Source the new configuration
source ~/.zshrc

# Verify history settings
echo $HISTSIZE $SAVEHIST $HISTFILE
```

### 3. Vim Configuration
```bash
# Create vim directories
mkdir -p ~/.vim/{backup,swap,undo}
chmod 700 ~/.vim/{backup,swap,undo}

# Test vim configuration
vim --version
```

## 🧪 Testing the Setup

### 1. Test YubiKey Detection
```bash
# Test YubiKey detection
~/.git-hooks/pre-commit
```

### 2. Test Git Hooks
```bash
# Create a test commit
echo "test" > test.txt
git add test.txt
git commit -m "Test commit"
```

### 3. Test Environment Variables
```bash
# Check environment
env | grep -E "(EDITOR|VISUAL|PAGER|HIST|UMASK)"
```

## 🔍 Troubleshooting

### Common Issues

#### 1. YubiKey Not Detected
```bash
# Check if YubiKey is connected
lsusb | grep -i yubikey

# Install YubiKey Manager
nix-env -iA nixpkgs.yubikey-manager

# Test YubiKey
ykman info
```

#### 2. Git Hooks Not Working
```bash
# Check git configuration
git config --get core.hooksPath

# Verify hooks are executable
ls -la ~/.git-hooks/

# Test hooks manually
~/.git-hooks/pre-commit
```

#### 3. Nix Flakes Not Working
```bash
# Enable flakes
mkdir -p ~/.config/nix
echo "experimental-features = nix-command flakes" >> ~/.config/nix/nix.conf

# Restart nix daemon (if needed)
sudo systemctl restart nix-daemon
```

### Debug Commands

```bash
# Check Nix configuration
nix show-config

# Check available packages
nix search nixpkgs yubikey

# Check flake status
nix flake show

# Check system configuration
nixos-option security.pam.u2f
```

## 📁 File Structure

```
~/Development/local/gists/
├── flake.nix              # Main Nix flake configuration
├── home.nix               # Home Manager configuration
├── darwin.nix             # macOS system configuration
├── nixos.nix              # NixOS system configuration
├── shell.nix              # Development shell
├── .git-hooks/            # Git security hooks
│   ├── pre-commit         # YubiKey authentication
│   ├── commit-msg         # Message validation
│   ├── post-commit        # Security logging
│   └── README.md          # Hooks documentation
├── .profile               # Shell environment
├── .zshrc                 # Zsh configuration
├── .vimrc                 # Vim configuration
├── .gitconfig             # Git configuration
└── DEPLOYMENT.md          # This guide
```

## 🔄 Updating the Configuration

### Update from Git
```bash
# Pull latest changes
git pull origin main

# Rebuild configuration
nix run .#deploy-home
```

### Update Nix Packages
```bash
# Update nixpkgs
nix flake update

# Rebuild with new packages
nix run .#deploy-home
```

## 🆘 Emergency Procedures

### Bypass YubiKey Check
```bash
# Emergency commit (bypasses all security checks)
git commit --no-verify -m "Emergency commit"
```

### Reset Configuration
```bash
# Reset to default configuration
git reset --hard HEAD
nix run .#deploy-home
```

### Disable Hooks Temporarily
```bash
# Disable hooks
git config --global core.hooksPath ""

# Re-enable hooks
git config --global core.hooksPath ~/.git-hooks
```

## 📞 Support

If you encounter issues:

1. Check the troubleshooting section above
2. Verify all prerequisites are installed
3. Check the logs in `~/.git-security.log`
4. Test individual components manually
5. Review the Nix configuration files

## 🎯 Next Steps

After successful deployment:

1. **Test YubiKey Authentication**: Ensure your YubiKey works with git commits
2. **Customize Configuration**: Modify the Nix files to match your preferences
3. **Add SSH Keys**: Configure SSH keys for secure access
4. **Set Up GPG**: Configure GPG for email signing and encryption
5. **Backup Configuration**: Commit your configuration to a secure repository

---

**Note**: This configuration provides enterprise-grade security for development environments. Always test in a safe environment before deploying to production systems.
