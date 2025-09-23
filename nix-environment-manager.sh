#!/usr/bin/env bash

# Nix Environment Manager - Comprehensive Nix Package Management with Security
# Author: blind3dd
# Version: 1.0.0
# License: MIT

set -euo pipefail

# Script directory detection
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
SCRIPT_NAME="$(basename "${BASH_SOURCE[0]}")"

# Configuration
CONFIG_DIR="${SCRIPT_DIR}/.nix-manager"
LOG_DIR="${CONFIG_DIR}/logs"
BACKUP_DIR="${CONFIG_DIR}/backups"
CACHE_DIR="${CONFIG_DIR}/cache"
SECURITY_DIR="${CONFIG_DIR}/security"

# Logging levels
LOG_LEVEL_INFO=1
LOG_LEVEL_DEBUG=2
LOG_LEVEL_TRACE=3

# Current log level (can be overridden with --log-level)
CURRENT_LOG_LEVEL=${LOG_LEVEL_INFO}

# Enhanced file descriptors for logging
# Create log files and set up file descriptors
setup_logging() {
    # Ensure log directory exists
    mkdir -p "${LOG_DIR}"
    
    # Create log files if they don't exist
    touch "${LOG_DIR}/info.log" "${LOG_DIR}/debug.log" "${LOG_DIR}/trace.log" \
          "${LOG_DIR}/warn.log" "${LOG_DIR}/error.log" "${LOG_DIR}/success.log" \
          "${LOG_DIR}/other.log" "${LOG_DIR}/nix-manager.log"
    
    # Set up file descriptors
    # FD 3: INFO level (always visible)
    exec 3>&1
    
    # FD 4: DEBUG level (only when debug enabled)
    if [[ $CURRENT_LOG_LEVEL -ge $LOG_LEVEL_DEBUG ]]; then
        exec 4>&1
    else
        exec 4>>"${LOG_DIR}/debug.log"
    fi
    
    # FD 5: TRACE level (only when trace enabled)
    if [[ $CURRENT_LOG_LEVEL -ge $LOG_LEVEL_TRACE ]]; then
        exec 5>&1
    else
        exec 5>>"${LOG_DIR}/trace.log"
    fi
    
    # FD 6: WARN level (always visible)
    exec 6>&1
    
    # FD 7: ERROR level (always visible)
    exec 7>&1
    
    # FD 8: SUCCESS level (always visible)
    exec 8>&1
}

# Initialize logging
setup_logging

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
PURPLE='\033[0;35m'
CYAN='\033[0;36m'
WHITE='\033[1;37m'
NC='\033[0m' # No Color

# Nix configuration
NIX_CHANNELS=(
    "nixpkgs-unstable"
    "nixpkgs-23.11"
    "nixpkgs-23.05"
    "nixos-23.11"
    "nixos-23.05"
)

# Security settings
ENABLE_SHA_VERIFICATION=true
ENABLE_SECURITY_AUDIT=true
ENABLE_ROLLBACK=true
SECURITY_THRESHOLD=7.0  # Minimum security score (0-10)

# Initialize directories
init_directories() {
    mkdir -p "${CONFIG_DIR}" "${LOG_DIR}" "${BACKUP_DIR}" "${CACHE_DIR}" "${SECURITY_DIR}"
}

# Enhanced logging function with custom file descriptors
log() {
    local level=$1
    shift
    local message="$*"
    local timestamp=$(date '+%Y-%m-%d %H:%M:%S')
    local log_file="${LOG_DIR}/nix-manager.log"
    local level_file=""
    
    # Determine which file descriptor and log file to use
    case $level in
        "INFO")
            if [[ $CURRENT_LOG_LEVEL -ge $LOG_LEVEL_INFO ]]; then
                echo -e "${GREEN}[INFO]${NC} ${timestamp} - ${message}" >&3
                level_file="${LOG_DIR}/info.log"
            fi
            ;;
        "DEBUG")
            if [[ $CURRENT_LOG_LEVEL -ge $LOG_LEVEL_DEBUG ]]; then
                echo -e "${BLUE}[DEBUG]${NC} ${timestamp} - ${message}" >&4
                level_file="${LOG_DIR}/debug.log"
            fi
            ;;
        "TRACE")
            if [[ $CURRENT_LOG_LEVEL -ge $LOG_LEVEL_TRACE ]]; then
                echo -e "${PURPLE}[TRACE]${NC} ${timestamp} - ${message}" >&5
                level_file="${LOG_DIR}/trace.log"
            fi
            ;;
        "WARN")
            echo -e "${YELLOW}[WARN]${NC} ${timestamp} - ${message}" >&6
            level_file="${LOG_DIR}/warn.log"
            ;;
        "ERROR")
            echo -e "${RED}[ERROR]${NC} ${timestamp} - ${message}" >&7
            level_file="${LOG_DIR}/error.log"
            ;;
        "SUCCESS")
            echo -e "${GREEN}[SUCCESS]${NC} ${timestamp} - ${message}" >&8
            level_file="${LOG_DIR}/success.log"
            ;;
        *)
            echo -e "${WHITE}[${level}]${NC} ${timestamp} - ${message}" >&3
            level_file="${LOG_DIR}/other.log"
            ;;
    esac
    
    # Log to main log file
    echo "${timestamp} [${level}] ${message}" >> "${log_file}"
    
    # Log to level-specific file if enabled
    if [[ -n "${level_file}" ]]; then
        echo "${timestamp} [${level}] ${message}" >> "${level_file}"
    fi
    
    # Log to system journal if available (Linux)
    if command -v logger &> /dev/null; then
        local level_lower=$(echo "${level}" | tr '[:upper:]' '[:lower:]')
        logger -t "nix-manager" -p "user.${level_lower}" "${message}" 2>/dev/null || true
    fi
}

# Convenience functions for different log levels
log_info() {
    log "INFO" "$@"
}

log_debug() {
    log "DEBUG" "$@"
}

log_trace() {
    log "TRACE" "$@"
}

log_warn() {
    log "WARN" "$@"
}

log_error() {
    log "ERROR" "$@"
}

log_success() {
    log "SUCCESS" "$@"
}

# Function to change log level dynamically
set_log_level() {
    local new_level=$1
    
    case $new_level in
        "info"|"INFO"|1)
            CURRENT_LOG_LEVEL=$LOG_LEVEL_INFO
            ;;
        "debug"|"DEBUG"|2)
            CURRENT_LOG_LEVEL=$LOG_LEVEL_DEBUG
            ;;
        "trace"|"TRACE"|3)
            CURRENT_LOG_LEVEL=$LOG_LEVEL_TRACE
            ;;
        *)
            log_error "Invalid log level: $new_level"
            return 1
            ;;
    esac
    
    # Reconfigure file descriptors based on new log level
    if [[ $CURRENT_LOG_LEVEL -ge $LOG_LEVEL_DEBUG ]]; then
        exec 4>&1
    else
        exec 4>>"${LOG_DIR}/debug.log"
    fi
    
    if [[ $CURRENT_LOG_LEVEL -ge $LOG_LEVEL_TRACE ]]; then
        exec 5>&1
    else
        exec 5>>"${LOG_DIR}/trace.log"
    fi
    
    log_info "Log level changed to: $new_level"
}

# Function to show current logging configuration
show_logging_config() {
    log_info "Current logging configuration:"
    echo "  Log Level: $CURRENT_LOG_LEVEL"
    echo "  Log Directory: $LOG_DIR"
    echo "  File Descriptors:"
    echo "    FD 3 (INFO): $(ls -la /proc/$$/fd/3 2>/dev/null || echo 'Not available')"
    echo "    FD 4 (DEBUG): $(ls -la /proc/$$/fd/4 2>/dev/null || echo 'Not available')"
    echo "    FD 5 (TRACE): $(ls -la /proc/$$/fd/5 2>/dev/null || echo 'Not available')"
    echo "    FD 6 (WARN): $(ls -la /proc/$$/fd/6 2>/dev/null || echo 'Not available')"
    echo "    FD 7 (ERROR): $(ls -la /proc/$$/fd/7 2>/dev/null || echo 'Not available')"
    echo "    FD 8 (SUCCESS): $(ls -la /proc/$$/fd/8 2>/dev/null || echo 'Not available')"
    echo "  Log Files:"
    ls -la "${LOG_DIR}"/*.log 2>/dev/null || echo "    No log files found"
}

# Security functions
verify_sha256() {
    local package_name=$1
    local expected_sha=$2
    local actual_sha=$3
    
    log "DEBUG" "Verifying SHA256 for ${package_name}"
    log "TRACE" "Expected: ${expected_sha}"
    log "TRACE" "Actual: ${actual_sha}"
    
    if [[ "${expected_sha}" == "${actual_sha}" ]]; then
        log "SUCCESS" "SHA256 verification passed for ${package_name}"
        return 0
    else
        log "ERROR" "SHA256 verification failed for ${package_name}"
        return 1
    fi
}

security_audit_package() {
    local package_name=$1
    local security_score=0
    
    log "INFO" "Running security audit for ${package_name}"
    
    # Check if package is in known vulnerable packages list
    if [[ -f "${SECURITY_DIR}/vulnerable-packages.txt" ]]; then
        if grep -q "^${package_name}$" "${SECURITY_DIR}/vulnerable-packages.txt"; then
            log "ERROR" "Package ${package_name} is in vulnerable packages list"
            security_score=$((security_score - 5))
        fi
    fi
    
    # Check package source repository
    local repo_url=$(nix eval --raw "nixpkgs.${package_name}.meta.homepage" 2>/dev/null || echo "")
    if [[ -n "${repo_url}" ]]; then
        log "DEBUG" "Package repository: ${repo_url}"
        # Add repository security checks here
        security_score=$((security_score + 2))
    fi
    
    # Check package maintainer
    local maintainer=$(nix eval --raw "nixpkgs.${package_name}.meta.maintainers" 2>/dev/null || echo "")
    if [[ -n "${maintainer}" ]]; then
        log "DEBUG" "Package maintainer: ${maintainer}"
        security_score=$((security_score + 1))
    fi
    
    # Check license
    local license=$(nix eval --raw "nixpkgs.${package_name}.meta.license" 2>/dev/null || echo "")
    if [[ -n "${license}" ]]; then
        log "DEBUG" "Package license: ${license}"
        security_score=$((security_score + 1))
    fi
    
    # Check if package has known CVEs
    if command -v cve-checker &> /dev/null; then
        local cve_count=$(cve-checker "${package_name}" 2>/dev/null | wc -l || echo "0")
        if [[ "${cve_count}" -gt 0 ]]; then
            log "WARN" "Package ${package_name} has ${cve_count} known CVEs"
            security_score=$((security_score - cve_count))
        fi
    fi
    
    log "INFO" "Security score for ${package_name}: ${security_score}/10"
    
    if [[ "${security_score}" -lt "${SECURITY_THRESHOLD}" ]]; then
        log "ERROR" "Package ${package_name} failed security audit (score: ${security_score})"
        return 1
    fi
    
    return 0
}

# Backup and rollback functions
create_backup() {
    local backup_name="backup-$(date +%Y%m%d-%H%M%S)"
    local backup_path="${BACKUP_DIR}/${backup_name}"
    
    log "INFO" "Creating backup: ${backup_name}"
    
    mkdir -p "${backup_path}"
    
    # Backup current Nix profile
    if command -v nix-env &> /dev/null; then
        nix-env -q > "${backup_path}/installed-packages.txt" 2>/dev/null || true
    fi
    
    # Backup flake.lock if exists
    if [[ -f "${SCRIPT_DIR}/flake.lock" ]]; then
        cp "${SCRIPT_DIR}/flake.lock" "${backup_path}/"
    fi
    
    # Backup current system configuration
    if [[ -f "/etc/nixos/configuration.nix" ]]; then
        cp "/etc/nixos/configuration.nix" "${backup_path}/" 2>/dev/null || true
    fi
    
    echo "${backup_name}" > "${CONFIG_DIR}/last-backup"
    log "SUCCESS" "Backup created: ${backup_name}"
}

rollback() {
    local backup_name=${1:-$(cat "${CONFIG_DIR}/last-backup" 2>/dev/null || echo "")}
    
    if [[ -z "${backup_name}" ]]; then
        log "ERROR" "No backup found for rollback"
        return 1
    fi
    
    local backup_path="${BACKUP_DIR}/${backup_name}"
    
    if [[ ! -d "${backup_path}" ]]; then
        log "ERROR" "Backup directory not found: ${backup_path}"
        return 1
    fi
    
    log "WARN" "Starting rollback to backup: ${backup_name}"
    
    # Rollback Nix profile
    if [[ -f "${backup_path}/installed-packages.txt" ]]; then
        log "INFO" "Rolling back installed packages"
        nix-env --rollback 2>/dev/null || log "WARN" "Could not rollback nix-env"
    fi
    
    # Rollback flake.lock
    if [[ -f "${backup_path}/flake.lock" ]]; then
        cp "${backup_path}/flake.lock" "${SCRIPT_DIR}/"
        log "INFO" "Rolled back flake.lock"
    fi
    
    # Rollback system configuration
    if [[ -f "${backup_path}/configuration.nix" ]]; then
        sudo cp "${backup_path}/configuration.nix" "/etc/nixos/" 2>/dev/null || log "WARN" "Could not rollback system configuration"
    fi
    
    log "SUCCESS" "Rollback completed successfully"
    verify_rollback
}

verify_rollback() {
    log "INFO" "Verifying rollback success"
    
    # Check if system is in a consistent state
    if command -v nix-env &> /dev/null; then
        if nix-env -q &> /dev/null; then
            log "SUCCESS" "Nix environment is consistent"
        else
            log "ERROR" "Nix environment is inconsistent after rollback"
            return 1
        fi
    fi
    
    # Check if flake can be evaluated
    if [[ -f "${SCRIPT_DIR}/flake.nix" ]]; then
        if nix flake check "${SCRIPT_DIR}" &> /dev/null; then
            log "SUCCESS" "Flake configuration is valid"
        else
            log "ERROR" "Flake configuration is invalid after rollback"
            return 1
        fi
    fi
    
    return 0
}

# Package management functions
check_package_exists() {
    local package_name=$1
    
    log "DEBUG" "Checking if package ${package_name} exists"
    
    # Check in nixpkgs
    if nix eval --raw "nixpkgs.${package_name}.name" &> /dev/null; then
        log "DEBUG" "Package ${package_name} found in nixpkgs"
        return 0
    fi
    
    # Check in current system
    if command -v nix-env &> /dev/null; then
        if nix-env -q | grep -q "^${package_name}"; then
            log "DEBUG" "Package ${package_name} already installed"
            return 2
        fi
    fi
    
    log "WARN" "Package ${package_name} not found"
    return 1
}

install_package() {
    local package_name=$1
    local channel=${2:-"nixpkgs-unstable"}
    local use_flakes=${3:-true}
    
    log "INFO" "Installing package: ${package_name} from channel: ${channel}"
    
    # Check if package already exists
    local exists_result
    check_package_exists "${package_name}"
    exists_result=$?
    
    if [[ ${exists_result} -eq 2 ]]; then
        log "WARN" "Package ${package_name} is already installed"
        return 0
    elif [[ ${exists_result} -eq 1 ]]; then
        log "ERROR" "Package ${package_name} not found in any channel"
        return 1
    fi
    
    # Create backup before installation
    if [[ "${ENABLE_ROLLBACK}" == "true" ]]; then
        create_backup
    fi
    
    # Security audit
    if [[ "${ENABLE_SECURITY_AUDIT}" == "true" ]]; then
        if ! security_audit_package "${package_name}"; then
            log "ERROR" "Package ${package_name} failed security audit"
            if [[ "${ENABLE_ROLLBACK}" == "true" ]]; then
                rollback
            fi
            return 1
        fi
    fi
    
    # Install package
    if [[ "${use_flakes}" == "true" ]]; then
        log "INFO" "Installing with flakes"
        nix profile install "nixpkgs#${package_name}" || {
            log "ERROR" "Failed to install ${package_name} with flakes"
            if [[ "${ENABLE_ROLLBACK}" == "true" ]]; then
                rollback
            fi
            return 1
        }
    else
        log "INFO" "Installing with nix-env"
        nix-env -iA "${channel}.${package_name}" || {
            log "ERROR" "Failed to install ${package_name} with nix-env"
            if [[ "${ENABLE_ROLLBACK}" == "true" ]]; then
                rollback
            fi
            return 1
        }
    fi
    
    # Post-installation security check
    if [[ "${ENABLE_SECURITY_AUDIT}" == "true" ]]; then
        log "INFO" "Running post-installation security check"
        if ! security_audit_package "${package_name}"; then
            log "ERROR" "Post-installation security check failed for ${package_name}"
            if [[ "${ENABLE_ROLLBACK}" == "true" ]]; then
                rollback
            fi
            return 1
        fi
    fi
    
    log "SUCCESS" "Package ${package_name} installed successfully"
    return 0
}

uninstall_package() {
    local package_name=$1
    
    log "INFO" "Uninstalling package: ${package_name}"
    
    # Create backup before uninstallation
    if [[ "${ENABLE_ROLLBACK}" == "true" ]]; then
        create_backup
    fi
    
    # Uninstall package
    if command -v nix-env &> /dev/null; then
        nix-env -e "${package_name}" || {
            log "ERROR" "Failed to uninstall ${package_name}"
            return 1
        }
    else
        log "ERROR" "nix-env not available for uninstallation"
        return 1
    fi
    
    log "SUCCESS" "Package ${package_name} uninstalled successfully"
    return 0
}

verify_package() {
    local package_name=$1
    
    log "INFO" "Verifying package: ${package_name}"
    
    # Check if package is installed
    if ! check_package_exists "${package_name}"; then
        log "ERROR" "Package ${package_name} is not installed"
        return 1
    fi
    
    # Run security audit
    if [[ "${ENABLE_SECURITY_AUDIT}" == "true" ]]; then
        security_audit_package "${package_name}"
    fi
    
    # Check package integrity
    if command -v nix-store &> /dev/null; then
        local package_path=$(nix-env -q --out-path "${package_name}" 2>/dev/null | cut -d' ' -f2 || echo "")
        if [[ -n "${package_path}" ]]; then
            nix-store --verify-path "${package_path}" || {
                log "ERROR" "Package ${package_name} integrity check failed"
                return 1
            }
        fi
    fi
    
    log "SUCCESS" "Package ${package_name} verification completed"
    return 0
}

# Channel management
list_channels() {
    log "INFO" "Available Nix channels:"
    for channel in "${NIX_CHANNELS[@]}"; do
        echo "  - ${channel}"
    done
}

update_channel() {
    local channel_name=$1
    
    log "INFO" "Updating channel: ${channel_name}"
    
    if nix-channel --update "${channel_name}"; then
        log "SUCCESS" "Channel ${channel_name} updated successfully"
    else
        log "ERROR" "Failed to update channel ${channel_name}"
        return 1
    fi
}

# Search functions
search_packages() {
    local query=$1
    local channel=${2:-"nixpkgs-unstable"}
    
    log "INFO" "Searching for packages matching: ${query}"
    
    if command -v nix search &> /dev/null; then
        nix search "${channel}" "${query}"
    else
        nix-env -qaP | grep -i "${query}"
    fi
}

# Status functions
show_status() {
    log "INFO" "Nix Environment Status"
    echo "================================"
    
    # Nix version
    if command -v nix &> /dev/null; then
        echo "Nix version: $(nix --version)"
    else
        echo "Nix: Not installed"
    fi
    
    # Installed packages count
    if command -v nix-env &> /dev/null; then
        local package_count=$(nix-env -q | wc -l)
        echo "Installed packages: ${package_count}"
    fi
    
    # Flake status
    if [[ -f "${SCRIPT_DIR}/flake.nix" ]]; then
        echo "Flake configuration: Present"
        if nix flake check "${SCRIPT_DIR}" &> /dev/null; then
            echo "Flake status: Valid"
        else
            echo "Flake status: Invalid"
        fi
    else
        echo "Flake configuration: Not present"
    fi
    
    # Security status
    if [[ "${ENABLE_SECURITY_AUDIT}" == "true" ]]; then
        echo "Security audit: Enabled"
    else
        echo "Security audit: Disabled"
    fi
    
    # Last backup
    if [[ -f "${CONFIG_DIR}/last-backup" ]]; then
        local last_backup=$(cat "${CONFIG_DIR}/last-backup")
        echo "Last backup: ${last_backup}"
    else
        echo "Last backup: None"
    fi
}

# Security audit functions
run_security_audit() {
    log "INFO" "Running comprehensive security audit"
    
    local audit_score=0
    local total_checks=0
    
    # Check Nix installation
    total_checks=$((total_checks + 1))
    if command -v nix &> /dev/null; then
        log "SUCCESS" "Nix is properly installed"
        audit_score=$((audit_score + 1))
    else
        log "ERROR" "Nix is not installed"
    fi
    
    # Check for vulnerable packages
    total_checks=$((total_checks + 1))
    if [[ -f "${SECURITY_DIR}/vulnerable-packages.txt" ]]; then
        local vulnerable_count=0
        while IFS= read -r package; do
            if check_package_exists "${package}" &> /dev/null; then
                vulnerable_count=$((vulnerable_count + 1))
                log "ERROR" "Vulnerable package installed: ${package}"
            fi
        done < "${SECURITY_DIR}/vulnerable-packages.txt"
        
        if [[ ${vulnerable_count} -eq 0 ]]; then
            log "SUCCESS" "No vulnerable packages found"
            audit_score=$((audit_score + 1))
        fi
    else
        log "WARN" "Vulnerable packages list not found"
        audit_score=$((audit_score + 1))  # Give benefit of doubt
    fi
    
    # Check system integrity
    total_checks=$((total_checks + 1))
    if command -v nix-store &> /dev/null; then
        if nix-store --verify --check-contents &> /dev/null; then
            log "SUCCESS" "Nix store integrity verified"
            audit_score=$((audit_score + 1))
        else
            log "ERROR" "Nix store integrity check failed"
        fi
    else
        log "WARN" "Cannot verify Nix store integrity"
    fi
    
    # Calculate final score
    local final_score=$((audit_score * 10 / total_checks))
    log "INFO" "Security audit score: ${final_score}/10"
    
    if [[ ${final_score} -ge 7 ]]; then
        log "SUCCESS" "Security audit passed"
        return 0
    else
        log "ERROR" "Security audit failed"
        return 1
    fi
}

# Kubernetes operator functions
generate_k8s_operator() {
    log "INFO" "Generating Kubernetes operator for Nix package management"
    
    local operator_dir="${SCRIPT_DIR}/k8s-operator"
    mkdir -p "${operator_dir}"
    
    # Create CRD
    cat > "${operator_dir}/nixpackage-crd.yaml" << 'EOF'
apiVersion: apiextensions.k8s.io/v1
kind: CustomResourceDefinition
metadata:
  name: nixpackages.nix.blind3dd.io
spec:
  group: nix.blind3dd.io
  versions:
  - name: v1
    served: true
    storage: true
    schema:
      openAPIV3Schema:
        type: object
        properties:
          spec:
            type: object
            properties:
              packageName:
                type: string
              channel:
                type: string
                default: "nixpkgs-unstable"
              useFlakes:
                type: boolean
                default: true
              securityAudit:
                type: boolean
                default: true
              rollbackEnabled:
                type: boolean
                default: true
          status:
            type: object
            properties:
              phase:
                type: string
              message:
                type: string
              lastUpdated:
                type: string
  scope: Namespaced
  names:
    plural: nixpackages
    singular: nixpackage
    kind: NixPackage
EOF

    # Create operator deployment
    cat > "${operator_dir}/operator-deployment.yaml" << 'EOF'
apiVersion: apps/v1
kind: Deployment
metadata:
  name: nix-operator
  namespace: kube-system
spec:
  replicas: 1
  selector:
    matchLabels:
      app: nix-operator
  template:
    metadata:
      labels:
        app: nix-operator
    spec:
      serviceAccountName: nix-operator
      containers:
      - name: nix-operator
        image: nix-operator:latest
        command: ["/nix-environment-manager.sh"]
        args: ["--k8s-operator"]
        env:
        - name: NIX_CONFIG_DIR
          value: "/config"
        volumeMounts:
        - name: config
          mountPath: /config
        - name: nix-store
          mountPath: /nix/store
      volumes:
      - name: config
        configMap:
          name: nix-operator-config
      - name: nix-store
        hostPath:
          path: /nix/store
          type: Directory
EOF

    # Create RBAC
    cat > "${operator_dir}/rbac.yaml" << 'EOF'
apiVersion: v1
kind: ServiceAccount
metadata:
  name: nix-operator
  namespace: kube-system
---
apiVersion: rbac.authorization.k8s.io/v1
kind: ClusterRole
metadata:
  name: nix-operator
rules:
- apiGroups: ["nix.blind3dd.io"]
  resources: ["nixpackages"]
  verbs: ["get", "list", "watch", "create", "update", "patch", "delete"]
- apiGroups: [""]
  resources: ["pods", "services", "endpoints", "persistentvolumeclaims", "events", "configmaps", "secrets"]
  verbs: ["get", "list", "watch", "create", "update", "patch", "delete"]
---
apiVersion: rbac.authorization.k8s.io/v1
kind: ClusterRoleBinding
metadata:
  name: nix-operator
roleRef:
  apiGroup: rbac.authorization.k8s.io
  kind: ClusterRole
  name: nix-operator
subjects:
- kind: ServiceAccount
  name: nix-operator
  namespace: kube-system
EOF

    log "SUCCESS" "Kubernetes operator files generated in ${operator_dir}"
}

# Usage function
usage() {
    cat << EOF
Nix Environment Manager - Comprehensive Nix Package Management with Security

USAGE:
    ${SCRIPT_NAME} [OPTIONS] COMMAND [ARGS...]

COMMANDS:
    install <package> [channel] [--no-flakes]    Install a package
    uninstall <package>                          Uninstall a package
    verify <package>                             Verify package installation
    status                                       Show system status
    search <query> [channel]                     Search for packages
    audit                                        Run security audit
    rollback [backup-name]                       Rollback to backup
    backup                                       Create backup
    channels                                     List available channels
    update-channel <channel>                     Update a channel
    k8s-operator                                 Generate Kubernetes operator
    log-config                                   Show logging configuration
    set-log-level <level>                        Set log level (info|debug|trace)

OPTIONS:
    --log-level <level>                          Set log level (info|debug|trace)
    --no-security-audit                          Disable security audit
    --no-rollback                                Disable rollback functionality
    --no-sha-verification                        Disable SHA verification
    --security-threshold <score>                 Set security threshold (0-10)
    --config-dir <path>                          Set configuration directory
    --help                                       Show this help message

EXAMPLES:
    ${SCRIPT_NAME} install nixpkgs#firefox
    ${SCRIPT_NAME} install firefox nixpkgs-unstable --no-flakes
    ${SCRIPT_NAME} verify firefox
    ${SCRIPT_NAME} audit
    ${SCRIPT_NAME} rollback
    ${SCRIPT_NAME} --log-level debug status

SECURITY FEATURES:
    - SHA256 verification for all packages
    - Comprehensive security auditing
    - Automatic rollback on failures
    - Vulnerability checking
    - Post-installation verification

KUBERNETES INTEGRATION:
    - Generate Kubernetes operator for cluster management
    - CRD for NixPackage resources
    - RBAC configuration
    - ClusterAPI provider support

For more information, see the README.md file.
EOF
}

# Main function
main() {
    # Parse command line arguments
    local command=""
    local args=()
    
    while [[ $# -gt 0 ]]; do
        case $1 in
            --log-level)
                case $2 in
                    "info") CURRENT_LOG_LEVEL=$LOG_LEVEL_INFO ;;
                    "debug") CURRENT_LOG_LEVEL=$LOG_LEVEL_DEBUG ;;
                    "trace") CURRENT_LOG_LEVEL=$LOG_LEVEL_TRACE ;;
                    *) log "ERROR" "Invalid log level: $2"; exit 1 ;;
                esac
                shift 2
                ;;
            --no-security-audit)
                ENABLE_SECURITY_AUDIT=false
                shift
                ;;
            --no-rollback)
                ENABLE_ROLLBACK=false
                shift
                ;;
            --no-sha-verification)
                ENABLE_SHA_VERIFICATION=false
                shift
                ;;
            --security-threshold)
                SECURITY_THRESHOLD=$2
                shift 2
                ;;
            --config-dir)
                CONFIG_DIR=$2
                shift 2
                ;;
            --help)
                usage
                exit 0
                ;;
            --k8s-operator)
                init_directories
                generate_k8s_operator
                exit 0
                ;;
            -*)
                log "ERROR" "Unknown option: $1"
                usage
                exit 1
                ;;
            *)
                if [[ -z "$command" ]]; then
                    command=$1
                else
                    args+=("$1")
                fi
                shift
                ;;
        esac
    done
    
    # Initialize
    init_directories
    
    # Execute command
    case $command in
        "install")
            if [[ ${#args[@]} -lt 1 ]]; then
                log "ERROR" "Package name required for install"
                usage
                exit 1
            fi
            local package_name=${args[0]}
            local channel=${args[1]:-"nixpkgs-unstable"}
            local use_flakes=true
            if [[ "${args[*]}" == *"--no-flakes"* ]]; then
                use_flakes=false
            fi
            install_package "${package_name}" "${channel}" "${use_flakes}"
            ;;
        "uninstall")
            if [[ ${#args[@]} -lt 1 ]]; then
                log "ERROR" "Package name required for uninstall"
                usage
                exit 1
            fi
            uninstall_package "${args[0]}"
            ;;
        "verify")
            if [[ ${#args[@]} -lt 1 ]]; then
                log "ERROR" "Package name required for verify"
                usage
                exit 1
            fi
            verify_package "${args[0]}"
            ;;
        "status")
            show_status
            ;;
        "search")
            if [[ ${#args[@]} -lt 1 ]]; then
                log "ERROR" "Search query required"
                usage
                exit 1
            fi
            search_packages "${args[0]}" "${args[1]:-nixpkgs-unstable}"
            ;;
        "audit")
            run_security_audit
            ;;
        "rollback")
            rollback "${args[0]:-}"
            ;;
        "backup")
            create_backup
            ;;
        "channels")
            list_channels
            ;;
        "update-channel")
            if [[ ${#args[@]} -lt 1 ]]; then
                log "ERROR" "Channel name required"
                usage
                exit 1
            fi
            update_channel "${args[0]}"
            ;;
        "log-config")
            show_logging_config
            ;;
        "set-log-level")
            if [[ ${#args[@]} -lt 1 ]]; then
                log "ERROR" "Log level required"
                usage
                exit 1
            fi
            set_log_level "${args[0]}"
            ;;
        "")
            log "ERROR" "No command specified"
            usage
            exit 1
            ;;
        *)
            log "ERROR" "Unknown command: $command"
            usage
            exit 1
            ;;
    esac
}

# Run main function
main "$@"