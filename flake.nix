{
  description = "Secure macOS/Linux configuration with YubiKey git hooks and binary cache for nix";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixpkgs-unstable";
    flake-utils.url = "github:numtide/flake-utils";
    home-manager = {
      url = "github:nix-community/home-manager";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    darwin = {
      url = "github:LnL7/nix-darwin";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    nixpkgs-windows = {
      url = "github:nixos/nixpkgs/nixpkgs-unstable";
      flake = false;
    };
  };

  outputs = { self, nixpkgs, flake-utils, home-manager, darwin, nixpkgs-windows }:
    flake-utils.lib.eachDefaultSystem (system:
      let
        pkgs = nixpkgs.legacyPackages.${system};
        pkgs-windows = nixpkgs.legacyPackages.x86_64-windows;
        lib = nixpkgs.lib;
      in
      {
        # Development shell with all required tools
        devShells.default = pkgs.mkShell {
          buildInputs = with pkgs; [
            # Git and version control
            git
            gitAndTools.gh
            gitAndTools.git-lfs
            
            # YubiKey tools (if available on platform)
            (lib.optionalAttrs (system != "x86_64-windows") yubikey-manager)
            (lib.optionalAttrs (system != "x86_64-windows") yubikey-personalization)
            (lib.optionalAttrs (system != "x86_64-windows") yubico-piv-tool)
            
            # Security tools
            gnupg
            pass
            age
            sops
            
            # Shell and terminal
            (lib.optionalAttrs (system != "x86_64-windows") zsh)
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
            
            # Windows-specific tools
            (lib.optionalAttrs (system == "x86_64-windows") pkgs-windows.powershell)
            (lib.optionalAttrs (system == "x86_64-windows") pkgs-windows.windows.winutils)
          ];
          
          shellHook = ''
            echo "🔐 Secure Development Environment Loaded"
            echo "System Information:"
            echo "  - User: ${builtins.getEnv "USER"}"
            echo "  - Home: ${builtins.getEnv "HOME"}"
            echo "  - Hostname: ${builtins.getEnv "HOSTNAME"}"
            echo "  - Shell: ${builtins.getEnv "SHELL"}"
            echo "  - System: ${builtins.currentSystem}"
            echo ""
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
            echo "  nix run .#deploy-windows # Deploy Windows config"
            echo ""
            
            # Set up environment
            export EDITOR=vim
            export VISUAL=vim
            export PAGER=less
            export SYSTEM_USER="${builtins.getEnv "USER"}"
            export SYSTEM_HOME="${builtins.getEnv "HOME"}"
            export SYSTEM_HOSTNAME="${builtins.getEnv "HOSTNAME"}"
            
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
        };

        # Home Manager configuration
        homeConfigurations = {
          "secure-user" = home-manager.lib.homeManagerConfiguration {
            inherit pkgs;
            modules = [
              ./home.nix
            ];
          };
        };

        # NixOS configuration
        nixosConfigurations = {
          "secure-nixos" = nixpkgs.lib.nixosSystem {
            inherit system;
            modules = [
              ./nixos.nix
            ];
          };
        };

        # Darwin (macOS) configuration
        darwinConfigurations = {
          "secure-darwin" = darwin.lib.darwinSystem {
            inherit system;
            modules = [
              ./darwin.nix
            ];
          };
        };

        # Deployment scripts
        apps = {
          deploy-home = {
            type = "app";
            program = "${pkgs.writeShellScript "deploy-home" ''
              set -e
              echo "🏠 Deploying Home Manager configuration..."
              # Use modern home-manager with flakes
              nix run nixpkgs#home-manager -- switch --flake .#secure-user
              echo "✅ Home Manager configuration deployed"
            ''}";
          };
          
          deploy-darwin = {
            type = "app";
            program = "${pkgs.writeShellScript "deploy-darwin" ''
              set -e
              echo "🍎 Deploying macOS configuration..."
              # Use modern nix-darwin with flakes
              nix run nixpkgs#nix-darwin -- switch --flake .#secure-darwin
              echo "✅ macOS configuration deployed"
            ''}";
          };
          
          deploy-nixos = {
            type = "app";
            program = "${pkgs.writeShellScript "deploy-nixos" ''
              set -e
              echo "🐧 Deploying NixOS configuration..."
              sudo nixos-rebuild switch --flake .#secure-nixos
              echo "✅ NixOS configuration deployed"
            ''}";
          };
          
          deploy-windows = {
            type = "app";
            program = "${pkgs.writeShellScript "deploy-windows" ''
              set -e
              echo "🪟 Deploying Windows configuration..."
              
              # Check if running on Windows
              if [[ "$OSTYPE" == "msys" ]] || [[ "$OSTYPE" == "cygwin" ]] || [[ -n "$WINDIR" ]]; then
                echo "Windows environment detected"
                
                # Deploy using PowerShell
                powershell.exe -ExecutionPolicy Bypass -File ./windows-deploy.ps1
                
                echo "✅ Windows configuration deployed"
              else
                echo "❌ Not running on Windows. Use deploy-windows only on Windows systems."
                exit 1
              fi
            ''}";
          };
          
          setup-git-hooks = {
            type = "app";
            program = "${pkgs.writeShellScript "setup-git-hooks" ''
              set -e
              echo "🔐 Setting up Git security hooks..."
              
              # Create git hooks directory
              mkdir -p ~/.git-hooks
              
              # Copy hooks from flake if they exist
              if [ -f ${./.git-hooks/pre-commit} ]; then
                cp ${./.git-hooks/pre-commit} ~/.git-hooks/pre-commit
              fi
              if [ -f ${./.git-hooks/commit-msg} ]; then
                cp ${./.git-hooks/commit-msg} ~/.git-hooks/commit-msg
              fi
              if [ -f ${./.git-hooks/post-commit} ]; then
                cp ${./.git-hooks/post-commit} ~/.git-hooks/post-commit
              fi
              
              # Make executable
              chmod +x ~/.git-hooks/*
              
              # Configure git to use hooks
              git config --global core.hooksPath ~/.git-hooks
              git config --global user.name "blind3dd"
              git config --global user.email "blind3dd@gmail.com"
              
              echo "✅ Git security hooks configured"
            ''}";
          };
          
          yubikey-commit-signing = {
            type = "app";
            program = "${pkgs.writeShellScript "yubikey-commit-signing-app" ''
              set -e
              echo "🔐 YubiKey Commit Signing Setup"
              
              # Detect operating system
              if [[ "$OSTYPE" == "msys" ]] || [[ "$OSTYPE" == "cygwin" ]] || [[ -n "$WINDIR" ]]; then
                echo "Windows detected. Running PowerShell script..."
                powershell.exe -ExecutionPolicy Bypass -File ${./yubikey-commit-signing.ps1}
              else
                echo "Linux/macOS detected. Running bash script..."
                ${./yubikey-commit-signing.sh}
              fi
            ''}";
          };
          
          start-azure-cache = {
            type = "app";
            program = "${pkgs.writeShellScript "start-azure-cache" ''
              set -e
              echo "🚀 Starting Azure Binary Cache..."
              
              # Detect operating system
              if [[ "$OSTYPE" == "msys" ]] || [[ "$OSTYPE" == "cygwin" ]] || [[ -n "$WINDIR" ]]; then
                echo "Windows detected. Running PowerShell script..."
                if [ -f ${./start-nix-cache.ps1} ]; then
                  powershell.exe -ExecutionPolicy Bypass -File ${./start-nix-cache.ps1}
                else
                  echo "❌ start-nix-cache.ps1 not found"
                  exit 1
                fi
              else
                echo "Unix/macOS/Linux detected. Running bash script..."
                if [ -f ${./start-nix-cache.sh} ]; then
                  ${./start-nix-cache.sh}
                else
                  echo "❌ start-nix-cache.sh not found"
                  exit 1
                fi
              fi
            ''}";
          };
          
          stop-azure-cache = {
            type = "app";
            program = "${pkgs.writeShellScript "stop-azure-cache" ''
              set -e
              echo "🛑 Stopping Azure Binary Cache..."
              
              # Detect operating system
              if [[ "$OSTYPE" == "msys" ]] || [[ "$OSTYPE" == "cygwin" ]] || [[ -n "$WINDIR" ]]; then
                echo "Windows detected. Running PowerShell script..."
                if [ -f ${./stop-nix-cache.ps1} ]; then
                  powershell.exe -ExecutionPolicy Bypass -File ${./stop-nix-cache.ps1}
                else
                  echo "❌ stop-nix-cache.ps1 not found"
                  exit 1
                fi
              else
                echo "Unix/macOS/Linux detected. Running bash script..."
                if [ -f ${./stop-nix-cache.sh} ]; then
                  ${./stop-nix-cache.sh}
                else
                  echo "❌ stop-nix-cache.sh not found"
                  exit 1
                fi
              fi
            ''}";
          };
          
          generate-home-config = {
            type = "app";
            program = "${pkgs.writeShellScript "generate-home-config" ''
              set -e
              echo "🔧 Generating Home Manager Configuration..."
              
              # Detect operating system
              if [[ "$OSTYPE" == "msys" ]] || [[ "$OSTYPE" == "cygwin" ]] || [[ -n "$WINDIR" ]]; then
                echo "Windows detected. Running PowerShell script..."
                if [ -f ${./generate-home-config.ps1} ]; then
                  powershell.exe -ExecutionPolicy Bypass -File ${./generate-home-config.ps1} "$@"
                else
                  echo "❌ generate-home-config.ps1 not found"
                  exit 1
                fi
              else
                echo "Unix/macOS/Linux detected. Running bash script..."
                if [ -f ${./generate-home-config.sh} ]; then
                  ${./generate-home-config.sh} "$@"
                else
                  echo "❌ generate-home-config.sh not found"
                  exit 1
                fi
              fi
            ''}";
          };
          
          nix-environment-manager = {
            type = "app";
            program = "${pkgs.writeShellScript "nix-environment-manager" ''
              set -e
              echo "🔧 Nix Environment Manager..."
              
              # Detect operating system
              if [[ "$OSTYPE" == "msys" ]] || [[ "$OSTYPE" == "cygwin" ]] || [[ -n "$WINDIR" ]]; then
                echo "Windows detected. Running PowerShell script..."
                if [ -f ${./nix-environment-manager.ps1} ]; then
                  powershell.exe -ExecutionPolicy Bypass -File ${./nix-environment-manager.ps1} "$@"
                else
                  echo "❌ nix-environment-manager.ps1 not found"
                  exit 1
                fi
              else
                echo "Unix/macOS/Linux detected. Running bash script..."
                if [ -f ${./nix-environment-manager.sh} ]; then
                  ${./nix-environment-manager.sh} "$@"
                else
                  echo "❌ nix-environment-manager.sh not found"
                  exit 1
                fi
              fi
            ''}";
          };
          
          nix-installer = {
            type = "app";
            program = "${pkgs.writeShellScript "nix-installer" ''
              set -e
              echo "📦 Nix Package Installer..."
              
              # Detect operating system
              if [[ "$OSTYPE" == "msys" ]] || [[ "$OSTYPE" == "cygwin" ]] || [[ -n "$WINDIR" ]]; then
                echo "Windows detected. Running PowerShell script..."
                if [ -f ${./nix-installer.ps1} ]; then
                  powershell.exe -ExecutionPolicy Bypass -File ${./nix-installer.ps1} "$@"
                else
                  echo "❌ nix-installer.ps1 not found"
                  exit 1
                fi
              else
                echo "Unix/macOS/Linux detected. Running bash script..."
                if [ -f ${./nix-installer.sh} ]; then
                  ${./nix-installer.sh} "$@"
                else
                  echo "❌ nix-installer.sh not found"
                  exit 1
                fi
              fi
            ''}";
          };
          
          setup = {
            type = "app";
            program = "${pkgs.writeShellScript "setup" ''
              set -e
              echo "🚀 NixGister Setup..."
              
              # Detect operating system
              if [[ "$OSTYPE" == "msys" ]] || [[ "$OSTYPE" == "cygwin" ]] || [[ -n "$WINDIR" ]]; then
                echo "Windows detected. Running PowerShell script..."
                if [ -f ${./setup.ps1} ]; then
                  powershell.exe -ExecutionPolicy Bypass -File ${./setup.ps1} "$@"
                else
                  echo "❌ setup.ps1 not found"
                  exit 1
                fi
              else
                echo "Unix/macOS/Linux detected. Running bash script..."
                if [ -f ${./setup.sh} ]; then
                  ${./setup.sh} "$@"
                else
                  echo "❌ setup.sh not found"
                  exit 1
                fi
              fi
            ''}";
          };
        };

        # Packages
        packages = {
          # Secure configuration package
          secure-config = pkgs.stdenv.mkDerivation {
            name = "secure-config";
            src = ./.;
            
            installPhase = ''
              mkdir -p $out
              cp -r . $out/
              chmod +x $out/.git-hooks/*
            '';
            
            meta = {
              description = "Secure configuration files and git hooks";
              license = pkgs.lib.licenses.mit;
            };
          };
          
          # YubiKey setup script
          yubikey-setup = pkgs.writeShellScript "yubikey-setup" ''
            set -e
            echo "🔐 Setting up YubiKey..."
            
            # Check if YubiKey is present
            if ! ykman info &> /dev/null; then
              echo "❌ YubiKey not detected. Please insert your YubiKey."
              exit 1
            fi
            
            echo "✅ YubiKey detected"
            
            # Configure PIV
            echo "🔧 Configuring PIV..."
            ykman piv reset --force
            ykman piv change-pin
            ykman piv change-puk
            ykman piv change-management-key
            
            # Generate certificate
            echo "📜 Generating certificate..."
            ykman piv generate-key 9a -a RSA2048 $HOME/.ssh/yubikey-piv.pub
            ykman piv generate-certificate 9a -s "CN=Secure User" $HOME/.ssh/yubikey-piv.pub
            
            echo "✅ YubiKey setup complete"
          '';
          
          # YubiKey commit signing setup script
          yubikey-commit-signing = pkgs.writeShellScript "yubikey-commit-signing" ''
            set -e
            echo "🔐 YubiKey Commit Signing Setup"
            
            # Detect operating system
            if [[ "$OSTYPE" == "msys" ]] || [[ "$OSTYPE" == "cygwin" ]] || [[ -n "$WINDIR" ]]; then
              echo "Windows detected. Running PowerShell script..."
              powershell.exe -ExecutionPolicy Bypass -File ${./yubikey-commit-signing.ps1}
            else
              echo "Linux/macOS detected. Running bash script..."
              ${./yubikey-commit-signing.sh}
            fi
          '';
        };
      }
    );
}
