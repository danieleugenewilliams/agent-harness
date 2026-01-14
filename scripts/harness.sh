#!/bin/bash
# harness.sh - Agent Harness unified script
# A lightweight workflow orchestration system for AI coding agents
# Version: 1.0.0

set -euo pipefail

# Get script directory and source common utilities
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
source "${SCRIPT_DIR}/harness-common.sh"

# ============================================================================
# USAGE
# ============================================================================

usage() {
    cat << EOF
${BOLD}Agent Harness v${HARNESS_VERSION}${NC}
A lightweight workflow orchestration system for AI coding agents.

${BOLD}USAGE${NC}
    harness.sh <command> [options]

${BOLD}COMMANDS${NC}
    ${CYAN}startup${NC} [--issue <n>]      Initialize a new session
    ${CYAN}status${NC}                     Show current session state
    ${CYAN}work${NC} "<description>"       Log a work item (in progress)
    ${CYAN}complete${NC}                   Mark current work item as done
    ${CYAN}blocker${NC} "<description>"    Log a blocker
    ${CYAN}note${NC} "<text>"              Add a note
    ${CYAN}focus${NC} "<description>"      Update current focus
    ${CYAN}end${NC}                        End session with summary
    ${CYAN}issue${NC} <subcommand>         GitHub issue management
    ${CYAN}help${NC}                       Show this help message

${BOLD}ISSUE SUBCOMMANDS${NC}
    issue list                  List open issues
    issue create "<title>"      Create new issue
    issue link <number>         Link session to issue
    issue detect                Detect issue from branch name

${BOLD}EXAMPLES${NC}
    harness.sh startup                    # Auto-detect issue from branch
    harness.sh startup --issue 42         # Link to specific issue
    harness.sh work "Implementing search" # Log work item
    harness.sh complete                   # Mark work done
    harness.sh end                        # End session

${BOLD}STATE FILE${NC}
    Session state is stored in .claude/harness.local.md

${BOLD}INTEGRATIONS${NC}
    Local Memory: $(detect_local_memory && echo "available ($LOCAL_MEMORY_MODE)" || echo "not available")
    GitHub CLI:   $(detect_github && echo "available (authenticated: $GH_AUTHENTICATED)" || echo "not available")

EOF
}

# ============================================================================
# STARTUP COMMAND
# ============================================================================

cmd_startup() {
    local issue_number=""

    # Parse arguments
    while [[ $# -gt 0 ]]; do
        case "$1" in
            --issue|-i)
                issue_number="$2"
                shift 2
                ;;
            --test)
                # Test mode - minimal output
                shift
                ;;
            *)
                shift
                ;;
        esac
    done

    print_header "Agent Harness - Session Startup"

    # Detect integrations
    print_section "Detecting Integrations"

    detect_local_memory && \
        log_success "  Local Memory: $LOCAL_MEMORY_MODE mode" || \
        log_warn "  Local Memory: not available (standalone mode)"

    detect_github || true
    if [[ "$GH_AVAILABLE" == "true" ]]; then
        if [[ "$GH_AUTHENTICATED" == "true" ]]; then
            log_success "  GitHub CLI: authenticated"
        else
            log_warn "  GitHub CLI: available but not authenticated"
        fi
    else
        log_warn "  GitHub CLI: not available"
    fi

    # Check for existing session
    if harness_exists; then
        local existing_session
        existing_session=$(get_harness_value "session_id")
        log_info "  Existing session found: $existing_session"
        log_info "  Continuing session..."

        # Update the file to note continuation
        set_harness_value "last_updated" "$(get_timestamp)"
        add_work_item "Session continued"

        # Store continuation in Local Memory
        if [[ "$LOCAL_MEMORY_MODE" != "none" ]]; then
            lm_observe "Agent session continued: $existing_session" "observation" "agent-harness,session-continue"
        fi
    else
        # Generate new session
        local session_id
        session_id=$(generate_session_id)

        # Get git branch
        local branch
        branch=$(get_git_branch)

        # Try to detect issue from branch if not provided
        if [[ -z "$issue_number" ]] && [[ -n "$branch" ]]; then
            issue_number=$(detect_issue_from_branch) || issue_number=""
        fi

        # Format issue for file
        local issue_value="null"
        [[ -n "$issue_number" ]] && issue_value="$issue_number"

        # Create harness file
        create_harness_file "$session_id" "$issue_value" "$branch"
        log_success "  Created new session: $session_id"

        # Store in Local Memory
        if [[ "$LOCAL_MEMORY_MODE" != "none" ]]; then
            lm_observe "Agent session started: $session_id - branch: $branch${issue_number:+ - issue: #$issue_number}" \
                "observation" "agent-harness,session-start,$session_id"
        fi
    fi

    # Load context from Local Memory
    if [[ "$LOCAL_MEMORY_MODE" != "none" ]]; then
        print_section "Loading Knowledge Context"

        local bootstrap_result
        bootstrap_result=$(lm_bootstrap "full" 2>/dev/null) || bootstrap_result=""

        if [[ -n "$bootstrap_result" ]]; then
            # Parse and display stats if jq available
            if command -v jq &>/dev/null; then
                local total patterns questions
                total=$(echo "$bootstrap_result" | jq -r '.memory_stats.total // 0' 2>/dev/null) || total="?"
                patterns=$(echo "$bootstrap_result" | jq -r '.memory_stats.by_level.pattern // 0' 2>/dev/null) || patterns="?"
                questions=$(echo "$bootstrap_result" | jq -r '.memory_stats.questions.pending // 0' 2>/dev/null) || questions="?"

                print_kv "Total memories" "$total"
                print_kv "Patterns (L2)" "$patterns"
                print_kv "Pending questions" "$questions"
            else
                log_info "  Context loaded from Local Memory"
            fi
        fi
    fi

    # Show project state
    print_section "Project State"

    local branch
    branch=$(get_git_branch)
    print_kv "Branch" "${branch:-not a git repo}"

    if [[ -n "$branch" ]]; then
        local status_summary
        status_summary=$(get_git_status_summary)
        print_kv "Git status" "$status_summary"

        local last_commit
        last_commit=$(get_last_commit_summary)
        print_kv "Last commit" "$last_commit"
    fi

    # Show linked issue if any
    local linked_issue
    linked_issue=$(get_harness_value "github_issue")
    if [[ -n "$linked_issue" && "$linked_issue" != "null" ]]; then
        print_section "Linked Issue"
        print_kv "Issue" "#$linked_issue"

        if [[ "$GH_AUTHENTICATED" == "true" ]]; then
            local issue_title
            issue_title=$(get_issue_title "$linked_issue") || issue_title=""
            [[ -n "$issue_title" ]] && print_kv "Title" "$issue_title"
        fi
    fi

    # Generate recommendations if Local Memory available
    if [[ "$LOCAL_MEMORY_MODE" != "none" ]]; then
        print_section "Recommendations"

        local context="Starting work session on $(get_git_branch)"
        [[ -n "$linked_issue" && "$linked_issue" != "null" ]] && context="$context for issue #$linked_issue"

        local predictions
        predictions=$(lm_predict "$context" "true" 2>/dev/null) || predictions=""

        if [[ -n "$predictions" ]] && command -v jq &>/dev/null; then
            echo "$predictions" | jq -r '.predictions[]? | "  - \(.prediction)"' 2>/dev/null | head -3 || \
                log_info "  No specific recommendations"
        else
            log_info "  Ready to work"
        fi
    fi

    echo ""
    log_success "Session ready! Track work with: harness.sh work \"description\""
}

# ============================================================================
# STATUS COMMAND
# ============================================================================

cmd_status() {
    if ! harness_exists; then
        log_warn "No active session. Run: harness.sh startup"
        return 1
    fi

    print_header "Agent Harness - Session Status"

    print_section "Session Info"
    print_kv "Session ID" "$(get_harness_value 'session_id')"
    print_kv "Started" "$(get_harness_value 'started_at')"
    print_kv "Last updated" "$(get_harness_value 'last_updated')"

    local issue
    issue=$(get_harness_value "github_issue")
    print_kv "GitHub Issue" "${issue:-none}"

    print_kv "Branch" "$(get_harness_value 'github_branch')"
    print_kv "Local Memory" "$(get_harness_value 'local_memory_available')"

    print_section "Current Focus"
    sed -n '/^## Current Focus$/,/^## /p' "$HARNESS_FILE" | grep -v "^## " | grep -v "^$" | head -1

    print_section "Work Log (recent)"
    sed -n '/^## Work Log$/,/^## /p' "$HARNESS_FILE" | grep "^- " | head -5

    print_section "Blockers"
    sed -n '/^## Blockers$/,/^## /p' "$HARNESS_FILE" | grep "^- " | head -3

    echo ""
}

# ============================================================================
# WORK COMMAND
# ============================================================================

cmd_work() {
    local description="$1"

    if ! harness_exists; then
        log_error "No active session. Run: harness.sh startup"
        return 1
    fi

    add_work_item "$description" "false"
    log_success "Work item logged: $description"

    # Store in Local Memory (ignore errors)
    if detect_local_memory; then
        lm_observe "Work started: $description" "observation" "agent-harness,work-item" || true
    fi
}

# ============================================================================
# COMPLETE COMMAND
# ============================================================================

cmd_complete() {
    if ! harness_exists; then
        log_error "No active session. Run: harness.sh startup"
        return 1
    fi

    complete_work_item
    log_success "Work item marked complete"
}

# ============================================================================
# BLOCKER COMMAND
# ============================================================================

cmd_blocker() {
    local description="$1"

    if ! harness_exists; then
        log_error "No active session. Run: harness.sh startup"
        return 1
    fi

    add_blocker "$description"
    log_warn "Blocker logged: $description"

    # Store in Local Memory (ignore errors)
    if detect_local_memory; then
        lm_observe "Blocker encountered: $description" "observation" "agent-harness,blocker" || true
    fi
}

# ============================================================================
# NOTE COMMAND
# ============================================================================

cmd_note() {
    local text="$1"

    if ! harness_exists; then
        log_error "No active session. Run: harness.sh startup"
        return 1
    fi

    add_note "$text"
    log_info "Note added"
}

# ============================================================================
# FOCUS COMMAND
# ============================================================================

cmd_focus() {
    local description="$1"

    if ! harness_exists; then
        log_error "No active session. Run: harness.sh startup"
        return 1
    fi

    set_focus "$description"
    log_info "Focus updated: $description"
}

# ============================================================================
# END COMMAND
# ============================================================================

cmd_end() {
    if ! harness_exists; then
        log_warn "No active session to end."
        return 1
    fi

    print_header "Agent Harness - Ending Session"

    local session_id
    session_id=$(get_harness_value "session_id")

    # Count work items
    local completed_count
    completed_count=$(grep -c '\[x\]' "$HARNESS_FILE" 2>/dev/null || echo "0")

    # Generate summary
    local summary="Completed $completed_count work items"

    print_section "Session Summary"
    print_kv "Session" "$session_id"
    print_kv "Work completed" "$completed_count items"

    # Store summary in Local Memory
    if detect_local_memory; then
        lm_observe "Session ended: $session_id - $summary" "learning" \
            "agent-harness,session-end,session-summary"

        # Process observations into learnings
        log_info "Processing observations..."
        lm_reflect "batch" 10 >/dev/null 2>&1 || true
    fi

    # Update session file with end time
    set_harness_value "last_updated" "$(get_timestamp)"

    # Generate structured commit message suggestion
    print_section "Suggested Commit Message"
    cat << EOF
Session $session_id completed

Work completed:
$(grep '\[x\]' "$HARNESS_FILE" | sed 's/^- \[x\] [0-9:]*- /- /' | head -5)

Co-Authored-By: Claude <noreply@anthropic.com>
EOF

    echo ""
    log_success "Session ended. Harness file preserved for reference."
}

# ============================================================================
# ISSUE COMMAND
# ============================================================================

cmd_issue() {
    local subcommand="${1:-list}"
    shift || true

    case "$subcommand" in
        list)
            if ! detect_github || [[ "$GH_AUTHENTICATED" != "true" ]]; then
                log_error "GitHub CLI not authenticated"
                return 1
            fi
            print_section "Open Issues"
            list_issues 10
            ;;

        create)
            if ! detect_github || [[ "$GH_AUTHENTICATED" != "true" ]]; then
                log_error "GitHub CLI not authenticated"
                return 1
            fi
            local title="$1"
            local body="${2:-}"
            local issue_num
            issue_num=$(create_issue "$title" "$body")
            if [[ -n "$issue_num" ]]; then
                log_success "Created issue #$issue_num"
                if harness_exists; then
                    set_harness_value "github_issue" "$issue_num"
                    log_info "Linked to current session"
                fi
            else
                log_error "Failed to create issue"
            fi
            ;;

        link)
            local issue_num="$1"
            if harness_exists; then
                set_harness_value "github_issue" "$issue_num"
                log_success "Linked session to issue #$issue_num"
            else
                log_error "No active session to link"
            fi
            ;;

        detect)
            local detected
            detected=$(detect_issue_from_branch)
            if [[ -n "$detected" ]]; then
                log_success "Detected issue #$detected from branch"
                echo "$detected"
            else
                log_warn "No issue number found in branch name"
            fi
            ;;

        *)
            log_error "Unknown issue subcommand: $subcommand"
            log_info "Available: list, create, link, detect"
            return 1
            ;;
    esac
}

# ============================================================================
# MAIN
# ============================================================================

main() {
    local command="${1:-help}"
    shift || true

    case "$command" in
        startup|start|init)
            cmd_startup "$@"
            ;;
        status|s)
            cmd_status
            ;;
        work|w)
            if [[ $# -lt 1 ]]; then
                log_error "Usage: harness.sh work \"<description>\""
                return 1
            fi
            cmd_work "$1"
            ;;
        complete|done|c)
            cmd_complete
            ;;
        blocker|block|b)
            if [[ $# -lt 1 ]]; then
                log_error "Usage: harness.sh blocker \"<description>\""
                return 1
            fi
            cmd_blocker "$1"
            ;;
        note|n)
            if [[ $# -lt 1 ]]; then
                log_error "Usage: harness.sh note \"<text>\""
                return 1
            fi
            cmd_note "$1"
            ;;
        focus|f)
            if [[ $# -lt 1 ]]; then
                log_error "Usage: harness.sh focus \"<description>\""
                return 1
            fi
            cmd_focus "$1"
            ;;
        end|finish)
            cmd_end
            ;;
        issue|i)
            cmd_issue "$@"
            ;;
        help|-h|--help)
            usage
            ;;
        version|-v|--version)
            echo "Agent Harness v${HARNESS_VERSION}"
            ;;
        *)
            log_error "Unknown command: $command"
            echo ""
            usage
            return 1
            ;;
    esac
}

main "$@"
