# Migration Guide

This guide helps you migrate from the previous JSON-based agent harness to the new simplified system.

## What's Changed

| Old System | New System |
|------------|------------|
| `.claude/features.json` | GitHub Issues |
| `.claude/progress/session_*.json` | `.claude/harness.local.md` |
| 7 separate scripts | Single `harness.sh` |
| `remember` CLI command | `observe` MCP tool |
| `search` CLI command | `bootstrap` + `search` MCP tools |

## Why the Change?

The old system had several pain points:

1. **Fragmentation**: Feature state spread across `features.json`, multiple session files, and git
2. **Unwieldy Files**: `features.json` grew large and hard to manage
3. **Sync Issues**: Local JSON files diverged from GitHub Issues
4. **Complexity**: 7 scripts with overlapping functionality

The new system:

1. **Single state file**: All session state in one markdown file
2. **Git-native features**: GitHub Issues as source of truth
3. **Simplified scripts**: One unified entry point
4. **Better Local Memory integration**: Uses new World Memory tools

## Migration Steps

### Step 1: Export Important Features

Before removing old files, export any important feature data:

```bash
# View current features
cat .claude/features.json | jq '.[] | {id, title, status, description}'
```

Create GitHub Issues for any features you want to keep tracking:

```bash
gh issue create --title "Feature: Add search" --body "Migrated from features.json"
```

### Step 2: Backup Old Files (Optional)

```bash
mkdir -p .claude/archive
mv .claude/features.json .claude/archive/
mv .claude/progress/ .claude/archive/
```

### Step 3: Remove Old Files

```bash
rm -f .claude/features.json
rm -rf .claude/progress/
rm -f .claude/.current_session
```

### Step 4: Remove Old Scripts

```bash
rm -f scripts/agent-startup.sh
rm -f scripts/agent-init.sh
rm -f scripts/session-manager.sh
rm -f scripts/feature-manager.sh
rm -f scripts/git-workflow.sh
rm -f scripts/memory-helper.sh
rm -f scripts/test-agent-harness.sh
```

### Step 5: Install New Harness

```bash
/path/to/agent-harness/install.sh
```

### Step 6: Update CLAUDE.md

Replace old harness documentation with the new snippet:

```bash
cat /path/to/agent-harness/templates/CLAUDE.md.snippet
```

### Step 7: Start Fresh Session

```bash
./scripts/harness.sh startup
```

## Command Mapping

| Old Command | New Command |
|-------------|-------------|
| `./scripts/agent-startup.sh` | `./scripts/harness.sh startup` |
| `./scripts/session-manager.sh start` | `./scripts/harness.sh startup` |
| `./scripts/session-manager.sh end` | `./scripts/harness.sh end` |
| `./scripts/feature-manager.sh create X` | `./scripts/harness.sh issue create "X"` |
| `./scripts/feature-manager.sh progress X completed` | `./scripts/harness.sh complete` |

## Local Memory Changes

The old system used deprecated CLI commands:

```bash
# Old
$LOCAL_MEMORY remember "content" --tags "..." --importance 7

# New
lm_observe "content" "observation" "tag1,tag2"
```

The new system uses MCP tools:
- `observe` instead of `remember`
- `bootstrap` for session initialization
- `reflect` for observation → learning promotion
- `predict` for recommendations

## Preserving History

Session history from old JSON files can be useful for:
- Generating changelogs
- Understanding past decisions
- Documentation

Consider keeping archived files for reference, or extract key information into GitHub Issues or Local Memory before deleting.

## Troubleshooting

### "Command not found: harness.sh"

Ensure scripts are installed:
```bash
ls -la scripts/harness.sh
```

### "No active session"

Start a new session:
```bash
./scripts/harness.sh startup
```

### Old scripts still being called

Check your CLAUDE.md and any aliases:
```bash
grep -r "agent-startup" .
grep -r "session-manager" .
grep -r "feature-manager" .
```

Update any references to use the new `harness.sh` commands.
