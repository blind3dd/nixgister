#!/bin/bash
# Dynamic Home Manager Configuration Generator
# This script generates or updates home.nix based on your current system

set -euo pipefail

# Script information
readonly SCRIPT_NAME="$(basename "${BASH_SOURCE[0]}")"
readonly SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
readonly SCRIPT_VERSION="1.0.0"

# Colors for output
readonly RED='\033[0;31m'
readonly GREEN='\033[0;32m'
readonly YELLOW='\033[1;33m'
readonly BLUE='\033[0;34m'
readonly PURPLE='\033[0;35m'
readonly CYAN='\033[0;36m'
readonly NC='\033[0m' # No Color

# Function to print colored output
print_status() {
    local color=$1
    local message=$2
    echo -e "${color}${message}${NC}"
}

# Function to show usage
usage() {
    echo "Usage: $0 [OPTIONS]"
    echo ""
    echo "Options:"
    echo "  -o, --output FILE     Output file (default: home.nix)"
    echo "  -b, --backup          Create backup of existing file"
    echo "  -d, --dry-run         Show what would be generated without writing"
    echo "  -v, --verbose         Verbose output"
    echo "  -h, --help            Show this help message"
    echo ""
    echo "Examples:"
    echo "  $0                    # Generate home.nix in current directory"
    echo "  $0 -o my-home.nix     # Generate custom output file"
    echo "  $0 -b                 # Create backup and generate new home.nix"
    echo "  $0 -d                 # Dry run - show what would be generated"
}

# Default values
OUTPUT_FILE="home.nix"
CREATE_BACKUP=false
DRY_RUN=false
VERBOSE=false

# Parse command line arguments
while [[ $# -gt 0 ]]; do
    case $1 in
        -o|--output)
            OUTPUT_FILE="$2"
            shift 2
            ;;
        -b|--backup)
            CREATE_BACKUP=true
            shift
            ;;
        -d|--dry-run)
            DRY_RUN=true
            shift
            ;;
        -v|--verbose)
            VERBOSE=true
            shift
            ;;
        -h|--help)
            usage
            exit 0
            ;;
        *)
            print_status $RED "Unknown option: $1"
            usage
            exit 1
            ;;
    esac
done

# Function to get system information
get_system_info() {
    local user=$(whoami)
    local home=$HOME
    local shell=$SHELL
    local hostname=$(hostname)
    local system=$(uname -s)
    local arch=$(uname -m)
    
    echo "user=$user"
    echo "home=$home"
    echo "shell=$shell"
    echo "hostname=$hostname"
    echo "system=$system"
    echo "arch=$arch"
}

# Function to get installed packages
get_installed_packages() {
    print_status $BLUE "📦 Analyzing installed packages..."
    
    local packages=()
    
    # Get packages from nix profile
    if command -v nix &> /dev/null && nix profile list &> /dev/null; then
        print_status $CYAN "  Found nix profile packages"
        while IFS= read -r line; do
            if [[ $line =~ ^Name:[[:space:]]+(.+)$ ]]; then
                local pkg_name="${BASH_REMATCH[1]}"
                # Remove ANSI color codes
                pkg_name=$(echo "$pkg_name" | sed 's/\x1b\[[0-9;]*m//g')
                packages+=("$pkg_name")
            fi
        done < <(nix profile list 2>/dev/null | grep "Name:")
    fi
    
    # Get packages from nix-env (legacy)
    if command -v nix-env &> /dev/null && nix-env -q &> /dev/null; then
        print_status $CYAN "  Found nix-env packages"
        while IFS= read -r line; do
            local pkg_name=$(echo "$line" | cut -d'-' -f1)
            packages+=("$pkg_name")
        done < <(nix-env -q 2>/dev/null)
    fi
    
    # Remove duplicates and sort
    if [[ ${#packages[@]} -gt 0 ]]; then
        printf '%s\n' "${packages[@]}" | sort -u
    else
        print_status $YELLOW "  No packages found in nix profile or nix-env"
    fi
}

# Function to categorize packages
categorize_packages() {
    local packages=("$@")
    
    # Define categories
    declare -A categories
    categories[cloud]="awscli2 azure-cli google-cloud-sdk ibmcloud-cli"
    categories[kubernetes]="kubectl kind k3d minikube cilium-cli hubble istioctl clusterctl"
    categories[containers]="docker podman colima qemu libvirt vfkit"
    categories[networking]="tailscale wireguard-tools"
    categories[security]="yubikey-manager gnupg"
    categories[system]="coreutils findutils gnugrep gnused gawk jq wget curl"
    categories[development]="git python3 nodejs rustc cargo"
    categories[other]=""
    
    # Categorize packages
    declare -A categorized
    for pkg in "${packages[@]}"; do
        local found=false
        for category in "${!categories[@]}"; do
            if [[ " ${categories[$category]} " =~ " $pkg " ]]; then
                categorized[$category]+="$pkg "
                found=true
                break
            fi
        done
        if [[ "$found" == false ]]; then
            categorized[other]+="$pkg "
        fi
    done
    
    # Output categorized packages
    for category in "${!categorized[@]}"; do
        if [[ -n "${categorized[$category]}" ]]; then
            echo "$category:${categorized[$category]}"
        fi
    done
}

# Function to generate home.nix content
generate_home_nix() {
    local system_info=$(get_system_info)
    local packages=($(get_installed_packages))
    
    if [[ ${#packages[@]} -eq 0 ]]; then
        print_status $YELLOW "⚠️  No packages found. Generating basic configuration."
    fi
    
    local categorized=$(categorize_packages "${packages[@]}")
    
    cat << 'EOF'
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

  # Packages to install - dynamically generated from current system
  home.packages = with pkgs; [
EOF

    # Add categorized packages
    while IFS=':' read -r category package_list; do
        if [[ -n "$package_list" ]]; then
            echo ""
            case $category in
                cloud)
                    echo "    # Cloud CLI tools"
                    ;;
                kubernetes)
                    echo "    # Kubernetes and container orchestration tools"
                    ;;
                containers)
                    echo "    # Container runtimes and tools"
                    ;;
                networking)
                    echo "    # Networking and VPN tools"
                    ;;
                security)
                    echo "    # Security tools"
                    ;;
                system)
                    echo "    # System utilities"
                    ;;
                development)
                    echo "    # Development tools"
                    ;;
                other)
                    echo "    # Other packages"
                    ;;
            esac
            
            for pkg in $package_list; do
                if [[ -n "$pkg" ]]; then
                    echo "    $pkg"
                fi
            done
        fi
    done <<< "$categorized"

    cat << 'EOF'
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
EOF
}

# Main function
main() {
    print_status $GREEN "🔧 Dynamic Home Manager Configuration Generator"
    print_status $GREEN "Version: $SCRIPT_VERSION"
    echo ""
    
    # Get system information
    print_status $BLUE "🖥️  System Information:"
    while IFS='=' read -r key value; do
        print_status $CYAN "  $key: $value"
    done < <(get_system_info)
    echo ""
    
    # Generate configuration
    print_status $BLUE "📝 Generating home.nix configuration..."
    
    if [[ "$DRY_RUN" == true ]]; then
        print_status $YELLOW "🔍 Dry run mode - showing what would be generated:"
        echo ""
        generate_home_nix
        echo ""
        print_status $GREEN "✅ Configuration generated successfully (dry run)"
    else
        # Create backup if requested
        if [[ "$CREATE_BACKUP" == true && -f "$OUTPUT_FILE" ]]; then
            local backup_file="${OUTPUT_FILE}.backup.$(date +%Y%m%d_%H%M%S)"
            cp "$OUTPUT_FILE" "$backup_file"
            print_status $GREEN "✅ Backup created: $backup_file"
        fi
        
        # Generate and write configuration
        generate_home_nix > "$OUTPUT_FILE"
        print_status $GREEN "✅ Configuration written to: $OUTPUT_FILE"
        
        # Show summary
        local package_count=$(grep -c "    [a-zA-Z]" "$OUTPUT_FILE" || echo "0")
        print_status $BLUE "📊 Summary:"
        print_status $CYAN "  - Output file: $OUTPUT_FILE"
        print_status $CYAN "  - Packages included: $package_count"
        print_status $CYAN "  - System: $(uname -s) $(uname -m)"
        print_status $CYAN "  - User: $(whoami)"
    fi
    
    echo ""
    print_status $GREEN "🎉 Home Manager configuration generation complete!"
    echo ""
    print_status $BLUE "Next steps:"
    print_status $CYAN "  1. Review the generated configuration: cat $OUTPUT_FILE"
    print_status $CYAN "  2. Deploy with: nix run .#deploy-home"
    print_status $CYAN "  3. Or use: nix run nixpkgs#home-manager -- switch --flake .#secure-user"
}

# Run main function
main "$@"
