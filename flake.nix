{
  description = "Secure macOS/Linux configuration with YubiKey git hooks";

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
              nix run nixpkgs#home-manager -- switch --flake .#secure-user
              echo "✅ Home Manager configuration deployed"
            ''}";
          };
          
          deploy-darwin = {
            type = "app";
            program = "${pkgs.writeShellScript "deploy-darwin" ''
              set -e
              echo "🍎 Deploying macOS configuration..."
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
              
              # Copy hooks from flake
              cp ${./.git-hooks/pre-commit} ~/.git-hooks/pre-commit
              cp ${./.git-hooks/commit-msg} ~/.git-hooks/commit-msg
              cp ${./.git-hooks/post-commit} ~/.git-hooks/post-commit
              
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
