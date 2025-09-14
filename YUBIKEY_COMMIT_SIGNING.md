# 🔐 YubiKey Commit Signing Setup

This guide explains how to set up YubiKey for Git commit signing with dynamic discovery and GitHub integration.

## 🎯 **Features**

- ✅ **Cross-Platform**: Works on Linux, macOS, and Windows
- ✅ **Dynamic Discovery**: Automatically detects YubiKey and GPG keys
- ✅ **GitHub Integration**: Complete instructions for GitHub setup
- ✅ **Git Hooks Integration**: Updates existing git hooks with YubiKey info
- ✅ **Status Monitoring**: Built-in YubiKey status checking
- ✅ **Backup & Recovery**: Automatic backup of key information

## 🚀 **Quick Start**

### **One-Command Setup**
```bash
# Automatically detects OS and runs appropriate script
nix run .#yubikey-commit-signing
```

### **Manual Setup**
```bash
# Linux/macOS
./yubikey-commit-signing.sh

# Windows PowerShell
.\yubikey-commit-signing.ps1
```

## 📋 **Prerequisites**

### **Required Software**
- **GPG**: GNU Privacy Guard
- **YubiKey Manager**: For YubiKey management
- **Git**: Version control system

### **Installation Commands**
```bash
# Linux (Nix)
nix-env -iA nixpkgs.gnupg nixpkgs.yubikey-manager

# macOS (Homebrew)
brew install gnupg yubikey-manager

# Windows
winget install GnuPG.GnuPG Yubico.YubiKeyManager
```

## 🔧 **Setup Process**

### **1. Interactive Configuration**
The script will prompt you for:
- **Full Name**: Your display name
- **Email Address**: Your email (defaults to `blind3dd@gmail.com`)
- **Comment**: Optional comment for the key
- **Key Size**: 2048 or 4096 bits (defaults to 4096)
- **Expiration**: Key expiration time (defaults to 1 year)

### **2. Automatic Key Generation**
- Generates GPG key directly on YubiKey hardware
- Configures Git for commit signing
- Updates git hooks with YubiKey information
- Creates backup of key information

### **3. GitHub Integration**
- Exports public key for GitHub
- Provides step-by-step GitHub setup instructions
- Configures verified commit display

## 📖 **Detailed GitHub Setup**

### **Step 1: Copy Your Public Key**
```bash
# Linux/macOS
cat ~/yubikey-public-key-YYYYMMDD.asc

# Windows
Get-Content $env:USERPROFILE\yubikey-public-key-YYYYMMDD.asc
```

### **Step 2: Add Key to GitHub**
1. Go to [GitHub Settings > GPG Keys](https://github.com/settings/keys)
2. Click **"New GPG key"**
3. Paste your public key
4. Click **"Add GPG key"**

### **Step 3: Enable Vigilant Mode**
1. Go to [GitHub Settings > SSH and GPG keys](https://github.com/settings/keys)
2. Enable **"Vigilant mode"** to see all commit signatures
3. This shows verified badges on all commits

### **Step 4: Verify Email**
1. Go to [GitHub Settings > Emails](https://github.com/settings/emails)
2. Ensure your email matches the GPG key email
3. Verify the email if not already verified

## 🧪 **Testing Commit Signing**

### **Create a Test Commit**
```bash
# Create a test file
echo "Test commit signing" > test.txt
git add test.txt

# Commit with signing (touch YubiKey when prompted)
git commit -S -m "Test commit with YubiKey signing"
```

### **Verify Signatures**
```bash
# Check local signatures
git log --show-signature

# Check on GitHub
# Look for "Verified" badges on commits
```

## 🔍 **YubiKey Status Monitoring**

### **Check Status Anytime**
```bash
# Linux/macOS
~/.git-hooks/yubikey-status

# Windows
$env:USERPROFILE\.git-hooks\yubikey-status.ps1
```

### **Status Information**
- ✅ YubiKey hardware detection
- ✅ GPG key availability
- ✅ Key ID verification
- ✅ Environment variables

## 🔄 **Dynamic Discovery Features**

### **Automatic Detection**
- **YubiKey Hardware**: Detects via `ykman info`
- **GPG Keys**: Finds keys on YubiKey
- **Git Configuration**: Updates git config automatically
- **Git Hooks**: Integrates with existing security hooks

### **Environment Variables**
```bash
# Set by the script
export YUBIKEY_GPG_KEY_ID="YOUR_KEY_ID"
export YUBIKEY_GPG_EMAIL="your@email.com"
export YUBIKEY_GPG_NAME="Your Name"
```

### **Git Hooks Integration**
The script automatically updates your existing git hooks:
- Adds YubiKey key information to pre-commit hooks
- Creates YubiKey status checking scripts
- Maintains existing security functionality

## 📁 **Generated Files**

### **Key Files**
- `yubikey-public-key-YYYYMMDD.asc` - Public key for GitHub
- `yubikey-key-backup-YYYYMMDD.txt` - Key information backup
- `~/.git-hooks/yubikey-status` - Status checking script

### **Configuration Updates**
- `~/.gnupg/gpg.conf` - GPG configuration
- `~/.gitconfig` - Git signing configuration
- `~/.git-hooks/pre-commit` - Updated with YubiKey info

## 🛠️ **Troubleshooting**

### **Common Issues**

#### **YubiKey Not Detected**
```bash
# Check YubiKey connection
ykman info

# Try different USB port
# Ensure YubiKey is not locked
```

#### **GPG Key Not Found**
```bash
# List available keys
gpg --list-secret-keys

# Check key ID
gpg --list-secret-keys --keyid-format LONG
```

#### **Git Signing Fails**
```bash
# Check git configuration
git config --list | grep -E "(signing|gpg)"

# Test GPG directly
echo "test" | gpg --clearsign
```

### **Reset and Reconfigure**
```bash
# Reset GPG configuration
rm -rf ~/.gnupg
gpg --list-keys

# Re-run setup
nix run .#yubikey-commit-signing
```

## 🔒 **Security Best Practices**

### **Key Management**
- ✅ Private key stored on YubiKey hardware
- ✅ Public key backed up securely
- ✅ Key information documented
- ✅ Regular status monitoring

### **Commit Signing**
- ✅ All commits automatically signed
- ✅ YubiKey touch required for signing
- ✅ Verified badges on GitHub
- ✅ Tamper-proof commit history

### **Backup Strategy**
- ✅ Public key exported and stored
- ✅ Key information documented
- ✅ Recovery procedures documented
- ✅ Multiple backup locations

## 📚 **Advanced Usage**

### **Custom Key Configuration**
```bash
# Generate key with custom settings
gpg --full-generate-key

# Import existing key to YubiKey
gpg --edit-key YOUR_KEY_ID
gpg> keytocard
```

### **Multiple YubiKeys**
```bash
# List all YubiKeys
ykman list

# Switch between YubiKeys
export YUBIKEY_GPG_KEY_ID="DIFFERENT_KEY_ID"
```

### **Team Setup**
```bash
# Share public keys
gpg --armor --export YOUR_KEY_ID > team-key.asc

# Import team keys
gpg --import team-key.asc
```

## 🔗 **Useful Commands**

### **Key Management**
```bash
# List keys
gpg --list-secret-keys --keyid-format LONG

# Export public key
gpg --armor --export YOUR_KEY_ID

# Check key details
gpg --list-secret-keys YOUR_KEY_ID
```

### **Git Operations**
```bash
# Sign specific commit
git commit -S -m "Signed commit"

# Verify signatures
git log --show-signature

# Check git config
git config --get user.signingkey
```

### **YubiKey Operations**
```bash
# YubiKey info
ykman info

# List YubiKey applications
ykman list

# Check PIV status
ykman piv info
```

## 🎉 **Success Indicators**

### **Local Verification**
- ✅ `git log --show-signature` shows valid signatures
- ✅ YubiKey status check passes
- ✅ GPG key listed in `gpg --list-secret-keys`

### **GitHub Verification**
- ✅ "Verified" badges appear on commits
- ✅ GPG key shows in GitHub settings
- ✅ Vigilant mode enabled
- ✅ Email verified in GitHub

### **Security Verification**
- ✅ Commits require YubiKey touch
- ✅ Private key never leaves YubiKey
- ✅ All commits automatically signed
- ✅ Tamper-proof commit history

---

**🎯 Your commits are now cryptographically signed with your YubiKey and will show as "Verified" on GitHub!**
