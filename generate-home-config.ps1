# Dynamic Home Manager Configuration Generator (Windows PowerShell)
# This script generates or updates home.nix based on your current system

param(
    [string]$OutputFile = "home.nix",
    [switch]$Backup,
    [switch]$DryRun,
    [switch]$Verbose
)

# Colors for output
$Red = "Red"
$Green = "Green"
$Yellow = "Yellow"
$Blue = "Blue"
$Purple = "Magenta"
$Cyan = "Cyan"
$White = "White"

# Function to print colored output
function Write-Status {
    param(
        [string]$Color,
        [string]$Message
    )
    Write-Host $Message -ForegroundColor $Color
}

# Function to show usage
function Show-Usage {
    Write-Host "Usage: .\generate-home-config.ps1 [OPTIONS]"
    Write-Host ""
    Write-Host "Options:"
    Write-Host "  -OutputFile FILE    Output file (default: home.nix)"
    Write-Host "  -Backup             Create backup of existing file"
    Write-Host "  -DryRun             Show what would be generated without writing"
    Write-Host "  -Verbose            Verbose output"
    Write-Host "  -Help               Show this help message"
    Write-Host ""
    Write-Host "Examples:"
    Write-Host "  .\generate-home-config.ps1                    # Generate home.nix in current directory"
    Write-Host "  .\generate-home-config.ps1 -OutputFile my-home.nix  # Generate custom output file"
    Write-Host "  .\generate-home-config.ps1 -Backup            # Create backup and generate new home.nix"
    Write-Host "  .\generate-home-config.ps1 -DryRun            # Dry run - show what would be generated"
}

# Function to get system information
function Get-SystemInfo {
    $user = $env:USERNAME
    $home = $env:USERPROFILE
    $shell = $env:SHELL
    $hostname = $env:COMPUTERNAME
    $system = "Windows"
    $arch = $env:PROCESSOR_ARCHITECTURE
    
    return @{
        user = $user
        home = $home
        shell = $shell
        hostname = $hostname
        system = $system
        arch = $arch
    }
}

# Function to get installed packages
function Get-InstalledPackages {
    Write-Status $Blue "📦 Analyzing installed packages..."
    
    $packages = @()
    
    # Get packages from nix profile
    if (Get-Command nix -ErrorAction SilentlyContinue) {
        try {
            $nixProfile = nix profile list 2>$null
            if ($LASTEXITCODE -eq 0) {
                Write-Status $Cyan "  Found nix profile packages"
                $nixProfile | ForEach-Object {
                    if ($_ -match "^Name:\s+(.+)$") {
                        $pkgName = $matches[1]
                        # Remove ANSI color codes
                        $pkgName = $pkgName -replace '\x1b\[[0-9;]*m', ''
                        $packages += $pkgName
                    }
                }
            }
        } catch {
            Write-Status $Yellow "  Could not read nix profile: $_"
        }
    }
    
    # Get packages from nix-env (legacy)
    if (Get-Command nix-env -ErrorAction SilentlyContinue) {
        try {
            $nixEnv = nix-env -q 2>$null
            if ($LASTEXITCODE -eq 0) {
                Write-Status $Cyan "  Found nix-env packages"
                $nixEnv | ForEach-Object {
                    $pkgName = ($_ -split '-')[0]
                    $packages += $pkgName
                }
            }
        } catch {
            Write-Status $Yellow "  Could not read nix-env: $_"
        }
    }
    
    # Remove duplicates and sort
    if ($packages.Count -gt 0) {
        return $packages | Sort-Object -Unique
    } else {
        Write-Status $Yellow "  No packages found in nix profile or nix-env"
        return @()
    }
}

# Function to categorize packages
function Categorize-Packages {
    param([array]$Packages)
    
    # Define categories
    $categories = @{
        cloud = @("awscli2", "azure-cli", "google-cloud-sdk", "ibmcloud-cli")
        kubernetes = @("kubectl", "kind", "k3d", "minikube", "cilium-cli", "hubble", "istioctl", "clusterctl")
        containers = @("docker", "podman", "colima", "qemu", "libvirt", "vfkit")
        networking = @("tailscale", "wireguard-tools")
        security = @("yubikey-manager", "gnupg")
        system = @("coreutils", "findutils", "gnugrep", "gnused", "gawk", "jq", "wget", "curl")
        development = @("git", "python3", "nodejs", "rustc", "cargo")
        windows = @("powershell", "windows.winutils")
        other = @()
    }
    
    # Categorize packages
    $categorized = @{}
    foreach ($category in $categories.Keys) {
        $categorized[$category] = @()
    }
    
    foreach ($pkg in $Packages) {
        $found = $false
        foreach ($category in $categories.Keys) {
            if ($categories[$category] -contains $pkg) {
                $categorized[$category] += $pkg
                $found = $true
                break
            }
        }
        if (-not $found) {
            $categorized["other"] += $pkg
        }
    }
    
    return $categorized
}

# Function to generate home.nix content
function Generate-HomeNix {
    $systemInfo = Get-SystemInfo
    $packages = Get-InstalledPackages
    
    if ($packages.Count -eq 0) {
        Write-Status $Yellow "⚠️  No packages found. Generating basic configuration."
    }
    
    $categorized = Categorize-Packages -Packages $packages
    
    $content = @"
{ config, pkgs, lib, ... }:

{
  # Home Manager configuration for secure development environment
  
  # Basic configuration - dynamically detect user and system
  home.username = builtins.getEnv "USERNAME";
  home.homeDirectory = builtins.getEnv "USERPROFILE";
  home.stateVersion = "23.11";
  
  # Dynamic system detection
  system = builtins.currentSystem;
  hostname = builtins.getEnv "COMPUTERNAME";

  # Let Home Manager install and manage itself
  programs.home-manager.enable = true;

  # Shell configuration - Windows specific
  programs.powershell = {
    enable = true;
    enableCompletion = true;
    extraConfig = ''
      # Security settings
      `$env:EDITOR = "vim"
      `$env:VISUAL = "vim"
      `$env:PAGER = "less"
      
      # Dynamic system information
      `$env:SYSTEM_USER = "`$env:USERNAME"
      `$env:SYSTEM_HOSTNAME = "`$env:COMPUTERNAME"
      `$env:SYSTEM_HOME = "`$env:USERPROFILE"
      `$env:CURRENT_SHELL = "`$env:SHELL"
      
      # Security: Set secure file creation permissions
      umask 022
    '';
    
    # Aliases
    aliases = {
      ll = "Get-ChildItem -Force";
      la = "Get-ChildItem -Force -Hidden";
      l = "Get-ChildItem";
      grep = "Select-String";
      find = "Get-ChildItem -Recurse";
    };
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
"@

    # Add categorized packages
    foreach ($category in $categorized.Keys) {
        if ($categorized[$category].Count -gt 0) {
            $content += "`n"
            switch ($category) {
                "cloud" { $content += "    # Cloud CLI tools`n" }
                "kubernetes" { $content += "    # Kubernetes and container orchestration tools`n" }
                "containers" { $content += "    # Container runtimes and tools`n" }
                "networking" { $content += "    # Networking and VPN tools`n" }
                "security" { $content += "    # Security tools`n" }
                "system" { $content += "    # System utilities`n" }
                "development" { $content += "    # Development tools`n" }
                "windows" { $content += "    # Windows-specific tools`n" }
                "other" { $content += "    # Other packages`n" }
            }
            
            foreach ($pkg in $categorized[$category]) {
                if ($pkg) {
                    $content += "    $pkg`n"
                }
            }
        }
    }

    $content += @"

  ];

  # XDG directories - Windows specific paths
  xdg = {
    enable = true;
    configHome = "`${builtins.getEnv "USERPROFILE"}/.config";
    dataHome = "`${builtins.getEnv "USERPROFILE"}/.local/share";
    cacheHome = "`${builtins.getEnv "USERPROFILE"}/.cache";
    stateHome = "`${builtins.getEnv "USERPROFILE"}/.local/state";
    runtimeDir = "`${builtins.getEnv "USERPROFILE"}/.local/run";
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
"@

    return $content
}

# Main function
function Main {
    Write-Status $Green "🔧 Dynamic Home Manager Configuration Generator (Windows)"
    Write-Status $Green "Version: 1.0.0"
    Write-Host ""
    
    # Get system information
    Write-Status $Blue "🖥️  System Information:"
    $systemInfo = Get-SystemInfo
    foreach ($key in $systemInfo.Keys) {
        Write-Status $Cyan "  $key`: $($systemInfo[$key])"
    }
    Write-Host ""
    
    # Generate configuration
    Write-Status $Blue "📝 Generating home.nix configuration..."
    
    if ($DryRun) {
        Write-Status $Yellow "🔍 Dry run mode - showing what would be generated:"
        Write-Host ""
        Generate-HomeNix
        Write-Host ""
        Write-Status $Green "✅ Configuration generated successfully (dry run)"
    } else {
        # Create backup if requested
        if ($Backup -and (Test-Path $OutputFile)) {
            $backupFile = "$OutputFile.backup.$(Get-Date -Format 'yyyyMMdd_HHmmss')"
            Copy-Item $OutputFile $backupFile
            Write-Status $Green "✅ Backup created: $backupFile"
        }
        
        # Generate and write configuration
        $content = Generate-HomeNix
        $content | Set-Content $OutputFile -Encoding UTF8
        Write-Status $Green "✅ Configuration written to: $OutputFile"
        
        # Show summary
        $packageCount = ($content | Select-String "    [a-zA-Z]" | Measure-Object).Count
        Write-Status $Blue "📊 Summary:"
        Write-Status $Cyan "  - Output file: $OutputFile"
        Write-Status $Cyan "  - Packages included: $packageCount"
        Write-Status $Cyan "  - System: Windows $($env:PROCESSOR_ARCHITECTURE)"
        Write-Status $Cyan "  - User: $($env:USERNAME)"
    }
    
    Write-Host ""
    Write-Status $Green "🎉 Home Manager configuration generation complete!"
    Write-Host ""
    Write-Status $Blue "Next steps:"
    Write-Status $Cyan "  1. Review the generated configuration: Get-Content $OutputFile"
    Write-Status $Cyan "  2. Deploy with: nix run .#deploy-home"
    Write-Status $Cyan "  3. Or use: nix run nixpkgs#home-manager -- switch --flake .#secure-user"
}

# Show help if requested
if ($args -contains "-Help" -or $args -contains "--help" -or $args -contains "-h") {
    Show-Usage
    exit 0
}

# Run main function
Main
