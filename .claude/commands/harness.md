# /harness

Agent Harness command - manage your coding session.

## Quick Commands

| Command | Description |
|---------|-------------|
| `/harness startup` | Initialize session (or just use `/startup`) |
| `/harness status` | Show current session state |
| `/harness work "desc"` | Log a work item |
| `/harness complete` | Mark current work done |
| `/harness end` | End session with summary |

## Full Usage

See `/startup` for detailed session initialization documentation.

### Work Tracking

```bash
# Log work you're starting
./scripts/harness.sh work "Implementing search handler"

# Mark it complete when done
./scripts/harness.sh complete

# Log blockers
./scripts/harness.sh blocker "Waiting on API spec"

# Add notes
./scripts/harness.sh note "Found edge case in validation"

# Update focus
./scripts/harness.sh focus "Now working on tests"
```

### GitHub Issues

```bash
# List open issues
./scripts/harness.sh issue list

# Create and link new issue
./scripts/harness.sh issue create "Add search feature"

# Link to existing issue
./scripts/harness.sh issue link 42

# Auto-detect from branch
./scripts/harness.sh issue detect
```

### Session Lifecycle

```bash
# Start session
./scripts/harness.sh startup

# ... do work, track progress ...

# End session (generates summary, stores in Local Memory)
./scripts/harness.sh end
```

## State File Location

`.claude/harness.local.md` - Single markdown file with YAML frontmatter for machine parsing and markdown body for human readability.
