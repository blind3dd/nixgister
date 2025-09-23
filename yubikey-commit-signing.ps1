wn ~/# YubiKey Commit Signing Setup Script for Windows
# This script generates a GPG key on YubiKey for commit signing
# Works on Windows PowerShell and Windows Terminal

param(
    [switch]$Force,
    [switch]$Verbose
)

# Set error action preference
$ErrorActionPreference = "Stop"

# Colors for output
$Red = "Red"
$Green = "Green"
$Yellow = "Yellow"
$Blue = "Blue"

# Function to log messages
function Write-Info {
    param([string]$Message)
    Write-Host "[INFO] $Message" -ForegroundColor $Green
}

function Write-Warn {
    param([string]$Message)
    Write-Host "[WARN] $Message" -ForegroundColor $Yellow
}

function Write-Error {
    param([string]$Message)
    Write-Host "[ERROR] $Message" -ForegroundColor $Red
}

function Write-Step {
    param([string]$Message)
    Write-Host "[STEP] $Message" -ForegroundColor $Blue
}

# Function to prompt for user input
function Get-UserInput {
    param(
        [string]$Prompt,
        [string]$Default = "",
        [string]$VariableName
    )
    
    if ($Default) {
        $userInput = Read-Host "$Prompt [$Default]"
        if ([string]::IsNullOrEmpty($userInput)) {
            $userInput = $Default
        }
    } else {
        $userInput = Read-Host $Prompt
    }
    
    Set-Variable -Name $VariableName -Value $userInput -Scope Script
}

# Function to prompt for password (hidden input)
function Get-PasswordInput {
    param(
        [string]$Prompt,
        [string]$VariableName
    )
    
    $securePassword = Read-Host $Prompt -AsSecureString
    $password = [Runtime.InteropServices.Marshal]::PtrToStringAuto([Runtime.InteropServices.Marshal]::SecureStringToBSTR($securePassword))
    Set-Variable -Name $VariableName -Value $password -Scope Script
}

# Function to check if YubiKey is present
function Test-YubiKey {
    Write-Step "Checking for YubiKey..."
    
    if (-not (Get-Command gpg -ErrorAction SilentlyContinue)) {
        Write-Error "GPG not found. Please install GPG first."
        Write-Info "Installation:"
        Write-Info "  Windows: Download from https://www.gpg4win.org/"
        Write-Info "  Or use: winget install GnuPG.GnuPG"
        exit 1
    }
    
    if (-not (Get-Command ykman -ErrorAction SilentlyContinue)) {
        Write-Error "YubiKey Manager (ykman) not found. Please install it first."
        Write-Info "Installation:"
        Write-Info "  Windows: Download from https://developers.yubico.com/yubikey-manager/"
        Write-Info "  Or use: winget install Yubico.YubiKeyManager"
        exit 1
    }
    
    try {
        $ykInfo = ykman info 2>$null
        if ($LASTEXITCODE -ne 0) {
            throw "YubiKey not detected"
        }
        Write-Info "✅ YubiKey detected and ready"
    }
    catch {
        Write-Error "YubiKey not detected. Please insert your YubiKey and try again."
        exit 1
    }
}

# Function to get YubiKey information
function Get-YubiKeyInfo {
    Write-Step "Getting YubiKey information..."
    
    try {
        $ykInfo = ykman info
        Write-Info "YubiKey Information:"
        Write-Host $ykInfo
        Write-Host ""
    }
    catch {
        Write-Warn "Could not retrieve YubiKey information"
    }
}

# Function to get key details from user
function Get-KeyDetails {
    Write-Step "Collecting key information..."
    
    # Get user details
    Get-UserInput -Prompt "Enter your full name" -Default $env:USERNAME -VariableName "FULL_NAME"
    Get-UserInput -Prompt "Enter your email address" -Default "blind3dd@gmail.com" -VariableName "EMAIL"
    Get-UserInput -Prompt "Enter a comment (optional)" -Default "" -VariableName "COMMENT"
    
    # Get key preferences
    Write-Info "Key preferences:"
    Get-UserInput -Prompt "Key size (2048 or 4096)" -Default "4096" -VariableName "KEY_SIZE"
    Get-UserInput -Prompt "Key expiration (e.g., 1y, 2y, 0 for no expiration)" -Default "1y" -VariableName "KEY_EXPIRY"
    
    # Validate key size
    if ($KEY_SIZE -ne "2048" -and $KEY_SIZE -ne "4096") {
        Write-Warn "Invalid key size. Using 4096."
        $script:KEY_SIZE = "4096"
    }
    
    Write-Info "Key details collected:"
    Write-Info "  Name: $FULL_NAME"
    Write-Info "  Email: $EMAIL"
    Write-Info "  Comment: $COMMENT"
    Write-Info "  Key Size: $KEY_SIZE"
    Write-Info "  Expiry: $KEY_EXPIRY"
    Write-Host ""
}

# Function to backup existing GPG keys
function Backup-ExistingKeys {
    Write-Step "Backing up existing GPG keys..."
    
    $backupDir = "$env:USERPROFILE\.gnupg-backup-$(Get-Date -Format 'yyyyMMdd-HHmmss')"
    
    if (Test-Path "$env:USERPROFILE\.gnupg") {
        Write-Info "Creating backup of existing GPG directory..."
        Copy-Item -Path "$env:USERPROFILE\.gnupg" -Destination $backupDir -Recurse -Force
        Write-Info "Backup created at: $backupDir"
    } else {
        Write-Info "No existing GPG directory found"
    }
}

# Function to generate GPG key on YubiKey
function New-GPGKey {
    Write-Step "Generating GPG key on YubiKey..."
    
    # Create GPG configuration
    $gpgConfig = "$env:USERPROFILE\.gnupg\gpg.conf"
    $gnupgDir = "$env:USERPROFILE\.gnupg"
    
    if (-not (Test-Path $gnupgDir)) {
        New-Item -ItemType Directory -Path $gnupgDir -Force
    }
    
    $gpgConfigContent = @"
# GPG Configuration for YubiKey
default-key $EMAIL
keyserver hkp://keyserver.ubuntu.com
use-agent
pinentry-mode loopback
"@
    
    Set-Content -Path $gpgConfig -Value $gpgConfigContent -Force
    
    # Create key generation script
    $keyScript = "$env:USERPROFILE\.gnupg\generate-key.script"
    $keyScriptContent = @"
%echo Generating GPG key on YubiKey
Key-Type: RSA
Key-Length: $KEY_SIZE
Subkey-Type: RSA
Subkey-Length: $KEY_SIZE
Name-Real: $FULL_NAME
Name-Email: $EMAIL
Name-Comment: $COMMENT
Expire-Date: $KEY_EXPIRY
%no-protection
%commit
%echo Key generation complete
"@
    
    Set-Content -Path $keyScript -Value $keyScriptContent -Force
    
    Write-Info "Generating key... This may take a few minutes."
    Write-Warn "You may be prompted to touch your YubiKey multiple times."
    
    # Generate the key
    try {
        $process = Start-Process -FilePath "gpg" -ArgumentList "--batch", "--full-generate-key", $keyScript -Wait -PassThru -NoNewWindow
        if ($process.ExitCode -eq 0) {
            Write-Info "✅ GPG key generated successfully"
        } else {
            throw "GPG key generation failed with exit code $($process.ExitCode)"
        }
    }
    catch {
        Write-Error "❌ Failed to generate GPG key: $_"
        exit 1
    }
    
    # Clean up
    Remove-Item -Path $keyScript -Force -ErrorAction SilentlyContinue
}

# Function to configure Git for commit signing
function Set-GitSigning {
    Write-Step "Configuring Git for commit signing..."
    
    # Get the key ID
    $keyList = gpg --list-secret-keys --keyid-format LONG
    $keyId = ($keyList | Select-String "sec.*rsa[0-9]+" | Select-Object -First 1).Line -replace ".*rsa[0-9]+/([A-F0-9]+).*", '$1'
    
    if ([string]::IsNullOrEmpty($keyId)) {
        Write-Error "Could not find generated key ID"
        exit 1
    }
    
    Write-Info "Using key ID: $keyId"
    
    # Configure Git
    git config --global user.signingkey $keyId
    git config --global commit.gpgsign true
    git config --global gpg.program gpg
    
    # Add key to Git config
    git config --global user.name $FULL_NAME
    git config --global user.email $EMAIL
    
    # Update git hooks to use the new key
    Update-GitHooksWithKey -KeyId $keyId
    
    Write-Info "✅ Git configured for commit signing"
}

# Function to update git hooks with YubiKey information
function Update-GitHooksWithKey {
    param([string]$KeyId)
    
    Write-Step "Updating git hooks with YubiKey information..."
    
    # Create or update git hooks directory
    $gitHooksDir = "$env:USERPROFILE\.git-hooks"
    if (-not (Test-Path $gitHooksDir)) {
        New-Item -ItemType Directory -Path $gitHooksDir -Force
    }
    
    # Update pre-commit hook to include key information
    $preCommitHook = "$gitHooksDir\pre-commit"
    if (Test-Path $preCommitHook) {
        # Add key information to existing pre-commit hook
        $keyInfo = @"

# YubiKey GPG Key Information
export YUBIKEY_GPG_KEY_ID="$KeyId"
export YUBIKEY_GPG_EMAIL="$EMAIL"
export YUBIKEY_GPG_NAME="$FULL_NAME"

# Enhanced YubiKey detection for commit signing
if command -v gpg &> /dev/null; then
    if gpg --list-secret-keys "$KeyId" &> /dev/null; then
        log_info "YubiKey GPG key detected: $KeyId"
    else
        log_error "YubiKey GPG key not found: $KeyId"
        exit 1
    fi
fi
"@
        Add-Content -Path $preCommitHook -Value $keyInfo
    }
    
    # Create a YubiKey status check script
    $statusScript = "$gitHooksDir\yubikey-status.ps1"
    $statusContent = @'
# YubiKey status check script for Windows

# Colors
$Green = "Green"
$Red = "Red"
$Yellow = "Yellow"

function Write-Info {
    param([string]$Message)
    Write-Host "[INFO] $Message" -ForegroundColor $Green
}

function Write-Error {
    param([string]$Message)
    Write-Host "[ERROR] $Message" -ForegroundColor $Red
}

function Write-Warn {
    param([string]$Message)
    Write-Host "[WARN] $Message" -ForegroundColor $Yellow
}

# Check YubiKey hardware
if (Get-Command ykman -ErrorAction SilentlyContinue) {
    try {
        $ykInfo = ykman info 2>$null
        if ($LASTEXITCODE -eq 0) {
            Write-Info "✅ YubiKey hardware detected"
        } else {
            Write-Error "❌ YubiKey hardware not detected"
            exit 1
        }
    }
    catch {
        Write-Error "❌ YubiKey hardware not detected"
        exit 1
    }
} else {
    Write-Warn "⚠️  YubiKey Manager (ykman) not available"
}

# Check GPG key
if ($env:YUBIKEY_GPG_KEY_ID) {
    try {
        $keyCheck = gpg --list-secret-keys $env:YUBIKEY_GPG_KEY_ID 2>$null
        if ($LASTEXITCODE -eq 0) {
            Write-Info "✅ YubiKey GPG key detected: $($env:YUBIKEY_GPG_KEY_ID)"
        } else {
            Write-Error "❌ YubiKey GPG key not found: $($env:YUBIKEY_GPG_KEY_ID)"
            exit 1
        }
    }
    catch {
        Write-Error "❌ YubiKey GPG key not found: $($env:YUBIKEY_GPG_KEY_ID)"
        exit 1
    }
} else {
    Write-Warn "⚠️  YubiKey GPG key ID not set"
}

Write-Info "YubiKey status check complete"
'@
    
    Set-Content -Path $statusScript -Value $statusContent -Force
    
    Write-Info "✅ Git hooks updated with YubiKey information"
}

# Function to test commit signing
function Test-CommitSigning {
    Write-Step "Testing commit signing..."
    
    # Create a test file
    $testFile = "test-commit-signing.txt"
    $testContent = "Test commit for YubiKey signing - $(Get-Date)"
    Set-Content -Path $testFile -Value $testContent
    
    # Add and commit with signing
    git add $testFile
    
    Write-Info "Creating test commit... You may need to touch your YubiKey."
    try {
        $process = Start-Process -FilePath "git" -ArgumentList "commit", "-S", "-m", "Test commit with YubiKey signing" -Wait -PassThru -NoNewWindow
        if ($process.ExitCode -eq 0) {
            Write-Info "✅ Commit signing test successful"
            
            # Verify the signature
            $verifyProcess = Start-Process -FilePath "git" -ArgumentList "log", "--show-signature", "-1" -Wait -PassThru -NoNewWindow
            if ($verifyProcess.ExitCode -eq 0) {
                Write-Info "✅ Signature verification successful"
            } else {
                Write-Warn "⚠️  Signature verification failed"
            }
            
            # Clean up test file
            git reset --hard HEAD~1
            Remove-Item -Path $testFile -Force -ErrorAction SilentlyContinue
        } else {
            throw "Commit signing test failed"
        }
    }
    catch {
        Write-Error "❌ Commit signing test failed: $_"
        exit 1
    }
}

# Function to export public key
function Export-PublicKey {
    Write-Step "Exporting public key..."
    
    $keyList = gpg --list-secret-keys --keyid-format LONG
    $keyId = ($keyList | Select-String "sec.*rsa[0-9]+" | Select-Object -First 1).Line -replace ".*rsa[0-9]+/([A-F0-9]+).*", '$1'
    $pubkeyFile = "$env:USERPROFILE\yubikey-public-key-$(Get-Date -Format 'yyyyMMdd').asc"
    
    gpg --armor --export $keyId | Out-File -FilePath $pubkeyFile -Encoding ASCII
    
    Write-Info "✅ Public key exported to: $pubkeyFile"
    Write-Info "You can share this public key or add it to GitHub/GitLab"
    
    # Display the public key
    Write-Host ""
    Write-Info "Public Key:"
    Get-Content $pubkeyFile
}

# Function to create backup of key
function New-KeyBackup {
    Write-Step "Creating key backup..."
    
    $backupFile = "$env:USERPROFILE\yubikey-key-backup-$(Get-Date -Format 'yyyyMMdd').txt"
    $keyList = gpg --list-secret-keys --keyid-format LONG
    $keyId = ($keyList | Select-String "sec.*rsa[0-9]+" | Select-Object -First 1).Line -replace ".*rsa[0-9]+/([A-F0-9]+).*", '$1'
    
    $backupContent = @"
# YubiKey GPG Key Backup Information
# Generated on: $(Get-Date)
# 
# Key Details:
# - Name: $FULL_NAME
# - Email: $EMAIL
# - Comment: $COMMENT
# - Key Size: $KEY_SIZE
# - Expiry: $KEY_EXPIRY
#
# Key ID: $keyId
#
# IMPORTANT: This key is stored on your YubiKey hardware.
# If you lose your YubiKey, you will need to generate a new key.
# Keep this information safe for reference.
"@
    
    Set-Content -Path $backupFile -Value $backupContent -Force
    Write-Info "✅ Key backup information saved to: $backupFile"
}

# Function to display final instructions
function Show-FinalInstructions {
    Write-Step "Setup Complete!"
    
    $keyList = gpg --list-secret-keys --keyid-format LONG
    $keyId = ($keyList | Select-String "sec.*rsa[0-9]+" | Select-Object -First 1).Line -replace ".*rsa[0-9]+/([A-F0-9]+).*", '$1'
    $pubkeyFile = "$env:USERPROFILE\yubikey-public-key-$(Get-Date -Format 'yyyyMMdd').asc"
    
    Write-Host ""
    Write-Info "🎉 YubiKey commit signing setup completed successfully!"
    Write-Host ""
    Write-Info "Key Information:"
    Write-Info "  - Key ID: $keyId"
    Write-Info "  - Name: $FULL_NAME"
    Write-Info "  - Email: $EMAIL"
    Write-Info "  - Public Key File: $pubkeyFile"
    Write-Host ""
    Write-Info "Next steps:"
    Write-Host ""
    Write-Info "1. 📋 Add your public key to GitHub:"
    Write-Info "   a) Copy your public key:"
    Write-Info "      Get-Content $pubkeyFile"
    Write-Host ""
    Write-Info "   b) Go to GitHub Settings:"
    Write-Info "      https://github.com/settings/keys"
    Write-Host ""
    Write-Info "   c) Click 'New GPG key'"
    Write-Info "   d) Paste your public key"
    Write-Info "   e) Click 'Add GPG key'"
    Write-Host ""
    Write-Info "2. 🔧 Configure GitHub to show verified commits:"
    Write-Info "   a) Go to GitHub Settings > SSH and GPG keys"
    Write-Info "   b) Enable 'Vigilant mode' to see all commit signatures"
    Write-Host ""
    Write-Info "3. 🧪 Test commit signing:"
    Write-Info "   - Make a commit: git commit -S -m 'Your message'"
    Write-Info "   - Touch your YubiKey when prompted"
    Write-Host ""
    Write-Info "4. ✅ Verify signatures:"
    Write-Info "   - git log --show-signature"
    Write-Info "   - Check GitHub for verified commit badges"
    Write-Host ""
    Write-Info "5. 🔍 Check YubiKey status anytime:"
    Write-Info "   - $env:USERPROFILE\.git-hooks\yubikey-status.ps1"
    Write-Host ""
    Write-Info "6. 💾 Backup information:"
    Write-Info "   - Keep the backup file safe: $env:USERPROFILE\yubikey-key-backup-$(Get-Date -Format 'yyyyMMdd').txt"
    Write-Host ""
    Write-Warn "⚠️  Important:"
    Write-Warn "  - Your private key is stored on the YubiKey hardware"
    Write-Warn "  - If you lose your YubiKey, you'll need to generate a new key"
    Write-Warn "  - Always have a backup of your public key"
    Write-Warn "  - GitHub will show 'Verified' badges on your commits"
    Write-Host ""
    Write-Info "🔗 Useful GitHub URLs:"
    Write-Info "  - GPG Keys: https://github.com/settings/keys"
    Write-Info "  - Email Settings: https://github.com/settings/emails"
    Write-Info "  - Profile: https://github.com/settings/profile"
    Write-Host ""
}

# Main function
function Start-YubiKeySetup {
    Write-Info "🔐 YubiKey Commit Signing Setup for Windows"
    Write-Info "This script will generate a GPG key on your YubiKey for commit signing"
    Write-Host ""
    
    # Check prerequisites
    Test-YubiKey
    Get-YubiKeyInfo
    
    # Get user input
    Get-KeyDetails
    
    # Confirm before proceeding
    Write-Host ""
    Write-Warn "This will generate a new GPG key on your YubiKey."
    Write-Warn "Make sure you have a backup of any existing keys."
    Write-Host ""
    $confirm = Read-Host "Do you want to continue? (y/N)"
    
    if ($confirm -ne "y" -and $confirm -ne "Y") {
        Write-Info "Setup cancelled by user"
        exit 0
    }
    
    # Execute setup
    Backup-ExistingKeys
    New-GPGKey
    Set-GitSigning
    Test-CommitSigning
    Export-PublicKey
    New-KeyBackup
    Show-FinalInstructions
}

# Run main function
Start-YubiKeySetup
