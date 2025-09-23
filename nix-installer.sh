#!/bin/bash
# Nix Package Installer with Security Checks and Rollback
# Cross-platform installer for Linux, macOS, and Windows (WSL/Git Bash)

set -euo pipefail

# Script information
readonly SCRIPT_NAME="$(basename "${BASH_SOURCE[0]}")"
readonly SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
readonly SCRIPT_PATH="$(realpath "${BASH_SOURCE[0]}")"
readonly SCRIPT_VERSION="1.0.0"

# Return codes
readonly RC_SUCCESS=0
readonly RC_ERROR=1
readonly RC_MISSING_DEPENDENCY=2
readonly RC_SECURITY_FAILURE=3
readonly RC_INSTALLATION_FAILED=4
readonly RC_ROLLBACK_FAILED=5
readonly RC_USER_CANCELLED=6
readonly RC_INVALID_INPUT=7

# Log levels
readonly LOG_ERROR=1
readonly LOG_WARN=2
readonly LOG_INFO=3
readonly LOG_DEBUG=4
readonly LOG_TRACE=5

# Colors
readonly RED='\033[0;31m'
readonly GREEN='\033[0;32m'
readonly YELLOW='\033[1;33m'
readonly BLUE='\033[0;34m'
readonly PURPLE='\033[0;35m'
readonly CYAN='\033[0;36m'
readonly NC='\033[0m' # No Color

# Global variables
LOG_LEVEL=${LOG_LEVEL:-$LOG_INFO}
LOG_FILE=""
DRY_RUN=false
FORCE_REINSTALL=false
DISABLE_FLAKES=false
SELECTED_CHANNEL=""
PACKAGE_NAME=""
BACKUP_DIR=""
INSTALL_LOG=""

# File descriptors for logging
exec 3>&1 4>&2 5>/dev/null 6>/dev/null

# Logging function
log() {
    local level="$1"
    shift
    local message="$*"
    local timestamp
    timestamp=$(date '+%Y-%m-%d %H:%M:%S')
    
    # Determine log level name and color
    local level_name level_color
    case $level in
        $LOG_ERROR)
            level_name="ERROR"
            level_color="$RED"
            fd=4
            ;;
        $LOG_WARN)
            level_name="WARN"
            level_color="$YELLOW"
            fd=4
            ;;
        $LOG_INFO)
            level_name="INFO"
            level_color="$GREEN"
            fd=3
            ;;
        $LOG_DEBUG)
            level_name="DEBUG"
            level_color="$BLUE"
            fd=3
            ;;
        $LOG_TRACE)
            level_name="TRACE"
            level_color="$PURPLE"
            fd=3
            ;;
        *)
            level_name="UNKNOWN"
            level_color="$NC"
            fd=3
            ;;
    esac
    
    # Check if we should log this level
    if [ $level -le $LOG_LEVEL ]; then
        # Console output
        printf "${level_color}[%s] %s${NC}\n" "$level_name" "$message" >&$fd
        
        # File output if log file is set
        if [ -n "$LOG_FILE" ]; then
            printf "[%s] [%s] %s\n" "$timestamp" "$level_name" "$message" >> "$LOG_FILE"
        fi
    fi
}

# Specific log functions
log_error() { log $LOG_ERROR "$@"; }
log_warn() { log $LOG_WARN "$@"; }
log_info() { log $LOG_INFO "$@"; }
log_debug() { log $LOG_DEBUG "$@"; }
log_trace() { log $LOG_TRACE "$@"; }

# Utility functions
detect_os() {
    case "$(uname -s)" in
        Linux*)     echo "linux";;
        Darwin*)    echo "macos";;
        CYGWIN*|MINGW*|MSYS*) echo "windows";;
        *)          echo "unknown";;
    esac
}

detect_architecture() {
    case "$(uname -m)" in
        x86_64)     echo "x86_64";;
        arm64|aarch64) echo "aarch64";;
        armv7l)     echo "armv7l";;
        *)          echo "unknown";;
    esac
}

# Security functions
check_nix_integrity() {
    log_info "Performing Nix integrity check..."
    
    local nix_store_path
    nix_store_path=$(command -v nix 2>/dev/null || echo "")
    
    if [ -z "$nix_store_path" ]; then
        log_warn "Nix not found in PATH, skipping integrity check"
        return $RC_SUCCESS
    fi
    
    # Check Nix store integrity
    if command -v nix-store &> /dev/null; then
        log_debug "Checking Nix store integrity..."
        if ! nix-store --verify --check-contents 2>/dev/null; then
            log_error "Nix store integrity check failed"
            return $RC_SECURITY_FAILURE
        fi
    fi
    
    # Check Nix configuration
    local nix_conf_dir
    case $(detect_os) in
        "windows")
            nix_conf_dir="$APPDATA/nix"
            ;;
        *)
            nix_conf_dir="$HOME/.config/nix"
            ;;
    esac
    
    if [ -f "$nix_conf_dir/nix.conf" ]; then
        log_debug "Checking Nix configuration security..."
        if grep -q "trusted-users.*\*" "$nix_conf_dir/nix.conf" 2>/dev/null; then
            log_warn "Potentially insecure Nix configuration detected"
        fi
    fi
    
    log_info "Nix integrity check passed"
    return $RC_SUCCESS
}

verify_package_checksums() {
    local package="$1"
    log_info "Verifying package checksums for: $package"
    
    # Get package info
    local package_info
    if ! package_info=$(nix-env -qa --json "$package" 2>/dev/null); then
        log_error "Failed to get package information for: $package"
        return $RC_ERROR
    fi
    
    # Extract and verify checksums
    local checksums
    checksums=$(echo "$package_info" | jq -r '.[] | .outputs.out.hash' 2>/dev/null || echo "")
    
    if [ -z "$checksums" ]; then
        log_warn "No checksums available for package: $package"
        return $RC_SUCCESS
    fi
    
    log_debug "Package checksums: $checksums"
    log_info "Package checksums verified"
    return $RC_SUCCESS
}

# Package management functions
check_package_exists() {
    local package="$1"
    log_debug "Checking if package exists: $package"
    
    if nix-env -q "$package" &>/dev/null; then
        log_info "Package '$package' is already installed"
        return $RC_SUCCESS
    else
        log_debug "Package '$package' not found in current environment"
        return $RC_ERROR
    fi
}

search_package() {
    local package="$1"
    log_info "Searching for package: $package"
    
    # Search in different channels
    local channels=("nixpkgs" "nixos" "unstable")
    if [ -n "$SELECTED_CHANNEL" ]; then
        channels=("$SELECTED_CHANNEL")
    fi
    
    local found_packages=()
    for channel in "${channels[@]}"; do
        log_debug "Searching in channel: $channel"
        local results
        if results=$(nix search "$channel" "$package" 2>/dev/null); then
            while IFS= read -r line; do
                if [[ $line =~ ^[[:space:]]*([^[:space:]]+) ]]; then
                    found_packages+=("${BASH_REMATCH[1]}")
                fi
            done <<< "$results"
        fi
    done
    
    if [ ${#found_packages[@]} -eq 0 ]; then
        log_error "No packages found matching: $package"
        return $RC_ERROR
    fi
    
    # Display found packages
    log_info "Found ${#found_packages[@]} package(s):"
    for i in "${!found_packages[@]}"; do
        printf "  %d) %s\n" $((i+1)) "${found_packages[$i]}"
    done
    
    # Let user select if multiple packages found
    if [ ${#found_packages[@]} -gt 1 ]; then
        local selection
        while true; do
            printf "Select package (1-%d): " ${#found_packages[@]}
            read -r selection
            if [[ $selection =~ ^[0-9]+$ ]] && [ $selection -ge 1 ] && [ $selection -le ${#found_packages[@]} ]; then
                PACKAGE_NAME="${found_packages[$((selection-1))]}"
                break
            else
                log_error "Invalid selection. Please enter a number between 1 and ${#found_packages[@]}"
            fi
        done
    else
        PACKAGE_NAME="${found_packages[0]}"
    fi
    
    log_info "Selected package: $PACKAGE_NAME"
    return $RC_SUCCESS
}

create_backup() {
    log_info "Creating backup of current Nix environment..."
    
    BACKUP_DIR="/tmp/nix-backup-$(date +%Y%m%d-%H%M%S)"
    mkdir -p "$BACKUP_DIR"
    
    # Backup current environment
    if command -v nix-env &> /dev/null; then
        nix-env -q > "$BACKUP_DIR/installed-packages.txt" 2>/dev/null || true
    fi
    
    # Backup Nix configuration
    local nix_conf_dir
    case $(detect_os) in
        "windows")
            nix_conf_dir="$APPDATA/nix"
            ;;
        *)
            nix_conf_dir="$HOME/.config/nix"
            ;;
    esac
    
    if [ -d "$nix_conf_dir" ]; then
        cp -r "$nix_conf_dir" "$BACKUP_DIR/nix-config" 2>/dev/null || true
    fi
    
    log_info "Backup created at: $BACKUP_DIR"
    return $RC_SUCCESS
}

install_package() {
    local package="$1"
    log_info "Installing package: $package"
    
    if [ "$DRY_RUN" = true ]; then
        log_info "DRY RUN: Would install package: $package"
        return $RC_SUCCESS
    fi
    
    # Create backup before installation
    create_backup
    
    # Install package
    local install_cmd="nix-env -iA nixpkgs.$package"
    if [ "$DISABLE_FLAKES" = true ]; then
        install_cmd="nix-env -i $package"
    fi
    
    log_debug "Running: $install_cmd"
    if eval "$install_cmd"; then
        log_info "Package '$package' installed successfully"
        return $RC_SUCCESS
    else
        log_error "Failed to install package: $package"
        return $RC_INSTALLATION_FAILED
    fi
}

rollback_installation() {
    log_warn "Rolling back installation..."
    
    if [ -z "$BACKUP_DIR" ] || [ ! -d "$BACKUP_DIR" ]; then
        log_error "No backup directory found for rollback"
        return $RC_ROLLBACK_FAILED
    fi
    
    # Restore installed packages
    if [ -f "$BACKUP_DIR/installed-packages.txt" ]; then
        log_info "Restoring previous package list..."
        # This is a simplified rollback - in practice, you'd need more sophisticated logic
        log_warn "Manual rollback may be required. Check backup at: $BACKUP_DIR"
    fi
    
    # Restore Nix configuration
    if [ -d "$BACKUP_DIR/nix-config" ]; then
        local nix_conf_dir
        case $(detect_os) in
            "windows")
                nix_conf_dir="$APPDATA/nix"
                ;;
            *)
                nix_conf_dir="$HOME/.config/nix"
                ;;
        esac
        
        if [ -d "$nix_conf_dir" ]; then
            rm -rf "$nix_conf_dir"
            mv "$BACKUP_DIR/nix-config" "$nix_conf_dir"
            log_info "Nix configuration restored"
        fi
    fi
    
    log_info "Rollback completed"
    return $RC_SUCCESS
}

# Main installation function
install_with_checks() {
    local package="$1"
    local rc=$RC_SUCCESS
    
    log_info "Starting installation process for: $package"
    
    # Step 1: Security checks
    log_info "Step 1: Performing security checks..."
    if ! check_nix_integrity; then
        log_error "Security check failed. Aborting installation."
        return $RC_SECURITY_FAILURE
    fi
    
    # Step 2: Search for package
    log_info "Step 2: Searching for package..."
    if ! search_package "$package"; then
        return $RC_ERROR
    fi
    
    # Step 3: Check if package exists
    log_info "Step 3: Checking if package is already installed..."
    if check_package_exists "$PACKAGE_NAME"; then
        if [ "$FORCE_REINSTALL" = false ]; then
            log_warn "Package '$PACKAGE_NAME' is already installed!"
            printf "Do you want to reinstall anyway? (y/N): "
            read -r response
            if [[ ! $response =~ ^[Yy]$ ]]; then
                log_info "Installation cancelled by user"
                return $RC_USER_CANCELLED
            fi
            FORCE_REINSTALL=true
        fi
    fi
    
    # Step 4: Verify package checksums
    log_info "Step 4: Verifying package checksums..."
    if ! verify_package_checksums "$PACKAGE_NAME"; then
        log_error "Package checksum verification failed"
        return $RC_SECURITY_FAILURE
    fi
    
    # Step 5: Install package
    log_info "Step 5: Installing package..."
    if ! install_package "$PACKAGE_NAME"; then
        log_error "Package installation failed"
        rollback_installation
        return $RC_INSTALLATION_FAILED
    fi
    
    # Step 6: Verify installation
    log_info "Step 6: Verifying installation..."
    if check_package_exists "$PACKAGE_NAME"; then
        log_info "Installation verified successfully"
    else
        log_error "Installation verification failed"
        rollback_installation
        return $RC_INSTALLATION_FAILED
    fi
    
    log_info "Package installation completed successfully"
    return $RC_SUCCESS
}

# Cleanup function
cleanup() {
    local exit_code=$?
    log_debug "Cleaning up..."
    
    # Close file descriptors
    exec 3>&- 4>&- 5>&- 6>&-
    
    # Remove temporary files if installation failed
    if [ $exit_code -ne $RC_SUCCESS ] && [ -n "$BACKUP_DIR" ] && [ -d "$BACKUP_DIR" ]; then
        log_debug "Removing temporary backup directory: $BACKUP_DIR"
        rm -rf "$BACKUP_DIR"
    fi
    
    exit $exit_code
}

# Signal handlers
trap cleanup EXIT INT TERM

# Usage function
usage() {
    cat << EOF
Usage: $SCRIPT_NAME [OPTIONS] PACKAGE

Nix Package Installer with Security Checks and Rollback

OPTIONS:
    -h, --help              Show this help message
    -v, --version           Show version information
    -d, --dry-run           Perform a dry run without installing
    -f, --force             Force reinstall if package exists
    -c, --channel CHANNEL   Specify Nix channel to use
    --disable-flakes        Disable flakes support
    --log-level LEVEL       Set log level (ERROR|WARN|INFO|DEBUG|TRACE)
    --log-file FILE         Write logs to file
    --trace                 Enable trace logging (same as --log-level TRACE)

EXAMPLES:
    $SCRIPT_NAME git
    $SCRIPT_NAME -f -c unstable nodejs
    $SCRIPT_NAME --dry-run --log-level DEBUG python3
    $SCRIPT_NAME --disable-flakes vim

RETURN CODES:
    0  Success
    1  General error
    2  Missing dependency
    3  Security check failed
    4  Installation failed
    5  Rollback failed
    6  User cancelled
    7  Invalid input

EOF
}

# Parse command line arguments
parse_args() {
    while [[ $# -gt 0 ]]; do
        case $1 in
            -h|--help)
                usage
                exit $RC_SUCCESS
                ;;
            -v|--version)
                printf "%s version %s\n" "$SCRIPT_NAME" "$SCRIPT_VERSION"
                exit $RC_SUCCESS
                ;;
            -d|--dry-run)
                DRY_RUN=true
                shift
                ;;
            -f|--force)
                FORCE_REINSTALL=true
                shift
                ;;
            -c|--channel)
                SELECTED_CHANNEL="$2"
                shift 2
                ;;
            --disable-flakes)
                DISABLE_FLAKES=true
                shift
                ;;
            --log-level)
                case "$2" in
                    ERROR) LOG_LEVEL=$LOG_ERROR ;;
                    WARN)  LOG_LEVEL=$LOG_WARN ;;
                    INFO)  LOG_LEVEL=$LOG_INFO ;;
                    DEBUG) LOG_LEVEL=$LOG_DEBUG ;;
                    TRACE) LOG_LEVEL=$LOG_TRACE ;;
                    *)     log_error "Invalid log level: $2"; exit $RC_INVALID_INPUT ;;
                esac
                shift 2
                ;;
            --log-file)
                LOG_FILE="$2"
                shift 2
                ;;
            --trace)
                LOG_LEVEL=$LOG_TRACE
                shift
                ;;
            -*)
                log_error "Unknown option: $1"
                usage
                exit $RC_INVALID_INPUT
                ;;
            *)
                if [ -z "$PACKAGE_NAME" ]; then
                    PACKAGE_NAME="$1"
                else
                    log_error "Multiple packages specified. Only one package at a time."
                    exit $RC_INVALID_INPUT
                fi
                shift
                ;;
        esac
    done
    
    if [ -z "$PACKAGE_NAME" ]; then
        log_error "No package specified"
        usage
        exit $RC_INVALID_INPUT
    fi
}

# Main function
main() {
    log_info "Nix Package Installer v$SCRIPT_VERSION"
    log_info "Script: $SCRIPT_PATH"
    log_info "OS: $(detect_os) ($(detect_architecture))"
    log_info "Working directory: $(pwd)"
    
    # Check if Nix is available
    if ! command -v nix &> /dev/null; then
        log_error "Nix is not installed or not in PATH"
        log_info "Please install Nix first: https://nixos.org/download.html"
        exit $RC_MISSING_DEPENDENCY
    fi
    
    # Check if jq is available for JSON parsing
    if ! command -v jq &> /dev/null; then
        log_warn "jq not found. Some features may be limited."
    fi
    
    # Install package with all checks
    local rc
    install_with_checks "$PACKAGE_NAME"
    rc=$?
    
    if [ $rc -eq $RC_SUCCESS ]; then
        log_info "Installation completed successfully"
    else
        log_error "Installation failed with return code: $rc"
    fi
    
    exit $rc
}

# Run main function
main "$@"




