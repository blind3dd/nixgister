{ config, pkgs, lib, ... }:

{
  # NixOS system configuration for secure development environment
  
  # Basic configuration
  system.stateVersion = "23.11";
  
  # Boot configuration
  boot = {
    # Enable secure boot
    loader = {
      systemd-boot.enable = true;
      efi.canTouchEfiVariables = true;
    };
    
    # Kernel security settings
    kernelParams = [
      "quiet"
      "loglevel=3"
      "systemd.show_status=false"
    ];
  };

  # User configuration - dynamically detect user
  users = {
    users.${builtins.getEnv "USER"} = {
      isNormalUser = true;
      extraGroups = [ "wheel" "networkmanager" "docker" "yubikey" ];
      shell = pkgs.zsh;
      openssh.authorizedKeys.keys = [
        # Add your SSH public keys here
        # "ssh-rsa AAAAB3NzaC1yc2EAAAADAQABAAABgQC..."
      ];
    };
    
    # Enable sudo for wheel group
    extraGroups.wheel.members = [ builtins.getEnv "USER" ];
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
    yubikey-agent
    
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
    shells = with pkgs; [ zsh bash ];
    loginShell = pkgs.zsh;
  };

  # Security settings
  security = {
    # Enable YubiKey PAM module
    pam = {
      enableSSHAgentAuth = true;
      services = {
        login = {
          u2fAuth = true;
        };
        sudo = {
          u2fAuth = true;
        };
      };
    };
    
    # YubiKey configuration
    yubikey = {
      enable = true;
    };
    
    # Disable core dumps
    limits = {
      "*" = {
        core = 0;
      };
    };
  };

  # System services
  services = {
    # YubiKey agent
    yubikey-agent = {
      enable = true;
    };
    
    # SSH service
    openssh = {
      enable = true;
      settings = {
        PermitRootLogin = "no";
        PasswordAuthentication = false;
        PubkeyAuthentication = true;
        X11Forwarding = false;
      };
    };
    
    # GPG agent
    pcscd.enable = true;
  };

  # Hardware configuration
  hardware = {
    # YubiKey support
    yubikey = {
      enable = true;
    };
  };

  # Networking
  networking = {
    networkmanager.enable = true;
    firewall = {
      enable = true;
      allowedTCPPorts = [ 22 ];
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
