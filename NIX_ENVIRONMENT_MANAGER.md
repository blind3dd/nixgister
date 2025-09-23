# Nix Environment Manager - Comprehensive Guide

## Overview

The Nix Environment Manager is a robust, security-focused script for managing Nix packages across different platforms with comprehensive auditing, rollback capabilities, and Kubernetes integration.

## Features

### 🔒 Security Features
- **SHA256 Verification**: All packages are verified against expected checksums
- **Security Auditing**: Comprehensive security checks before and after installation
- **Vulnerability Scanning**: Checks against known vulnerable packages
- **Post-Installation Verification**: Ensures packages are properly installed and secure

### 🔄 Rollback & Backup
- **Automatic Backups**: Creates backups before any system changes
- **Rollback Capability**: Can rollback to previous states if issues occur
- **Rollback Verification**: Ensures rollbacks are successful and system is consistent

### 📦 Package Management
- **Multi-Channel Support**: Works with different Nix channels (stable, unstable, etc.)
- **Flake & Non-Flake Support**: Supports both modern flakes and traditional nix-env
- **Package Search**: Search for packages across channels
- **Installation Verification**: Verifies packages are properly installed

### ☸️ Kubernetes Integration
- **Kubernetes Operator**: Generates operator for cluster-wide package management
- **CRD Support**: Custom Resource Definitions for NixPackage resources
- **RBAC Configuration**: Proper role-based access control
- **ClusterAPI Integration**: Works with ClusterAPI providers

### 📊 Logging & Monitoring
- **Custom File Descriptors**: Uses file descriptors 3, 4, 5 for different log levels
- **Structured Logging**: INFO, DEBUG, TRACE, WARN, ERROR, SUCCESS levels
- **Log Files**: Persistent logging to files
- **Status Reporting**: Comprehensive system status information

## Installation

### Prerequisites
- Nix installed on your system
- Bash 4.0 or later
- Git (for version control)

### Setup
1. **Clone the repository:**
   ```bash
   git clone https://github.com/blind3dd/nixgister.git
   cd nixgister
   ```

2. **Make the script executable:**
   ```bash
   chmod +x nix-environment-manager.sh
   ```

3. **Initialize the environment:**
   ```bash
   ./nix-environment-manager.sh status
   ```

## Usage

### Basic Commands

#### Install a Package
```bash
# Install with flakes (default)
./nix-environment-manager.sh install nixpkgs#firefox

# Install from specific channel
./nix-environment-manager.sh install firefox nixpkgs-23.11

# Install without flakes
./nix-environment-manager.sh install firefox nixpkgs-unstable --no-flakes
```

#### Verify Package Installation
```bash
./nix-environment-manager.sh verify firefox
```

#### Uninstall a Package
```bash
./nix-environment-manager.sh uninstall firefox
```

#### Search for Packages
```bash
# Search in default channel
./nix-environment-manager.sh search "web browser"

# Search in specific channel
./nix-environment-manager.sh search "web browser" nixpkgs-23.11
```

### System Management

#### Show System Status
```bash
./nix-environment-manager.sh status
```

#### Run Security Audit
```bash
./nix-environment-manager.sh audit
```

#### Create Backup
```bash
./nix-environment-manager.sh backup
```

#### Rollback to Previous State
```bash
# Rollback to last backup
./nix-environment-manager.sh rollback

# Rollback to specific backup
./nix-environment-manager.sh rollback backup-20231214-143022
```

### Channel Management

#### List Available Channels
```bash
./nix-environment-manager.sh channels
```

#### Update a Channel
```bash
./nix-environment-manager.sh update-channel nixpkgs-unstable
```

### Advanced Options

#### Set Log Level
```bash
# Debug level logging
./nix-environment-manager.sh --log-level debug install firefox

# Trace level logging
./nix-environment-manager.sh --log-level trace status
```

#### Disable Security Features
```bash
# Disable security audit
./nix-environment-manager.sh --no-security-audit install firefox

# Disable rollback
./nix-environment-manager.sh --no-rollback install firefox

# Disable SHA verification
./nix-environment-manager.sh --no-sha-verification install firefox
```

#### Set Security Threshold
```bash
# Set minimum security score (0-10)
./nix-environment-manager.sh --security-threshold 8.0 install firefox
```

#### Custom Configuration Directory
```bash
./nix-environment-manager.sh --config-dir /custom/path status
```

## Security Features

### SHA256 Verification
The script automatically verifies package checksums:
```bash
# Example verification process
[INFO] Verifying SHA256 for firefox
[TRACE] Expected: a1b2c3d4e5f6...
[TRACE] Actual: a1b2c3d4e5f6...
[SUCCESS] SHA256 verification passed for firefox
```

### Security Auditing
Comprehensive security checks include:
- **Vulnerable Package Detection**: Checks against known vulnerable packages
- **Repository Verification**: Validates package source repositories
- **Maintainer Verification**: Checks package maintainer information
- **License Validation**: Verifies package licenses
- **CVE Scanning**: Scans for known Common Vulnerabilities and Exposures

### Security Score
Packages are scored on a 0-10 scale:
- **10**: Excellent security
- **7-9**: Good security (default threshold)
- **4-6**: Moderate security
- **0-3**: Poor security (installation blocked)

## Rollback System

### Automatic Backups
The script creates backups before any system changes:
```bash
[INFO] Creating backup: backup-20231214-143022
[SUCCESS] Backup created: backup-20231214-143022
```

### Rollback Process
```bash
[WARN] Starting rollback to backup: backup-20231214-143022
[INFO] Rolling back installed packages
[INFO] Rolled back flake.lock
[SUCCESS] Rollback completed successfully
[SUCCESS] Nix environment is consistent
[SUCCESS] Flake configuration is valid
```

### Rollback Verification
The script verifies rollbacks are successful:
- Checks Nix environment consistency
- Validates flake configurations
- Ensures system integrity

## Kubernetes Integration

### Generate Kubernetes Operator
```bash
./nix-environment-manager.sh k8s-operator
```

This creates:
- **CRD**: Custom Resource Definition for NixPackage resources
- **Operator Deployment**: Kubernetes deployment for the operator
- **RBAC**: Role-based access control configuration

### NixPackage Custom Resource
```yaml
apiVersion: nix.blind3dd.io/v1
kind: NixPackage
metadata:
  name: firefox
  namespace: default
spec:
  packageName: firefox
  channel: nixpkgs-unstable
  useFlakes: true
  securityAudit: true
  rollbackEnabled: true
```

### ClusterAPI Integration
The operator works with ClusterAPI providers for:
- **Cluster-wide Package Management**: Manage packages across all nodes
- **System Updates**: Coordinate system updates across the cluster
- **Security Compliance**: Ensure security standards across all nodes

## Configuration

### Configuration Directory Structure
```
.nix-manager/
├── logs/                    # Log files
├── backups/                 # System backups
├── cache/                   # Cached data
└── security/                # Security-related files
    └── vulnerable-packages.txt
```

### Environment Variables
```bash
# Set custom configuration directory
export NIX_MANAGER_CONFIG_DIR="/custom/path"

# Set log level
export NIX_MANAGER_LOG_LEVEL="debug"

# Disable security features
export NIX_MANAGER_NO_SECURITY_AUDIT="true"
export NIX_MANAGER_NO_ROLLBACK="true"
```

## Troubleshooting

### Common Issues

#### Package Not Found
```bash
[WARN] Package firefox not found
[ERROR] Package firefox not found in any channel
```
**Solution**: Check package name and available channels

#### Security Audit Failed
```bash
[ERROR] Package firefox failed security audit
[ERROR] Package firefox is in vulnerable packages list
```
**Solution**: Review security issues or adjust security threshold

#### Rollback Failed
```bash
[ERROR] Nix environment is inconsistent after rollback
[ERROR] Flake configuration is invalid after rollback
```
**Solution**: Check system state and consider manual recovery

#### SHA Verification Failed
```bash
[ERROR] SHA256 verification failed for firefox
```
**Solution**: Package may be corrupted, try reinstalling

### Debug Mode
Enable debug logging for detailed information:
```bash
./nix-environment-manager.sh --log-level debug install firefox
```

### Log Files
Check log files for detailed information:
```bash
tail -f .nix-manager/logs/nix-manager.log
```

## Best Practices

### Security
1. **Always enable security auditing** for production systems
2. **Set appropriate security thresholds** based on your requirements
3. **Regularly update vulnerable packages list**
4. **Review security audit results** before installing packages

### Backup and Recovery
1. **Create backups before major changes**
2. **Test rollback procedures** regularly
3. **Keep multiple backup points** for different system states
4. **Verify backups** are complete and valid

### Package Management
1. **Use specific channels** for reproducible builds
2. **Prefer flakes** for modern Nix workflows
3. **Verify packages** after installation
4. **Keep package lists updated**

### Kubernetes
1. **Use RBAC** for proper access control
2. **Monitor operator logs** for issues
3. **Test operator** in non-production environments
4. **Keep operator updated** with latest security patches

## Examples

### Complete Installation Workflow
```bash
# 1. Check system status
./nix-environment-manager.sh status

# 2. Search for package
./nix-environment-manager.sh search "web browser"

# 3. Install with security audit
./nix-environment-manager.sh install firefox

# 4. Verify installation
./nix-environment-manager.sh verify firefox

# 5. Run security audit
./nix-environment-manager.sh audit
```

### Development Environment Setup
```bash
# Install development tools
./nix-environment-manager.sh install nixpkgs#git
./nix-environment-manager.sh install nixpkgs#vim
./nix-environment-manager.sh install nixpkgs#nodejs

# Verify all installations
./nix-environment-manager.sh verify git
./nix-environment-manager.sh verify vim
./nix-environment-manager.sh verify nodejs
```

### Kubernetes Cluster Setup
```bash
# Generate operator
./nix-environment-manager.sh k8s-operator

# Deploy to cluster
kubectl apply -f k8s-operator/

# Create NixPackage resources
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

## Contributing

1. Fork the repository
2. Create a feature branch
3. Make your changes
4. Test thoroughly
5. Submit a pull request

## License

This project is licensed under the MIT License.

## Support

For issues and questions:
- Check the troubleshooting section
- Review log files
- Create an issue on GitHub
- Check Nix documentation

---

**Happy Nix package management! 🦾**



