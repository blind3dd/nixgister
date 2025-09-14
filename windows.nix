{ config, pkgs, lib, ... }:

{
  # Windows configuration using Nix on Windows (WSL2 or native)
  
  # Basic configuration
  system.stateVersion = "23.11";
  
  # User configuration - dynamically detect user
  users.users.${builtins.getEnv "USER"} = {
    isNormalUser = true;
    extraGroups = [ "wheel" "docker" ];
    shell = pkgs.bash;
  };

  # System packages
  environment.systemPackages = with pkgs; [
    # Core system tools
    git
    vim
    curl
    wget
    jq
    yq-go
    
    # Security tools
    gnupg
    pass
    age
    sops
    
    # Development tools
    nodejs
    python3
    rustc
    cargo
    
    # Nix tools
    nixpkgs-fmt
    nix-tree
    nix-diff
    
    # Windows-specific tools
    powershell
    windows.winutils
    
    # System utilities
    htop
    tree
    ripgrep
    fd
    bat
  ];

  # System environment
  environment = {
    # Set secure umask system-wide
    variables = {
      UMASK = "022";
      EDITOR = "vim";
      VISUAL = "vim";
      PAGER = "less";
    };
    
    # Shell configuration
    shells = with pkgs; [ bash powershell ];
    loginShell = pkgs.bash;
  };

  # Security settings
  security = {
    # Disable core dumps
    limits = {
      "*" = {
        core = 0;
      };
    };
  };

  # System services
  services = {
    # SSH service (if available on Windows)
    openssh = {
      enable = true;
      settings = {
        PermitRootLogin = "no";
        PasswordAuthentication = false;
        PubkeyAuthentication = true;
        X11Forwarding = false;
      };
    };
  };

  # Nix configuration
  nix = {
    package = pkgs.nix;
    settings = {
      auto-optimise-store = true;
      experimental-features = [ "nix-command" "flakes" ];
    };
    gc = {
      automatic = true;
      options = "--delete-older-than 30d";
    };
  };

  # System activation scripts
  system.activationScripts = {
    # Set up secure file permissions
    securePermissions = ''
      # Set secure umask
      umask 022
      
      # Create secure directories
      mkdir -p /home/usualsuspectx/.git-hooks
      mkdir -p /home/usualsuspectx/.vim/backup
      mkdir -p /home/usualsuspectx/.vim/swap
      mkdir -p /home/usualsuspectx/.vim/undo
      
      # Set secure permissions
      chmod 700 /home/usualsuspectx/.git-hooks
      chmod 700 /home/usualsuspectx/.vim/backup
      chmod 700 /home/usualsuspectx/.vim/swap
      chmod 700 /home/usualsuspectx/.vim/undo
      
      # Set up git hooks if they exist
      if [ -f /home/usualsuspectx/Development/local/gists/.git-hooks/pre-commit ]; then
        cp /home/usualsuspectx/Development/local/gists/.git-hooks/* /home/usualsuspectx/.git-hooks/
        chmod +x /home/usualsuspectx/.git-hooks/*
      fi
    '';
  };
}
