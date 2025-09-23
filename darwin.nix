{ config, pkgs, lib, ... }:

{
  # macOS system configuration using nix-darwin
  
  # Basic configuration - dynamically detect system
  system.stateVersion = 4;
  
  # Dynamic system detection
  hostname = builtins.getEnv "HOSTNAME";
  currentSystem = builtins.currentSystem;
  
  # User configuration - dynamically detect user
  users.users.${builtins.getEnv "USER"} = {
    name = builtins.getEnv "USER";
    home = builtins.getEnv "HOME";
    shell = pkgs.zsh;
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
    
    # YubiKey tools
    yubikey-manager
    yubikey-personalization
    yubico-piv-tool
    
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
    shells = with pkgs; [ zsh bash ];
    loginShell = pkgs.zsh;
  };

  # Security settings
  security = {
    # Disable core dumps
    pam.enableSSHAgentAuth = true;
  };

  # System services
  services = {
    # YubiKey PAM module
    yubikey-agent = {
      enable = true;
    };
  };

  # Launchd services
  launchd.user.agents = {
    # YubiKey monitoring service
    yubikey-monitor = {
      serviceConfig = {
        ProgramArguments = [ "${pkgs.yubikey-manager}/bin/ykman" "info" ];
        StartInterval = 60;
        RunAtLoad = true;
      };
    };
  };

  # System defaults (macOS specific)
  system.defaults = {
    # Security settings
    loginwindow = {
      GuestEnabled = false;
      SHOWFULLNAME = true;
    };
    
    # Finder settings
    finder = {
      AppleShowAllExtensions = true;
      ShowPathbar = true;
      ShowStatusBar = true;
    };
    
    # Dock settings
    dock = {
      autohide = true;
      showhidden = true;
    };
    
    # System preferences
    NSGlobalDomain = {
      AppleShowAllExtensions = true;
      AppleShowScrollBars = "Always";
      NSTableViewDefaultSizeMode = 1;
    };
  };

  # Homebrew integration
  homebrew = {
    enable = true;
    casks = [
      "yubico-authenticator"
      "yubico-yubikey-manager"
    ];
  };

  # Nix configuration
  nix = {
    package = pkgs.nix;
    settings = {
      auto-optimise-store = true;
      experimental-features = [ "nix-command" "flakes" ];
      # Azure binary cache configuration (will be set by start-nix-cache.sh)
      # substituters = [ "https://cache.nixos.org" ];
      # trusted-substituters = [ ];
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
      mkdir -p $HOME/.git-hooks
      mkdir -p $HOME/.vim/backup
      mkdir -p $HOME/.vim/swap
      mkdir -p $HOME/.vim/undo
      
      # Set secure permissions
      chmod 700 $HOME/.git-hooks
      chmod 700 $HOME/.vim/backup
      chmod 700 $HOME/.vim/swap
      chmod 700 $HOME/.vim/undo
      
      # Set up git hooks if they exist
      if [ -f $HOME/Development/local/nixgister/.git-hooks/pre-commit ]; then
        cp $HOME/Development/local/nixgister/.git-hooks/* $HOME/.git-hooks/
        chmod +x $HOME/.git-hooks/*
      fi
    '';
  };
}
