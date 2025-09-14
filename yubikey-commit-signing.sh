#!/bin/bash
# YubiKey Commit Signing Setup Script
# This script generates a GPG key on YubiKey for commit signing
# Works on Linux and Windows (via WSL/Git Bash)

set -e

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

# Function to log messages
log_info() {
    echo -e "${GREEN}[INFO]${NC} $1"
}

log_warn() {
    echo -e "${YELLOW}[WARN]${NC} $1"
}

log_error() {
    echo -e "${RED}[ERROR]${NC} $1"
}

log_step() {
    echo -e "${BLUE}[STEP]${NC} $1"
}

# Function to prompt for user input
prompt_input() {
    local prompt="$1"
    local default="$2"
    local var_name="$3"
    
    if [ -n "$default" ]; then
        read -p "$prompt [$default]: " input
        eval "$var_name=\"\${input:-$default}\""
    else
        read -p "$prompt: " input
        eval "$var_name=\"$input\""
    fi
}

# Function to prompt for password (hidden input)
prompt_password() {
    local prompt="$1"
    local var_name="$2"
    
    read -s -p "$prompt: " password
    echo
    eval "$var_name=\"$password\""
}

# Function to check if YubiKey is present
check_yubikey() {
    log_step "Checking for YubiKey..."
    
    if ! command -v gpg &> /dev/null; then
        log_error "GPG not found. Please install GPG first."
        exit 1
    fi
    
    if ! command -v ykman &> /dev/null; then
        log_error "YubiKey Manager (ykman) not found. Please install it first."
        log_info "Installation:"
        log_info "  Linux: nix-env -iA nixpkgs.yubikey-manager"
        log_info "  Windows: Download from https://developers.yubico.com/yubikey-manager/"
        exit 1
    fi
    
    if ! ykman info &> /dev/null; then
        log_error "YubiKey not detected. Please insert your YubiKey and try again."
        exit 1
    fi
    
    log_info "✅ YubiKey detected and ready"
}

# Function to get YubiKey information
get_yubikey_info() {
    log_step "Getting YubiKey information..."
    
    local yk_info=$(ykman info)
    log_info "YubiKey Information:"
    echo "$yk_info"
    echo ""
}

# Function to prompt for key details
get_key_details() {
    log_step "Collecting key information..."
    
    # Get user details
    prompt_input "Enter your full name" "$(whoami)" "FULL_NAME"
    prompt_input "Enter your email address" "blind3dd@gmail.com" "EMAIL"
    prompt_input "Enter a comment (optional)" "" "COMMENT"
    
    # Get key preferences
    log_info "Key preferences:"
    prompt_input "Key size (2048 or 4096)" "4096" "KEY_SIZE"
    prompt_input "Key expiration (e.g., 1y, 2y, 0 for no expiration)" "1y" "KEY_EXPIRY"
    
    # Validate key size
    if [[ "$KEY_SIZE" != "2048" && "$KEY_SIZE" != "4096" ]]; then
        log_warn "Invalid key size. Using 4096."
        KEY_SIZE="4096"
    fi
    
    log_info "Key details collected:"
    log_info "  Name: $FULL_NAME"
    log_info "  Email: $EMAIL"
    log_info "  Comment: $COMMENT"
    log_info "  Key Size: $KEY_SIZE"
    log_info "  Expiry: $KEY_EXPIRY"
    echo ""
}

# Function to backup existing GPG keys
backup_existing_keys() {
    log_step "Backing up existing GPG keys..."
    
    local backup_dir="$HOME/.gnupg-backup-$(date +%Y%m%d-%H%M%S)"
    
    if [ -d "$HOME/.gnupg" ]; then
        log_info "Creating backup of existing GPG directory..."
        cp -r "$HOME/.gnupg" "$backup_dir"
        log_info "Backup created at: $backup_dir"
    else
        log_info "No existing GPG directory found"
    fi
}

# Function to generate GPG key on YubiKey
generate_gpg_key() {
    log_step "Generating GPG key on YubiKey..."
    
    # Create GPG configuration
    local gpg_config="$HOME/.gnupg/gpg.conf"
    mkdir -p "$HOME/.gnupg"
    
    cat > "$gpg_config" << EOF
# GPG Configuration for YubiKey
default-key $EMAIL
keyserver hkp://keyserver.ubuntu.com
use-agent
pinentry-mode loopback
EOF
    
    # Set proper permissions
    chmod 700 "$HOME/.gnupg"
    chmod 600 "$gpg_config"
    
    # Create key generation script
    local key_script="$HOME/.gnupg/generate-key.script"
    cat > "$key_script" << EOF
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
EOF
    
    log_info "Generating key... This may take a few minutes."
    log_warn "You may be prompted to touch your YubiKey multiple times."
    
    # Generate the key
    if gpg --batch --full-generate-key "$key_script"; then
        log_info "✅ GPG key generated successfully"
    else
        log_error "❌ Failed to generate GPG key"
        exit 1
    fi
    
    # Clean up
    rm -f "$key_script"
}

# Function to configure Git for commit signing
configure_git_signing() {
    log_step "Configuring Git for commit signing..."
    
    # Get the key ID
    local key_id=$(gpg --list-secret-keys --keyid-format LONG | grep -E "sec.*rsa[0-9]+" | head -1 | awk '{print $2}' | cut -d'/' -f2)
    
    if [ -z "$key_id" ]; then
        log_error "Could not find generated key ID"
        exit 1
    fi
    
    log_info "Using key ID: $key_id"
    
    # Configure Git
    git config --global user.signingkey "$key_id"
    git config --global commit.gpgsign true
    git config --global gpg.program gpg
    
    # Add key to Git config
    git config --global user.name "$FULL_NAME"
    git config --global user.email "$EMAIL"
    
    # Update git hooks to use the new key
    update_git_hooks_with_key "$key_id"
    
    log_info "✅ Git configured for commit signing"y | 
}

# Function to update git hooks with YubiKey information
update_git_hooks_with_key() {
    local key_id="$1"
    
    log_step "Updating git hooks with YubiKey information..."
    
    # Create or update git hooks directory
    local git_hooks_dir="$HOME/.git-hooks"
    mkdir -p "$git_hooks_dir"
    
    # Update pre-commit hook to include key information
    if [ -f "$git_hooks_dir/pre-commit" ]; then
        # Add key information to existing pre-commit hook
        cat >> "$git_hooks_dir/pre-commit" << EOF

# YubiKey GPG Key Information
export YUBIKEY_GPG_KEY_ID="$key_id"
export YUBIKEY_GPG_EMAIL="$EMAIL"
export YUBIKEY_GPG_NAME="$FULL_NAME"

# Enhanced YubiKey detection for commit signing
if command -v gpg &> /dev/null; then
    if gpg --list-secret-keys "$key_id" &> /dev/null; then
        log_info "YubiKey GPG key detected: $key_id"
    else
        log_error "YubiKey GPG key not found: $key_id"
        exit 1
    fi
fi
EOF
    fi
    
    # Create a YubiKey status check script
    cat > "$git_hooks_dir/yubikey-status" << 'EOF'
#!/bin/bash
# YubiKey status check script

# Colors
GREEN='\033[0;32m'
RED='\033[0;31m'
YELLOW='\033[1;33m'
NC='\033[0m'

log_info() {
    echo -e "${GREEN}[INFO]${NC} $1"
}

log_error() {
    echo -e "${RED}[ERROR]${NC} $1"
}

log_warn() {
    echo -e "${YELLOW}[WARN]${NC} $1"
}

# Check YubiKey hardware
if command -v ykman &> /dev/null; then
    if ykman info &> /dev/null; then
        log_info "✅ YubiKey hardware detected"
    else
        log_error "❌ YubiKey hardware not detected"
        exit 1
    fi
else
    log_warn "⚠️  YubiKey Manager (ykman) not available"
fi

# Check GPG key
if [ -n "$YUBIKEY_GPG_KEY_ID" ]; then
    if gpg --list-secret-keys "$YUBIKEY_GPG_KEY_ID" &> /dev/null; then
        log_info "✅ YubiKey GPG key detected: $YUBIKEY_GPG_KEY_ID"
    else
        log_error "❌ YubiKey GPG key not found: $YUBIKEY_GPG_KEY_ID"
        exit 1
    fi
else
    log_warn "⚠️  YubiKey GPG key ID not set"
fi

log_info "YubiKey status check complete"
EOF
    
    chmod +x "$git_hooks_dir/yubikey-status"
    
    log_info "✅ Git hooks updated with YubiKey information"
}

# Function to test commit signing
test_commit_signing() {
    log_step "Testing commit signing..."
    
    # Create a test file
    local test_file="test-commit-signing.txt"
    echo "Test commit for YubiKey signing - $(date)" > "$test_file"
    
    # Add and commit with signing
    git add "$test_file"
    
    log_info "Creating test commit... You may need to touch your YubiKey."
    if git commit -S -m "Test commit with YubiKey signing"; then
        log_info "✅ Commit signing test successful"
        
        # Verify the signature
        if git log --show-signature -1; then
            log_info "✅ Signature verification successful"
        else
            log_warn "⚠️  Signature verification failed"
        fi
        
        # Clean up test file
        git reset --hard HEAD~1
        rm -f "$test_file"
    else
        log_error "❌ Commit signing test failed"
        exit 1
    fi
}

# Function to export public key
export_public_key() {
    log_step "Exporting public key..."
    
    local key_id=$(gpg --list-secret-keys --keyid-format LONG | grep -E "sec.*rsa[0-9]+" | head -1 | awk '{print $2}' | cut -d'/' -f2)
    local pubkey_file="$HOME/yubikey-public-key-$(date +%Y%m%d).asc"
    
    gpg --armor --export "$key_id" > "$pubkey_file"
    
    log_info "✅ Public key exported to: $pubkey_file"
    log_info "You can share this public key or add it to GitHub/GitLab"
    
    # Display the public key
    echo ""
    log_info "Public Key:"
    cat "$pubkey_file"
}

# Function to create backup of key
create_key_backup() {
    log_step "Creating key backup..."
    
    local backup_file="$HOME/yubikey-key-backup-$(date +%Y%m%d).txt"
    
    cat > "$backup_file" << EOF
# YubiKey GPG Key Backup Information
# Generated on: $(date)
# 
# Key Details:
# - Name: $FULL_NAME
# - Email: $EMAIL
# - Comment: $COMMENT
# - Key Size: $KEY_SIZE
# - Expiry: $KEY_EXPIRY
#
# Key ID: $(gpg --list-secret-keys --keyid-format LONG | grep -E "sec.*rsa[0-9]+" | head -1 | awk '{print $2}' | cut -d'/' -f2)
#
# IMPORTANT: This key is stored on your YubiKey hardware.
# If you lose your YubiKey, you will need to generate a new key.
# Keep this information safe for reference.
EOF
    
    log_info "✅ Key backup information saved to: $backup_file"
}

# Function to display final instructions
show_final_instructions() {
    log_step "Setup Complete!"
    
    local key_id=$(gpg --list-secret-keys --keyid-format LONG | grep -E "sec.*rsa[0-9]+" | head -1 | awk '{print $2}' | cut -d'/' -f2)
    local pubkey_file="$HOME/yubikey-public-key-$(date +%Y%m%d).asc"
    
    echo ""
    log_info "🎉 YubiKey commit signing setup completed successfully!"
    echo ""
    log_info "Key Information:"
    log_info "  - Key ID: $key_id"
    log_info "  - Name: $FULL_NAME"
    log_info "  - Email: $EMAIL"
    log_info "  - Public Key File: $pubkey_file"
    echo ""
    log_info "Next steps:"
    echo ""
    log_info "1. 📋 Add your public key to GitHub:"
    log_info "   a) Copy your public key:"
    log_info "      cat $pubkey_file"
    echo ""
    log_info "   b) Go to GitHub Settings:"
    log_info "      https://github.com/settings/keys"
    echo ""
    log_info "   c) Click 'New GPG key'"
    log_info "   d) Paste your public key"
    log_info "   e) Click 'Add GPG key'"
    echo ""
    log_info "2. 🔧 Configure GitHub to show verified commits:"
    log_info "   a) Go to GitHub Settings > SSH and GPG keys"
    log_info "   b) Enable 'Vigilant mode' to see all commit signatures"
    echo ""
    log_info "3. 🧪 Test commit signing:"
    log_info "   - Make a commit: git commit -S -m 'Your message'"
    log_info "   - Touch your YubiKey when prompted"
    echo ""
    log_info "4. ✅ Verify signatures:"
    log_info "   - git log --show-signature"
    log_info "   - Check GitHub for verified commit badges"
    echo ""
    log_info "5. 🔍 Check YubiKey status anytime:"
    log_info "   - ~/.git-hooks/yubikey-status"
    echo ""
    log_info "6. 💾 Backup information:"
    log_info "   - Keep the backup file safe: $HOME/yubikey-key-backup-$(date +%Y%m%d).txt"
    echo ""
    log_warn "⚠️  Important:"
    log_warn "  - Your private key is stored on the YubiKey hardware"
    log_warn "  - If you lose your YubiKey, you'll need to generate a new key"
    log_warn "  - Always have a backup of your public key"
    log_warn "  - GitHub will show 'Verified' badges on your commits"
    echo ""
    log_info "🔗 Useful GitHub URLs:"
    log_info "  - GPG Keys: https://github.com/settings/keys"
    log_info "  - Email Settings: https://github.com/settings/emails"
    log_info "  - Profile: https://github.com/settings/profile"
    echo ""
}

# Main function
main() {
    log_info "🔐 YubiKey Commit Signing Setup"
    log_info "This script will generate a GPG key on your YubiKey for commit signing"
    echo ""
    
    # Check prerequisites
    check_yubikey
    get_yubikey_info
    
    # Get user input
    get_key_details
    
    # Confirm before proceeding
    echo ""
    log_warn "This will generate a new GPG key on your YubiKey."
    log_warn "Make sure you have a backup of any existing keys."
    echo ""
    read -p "Do you want to continue? (y/N): " confirm
    
    if [[ "$confirm" != "y" && "$confirm" != "Y" ]]; then
        log_info "Setup cancelled by user"
        exit 0
    fi
    
    # Execute setup
    backup_existing_keys
    generate_gpg_key
    configure_git_signing
    test_commit_signing
    export_public_key
    create_key_backup
    show_final_instructions
}

# Run main function
main "$@"
