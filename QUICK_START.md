./# Quick Start Guide - Nix Environment Manager

## 🚀 Get Started in 5 Minutes

### 1. Prerequisites
```bash
# Ensure Nix is installed
nix --version

# If not installed, install Nix:
curl --proto '=https' --tlsv1.2 -sSf -L https://install.determinate.systems/nix | sh -s -- install
```

### 2. Clone and Setup
```bash
git clone https://github.com/blind3dd/nixgister.git
cd nixgister
chmod +x nix-environment-manager.sh
```

### 3. Check System Status
```bash
./nix-environment-manager.sh status
```

### 4. Install Your First Package
```bash
# Install Firefox with full security audit
./nix-environment-manager.sh install nixpkgs#firefox

# Verify installation
./nix-environment-manager.sh verify firefox
```

### 5. Run Security Audit
```bash
./nix-environment-manager.sh audit
```

## 🔧 Common Commands

### Package Management
```bash
# Search for packages
./nix-environment-manager.sh search "web browser"

# Install from specific channel
./nix-environment-manager.sh install firefox nixpkgs-23.11

# Install without flakes
./nix-environment-manager.sh install firefox nixpkgs-unstable --no-flakes

# Uninstall package
./nix-environment-manager.sh uninstall firefox
```

### System Management
```bash
# Show system status
./nix-environment-manager.sh status

# Create backup
./nix-environment-manager.sh backup

# Rollback to last backup
./nix-environment-manager.sh rollback

# List available channels
./nix-environment-manager.sh channels
```

### Security & Debugging
```bash
# Run security audit
./nix-environment-manager.sh audit

# Debug mode
./nix-environment-manager.sh --log-level debug install firefox

# Disable security audit (not recommended)
./nix-environment-manager.sh --no-security-audit install firefox
```

## ☸️ Kubernetes Setup

### Generate Operator
```bash
./nix-environment-manager.sh k8s-operator
```

### Deploy to Cluster
```bash
kubectl apply -f k8s-operator/
```

### Create NixPackage Resource
```bash
kubectl apply -f - <<EOF
apiVersion: nix.blind3dd.io/v1
kind: NixPackage
metadata:
  name: firefox
spec:
  packageName: firefox
  securityAudit: true
EOF
```

## 🆘 Troubleshooting

### Package Not Found
```bash
# Check available channels
./nix-environment-manager.sh channels

# Search in specific channel
./nix-environment-manager.sh search firefox nixpkgs-23.11
```

### Security Audit Failed
```bash
# Check security threshold
./nix-environment-manager.sh --security-threshold 5.0 install firefox

# Disable security audit (temporary)
./nix-environment-manager.sh --no-security-audit install firefox
```

### Rollback Issues
```bash
# List available backups
ls .nix-manager/backups/

# Rollback to specific backup
./nix-environment-manager.sh rollback backup-20231214-143022
```

## 📚 Next Steps

1. **Read the full documentation**: [NIX_ENVIRONMENT_MANAGER.md](NIX_ENVIRONMENT_MANAGER.md)
2. **Explore security features**: Run `./nix-environment-manager.sh audit`
3. **Set up Kubernetes**: Generate and deploy the operator
4. **Customize configuration**: Modify security thresholds and settings

## 🔗 Useful Links

- [Full Documentation](NIX_ENVIRONMENT_MANAGER.md)
- [Main README](README.md)
- [YubiKey Setup](YUBIKEY_COMMIT_SIGNING.md)
- [Nix Documentation](https://nixos.org/manual/)

---

**Ready to manage Nix packages securely! 🦾**
