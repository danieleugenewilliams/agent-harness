# Agent Harness

A lightweight workflow orchestration system for AI coding agents, implementing structured session tracking with optional Local Memory integration.

## Features

- **Single-file state management** - All session state in `.claude/harness.local.md`
- **Git-native feature tracking** - GitHub Issues as primary feature tracking
- **Optional Local Memory integration** - Cross-session knowledge with graceful degradation
- **Slash commands for Claude Code** - `/startup` and `/harness` commands
- **Structured session summaries** - Generate changelogs and documentation

## Quick Start

### Installation

```bash
# Clone the repository
git clone https://github.com/yourusername/agent-harness.git

# Install to your project
cd your-project
/path/to/agent-harness/install.sh

# Or install globally
/path/to/agent-harness/install.sh --global
```

### Basic Usage

```bash
# Start a session
./scripts/harness.sh startup

# Track your work
./scripts/harness.sh work "Implementing search feature"
./scripts/harness.sh complete

# End session with summary
./scripts/harness.sh end
```

### With Claude Code

Use the slash commands:
- `/startup` - Initialize session with full context
- `/harness status` - Check current session state

## Commands

| Command | Description |
|---------|-------------|
| `startup [--issue N]` | Initialize session, optionally link to issue |
| `status` | Show current session state |
| `work "<desc>"` | Log a work item (in progress) |
| `complete` | Mark current work item as done |
| `blocker "<desc>"` | Log a blocker |
| `note "<text>"` | Add a note |
| `focus "<desc>"` | Update current focus |
| `end` | End session with summary |
| `issue list` | List open GitHub issues |
| `issue create "<title>"` | Create and link new issue |
| `issue link <number>` | Link session to existing issue |

## State File Format

Session state is stored in `.claude/harness.local.md`:

```markdown
---
session_id: "session_20260114_103045"
started_at: "2026-01-14T10:30:45Z"
github_issue: 42
github_branch: "feature/42-add-search"
last_updated: "2026-01-14T11:45:00Z"
local_memory_available: true
---

## Current Focus
Implementing search functionality for #42

## Work Log
- [x] 11:45 - Completed search handler
- [x] 11:30 - Added parameter validation
- [ ] 11:15 - Started work on search feature

## Blockers
- None

## Notes
- Using vector embeddings when Ollama available

## Session Summary (for handoff)
Completed: Search handler with validation
Next: Pagination, testing
```

## Local Memory Integration

Agent Harness optionally integrates with [Local Memory](https://github.com/yourusername/local-memory) for persistent cross-session knowledge.

### Detection Priority

1. `$LOCAL_MEMORY_PATH` environment variable
2. `local-memory` in PATH
3. REST API at `http://localhost:3002`

### Features Used

| Tool | Purpose |
|------|---------|
| `bootstrap` | Load session context at startup |
| `observe` | Store observations and learnings |
| `reflect` | Process observations into learnings at session end |
| `predict` | Generate action recommendations |

### Knowledge Levels

| Event | Level | Weight |
|-------|-------|--------|
| Session start | L0 (observation) | 1.0 |
| Work completed | L0 (observation) | 1.0 |
| Session summary | L1 (learning) | 2.5 |

### Without Local Memory

The harness works standalone using only the `.claude/harness.local.md` file for state. No external dependencies required.

## GitHub Integration

### Auto-Detection

Issue numbers are auto-detected from branch names:
- `feature/42-add-search` → Issue #42
- `fix/123-bug-fix` → Issue #123

### Manual Linking

```bash
./scripts/harness.sh issue link 42
./scripts/harness.sh issue create "New feature title"
```

### Requirements

- GitHub CLI (`gh`) installed and authenticated
- Falls back gracefully if unavailable

## Configuration

### Environment Variables

| Variable | Description | Default |
|----------|-------------|---------|
| `LOCAL_MEMORY_PATH` | Path to local-memory binary | (searches PATH) |
| `LOCAL_MEMORY_URL` | REST API URL | `http://localhost:3002` |
| `HARNESS_DIR` | Directory for harness files | `.claude` |
| `HARNESS_GH_UNSET_TOKENS` | Set to `true` to unset GH_TOKEN/GITHUB_TOKEN before gh commands (fixes some auth issues) | `false` |

## Project Structure

```
agent-harness/
├── scripts/
│   ├── harness.sh              # Main unified script
│   ├── harness-common.sh       # Shared utilities
│   └── test-harness.sh         # Validation tests
├── .claude/commands/
│   ├── startup.md              # /startup slash command
│   └── harness.md              # /harness slash command
├── templates/
│   ├── harness.local.md.template
│   └── CLAUDE.md.snippet
├── docs/
│   ├── getting-started.md
│   ├── local-memory-integration.md
│   └── github-issues-workflow.md
├── install.sh
└── README.md
```

## Migration from Previous Harness

If migrating from the JSON-based harness system:

1. Export any important feature data from `features.json` to GitHub Issues
2. Remove old files: `rm -rf .claude/features.json .claude/progress/`
3. Install new harness: `./install.sh`
4. Start fresh session: `./scripts/harness.sh startup`

See [Migration Guide](docs/migration-guide.md) for details.

## License

MIT
