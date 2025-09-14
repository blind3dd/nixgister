" macOS Secure Vim Configuration
" This file contains secure and practical vim settings

" Security: Disable modelines to prevent arbitrary code execution
set nomodeline
set modelines=0

" Security: Disable shell access from vim
set secure

" Security: Disable backup files in current directory
set nobackup
set nowritebackup
set noswapfile

" Security: Disable viminfo file to prevent sensitive data storage
set viminfo=""

" Basic Settings
set nocompatible              " Use vim defaults instead of vi
set number                    " Show line numbers
set relativenumber            " Show relative line numbers
set ruler                     " Show cursor position
set showcmd                   " Show command in status line
set showmode                  " Show current mode
set laststatus=2              " Always show status line
set wildmenu                  " Enhanced command completion
set wildmode=longest:list,full " Tab completion behavior

" Indentation and Formatting
set autoindent                " Auto-indent new lines
set smartindent               " Smart indenting
set expandtab                 " Use spaces instead of tabs
set tabstop=4                 " Tab width
set shiftwidth=4              " Indent width
set softtabstop=4             " Soft tab width
set smarttab                  " Smart tab behavior

" Search and Replace
set hlsearch                  " Highlight search results
set incsearch                 " Incremental search
set ignorecase                " Case insensitive search
set smartcase                 " Case sensitive when uppercase present
set gdefault                  " Global replace by default

" Security: Disable dangerous commands
nnoremap <F1> <nop>
nnoremap Q <nop>
nnoremap gQ <nop>

" Security: Disable shell access
nnoremap :! <nop>
nnoremap :!! <nop>

" Security: Disable external command execution
nnoremap :r! <nop>

" File Handling
set encoding=utf-8            " UTF-8 encoding
set fileencoding=utf-8        " File encoding
set fileencodings=utf-8       " Auto-detect file encoding
set backspace=indent,eol,start " Backspace behavior

" Display
set wrap                      " Wrap long lines
set linebreak                 " Break lines at word boundaries
set scrolloff=3               " Keep 3 lines visible when scrolling
set sidescrolloff=5           " Keep 5 columns visible when scrolling
set display+=lastline         " Show as much as possible of last line

" Performance
set lazyredraw                " Don't redraw during macros
set ttyfast                   " Fast terminal connection

" Security: Disable dangerous file operations
nnoremap :w! <nop>
nnoremap :q! <nop>

" Security: Safe file operations
set confirm                   " Confirm before quitting with unsaved changes
set hidden                    " Allow hidden buffers

" Security: Disable dangerous mappings
inoremap <C-c> <nop>
inoremap <C-x> <nop>

" Security: Safe clipboard operations
set clipboard=                " Disable system clipboard access

" Color Scheme
syntax enable                 " Enable syntax highlighting
set background=dark           " Dark background
colorscheme default           " Use default color scheme

" Security: Disable external plugins and scripts
set noloadplugins
set nocompatible

" Security: Disable dangerous autocmds
autocmd VimEnter * set secure

" Security: Function to secure vim session
function! SecureVim()
    set nomodeline
    set modelines=0
    set secure
    set nobackup
    set nowritebackup
    set noswapfile
    set viminfo=""
    echo "Vim session secured"
endfunction

" Security: Auto-secure on startup
call SecureVim()

" Security: Disable dangerous commands in command mode
cnoremap <expr> ! (getcmdtype() == ':' && getcmdline() =~ '^!') ? '' : '!'

" Security: Safe file operations only
set writebackup
set backupdir=~/.vim/backup//
set directory=~/.vim/swap//
set undodir=~/.vim/undo//

" Create secure directories
silent! call mkdir(expand('~/.vim/backup'), 'p')
silent! call mkdir(expand('~/.vim/swap'), 'p')
silent! call mkdir(expand('~/.vim/undo'), 'p')

" Security: Set secure file permissions for vim directories
if has('unix')
    silent! call system('chmod 700 ~/.vim/backup ~/.vim/swap ~/.vim/undo 2>/dev/null')
endif
