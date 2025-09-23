{ config, pkgs, lib, ... }:

{
  # Home Manager configuration for secure development environment
  
  # Basic configuration - dynamically detect user and system
  home.username = builtins.getEnv "USER";
  home.homeDirectory = builtins.getEnv "HOME";
  home.stateVersion = "23.11";
  
  # Dynamic system detection
  system = builtins.currentSystem;
  hostname = builtins.getEnv "HOSTNAME";

  # Let Home Manager install and manage itself
  programs.home-manager.enable = true;

  # Shell configuration - dynamically detect shell
  programs.zsh = {
    enable = if builtins.getEnv "SHELL" == "/bin/zsh" || builtins.getEnv "SHELL" == "/usr/bin/zsh" then true else false;
    enableCompletion = true;
    enableAutosuggestions = true;
    enableSyntaxHighlighting = true;
    
    # History configuration
    history = {
      size = 10000;
      save = 10000;
      path = "${config.xdg.dataHome}/zsh/history";
      ignoreDups = true;
      ignoreSpace = true;
      share = true;
    };
    
    # Shell options
    shellOptions = [
      "HIST_VERIFY"
      "SHARE_HISTORY"
      "APPEND_HISTORY"
      "INC_APPEND_HISTORY"
      "HIST_IGNORE_DUPS"
      "HIST_IGNORE_ALL_DUPS"
      "HIST_FIND_NO_DUPS"
      "HIST_IGNORE_SPACE"
      "HIST_SAVE_NO_DUPS"
      "HIST_REDUCE_BLANKS"
      "HIST_EXPIRE_DUPS_FIRST"
    ];
    
    # Environment variables - dynamically set based on system
    envExtra = ''
      # Security settings
      umask 022
      export EDITOR=vim
      export VISUAL=vim
      export PAGER=less
      export HISTCONTROL=ignoreboth:erasedups
      export HISTIGNORE="&:ls:[bf]g:exit:history:clear"
      
      # Dynamic system information
      export SYSTEM_USER="${builtins.getEnv "USER"}"
      export SYSTEM_HOSTNAME="${builtins.getEnv "HOSTNAME"}"
      export SYSTEM_HOME="${builtins.getEnv "HOME"}"
      export CURRENT_SHELL="${builtins.getEnv "SHELL"}"
      
      # Disable dangerous history expansion
      set +H
    '';
    
    # Aliases
    shellAliases = {
      ll = "ls -la";
      la = "ls -A";
      l = "ls -CF";
      ".." = "cd ..";
      "..." = "cd ../..";
      grep = "grep --color=auto";
      fgrep = "fgrep --color=auto";
      egrep = "egrep --color=auto";
      # Security aliases
      rm = "rm -i";
      cp = "cp -i";
      mv = "mv -i";
      mkdir = "mkdir -p";
    };
    
    # Functions
    initExtra = ''
      # Security function to clear sensitive history
      function clear_sensitive_history() {
        echo "Clearing sensitive history entries..."
        sed -i '' '/password\|secret\|key\|token\|passwd\|ssh\|sudo/d' ~/.zsh_history
        echo "History cleared of sensitive entries."
      }
      
      # Security function to secure current session
      function secure_session() {
        echo "Securing current session..."
        umask 022
        limit coredumpsize 0
        set +H
        echo "Session secured."
      }
      
      # Load secure session by default
      secure_session
    '';
  };

  # Git configuration
  programs.git = {
    enable = true;
    userName = "blind3dd";
    userEmail = "blind3dd@gmail.com";
    extraConfig = {
      core = {
        editor = "vim";
        hooksPath = "~/.git-hooks";
      };
      init = {
        defaultBranch = "main";
      };
      pull = {
        rebase = true;
      };
      push = {
        default = "simple";
      };
    };
  };

  # Vim configuration
  programs.vim = {
    enable = true;
    extraConfig = ''
      " Security: Disable modelines to prevent arbitrary code execution
      set nomodeline
      set modelines=0
      
      " Security: Disable shell access from vim
      set secure
      
      " Security: Disable backup files in current directory
      set nobackup
      set nowritebackup
      set noswapfile
      
      " Security: Disable viminfo file to prevent sensitive data storage
      set viminfo=""
      
      " Basic Settings
      set nocompatible
      set number
      set relativenumber
      set ruler
      set showcmd
      set showmode
      set laststatus=2
      set wildmenu
      set wildmode=longest:list,full
      
      " Indentation and Formatting
      set autoindent
      set smartindent
      set expandtab
      set tabstop=4
      set shiftwidth=4
      set softtabstop=4
      set smarttab
      
      " Search and Replace
      set hlsearch
      set incsearch
      set ignorecase
      set smartcase
      set gdefault
      
      " Security: Disable dangerous commands
      nnoremap <F1> <nop>
      nnoremap Q <nop>
      nnoremap gQ <nop>
      nnoremap :! <nop>
      nnoremap :!! <nop>
      nnoremap :r! <nop>
      
      " File Handling
      set encoding=utf-8
      set fileencoding=utf-8
      set fileencodings=utf-8
      set backspace=indent,eol,start
      
      " Display
      set wrap
      set linebreak
      set scrolloff=3
      set sidescrolloff=5
      set display+=lastline
      
      " Performance
      set lazyredraw
      set ttyfast
      
      " Security: Disable dangerous file operations
      nnoremap :w! <nop>
      nnoremap :q! <nop>
      
      " Security: Safe file operations
      set confirm
      set hidden
      
      " Security: Disable dangerous mappings
      inoremap <C-c> <nop>
      inoremap <C-x> <nop>
      
      " Security: Safe clipboard operations
      set clipboard=
      
      " Color Scheme
      syntax enable
      set background=dark
      colorscheme default
      
      " Security: Disable external plugins and scripts
      set noloadplugins
      set nocompatible
      
      " Security: Disable dangerous autocmds
      autocmd VimEnter * set secure
    '';
  };

  # Packages to install - based on current nix profile
  home.packages = with pkgs; [
    # Cloud CLI tools
    awscli2
    azure-cli
    google-cloud-sdk
    ibmcloud-cli
    
    # Kubernetes and container tools
    kubectl
    kind
    k3d
    minikube
    cilium-cli
    hubble
    istioctl
    clusterctl
    
    # Container runtimes
    docker
    podman
    colima
    qemu
    libvirt
    vfkit
    
    # Networking and security
    tailscale
    wireguard-tools
    yubikey-manager
    gnupg
    
    # System utilities
    coreutils
    findutils
    gnugrep
    gnused
    gawk
    jq
    wget
    hello
    
    # Development tools
    git
    python3
  ];

  # XDG directories - dynamically set based on home directory
  xdg = {
    enable = true;
    configHome = "${builtins.getEnv "HOME"}/.config";
    dataHome = "${builtins.getEnv "HOME"}/.local/share";
    cacheHome = "${builtins.getEnv "HOME"}/.cache";
    stateHome = "${builtins.getEnv "HOME"}/.local/state";
    runtimeDir = "${builtins.getEnv "HOME"}/.local/run";
  };

  # Services
  services = {
    # GPG agent for YubiKey support
    gpg-agent = {
      enable = true;
      enableSshSupport = true;
      pinentryFlavor = "curses";
    };
  };

  # Programs
  programs = {
    # GPG configuration
    gpg = {
      enable = true;
      settings = {
        default-key = "blind3dd@gmail.com";
        keyserver = "hkp://keyserver.ubuntu.com";
      };
    };
  };
}
