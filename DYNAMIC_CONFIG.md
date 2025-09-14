# 🔄 Dynamic Configuration Features

This document outlines all the dynamic detection features implemented in the secure configuration system.

## 🎯 **Dynamically Detected Values**

### **User & System Information**
- **Username**: `builtins.getEnv "USER"` - Automatically detects current user
- **Home Directory**: `builtins.getEnv "HOME"` - Uses actual home directory
- **Hostname**: `builtins.getEnv "HOSTNAME"` - Detects system hostname
- **Current Shell**: `builtins.getEnv "SHELL"` - Detects default shell
- **System Architecture**: `builtins.currentSystem` - Detects CPU architecture
- **Operating System**: Detected via `uname -s` or PowerShell

### **Environment Variables**
- **System User**: `$SYSTEM_USER` - Current username
- **System Home**: `$SYSTEM_HOME` - Current home directory
- **System Hostname**: `$SYSTEM_HOSTNAME` - Current hostname
- **Current Shell**: `$CURRENT_SHELL` - Current shell path

### **XDG Directories**
- **Config Home**: `$HOME/.config`
- **Data Home**: `$HOME/.local/share`
- **Cache Home**: `$HOME/.cache`
- **State Home**: `$HOME/.local/state`
- **Runtime Directory**: `$HOME/.local/run`

### **Git Configuration**
- **Username**: `blind3dd` (fixed for git identity)
- **Email**: `blind3dd@gmail.com` (fixed for git identity)
- **Hooks Path**: `~/.git-hooks` (relative to user's home)

### **Shell Configuration**
- **Zsh Enable**: Automatically enabled if `$SHELL` is zsh
- **History Path**: `$HOME/.zsh_history`
- **Profile Path**: `$HOME/.profile`

### **Vim Configuration**
- **Backup Directory**: `$HOME/.vim/backup`
- **Swap Directory**: `$HOME/.vim/swap`
- **Undo Directory**: `$HOME/.vim/undo`

## 🖥️ **Platform-Specific Detection**

### **macOS (Darwin)**
- **System Version**: Automatically detected
- **User Configuration**: Uses `$USER` and `$HOME`
- **Shell**: Defaults to zsh
- **System Profiler**: Used for YubiKey detection

### **Linux**
- **Distribution**: Detected via `uname -s`
- **User Configuration**: Uses `$USER` and `$HOME`
- **Shell**: Defaults to bash or zsh
- **Package Manager**: Detected automatically

### **Windows**
- **Username**: `$env:USERNAME`
- **Home Directory**: `$env:USERPROFILE`
- **Computer Name**: `$env:COMPUTERNAME`
- **OS Version**: Detected via WMI
- **Architecture**: `$env:PROCESSOR_ARCHITECTURE`
- **PowerShell Version**: `$PSVersionTable.PSVersion`

### **NixOS**
- **System Configuration**: Uses NixOS modules
- **User Configuration**: Dynamic user detection
- **Services**: Platform-specific services

## 🔧 **Dynamic Features**

### **1. Automatic User Detection**
```nix
home.username = builtins.getEnv "USER";
home.homeDirectory = builtins.getEnv "HOME";
```

### **2. Shell Detection**
```nix
programs.zsh.enable = if builtins.getEnv "SHELL" == "/bin/zsh" then true else false;
```

### **3. System Information**
```nix
system = builtins.currentSystem;
hostname = builtins.getEnv "HOSTNAME";
```

### **4. Dynamic Paths**
```nix
configHome = "${builtins.getEnv "HOME"}/.config";
dataHome = "${builtins.getEnv "HOME"}/.local/share";
```

### **5. Environment Variables**
```bash
export SYSTEM_USER="${builtins.getEnv "USER"}"
export SYSTEM_HOME="${builtins.getEnv "HOME"}"
export SYSTEM_HOSTNAME="${builtins.getEnv "HOSTNAME"}"
```

## 🚀 **Benefits of Dynamic Configuration**

1. **Portability**: Works on any system without manual configuration
2. **User Agnostic**: Automatically adapts to different usernames
3. **System Agnostic**: Works across different operating systems
4. **Path Agnostic**: Adapts to different home directory structures
5. **Shell Agnostic**: Detects and configures the appropriate shell
6. **Architecture Agnostic**: Works on different CPU architectures

## 📋 **Usage Examples**

### **Deploy on Any System**
```bash
# Automatically detects system and user
./setup.sh
```

### **Development Shell**
```bash
# Shows dynamic system information
nix develop
```

### **Platform-Specific Deployment**
```bash
# macOS
nix run .#deploy-darwin

# Linux
nix run .#deploy-home

# Windows
nix run .#deploy-windows

# NixOS
nix run .#deploy-nixos
```

## 🔍 **Verification**

To verify dynamic detection is working:

```bash
# Check system information
echo "User: $USER"
echo "Home: $HOME"
echo "Hostname: $HOSTNAME"
echo "Shell: $SHELL"

# Check Nix environment
nix develop --command env | grep SYSTEM_
```

## 🎯 **Customization**

While the system is fully dynamic, you can still customize:

1. **Git Identity**: Edit `.gitconfig` for your git username/email
2. **Shell Preferences**: Modify shell configuration in `home.nix`
3. **Additional Packages**: Add packages to the `home.packages` list
4. **Custom Aliases**: Add custom aliases in shell configuration
5. **Environment Variables**: Add custom environment variables

The system will automatically adapt these customizations to your specific environment while maintaining the dynamic detection for system-specific values.
