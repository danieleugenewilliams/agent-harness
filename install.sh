#!/bin/bash
# install.sh - Agent Harness installation script
# Installs agent-harness into a project or globally

set -euo pipefail

# Colors
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
BOLD='\033[1m'
NC='\033[0m'

log() { echo -e "${2:-$NC}$1${NC}"; }
log_info() { log "$1" "$BLUE"; }
log_success() { log "$1" "$GREEN"; }
log_warn() { log "$1" "$YELLOW"; }
log_error() { log "$1" "$RED"; }

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
HARNESS_VERSION="1.0.0"

usage() {
    cat << EOF
${BOLD}Agent Harness Installer v${HARNESS_VERSION}${NC}

${BOLD}USAGE${NC}
    install.sh [options] [target_directory]

${BOLD}OPTIONS${NC}
    --global        Install to ~/.local/bin (adds to PATH)
    --project       Install to current project's scripts/ directory (default)
    --claude-only   Only install .claude/commands/ (for projects with existing scripts)
    -h, --help      Show this help

${BOLD}EXAMPLES${NC}
    ./install.sh                     # Install to current project
    ./install.sh --global            # Install globally
    ./install.sh /path/to/project    # Install to specific project
    ./install.sh --claude-only       # Only install slash commands

EOF
}

install_project() {
    local target_dir="${1:-.}"

    log_info "Installing Agent Harness to: $target_dir"

    # Create directories
    mkdir -p "$target_dir/scripts"
    mkdir -p "$target_dir/.claude/commands"

    # Copy scripts
    cp "$SCRIPT_DIR/scripts/harness.sh" "$target_dir/scripts/"
    cp "$SCRIPT_DIR/scripts/harness-common.sh" "$target_dir/scripts/"
    chmod +x "$target_dir/scripts/harness.sh"
    chmod +x "$target_dir/scripts/harness-common.sh"

    # Copy slash commands
    cp "$SCRIPT_DIR/.claude/commands/startup.md" "$target_dir/.claude/commands/"
    cp "$SCRIPT_DIR/.claude/commands/harness.md" "$target_dir/.claude/commands/"

    # Copy template
    mkdir -p "$target_dir/templates"
    cp "$SCRIPT_DIR/templates/harness.local.md.template" "$target_dir/templates/" 2>/dev/null || true

    log_success "Installation complete!"
    echo ""
    log_info "Next steps:"
    echo "  1. Add to your CLAUDE.md (see templates/CLAUDE.md.snippet)"
    echo "  2. Start a session: ./scripts/harness.sh startup"
    echo "  3. Or use slash command: /startup"
}

install_global() {
    local bin_dir="${HOME}/.local/bin"

    log_info "Installing Agent Harness globally to: $bin_dir"

    mkdir -p "$bin_dir"

    # Create wrapper script
    cat > "$bin_dir/harness" << 'EOF'
#!/bin/bash
# Agent Harness global wrapper
HARNESS_DIR="${HARNESS_DIR:-$HOME/.agent-harness}"
source "$HARNESS_DIR/scripts/harness-common.sh"
source "$HARNESS_DIR/scripts/harness.sh" "$@"
EOF
    chmod +x "$bin_dir/harness"

    # Copy to home directory
    local harness_home="${HOME}/.agent-harness"
    mkdir -p "$harness_home/scripts"
    cp "$SCRIPT_DIR/scripts/harness.sh" "$harness_home/scripts/"
    cp "$SCRIPT_DIR/scripts/harness-common.sh" "$harness_home/scripts/"

    log_success "Global installation complete!"
    echo ""

    # Check if bin_dir is in PATH
    if [[ ":$PATH:" != *":$bin_dir:"* ]]; then
        log_warn "Add to your PATH: export PATH=\"\$PATH:$bin_dir\""
    fi

    log_info "Usage: harness startup"
}

install_claude_only() {
    local target_dir="${1:-.}"

    log_info "Installing slash commands to: $target_dir/.claude/commands/"

    mkdir -p "$target_dir/.claude/commands"
    cp "$SCRIPT_DIR/.claude/commands/startup.md" "$target_dir/.claude/commands/"
    cp "$SCRIPT_DIR/.claude/commands/harness.md" "$target_dir/.claude/commands/"

    log_success "Slash commands installed!"
    echo ""
    log_info "Available commands: /startup, /harness"
}

main() {
    local mode="project"
    local target_dir="."

    while [[ $# -gt 0 ]]; do
        case "$1" in
            --global)
                mode="global"
                shift
                ;;
            --project)
                mode="project"
                shift
                ;;
            --claude-only)
                mode="claude-only"
                shift
                ;;
            -h|--help)
                usage
                exit 0
                ;;
            *)
                target_dir="$1"
                shift
                ;;
        esac
    done

    echo ""
    log "${BOLD}Agent Harness Installer${NC}"
    echo ""

    case "$mode" in
        global)
            install_global
            ;;
        project)
            install_project "$target_dir"
            ;;
        claude-only)
            install_claude_only "$target_dir"
            ;;
    esac
}

main "$@"
