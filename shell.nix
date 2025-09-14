{ pkgs ? import <nixpkgs> {} }:

pkgs.mkShell {
  buildInputs = with pkgs; [
    # Git and version control
    git
    gitAndTools.gh
    gitAndTools.git-lfs
    
    # YubiKey tools
    yubikey-manager
    yubikey-personalization
    yubico-piv-tool
    
    # Security tools
    gnupg
    pass
    age
    sops
    
    # Shell and terminal
    zsh
    bash
    vim
    neovim
    
    # System utilities
    coreutils
    findutils
    gnumake
    curl
    wget
    jq
    yq-go
    
    # Development tools
    nodejs
    python3
    rustc
    cargo
    
    # Nix tools
    nixpkgs-fmt
    nix-tree
    nix-diff
  ];
  
  shellHook = ''
    echo "🔐 Secure Development Environment Loaded"
    echo "Available tools:"
    echo "  - Git with YubiKey hooks"
    echo "  - YubiKey Manager (ykman)"
    echo "  - GPG and security tools"
    echo "  - Development languages and tools"
    echo ""
    echo "To deploy configurations:"
    echo "  nix run .#deploy-home  # Deploy home-manager config"
    echo "  nix run .#deploy-darwin # Deploy macOS system config"
    echo "  nix run .#deploy-nixos  # Deploy NixOS system config"
    echo ""
    
    # Set up environment
    export EDITOR=vim
    export VISUAL=vim
    export PAGER=less
    
    # YubiKey detection
    if command -v ykman &> /dev/null; then
      if ykman info &> /dev/null; then
        echo "✅ YubiKey detected and ready"
      else
        echo "⚠️  YubiKey detected but may need authentication"
      fi
    else
      echo "ℹ️  YubiKey Manager not available (install yubikey-manager)"
    fi
  '';
}
