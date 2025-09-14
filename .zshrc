# macOS Secure Zsh Configuration
# This file is sourced by interactive zsh shells

# Source .profile for environment variables
if [[ -f ~/.profile ]]; then
    source ~/.profile
fi

# Nix configuration (preserving existing setup)
export PATH="/nix/var/nix/profiles/default/bin:$PATH"

# History Configuration - Enhanced Security and Persistence
HISTSIZE=10000
SAVEHIST=10000
HISTFILE=~/.zsh_history

# History options for security and usability
setopt HIST_VERIFY              # Show command with history expansion before executing
setopt SHARE_HISTORY            # Share history between all sessions
setopt APPEND_HISTORY           # Append to history file instead of overwriting
setopt INC_APPEND_HISTORY       # Write to history file immediately
setopt HIST_IGNORE_DUPS         # Don't record duplicate entries
setopt HIST_IGNORE_ALL_DUPS     # Remove older duplicate entries
setopt HIST_FIND_NO_DUPS        # Don't display duplicates when searching
setopt HIST_IGNORE_SPACE        # Don't record commands starting with space
setopt HIST_SAVE_NO_DUPS        # Don't write duplicate entries to history file
setopt HIST_REDUCE_BLANKS       # Remove superfluous blanks from history
setopt HIST_EXPIRE_DUPS_FIRST   # Expire duplicates first when trimming history

# Security: Disable dangerous history expansion
unsetopt BANG_HIST

# Prompt Configuration
autoload -U colors && colors
PROMPT="%{$fg[green]%}%n@%m%{$reset_color%}:%{$fg[blue]%}%~%{$reset_color%}$ "

# Security: Set secure umask
umask 022

# Security: Disable core dumps
limit coredumpsize 0

# Security: Set secure file permissions for new files
umask 022

# Aliases for security and convenience
alias ll='ls -la'
alias la='ls -A'
alias l='ls -CF'
alias ..='cd ..'
alias ...='cd ../..'
alias grep='grep --color=auto'
alias fgrep='fgrep --color=auto'
alias egrep='egrep --color=auto'

# Security aliases
alias rm='rm -i'
alias cp='cp -i'
alias mv='mv -i'
alias mkdir='mkdir -p'

# Security: Clear sensitive data from history on exit
function cleanup_history() {
    # Remove lines containing sensitive patterns
    sed -i '' '/password\|secret\|key\|token/d' ~/.zsh_history
}

# Security: Set up secure environment
export HISTCONTROL=ignoreboth:erasedups
export HISTIGNORE="&:ls:[bf]g:exit:history:clear"

# Security: Disable history expansion
set +H

# Auto-completion
autoload -U compinit && compinit
setopt COMPLETE_ALIASES

# Security: Secure file permissions
chmod 600 ~/.zsh_history 2>/dev/null || true

# Security: Function to clear sensitive history entries
function clear_sensitive_history() {
    echo "Clearing sensitive history entries..."
    sed -i '' '/password\|secret\|key\|token\|passwd\|ssh\|sudo/d' ~/.zsh_history
    echo "History cleared of sensitive entries."
}

# Security: Function to secure current session
function secure_session() {
    echo "Securing current session..."
    umask 022
    limit coredumpsize 0
    set +H
    echo "Session secured."
}

# Load secure session by default
secure_session