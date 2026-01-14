#!/bin/bash
# harness-common.sh - Shared utilities for agent-harness
# Version: 1.0.0

# Only set strict mode if not being sourced by test script
if [[ "${HARNESS_TEST_MODE:-}" != "true" ]]; then
    set -euo pipefail
fi

# ============================================================================
# COLORS AND FORMATTING
# ============================================================================

RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
CYAN='\033[0;36m'
BOLD='\033[1m'
NC='\033[0m' # No Color

log() {
    local message="$1"
    local color="${2:-$NC}"
    echo -e "${color}${message}${NC}"
}

log_info() { log "$1" "$BLUE"; }
log_success() { log "$1" "$GREEN"; }
log_warn() { log "$1" "$YELLOW"; }
log_error() { log "$1" "$RED"; }

# ============================================================================
# PATHS AND CONFIGURATION
# ============================================================================

HARNESS_VERSION="1.0.0"
HARNESS_DIR="${HARNESS_DIR:-.claude}"
HARNESS_FILE="${HARNESS_DIR}/harness.local.md"
HARNESS_TEMPLATE_DIR="${HARNESS_TEMPLATE_DIR:-}"

# Local Memory connection state
LOCAL_MEMORY_MODE="none"  # binary, rest, none
LOCAL_MEMORY_CMD=""
LOCAL_MEMORY_URL=""

# GitHub state
GH_AVAILABLE=false
GH_AUTHENTICATED=false

# ============================================================================
# LOCAL MEMORY DETECTION
# ============================================================================

detect_local_memory() {
    # Priority: env var -> PATH -> REST API

    # 1. Check for explicit path via environment variable
    if [[ -n "${LOCAL_MEMORY_PATH:-}" ]] && [[ -x "$LOCAL_MEMORY_PATH" ]]; then
        LOCAL_MEMORY_MODE="binary"
        LOCAL_MEMORY_CMD="$LOCAL_MEMORY_PATH"
        return 0
    fi

    # 2. Check if local-memory is in PATH
    if command -v local-memory &>/dev/null; then
        LOCAL_MEMORY_MODE="binary"
        LOCAL_MEMORY_CMD="local-memory"
        return 0
    fi

    # 3. Check for REST API
    if curl -s --max-time 2 "http://localhost:3002/health" &>/dev/null; then
        LOCAL_MEMORY_MODE="rest"
        LOCAL_MEMORY_URL="${LOCAL_MEMORY_URL:-http://localhost:3002}"
        return 0
    fi

    # Not available
    LOCAL_MEMORY_MODE="none"
    return 1
}

# ============================================================================
# LOCAL MEMORY MCP TOOLS (NEW API)
# ============================================================================

# observe - Record observations and learnings (replaces remember)
lm_observe() {
    local content="$1"
    local level="${2:-observation}"  # observation, learning, pattern, schema
    local tags="${3:-}"
    local domain="${4:-}"

    [[ "$LOCAL_MEMORY_MODE" == "none" ]] && return 1

    if [[ "$LOCAL_MEMORY_MODE" == "binary" ]]; then
        # Content is positional argument, not a flag
        local args=("observe" "$content")
        args+=("--level" "$level")
        [[ -n "$tags" ]] && args+=("--tags" "$tags")
        [[ -n "$domain" ]] && args+=("--domain" "$domain")
        $LOCAL_MEMORY_CMD "${args[@]}" --quiet >/dev/null 2>&1
    elif [[ "$LOCAL_MEMORY_MODE" == "rest" ]]; then
        local tags_json="[]"
        if [[ -n "$tags" ]]; then
            tags_json=$(echo "$tags" | tr ',' '\n' | jq -R . | jq -s .)
        fi
        curl -s -X POST "$LOCAL_MEMORY_URL/api/v1/observe" \
            -H "Content-Type: application/json" \
            -d "{\"content\":\"$content\",\"level\":\"$level\",\"tags\":$tags_json${domain:+,\"domain\":\"$domain\"}}" >/dev/null 2>&1
    fi
}

# bootstrap - Initialize session with knowledge context
lm_bootstrap() {
    local mode="${1:-full}"  # full, minimal, domain
    local domain="${2:-}"

    [[ "$LOCAL_MEMORY_MODE" == "none" ]] && return 1

    if [[ "$LOCAL_MEMORY_MODE" == "binary" ]]; then
        local args=("bootstrap")
        args+=("--mode" "$mode")
        args+=("--include_questions")
        args+=("--json")
        [[ -n "$domain" ]] && args+=("--domain" "$domain")
        $LOCAL_MEMORY_CMD "${args[@]}" 2>/dev/null
    elif [[ "$LOCAL_MEMORY_MODE" == "rest" ]]; then
        curl -s -X POST "$LOCAL_MEMORY_URL/api/v1/bootstrap" \
            -H "Content-Type: application/json" \
            -d "{\"mode\":\"$mode\",\"include_questions\":true${domain:+,\"domain\":\"$domain\"}}" 2>/dev/null
    fi
}

# reflect - Process observations into learnings
lm_reflect() {
    local mode="${1:-batch}"  # single, batch, auto
    local batch_size="${2:-10}"

    [[ "$LOCAL_MEMORY_MODE" == "none" ]] && return 1

    if [[ "$LOCAL_MEMORY_MODE" == "binary" ]]; then
        # Mode is positional argument
        $LOCAL_MEMORY_CMD reflect "$mode" --batch_size "$batch_size" --quiet >/dev/null 2>&1
    elif [[ "$LOCAL_MEMORY_MODE" == "rest" ]]; then
        curl -s -X POST "$LOCAL_MEMORY_URL/api/v1/reflect" \
            -H "Content-Type: application/json" \
            -d "{\"mode\":\"$mode\",\"batch_size\":$batch_size}" >/dev/null 2>&1
    fi
}

# predict - Generate action recommendations
lm_predict() {
    local context="$1"
    local use_ai="${2:-true}"

    [[ "$LOCAL_MEMORY_MODE" == "none" ]] && return 1

    if [[ "$LOCAL_MEMORY_MODE" == "binary" ]]; then
        # Given is positional argument
        local args=("predict" "$context")
        [[ "$use_ai" == "true" ]] && args+=("--use_ai")
        args+=("--json")
        $LOCAL_MEMORY_CMD "${args[@]}" 2>/dev/null
    elif [[ "$LOCAL_MEMORY_MODE" == "rest" ]]; then
        curl -s -X POST "$LOCAL_MEMORY_URL/api/v1/predict" \
            -H "Content-Type: application/json" \
            -d "{\"given\":\"$context\",\"use_ai\":$use_ai}" 2>/dev/null
    fi
}

# search - Search memories
lm_search() {
    local query="$1"
    local search_type="${2:-semantic}"  # semantic, tags, hybrid
    local limit="${3:-5}"

    [[ "$LOCAL_MEMORY_MODE" == "none" ]] && return 1

    if [[ "$LOCAL_MEMORY_MODE" == "binary" ]]; then
        local args=("--mcp" "search")
        args+=("--query" "$query")
        args+=("--search-type" "$search_type")
        args+=("--limit" "$limit")
        args+=("--response-format" "summary")
        $LOCAL_MEMORY_CMD "${args[@]}" 2>/dev/null
    elif [[ "$LOCAL_MEMORY_MODE" == "rest" ]]; then
        curl -s -X POST "$LOCAL_MEMORY_URL/api/v1/search" \
            -H "Content-Type: application/json" \
            -d "{\"query\":\"$query\",\"search_type\":\"$search_type\",\"limit\":$limit,\"response_format\":\"summary\"}" 2>/dev/null
    fi
}

# ============================================================================
# GITHUB INTEGRATION
# ============================================================================

# Run gh command (optionally clearing token environment if HARNESS_GH_UNSET_TOKENS=true)
gh_cmd() {
    if [[ "${HARNESS_GH_UNSET_TOKENS:-}" == "true" ]]; then
        (unset GH_TOKEN GITHUB_TOKEN; gh "$@")
    else
        gh "$@"
    fi
}

detect_github() {
    if command -v gh &>/dev/null; then
        GH_AVAILABLE=true
        if gh_cmd auth status &>/dev/null 2>&1; then
            GH_AUTHENTICATED=true
            return 0
        fi
    fi
    return 1
}

# Detect issue number from branch name (e.g., feature/42-add-auth -> 42)
detect_issue_from_branch() {
    local branch
    branch=$(git branch --show-current 2>/dev/null) || return 1

    if [[ "$branch" =~ ([0-9]+) ]]; then
        echo "${BASH_REMATCH[1]}"
        return 0
    fi
    return 1
}

# Get issue title by number
get_issue_title() {
    local issue_number="$1"
    [[ "$GH_AUTHENTICATED" != "true" ]] && return 1

    gh_cmd issue view "$issue_number" --json title -q '.title' 2>/dev/null
}

# Create a new GitHub issue
create_issue() {
    local title="$1"
    local body="${2:-}"
    [[ "$GH_AUTHENTICATED" != "true" ]] && return 1

    local result
    result=$(gh_cmd issue create --title "$title" --body "$body" 2>/dev/null)
    # Extract issue number from URL
    echo "$result" | grep -oE '[0-9]+$'
}

# List open issues
list_issues() {
    local limit="${1:-10}"
    [[ "$GH_AUTHENTICATED" != "true" ]] && return 1

    gh_cmd issue list --limit "$limit" --json number,title,labels \
        --template '{{range .}}#{{.number}} {{.title}}{{"\n"}}{{end}}' 2>/dev/null
}

# ============================================================================
# HARNESS STATE FILE MANAGEMENT
# ============================================================================

ensure_harness_dir() {
    mkdir -p "$HARNESS_DIR"
}

# Check if harness file exists
harness_exists() {
    [[ -f "$HARNESS_FILE" ]]
}

# Generate a new session ID
generate_session_id() {
    echo "session_$(date +%Y%m%d_%H%M%S)"
}

# Get current timestamp in ISO format
get_timestamp() {
    date -u +"%Y-%m-%dT%H:%M:%SZ"
}

# Get current time in HH:MM format
get_time() {
    date +"%H:%M"
}

# Read YAML frontmatter value from harness file
get_harness_value() {
    local key="$1"
    [[ ! -f "$HARNESS_FILE" ]] && return 1

    # Extract value from YAML frontmatter
    sed -n '/^---$/,/^---$/p' "$HARNESS_FILE" | \
        grep "^${key}:" | \
        sed "s/^${key}: *//" | \
        sed 's/^"//' | sed 's/"$//'
}

# Update YAML frontmatter value
set_harness_value() {
    local key="$1"
    local value="$2"
    [[ ! -f "$HARNESS_FILE" ]] && return 1

    # Handle different value types
    if [[ "$value" == "null" ]] || [[ "$value" =~ ^[0-9]+$ ]] || [[ "$value" == "true" ]] || [[ "$value" == "false" ]]; then
        # Number, boolean, or null - no quotes
        sed -i.bak "s/^${key}: .*/${key}: ${value}/" "$HARNESS_FILE"
    else
        # String - use quotes
        sed -i.bak "s/^${key}: .*/${key}: \"${value}\"/" "$HARNESS_FILE"
    fi
    rm -f "${HARNESS_FILE}.bak"
}

# Create new harness file from template
create_harness_file() {
    local session_id="$1"
    local issue_number="${2:-null}"
    local branch="${3:-}"

    ensure_harness_dir

    cat > "$HARNESS_FILE" << EOF
---
session_id: "$session_id"
started_at: "$(get_timestamp)"
github_issue: $issue_number
github_branch: "$branch"
last_updated: "$(get_timestamp)"
local_memory_available: $( [[ "$LOCAL_MEMORY_MODE" != "none" ]] && echo "true" || echo "false" )
---

## Current Focus
$( [[ -n "$issue_number" && "$issue_number" != "null" ]] && echo "Working on #$issue_number" || echo "<!-- Describe what you're working on -->" )

## Work Log
- [ ] $(get_time) - Session started

## Blockers
- None

## Notes
<!-- Add notes for context -->

## Session Summary (for handoff)
<!-- Completed: ... -->
<!-- Next: ... -->
EOF
}

# Add work item to log
add_work_item() {
    local description="$1"
    local completed="${2:-false}"
    local checkbox="[ ]"
    [[ "$completed" == "true" ]] && checkbox="[x]"

    local entry="- $checkbox $(get_time) - $description"

    # Insert after "## Work Log" line
    sed -i.bak "/^## Work Log$/a\\
$entry" "$HARNESS_FILE"
    rm -f "${HARNESS_FILE}.bak"

    set_harness_value "last_updated" "$(get_timestamp)"
}

# Mark most recent incomplete work item as complete
complete_work_item() {
    # Find first incomplete item and mark it complete
    sed -i.bak 's/^- \[ \] \([0-9]\{2\}:[0-9]\{2\}\)/- [x] \1/' "$HARNESS_FILE"
    rm -f "${HARNESS_FILE}.bak"
    set_harness_value "last_updated" "$(get_timestamp)"
}

# Add blocker
add_blocker() {
    local description="$1"

    # Replace "- None" if it's the only blocker
    if grep -q "^- None$" "$HARNESS_FILE"; then
        sed -i.bak "s/^- None$/- $description/" "$HARNESS_FILE"
    else
        sed -i.bak "/^## Blockers$/a\\
- $description" "$HARNESS_FILE"
    fi
    rm -f "${HARNESS_FILE}.bak"
    set_harness_value "last_updated" "$(get_timestamp)"
}

# Add note
add_note() {
    local text="$1"

    sed -i.bak "/^## Notes$/a\\
- $text" "$HARNESS_FILE"
    rm -f "${HARNESS_FILE}.bak"
    set_harness_value "last_updated" "$(get_timestamp)"
}

# Update current focus
set_focus() {
    local focus="$1"

    # Replace the line after "## Current Focus"
    sed -i.bak "/^## Current Focus$/,/^## /{s/^[^#].*/$focus/;}" "$HARNESS_FILE"
    rm -f "${HARNESS_FILE}.bak"
    set_harness_value "last_updated" "$(get_timestamp)"
}

# Get session summary section
get_session_summary() {
    sed -n '/^## Session Summary/,/^## /p' "$HARNESS_FILE" | grep -v "^## " | grep -v "^<!--"
}

# Update session summary
set_session_summary() {
    local summary="$1"

    # Replace content in Session Summary section
    sed -i.bak "/^## Session Summary/,\$c\\
## Session Summary (for handoff)\\
$summary" "$HARNESS_FILE"
    rm -f "${HARNESS_FILE}.bak"
    set_harness_value "last_updated" "$(get_timestamp)"
}

# ============================================================================
# GIT HELPERS
# ============================================================================

get_git_branch() {
    git branch --show-current 2>/dev/null || echo ""
}

get_git_status_summary() {
    local modified staged untracked
    modified=$(git diff --name-only 2>/dev/null | wc -l | tr -d ' ')
    staged=$(git diff --cached --name-only 2>/dev/null | wc -l | tr -d ' ')
    untracked=$(git ls-files --others --exclude-standard 2>/dev/null | wc -l | tr -d ' ')
    echo "modified:$modified staged:$staged untracked:$untracked"
}

get_last_commit_summary() {
    git log -1 --pretty=format:"%h %s" 2>/dev/null || echo "no commits"
}

# ============================================================================
# DISPLAY HELPERS
# ============================================================================

print_header() {
    local title="$1"
    echo ""
    log "${BOLD}═══════════════════════════════════════════════════════════${NC}"
    log "${BOLD}  $title${NC}"
    log "${BOLD}═══════════════════════════════════════════════════════════${NC}"
}

print_section() {
    local title="$1"
    echo ""
    log "${CYAN}─── $title ───${NC}"
}

print_kv() {
    local key="$1"
    local value="$2"
    printf "  ${BOLD}%-20s${NC} %s\n" "$key:" "$value"
}
