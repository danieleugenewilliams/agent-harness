# /startup

Initialize an agent session with harness tracking.

## Usage

Run this command at the start of a coding session to:
1. Initialize session tracking in `.claude/harness.local.md`
2. Load context from Local Memory (if available)
3. Link to GitHub Issues (auto-detected from branch name)
4. Get action recommendations based on project state

## What Happens

### 1. Environment Detection
- Checks for Local Memory (`local-memory` in PATH or `$LOCAL_MEMORY_PATH`)
- Checks for GitHub CLI authentication
- Falls back gracefully if dependencies unavailable

### 2. Session Initialization
- Creates/continues `.claude/harness.local.md` state file
- Generates unique session ID with timestamp
- Auto-detects GitHub issue from branch name (e.g., `feature/42-*` → #42)

### 3. Context Loading (if Local Memory available)
- Calls `bootstrap` to load knowledge context
- Shows memory statistics and pending questions
- Displays relevant patterns from previous sessions

### 4. Recommendations
- Uses `predict` to suggest next actions
- Shows project state (git status, recent commits)
- Lists linked issue details if available

## Tracking Work

After startup, track your work:

```bash
./scripts/harness.sh work "Implementing feature X"  # Log work item
./scripts/harness.sh complete                       # Mark done
./scripts/harness.sh blocker "Waiting on API"       # Log blocker
./scripts/harness.sh note "Important finding"       # Add note
./scripts/harness.sh end                            # End session
```

## Environment Variables

- `LOCAL_MEMORY_PATH` - Path to local-memory binary (if not in PATH)
- `LOCAL_MEMORY_URL` - REST API URL (default: http://localhost:3002)

## State File

Session state is stored in `.claude/harness.local.md`:

```markdown
---
session_id: "session_20260114_103045"
github_issue: 42
github_branch: "feature/42-add-search"
local_memory_available: true
---

## Current Focus
Working on #42

## Work Log
- [x] 11:45 - Completed handler
- [ ] 11:30 - Started work

## Blockers
- None

## Notes
- Using vector embeddings
```

## Integration with Git

End-of-session commits can include structured summaries from the harness file for better changelogs and documentation.
