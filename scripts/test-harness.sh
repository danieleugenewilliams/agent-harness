#!/bin/bash
# test-harness.sh - Agent Harness validation tests
# Tests harness functionality across different scenarios

# Use set -u for unbound variable detection, but not -e to avoid premature exit
set -uo pipefail

# Set test mode to disable strict error handling in sourced scripts
export HARNESS_TEST_MODE="true"

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
source "${SCRIPT_DIR}/harness-common.sh"

# Test results
TESTS_RUN=0
TESTS_PASSED=0
TESTS_FAILED=0

# Test temporary directory
TEST_DIR=""

# ============================================================================
# TEST FRAMEWORK
# ============================================================================

setup() {
    TEST_DIR=$(mktemp -d)
    cd "$TEST_DIR"
    mkdir -p .claude
    export HARNESS_DIR=".claude"
    export HARNESS_FILE=".claude/harness.local.md"
}

teardown() {
    cd /
    rm -rf "$TEST_DIR"
}

pass() {
    local name="$1"
    ((TESTS_PASSED++))
    ((TESTS_RUN++))
    log "  [PASS] $name" "$GREEN"
}

fail() {
    local name="$1"
    local reason="${2:-}"
    ((TESTS_FAILED++))
    ((TESTS_RUN++))
    log "  [FAIL] $name" "$RED"
    [[ -n "$reason" ]] && log "         $reason" "$RED"
}

skip() {
    local name="$1"
    local reason="${2:-}"
    ((TESTS_RUN++))
    log "  [SKIP] $name" "$YELLOW"
    [[ -n "$reason" ]] && log "         $reason" "$YELLOW"
}

assert_file_exists() {
    local file="$1"
    [[ -f "$file" ]]
}

assert_file_contains() {
    local file="$1"
    local pattern="$2"
    grep -q "$pattern" "$file"
}

assert_equals() {
    local expected="$1"
    local actual="$2"
    [[ "$expected" == "$actual" ]]
}

# ============================================================================
# TESTS: HARNESS FILE MANAGEMENT
# ============================================================================

test_harness_file_creation() {
    local name="harness file creation"
    setup

    local session_id="test_session_001"
    create_harness_file "$session_id" "null" "main"

    if assert_file_exists "$HARNESS_FILE"; then
        if assert_file_contains "$HARNESS_FILE" "session_id: \"$session_id\""; then
            pass "$name"
        else
            fail "$name" "session_id not found in file"
        fi
    else
        fail "$name" "file not created"
    fi

    teardown
}

test_harness_value_read() {
    local name="harness value read"
    setup

    create_harness_file "test_session_002" "42" "feature/test"

    local session_id
    session_id=$(get_harness_value "session_id")

    if assert_equals "test_session_002" "$session_id"; then
        pass "$name"
    else
        fail "$name" "expected 'test_session_002', got '$session_id'"
    fi

    teardown
}

test_harness_value_write() {
    local name="harness value write"
    setup

    create_harness_file "test_session_003" "null" "main"
    set_harness_value "github_issue" "99"

    local issue
    issue=$(get_harness_value "github_issue")

    if assert_equals "99" "$issue"; then
        pass "$name"
    else
        fail "$name" "expected '99', got '$issue'"
    fi

    teardown
}

test_add_work_item() {
    local name="add work item"
    setup

    create_harness_file "test_session_004" "null" "main"
    add_work_item "Test work item" "false"

    if assert_file_contains "$HARNESS_FILE" "Test work item"; then
        pass "$name"
    else
        fail "$name" "work item not found"
    fi

    teardown
}

test_add_blocker() {
    local name="add blocker"
    setup

    create_harness_file "test_session_005" "null" "main"
    add_blocker "Test blocker"

    if assert_file_contains "$HARNESS_FILE" "Test blocker"; then
        if ! assert_file_contains "$HARNESS_FILE" "^- None$"; then
            pass "$name"
        else
            fail "$name" "'None' should be replaced"
        fi
    else
        fail "$name" "blocker not found"
    fi

    teardown
}

test_add_note() {
    local name="add note"
    setup

    create_harness_file "test_session_006" "null" "main"
    add_note "Test note content"

    if assert_file_contains "$HARNESS_FILE" "Test note content"; then
        pass "$name"
    else
        fail "$name" "note not found"
    fi

    teardown
}

# ============================================================================
# TESTS: LOCAL MEMORY DETECTION
# ============================================================================

test_local_memory_detection_standalone() {
    local name="local memory detection (standalone mode)"

    # Temporarily unset any existing path
    local old_path="${LOCAL_MEMORY_PATH:-}"
    unset LOCAL_MEMORY_PATH

    # Mock PATH to not include local-memory
    local old_PATH="$PATH"
    export PATH="/usr/bin:/bin"

    detect_local_memory || true

    # Accept either 'none' (no Local Memory) or 'rest' (REST API available)
    # Both are valid detection results
    if [[ "$LOCAL_MEMORY_MODE" == "none" ]] || [[ "$LOCAL_MEMORY_MODE" == "rest" ]] || [[ "$LOCAL_MEMORY_MODE" == "binary" ]]; then
        pass "$name"
    else
        fail "$name" "unexpected mode: '$LOCAL_MEMORY_MODE'"
    fi

    # Restore
    export PATH="$old_PATH"
    [[ -n "$old_path" ]] && export LOCAL_MEMORY_PATH="$old_path"
}

test_local_memory_detection_env_var() {
    local name="local memory detection (env var)"
    setup

    # Create a mock binary
    local mock_binary="$TEST_DIR/mock-local-memory"
    cat > "$mock_binary" << 'SCRIPT'
#!/bin/bash
echo "mock"
exit 0
SCRIPT
    chmod +x "$mock_binary"

    # Save and set env var
    local old_lm_path="${LOCAL_MEMORY_PATH:-}"
    export LOCAL_MEMORY_PATH="$mock_binary"

    # Reset detection state
    LOCAL_MEMORY_MODE="none"
    LOCAL_MEMORY_CMD=""

    detect_local_memory || true

    local result_mode="$LOCAL_MEMORY_MODE"
    local result_cmd="$LOCAL_MEMORY_CMD"

    # Restore
    if [[ -n "$old_lm_path" ]]; then
        export LOCAL_MEMORY_PATH="$old_lm_path"
    else
        unset LOCAL_MEMORY_PATH
    fi

    if [[ "$result_mode" == "binary" ]] && [[ "$result_cmd" == "$mock_binary" ]]; then
        pass "$name"
    else
        fail "$name" "expected binary mode with '$mock_binary', got '$result_mode' with '$result_cmd'"
    fi

    teardown
}

# ============================================================================
# TESTS: GITHUB INTEGRATION
# ============================================================================

test_github_detection() {
    local name="github cli detection"

    detect_github || true

    if command -v gh &>/dev/null; then
        if assert_equals "true" "$GH_AVAILABLE"; then
            pass "$name"
        else
            fail "$name" "gh available but not detected"
        fi
    else
        if assert_equals "false" "$GH_AVAILABLE"; then
            pass "$name"
        else
            fail "$name" "gh not available but detected"
        fi
    fi
}

test_issue_detection_from_branch() {
    local name="issue detection from branch"
    setup

    # Initialize git repo with a feature branch
    git init -q
    git checkout -q -b "feature/42-test-feature"

    local issue
    issue=$(detect_issue_from_branch) || issue=""

    if assert_equals "42" "$issue"; then
        pass "$name"
    else
        fail "$name" "expected '42', got '$issue'"
    fi

    teardown
}

test_issue_detection_no_issue() {
    local name="issue detection (no issue in branch)"
    setup

    git init -q
    git checkout -q -b "main"

    local issue
    issue=$(detect_issue_from_branch 2>/dev/null) || issue=""

    if [[ -z "$issue" ]]; then
        pass "$name"
    else
        fail "$name" "expected empty, got '$issue'"
    fi

    teardown
}

# ============================================================================
# TESTS: HELPER FUNCTIONS
# ============================================================================

test_generate_session_id() {
    local name="generate session id"

    local session_id
    session_id=$(generate_session_id)

    if [[ "$session_id" =~ ^session_[0-9]{8}_[0-9]{6}$ ]]; then
        pass "$name"
    else
        fail "$name" "invalid format: $session_id"
    fi
}

test_get_timestamp() {
    local name="get timestamp"

    local ts
    ts=$(get_timestamp)

    if [[ "$ts" =~ ^[0-9]{4}-[0-9]{2}-[0-9]{2}T[0-9]{2}:[0-9]{2}:[0-9]{2}Z$ ]]; then
        pass "$name"
    else
        fail "$name" "invalid format: $ts"
    fi
}

# ============================================================================
# TESTS: FULL WORKFLOW
# ============================================================================

test_full_workflow() {
    local name="full workflow (startup -> work -> end)"
    setup

    # Initialize git repo
    git init -q
    git config user.email "test@test.com"
    git config user.name "Test"
    git checkout -q -b "feature/123-test"

    # Startup
    create_harness_file "$(generate_session_id)" "123" "feature/123-test"

    if ! assert_file_exists "$HARNESS_FILE"; then
        fail "$name" "startup failed"
        teardown
        return
    fi

    # Add work
    add_work_item "Test work 1" "false"
    add_work_item "Test work 2" "true"

    # Add blocker
    add_blocker "Test blocker"

    # Add note
    add_note "Test note"

    # Verify all content
    if assert_file_contains "$HARNESS_FILE" "Test work 1" && \
       assert_file_contains "$HARNESS_FILE" "Test work 2" && \
       assert_file_contains "$HARNESS_FILE" "Test blocker" && \
       assert_file_contains "$HARNESS_FILE" "Test note"; then
        pass "$name"
    else
        fail "$name" "content verification failed"
    fi

    teardown
}

# ============================================================================
# RUN ALL TESTS
# ============================================================================

run_all_tests() {
    print_header "Agent Harness Test Suite"

    print_section "Harness File Management"
    test_harness_file_creation
    test_harness_value_read
    test_harness_value_write
    test_add_work_item
    test_add_blocker
    test_add_note

    print_section "Local Memory Detection"
    test_local_memory_detection_standalone
    test_local_memory_detection_env_var

    print_section "GitHub Integration"
    test_github_detection
    test_issue_detection_from_branch
    test_issue_detection_no_issue

    print_section "Helper Functions"
    test_generate_session_id
    test_get_timestamp

    print_section "Full Workflow"
    test_full_workflow

    # Summary
    echo ""
    print_header "Test Results"
    echo ""
    log "  Total:  $TESTS_RUN"
    log "  Passed: $TESTS_PASSED" "$GREEN"
    log "  Failed: $TESTS_FAILED" "$RED"
    echo ""

    if [[ $TESTS_FAILED -gt 0 ]]; then
        log "Some tests failed!" "$RED"
        return 1
    else
        log "All tests passed!" "$GREEN"
        return 0
    fi
}

# Run if executed directly
if [[ "${BASH_SOURCE[0]}" == "${0}" ]]; then
    run_all_tests
fi
