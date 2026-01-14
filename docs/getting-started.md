# Getting Started with Agent Harness

Agent Harness is a lightweight workflow orchestration system for AI coding agents. It tracks session state, integrates with GitHub Issues, and optionally connects to Local Memory for cross-session knowledge.

## Installation

### Option 1: Install to a Project

```bash
# Clone agent-harness
git clone https://github.com/yourusername/agent-harness.git /tmp/agent-harness

# Install to your project
cd /path/to/your/project
/tmp/agent-harness/install.sh
```

This copies:
- `scripts/harness.sh` and `scripts/harness-common.sh`
- `.claude/commands/startup.md` and `harness.md`

### Option 2: Install Globally

```bash
/tmp/agent-harness/install.sh --global
```

This installs to `~/.local/bin/harness` so you can run `harness` from any directory.

### Option 3: Slash Commands Only

If you already have scripts set up:

```bash
/tmp/agent-harness/install.sh --claude-only
```

## Your First Session

### 1. Start a Session

```bash
./scripts/harness.sh startup
```

Or use the slash command in Claude Code:
```
/startup
```

This will:
- Create `.claude/harness.local.md` state file
- Detect Local Memory and GitHub CLI availability
- Auto-detect GitHub issue from branch name
- Load context if Local Memory is available

### 2. Track Your Work

As you work, log your progress:

```bash
# Starting a task
./scripts/harness.sh work "Implementing user authentication"

# When done
./scripts/harness.sh complete

# Hit a blocker?
./scripts/harness.sh blocker "Waiting for API documentation"

# Add notes
./scripts/harness.sh note "Found edge case in login flow"
```

### 3. Check Status

```bash
./scripts/harness.sh status
```

Shows:
- Current session ID and timestamps
- Linked GitHub issue
- Recent work log
- Current blockers

### 4. End the Session

```bash
./scripts/harness.sh end
```

This:
- Generates a session summary
- Stores the summary in Local Memory (if available)
- Processes observations into learnings via `reflect`

## Working with GitHub Issues

### Auto-Detection

When your branch is named like `feature/42-add-search`, the harness automatically links to issue #42.

### Manual Linking

```bash
# Link to existing issue
./scripts/harness.sh issue link 42

# Create new issue and link
./scripts/harness.sh issue create "Add search feature"

# List open issues
./scripts/harness.sh issue list
```

## Understanding the State File

The `.claude/harness.local.md` file has two parts:

### YAML Frontmatter (Machine-Readable)

```yaml
---
session_id: "session_20260114_103045"
started_at: "2026-01-14T10:30:45Z"
github_issue: 42
github_branch: "feature/42-add-search"
last_updated: "2026-01-14T11:45:00Z"
local_memory_available: true
---
```

### Markdown Body (Human-Readable)

```markdown
## Current Focus
Implementing search functionality

## Work Log
- [x] 11:45 - Completed search handler
- [ ] 11:30 - Started validation

## Blockers
- None

## Notes
- Using vector embeddings

## Session Summary (for handoff)
Completed: Search handler
Next: Tests
```

## Next Steps

- See [Local Memory Integration](local-memory-integration.md) for details on knowledge persistence
- See [GitHub Issues Workflow](github-issues-workflow.md) for feature tracking patterns
- See [Migration Guide](migration-guide.md) if upgrading from the old JSON-based harness
