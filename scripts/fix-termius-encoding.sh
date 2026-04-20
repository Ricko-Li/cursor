#!/usr/bin/env bash
#
# fix-termius-encoding.sh
#
# Diagnose and fix terminal encoding issues that cause garbled text (乱码)
# when connecting via Termius on Mac.
#
# Usage:
#   bash fix-termius-encoding.sh --check    # Diagnose only
#   bash fix-termius-encoding.sh --fix      # Apply fixes
#   bash fix-termius-encoding.sh --help     # Show help

set -euo pipefail

RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m'

print_ok()   { echo -e "${GREEN}[OK]${NC}    $1"; }
print_warn() { echo -e "${YELLOW}[WARN]${NC}  $1"; }
print_fail() { echo -e "${RED}[FAIL]${NC}  $1"; }
print_info() { echo -e "${BLUE}[INFO]${NC}  $1"; }

ISSUES_FOUND=0

check_locale_installed() {
    print_info "Checking if UTF-8 locale is available..."
    if locale -a 2>/dev/null | grep -qi 'en_us.*utf.*8\|utf-8'; then
        print_ok "UTF-8 locale is available"
    else
        print_fail "No UTF-8 locale found"
        ISSUES_FOUND=$((ISSUES_FOUND + 1))
    fi
}

check_lang_var() {
    print_info "Checking LANG environment variable..."
    if [ -z "${LANG:-}" ]; then
        print_fail "LANG is not set"
        ISSUES_FOUND=$((ISSUES_FOUND + 1))
    elif echo "$LANG" | grep -qi 'utf.*8'; then
        print_ok "LANG=$LANG (UTF-8)"
    else
        print_warn "LANG=$LANG (not UTF-8, may cause issues)"
        ISSUES_FOUND=$((ISSUES_FOUND + 1))
    fi
}

check_lc_all_var() {
    print_info "Checking LC_ALL environment variable..."
    if [ -z "${LC_ALL:-}" ]; then
        print_warn "LC_ALL is not set (optional but recommended)"
    elif echo "$LC_ALL" | grep -qi 'utf.*8'; then
        print_ok "LC_ALL=$LC_ALL (UTF-8)"
    else
        print_warn "LC_ALL=$LC_ALL (not UTF-8)"
        ISSUES_FOUND=$((ISSUES_FOUND + 1))
    fi
}

check_lc_ctype_var() {
    print_info "Checking LC_CTYPE environment variable..."
    local lc_ctype="${LC_CTYPE:-}"
    if [ -z "$lc_ctype" ]; then
        lc_ctype=$(locale 2>/dev/null | grep LC_CTYPE | cut -d= -f2 | tr -d '"')
    fi
    if [ -z "$lc_ctype" ]; then
        print_warn "LC_CTYPE is not set"
    elif echo "$lc_ctype" | grep -qi 'utf.*8'; then
        print_ok "LC_CTYPE=$lc_ctype (UTF-8)"
    else
        print_fail "LC_CTYPE=$lc_ctype (not UTF-8, this is the primary cause of garbled text)"
        ISSUES_FOUND=$((ISSUES_FOUND + 1))
    fi
}

check_term_var() {
    print_info "Checking TERM environment variable..."
    if [ -z "${TERM:-}" ]; then
        print_warn "TERM is not set"
    elif echo "$TERM" | grep -q 'xterm'; then
        print_ok "TERM=$TERM"
    else
        print_warn "TERM=$TERM (consider using xterm-256color)"
    fi
}

check_ssh_config() {
    print_info "Checking SSH server AcceptEnv configuration..."
    if [ -f /etc/ssh/sshd_config ]; then
        if grep -q '^AcceptEnv.*LANG\|^AcceptEnv.*LC_' /etc/ssh/sshd_config 2>/dev/null; then
            print_ok "SSH server accepts LANG/LC_* environment variables"
        else
            print_warn "SSH server may not accept locale environment variables"
            print_info "  Add 'AcceptEnv LANG LC_*' to /etc/ssh/sshd_config"
        fi
    else
        print_info "Cannot check sshd_config (file not found or no permission)"
    fi
}

check_chinese_display() {
    print_info "Testing character display..."
    echo -e "  Chinese:  中文测试"
    echo -e "  Japanese: 日本語テスト"
    echo -e "  Korean:   한국어 테스트"
    echo -e "  Symbols:  ├── └── │ ● ◆ ★ ✓ ✗"
    echo -e "  Emoji:    🎉 🚀 ✅ ❌"
    print_info "If the above characters display correctly, your terminal encoding is working."
    print_info "If you see ??? or boxes, there is an encoding issue."
}

detect_distro() {
    if [ -f /etc/os-release ]; then
        . /etc/os-release
        echo "$ID"
    elif [ -f /etc/redhat-release ]; then
        echo "rhel"
    elif [ -f /etc/debian_version ]; then
        echo "debian"
    else
        echo "unknown"
    fi
}

detect_shell_rc() {
    local current_shell
    current_shell=$(basename "${SHELL:-/bin/bash}")
    case "$current_shell" in
        zsh)  echo "$HOME/.zshrc" ;;
        bash) echo "$HOME/.bashrc" ;;
        fish) echo "$HOME/.config/fish/config.fish" ;;
        *)    echo "$HOME/.profile" ;;
    esac
}

do_check() {
    echo "======================================"
    echo " Terminal Encoding Diagnostic"
    echo " 终端编码诊断工具"
    echo "======================================"
    echo ""

    check_locale_installed
    check_lang_var
    check_lc_all_var
    check_lc_ctype_var
    check_term_var
    check_ssh_config
    echo ""
    check_chinese_display
    echo ""

    if [ "$ISSUES_FOUND" -gt 0 ]; then
        print_fail "Found $ISSUES_FOUND issue(s). Run with --fix to apply fixes."
    else
        print_ok "No encoding issues detected!"
    fi
}

do_fix() {
    echo "======================================"
    echo " Terminal Encoding Fix"
    echo " 终端编码修复工具"
    echo "======================================"
    echo ""

    local distro
    distro=$(detect_distro)
    print_info "Detected distribution: $distro"

    # Step 1: Install and generate UTF-8 locale
    print_info "Step 1: Ensuring UTF-8 locale is available..."
    case "$distro" in
        ubuntu|debian)
            if ! locale -a 2>/dev/null | grep -qi 'en_us.*utf.*8'; then
                print_info "Installing locales package..."
                sudo apt-get update -qq
                sudo apt-get install -y -qq locales
                sudo locale-gen en_US.UTF-8
                sudo locale-gen zh_CN.UTF-8
                sudo update-locale LANG=en_US.UTF-8
                print_ok "UTF-8 locales generated"
            else
                print_ok "UTF-8 locale already available"
            fi
            ;;
        centos|rhel|fedora|rocky|alma)
            if command -v dnf &>/dev/null; then
                sudo dnf install -y -q glibc-langpack-en glibc-langpack-zh 2>/dev/null || true
            else
                sudo yum install -y -q glibc-common 2>/dev/null || true
                sudo localedef -i en_US -c -f UTF-8 en_US.UTF-8 2>/dev/null || true
                sudo localedef -i zh_CN -c -f UTF-8 zh_CN.UTF-8 2>/dev/null || true
            fi
            print_ok "UTF-8 locales configured"
            ;;
        arch|manjaro)
            sudo sed -i 's/^#en_US.UTF-8/en_US.UTF-8/' /etc/locale.gen 2>/dev/null || true
            sudo sed -i 's/^#zh_CN.UTF-8/zh_CN.UTF-8/' /etc/locale.gen 2>/dev/null || true
            sudo locale-gen 2>/dev/null || true
            print_ok "UTF-8 locales generated"
            ;;
        alpine)
            print_warn "Alpine uses musl libc with limited locale support."
            print_info "Consider installing 'musl-locales' if available."
            ;;
        *)
            print_warn "Unknown distribution. Attempting generic locale generation..."
            sudo localedef -i en_US -c -f UTF-8 en_US.UTF-8 2>/dev/null || true
            ;;
    esac

    # Step 2: Set environment variables in shell RC
    print_info "Step 2: Configuring shell environment variables..."
    local shell_rc
    shell_rc=$(detect_shell_rc)
    print_info "Shell config file: $shell_rc"

    local marker="# >>> termius-encoding-fix >>>"
    local marker_end="# <<< termius-encoding-fix <<<"

    if [ -f "$shell_rc" ] && grep -q "$marker" "$shell_rc" 2>/dev/null; then
        print_ok "Encoding variables already configured in $shell_rc"
    else
        {
            echo ""
            echo "$marker"
            echo "export LANG=en_US.UTF-8"
            echo "export LC_ALL=en_US.UTF-8"
            echo "export LC_CTYPE=en_US.UTF-8"
            echo "$marker_end"
        } >> "$shell_rc"
        print_ok "Added encoding variables to $shell_rc"
    fi

    # Step 3: Apply to current session
    print_info "Step 3: Applying to current session..."
    export LANG=en_US.UTF-8
    export LC_ALL=en_US.UTF-8
    export LC_CTYPE=en_US.UTF-8
    print_ok "Environment variables set for current session"

    echo ""
    print_ok "Fix applied successfully!"
    print_info "Please reconnect your Termius session for changes to take full effect."
    echo ""

    check_chinese_display
}

show_help() {
    echo "Usage: $(basename "$0") [OPTION]"
    echo ""
    echo "Diagnose and fix terminal encoding issues (garbled text / 乱码)"
    echo "commonly encountered when using Termius on Mac."
    echo ""
    echo "Options:"
    echo "  --check    Run diagnostics only (no changes made)"
    echo "  --fix      Diagnose and apply fixes"
    echo "  --help     Show this help message"
    echo ""
    echo "Examples:"
    echo "  bash $(basename "$0") --check"
    echo "  bash $(basename "$0") --fix"
}

case "${1:---help}" in
    --check) do_check ;;
    --fix)   do_fix ;;
    --help)  show_help ;;
    *)
        echo "Unknown option: $1"
        show_help
        exit 1
        ;;
esac
