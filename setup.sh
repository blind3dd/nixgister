#!/bin/bash
# Quick setup script for secure configuration deployment
# This script automates the deployment process

set -e

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

# Function to log messages
log_info() {
    echo -e "${GREEN}[INFO]${NC} $1"
}

log_warn() {
    echo -e "${YELLOW}[WARN]${NC} $1"
}

log_error() {
    echo -e "${RED}[ERROR]${NC} $1"
}

log_step() {
    echo -e "${BLUE}[STEP]${NC} $1"
}

# Detect operating system
detect_os() {
    if [[ "$OSTYPE" == "darwin"* ]]; then
        echo "macos"
    elif [[ "$OSTYPE" == "linux-gnu"* ]]; then
        echo "linux"
    elif [[ "$OSTYPE" == "msys" ]] || [[ "$OSTYPE" == "cygwin" ]] || [[ -n "$WINDIR" ]]; then
        echo "windows"
    else
        echo "unknown"
    fi
}

# Check if Nix is installed
check_nix() {
    log_step "Checking Nix installation..."
    
    if command -v nix &> /dev/null; then
        log_info "Nix is installed: $(nix --version)"
        
        # Check if using Determinate Nix installer
        if command -v nix profile &> /dev/null; then
            log_info "✅ Modern Nix (flakes) detected"
        else
            log_warn "⚠️  Legacy Nix detected. Consider upgrading to modern Nix."
        fi
    else
        log_error "Nix is not installed. Please install Nix first."
        log_info "Installation instructions:"
        log_info "  macOS: curl --proto '=https' --tlsv1.2 -sSf -L https://install.determinate.systems/nix | sh -s -- install"
        log_info "  Linux: curl --proto '=https' --tlsv1.2 -sSf -L https://install.determinate.systems/nix | sh -s -- install linux"
        exit 1
    fi
}

# Check if flakes are enabled
check_flakes() {
    log_step "Checking Nix flakes support..."
    
    if nix flake --help &> /dev/null; then
        log_info "Nix flakes are enabled"
    else
        log_warn "Nix flakes are not enabled. Enabling..."
        
        # Enable flakes
        mkdir -p ~/.config/nix
        echo "experimental-features = nix-command flakes" >> ~/.config/nix/nix.conf
        
        log_info "Flakes enabled. Please restart your shell and run this script again."
        exit 0
    fi
}

# Install required tools
install_tools() {
    local os=$(detect_os)
    
    log_step "Installing required tools for $os..."
    
    case $os in
        "macos")
            # Install nix-darwin if not present
            if ! command -v darwin-rebuild &> /dev/null; then
                log_info "Installing nix-darwin..."
                nix run nixpkgs#nix-darwin -- --help &> /dev/null || {
                    log_info "Installing nix-darwin via flake..."
                    nix run nixpkgs#nix-darwin -- switch --flake github:LnL7/nix-darwin#default
                }
            fi
            
            # Install Home Manager via flake
            if ! command -v home-manager &> /dev/null; then
                log_info "Installing Home Manager via flake..."
                nix run nixpkgs#home-manager -- --help &> /dev/null || {
                    log_info "Home Manager available via flake"
                }
            fi
            ;;
        "linux")
            # Install Home Manager via flake
            if ! command -v home-manager &> /dev/null; then
                log_info "Installing Home Manager via flake..."
                nix run nixpkgs#home-manager -- --help &> /dev/null || {
                    log_info "Home Manager available via flake"
                }
            fi
            ;;
        "windows")
            log_info "Windows detected. Using PowerShell deployment script..."
            if command -v powershell.exe &> /dev/null; then
                powershell.exe -ExecutionPolicy Bypass -File ./windows-deploy.ps1
            else
                log_error "PowerShell not found. Please install PowerShell and try again."
                exit 1
            fi
            ;;
    esac
}

# Deploy configuration
deploy_config() {
    local os=$(detect_os)
    
    log_step "Deploying configuration for $os..."
    
    case $os in
        "macos")
            log_info "Deploying macOS configuration..."
            
            # Deploy system configuration
            if command -v darwin-rebuild &> /dev/null; then
                nix run .#deploy-darwin
            else
                log_warn "nix-darwin not available, skipping system configuration"
            fi
            
            # Deploy user configuration
            nix run .#deploy-home
            ;;
        "linux")
            log_info "Deploying Linux configuration..."
            nix run .#deploy-home
            ;;
        "nixos")
            log_info "Deploying NixOS configuration..."
            nix run .#deploy-nixos
            ;;
        "windows")
            log_info "Deploying Windows configuration..."
            nix run .#deploy-windows
            ;;
    esac
}

# Set up git hooks
setup_git_hooks() {
    log_step "Setting up Git security hooks..."
    nix run .#setup-git-hooks
}

# Test configuration
test_config() {
    log_step "Testing configuration..."
    
    # Test YubiKey detection
    log_info "Testing YubiKey detection..."
    if ~/.git-hooks/pre-commit; then
        log_info "✅ YubiKey detection working"
    else
        log_warn "⚠️  YubiKey detection failed (this is expected if no YubiKey is connected)"
    fi
    
    # Test environment variables
    log_info "Testing environment variables..."
    if env | grep -q "EDITOR=vim"; then
        log_info "✅ Environment variables configured"
    else
        log_warn "⚠️  Environment variables not properly configured"
    fi
    
    # Test git configuration
    log_info "Testing git configuration..."
    if git config --get core.hooksPath | grep -q ".git-hooks"; then
        log_info "✅ Git hooks configured"
    else
        log_warn "⚠️  Git hooks not properly configured"
    fi
}

# Main function
main() {
    log_info "🔐 Starting secure configuration deployment..."
    log_info "System Information:"
    log_info "  - User: $(whoami)"
    log_info "  - Home: $HOME"
    log_info "  - Hostname: $(hostname)"
    log_info "  - Shell: $SHELL"
    log_info "  - OS: $(uname -s)"
    log_info "  - Architecture: $(uname -m)"
    echo ""
    
    # Check prerequisites
    check_nix
    check_flakes
    install_tools
    
    # Deploy configuration
    deploy_config
    setup_git_hooks
    
    # Test configuration
    test_config
    
    echo ""
    log_info "🎉 Configuration deployment completed!"
    echo ""
    log_info "Next steps:"
    log_info "  1. Insert your YubiKey"
    log_info "  2. Test a git commit: git add . && git commit -m 'Test commit'"
    log_info "  3. Check the security log: cat $HOME/.git-security.log"
    echo ""
    log_info "For more information, see DEPLOYMENT.md"
}

# Run main function
main "$@"
