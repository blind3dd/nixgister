# NixGister - Cross-Platform Nix Configuration

A comprehensive Nix configuration repository for setting up development environments across macOS, Linux, and Windows platforms.

## 🚀 Quick Start

### Prerequisites
- [Nix](https://nixos.org/download.html) installed on your system
- Git configured with your credentials

### Installation

1. **Clone the repository:**
   ```bash
   git clone https://github.com/blind3dd/nixgister.git
   cd nixgister
   ```

2. **Run the setup script for your platform:**
   ```bash
   # macOS/Linux
   ./setup.sh
   
   # Windows (PowerShell)
   .\windows-deploy.ps1
   ```

## 📋 What This Repository Provides

### Core Components
- **Nix Flake Configuration** - Reproducible development environments
- **Home Manager Integration** - User environment management
- **Cross-Platform Support** - macOS, Linux, and Windows configurations
- **YubiKey Integration** - GPG commit signing setup
- **Development Tools** - Shell, editor, and Git configurations

### Platform-Specific Configurations

#### 🍎 macOS (Darwin)
- **File:** `darwin.nix`
- **Features:** Homebrew integration, macOS-specific tools
- **Usage:** `nix run nix-darwin switch --flake .#your-hostname`

#### 🐧 Linux (NixOS)
- **File:** `nixos.nix`
- **Features:** System-wide configuration, services, hardware
- **Usage:** `sudo nixos-rebuild switch --flake .#your-hostname`

#### 🪟 Windows
- **File:** `windows.nix`
- **Features:** WSL2 integration, Windows-specific tools
- **Usage:** `nix run nixpkgs#home-manager switch --flake .#your-username`

## 🔧 Configuration Files

### Nix Configuration
- `flake.nix` - Main flake configuration
- `flake.lock` - Dependency lock file
- `home.nix` - Home Manager configuration
- `shell.nix` - Development shell environment

### Platform Configurations
- `darwin.nix` - macOS system configuration
- `nixos.nix` - Linux system configuration  
- `windows.nix` - Windows development environment

### Setup Scripts
- `setup.sh` / `setup.ps1` - Cross-platform setup script
- `windows-deploy.ps1` - Windows PowerShell deployment
- `nix-installer.sh` / `nix-installer.ps1` - Nix package installer
- `nix-environment-manager.sh` / `nix-environment-manager.ps1` - Package management
- `generate-home-config.sh` / `generate-home-config.ps1` - Dynamic home config generator
- `start-nix-cache.sh` / `start-nix-cache.ps1` - Start Azure binary cache
- `stop-nix-cache.sh` / `stop-nix-cache.ps1` - Stop Azure binary cache
- `yubikey-commit-signing.sh` / `yubikey-commit-signing.ps1` - YubiKey setup

## 🔐 YubiKey Commit Signing

This repository includes comprehensive YubiKey setup for secure Git commit signing.

### Setup Instructions

#### Windows
```powershell
# Run the PowerShell script
.\yubikey-commit-signing.ps1
```

#### macOS/Linux
```bash
# Run the shell script
./yubikey-commit-signing.sh
```

### What It Does
- Generates GPG keys on your YubiKey hardware
- Configures Git for commit signing
- Sets up verification and testing
- Exports public keys for GitHub/GitLab
- Creates backup information

### Post-Setup
1. Add your public key to GitHub: [Settings → SSH and GPG keys](https://github.com/settings/keys)
2. Enable "Vigilant mode" to see all commit signatures
3. Test with: `git commit -S -m "Test signed commit"`

## 🛠️ Development Environment

### Shell Configuration
- **Zsh** with Oh My Zsh and custom plugins
- **PowerShell** profile for Windows development
- **Bash** compatibility and aliases

### Editor Configuration
- **Vim/Neovim** with modern plugins and settings
- **VS Code** integration (when available)
- Syntax highlighting and formatting

### Git Configuration
- Commit signing with YubiKey
- Useful aliases and hooks
- Cross-platform compatibility

## 📁 File Structure

```
nixgister/
├── README.md                    # This file
├── flake.nix                   # Main Nix flake
├── flake.lock                  # Dependency lock
├── home.nix                    # Home Manager config
├── darwin.nix                  # macOS configuration
├── nixos.nix                   # Linux configuration
├── windows.nix                 # Windows configuration
├── shell.nix                   # Development shell
├── setup.sh                    # Unix setup script
├── windows-deploy.ps1          # Windows deployment
├── nix-installer.sh            # Nix installer
├── start-nix-cache.sh          # Start Azure binary cache tunnel
├── stop-nix-cache.sh           # Stop Azure binary cache tunnel
├── yubikey-commit-signing.ps1  # Windows YubiKey setup
├── yubikey-commit-signing.sh   # Unix YubiKey setup
├── YUBIKEY_COMMIT_SIGNING.md   # YubiKey documentation
├── AZURE_BINARY_CACHE.md       # Azure binary cache setup guide
├── DEPLOYMENT.md               # Deployment guide
├── DYNAMIC_CONFIG.md           # Dynamic config docs
├── .gitconfig                  # Git configuration
├── .profile                    # Shell profile
├── .zshrc                      # Zsh configuration
└── .vimrc                      # Vim configuration
```

## 🚀 Usage Examples

### Setting Up a New Machine

1. **Install Nix:**
   ```bash
   curl --proto '=https' --tlsv1.2 -sSf -L https://install.determinate.systems/nix | sh -s -- install
   ```

2. **Clone and Setup:**
   ```bash
   git clone https://github.com/blind3dd/nixgister.git
   cd nixgister
   ./setup.sh  # or .\windows-deploy.ps1 on Windows
   ```

3. **Activate Configuration:**
   ```bash
   # For Home Manager
   home-manager switch --flake .#your-username
   
   # For NixOS
   sudo nixos-rebuild switch --flake .#your-hostname
   ```

### Development Shell
```bash
# Enter development environment
nix develop

# Or use direnv (if configured)
direnv allow
```

### YubiKey Setup
```bash
# Windows
.\yubikey-commit-signing.ps1

# Unix/macOS
./yubikey-commit-signing.sh
```

## 🔧 Customization

### Adding New Packages
Edit the appropriate configuration file:
- `home.nix` for user packages
- `darwin.nix` for macOS system packages
- `nixos.nix` for Linux system packages
- `windows.nix` for Windows development tools

### Modifying Shell Configuration
- Edit `.zshrc` for Zsh settings
- Edit `.profile` for general shell settings
- Edit `shell.nix` for Nix development environment

### Git Configuration
- Edit `.gitconfig` for Git settings
- Modify YubiKey scripts for different key configurations

## 📚 Documentation

- [DEPLOYMENT.md](DEPLOYMENT.md) - Detailed deployment instructions
- [DYNAMIC_CONFIG.md](DYNAMIC_CONFIG.md) - Dynamic configuration guide
- [YUBIKEY_COMMIT_SIGNING.md](YUBIKEY_COMMIT_SIGNING.md) - YubiKey setup guide
- [AZURE_BINARY_CACHE.md](AZURE_BINARY_CACHE.md) - Azure VM binary cache setup guide

## 🤝 Contributing

1. Fork the repository
2. Create a feature branch: `git checkout -b feature-name`
3. Make your changes
4. Commit with YubiKey signing: `git commit -S -m "Add feature"`
5. Push to your fork: `git push origin feature-name`
6. Create a Pull Request

## 📄 License

This project is licensed under the MIT License - see the LICENSE file for details.

## 🆘 Troubleshooting

### Common Issues

**Nix not found:**
```bash
# Install Nix first
curl --proto '=https' --tlsv1.2 -sSf -L https://install.determinate.systems/nix | sh -s -- install
```

**YubiKey not detected:**
- Ensure YubiKey is inserted and unlocked
- Install YubiKey Manager: `ykman --version`
- Check USB connection and drivers

**Git signing fails:**
- Verify YubiKey is connected
- Check GPG configuration: `gpg --list-secret-keys`
- Ensure pinentry is configured correctly

**Flake build fails:**
- Update flake lock: `nix flake update`
- Check system compatibility
- Review error messages for missing dependencies

### Getting Help

- Check the documentation files in this repository
- Review Nix documentation: [nixos.org/manual](https://nixos.org/manual/)
- YubiKey documentation: [developers.yubico.com](https://developers.yubico.com/)

## 🚀 Azure Binary Cache

This repository includes Azure VM binary cache integration for faster package installations.

### Quick Start
```bash
# Start Azure binary cache
nix run .#start-azure-cache

# Stop Azure binary cache  
nix run .#stop-azure-cache

# Generate home configuration
nix run .#generate-home-config

# Manage packages
nix run .#nix-environment-manager install firefox

# Install packages
nix run .#nix-installer firefox

# Setup everything
nix run .#setup
```

### Manual Usage

#### Unix/macOS/Linux
```bash
# Start cache with custom settings
./start-nix-cache.sh your-azure-vm-ip your-username

# Stop cache
./stop-nix-cache.sh
```

#### Windows
```powershell
# Start cache with custom settings
.\start-nix-cache.ps1 your-azure-vm-ip your-username

# Stop cache
.\stop-nix-cache.ps1
```

For detailed setup instructions, see [AZURE_BINARY_CACHE.md](AZURE_BINARY_CACHE.md).

## 🔗 Links

- [Nix Documentation](https://nixos.org/manual/)
- [Home Manager](https://nix-community.github.io/home-manager/)
- [YubiKey Developer Guide](https://developers.yubico.com/)
- [GitHub GPG Keys](https://github.com/settings/keys)
- [Azure Binary Cache Setup](AZURE_BINARY_CACHE.md)

---

**Happy coding with Nix! 🦾**
