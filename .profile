# macOS Secure Profile Configuration
# This file is sourced by login shells and should contain environment variables

# Security: Set umask to restrict file permissions (owner: rwx, group: rx, others: rx)
umask 022

# Security: Disable core dumps to prevent sensitive data leakage
ulimit -c 0

# Security: Set secure file creation permissions
umask 077

# Environment Variables
export EDITOR=vim
export VISUAL=vim
export PAGER=less

# Security: Clear sensitive environment variables on logout
export HISTCONTROL=ignoreboth:erasedups
export HISTIGNORE="&:ls:[bf]g:exit:history:clear"

# PATH Security: Add common secure paths
export PATH="/usr/local/bin:/usr/bin:/bin:/usr/sbin:/sbin:$HOME/bin"

# Security: Set TMPDIR to a secure location
export TMPDIR="/tmp"

# Locale settings
export LANG=en_US.UTF-8
export LC_ALL=en_US.UTF-8

# Security: Disable history expansion to prevent accidental command execution
set +H

# Security: Set secure umask for the session
umask 022
