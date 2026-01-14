# Local Memory Integration

Agent Harness optionally integrates with [Local Memory](https://localmemory.co) for persistent cross-session knowledge. This enables context loading, observation storage, and intelligent recommendations.

## Detection

The harness detects Local Memory in this order:

1. **Environment Variable**: `$LOCAL_MEMORY_PATH` pointing to the binary
2. **PATH**: `local-memory` command available in PATH
3. **REST API**: Server running at `http://localhost:3002`

If none are found, the harness operates in standalone mode.

## Configuration

### Using Environment Variables

```bash
# Point to specific binary
export LOCAL_MEMORY_PATH="/usr/local/bin/local-memory"

# Or use custom REST API URL
export LOCAL_MEMORY_URL="http://localhost:3002"
```

### In Your Shell Profile

Add to `~/.bashrc` or `~/.zshrc`:

```bash
export LOCAL_MEMORY_PATH="$(which local-memory)"
```

## MCP Tools Used

### bootstrap

Called at session startup to load knowledge context.

```bash
lm_bootstrap "full"
```

Returns:
- Memory statistics (total, by level, by domain)
- Top patterns and schemas
- Pending questions for investigation

### observe

Stores observations and learnings throughout the session.

```bash
# L0 observation (raw intake)
lm_observe "Started work on search feature" "observation" "agent-harness,session-start"

# L1 learning (processed insight)
lm_observe "Session completed with 5 items done" "learning" "agent-harness,session-summary"
```

### reflect

Called at session end to process observations into learnings.

```bash
lm_reflect "batch" 10
```

This promotes relevant L0 observations to L1 learnings based on patterns.

### predict

Generates action recommendations based on context.

```bash
lm_predict "Starting work on feature/42-add-search"
```

Returns predictions based on stored patterns and schemas.

### search

Searches for relevant memories.

```bash
lm_search "authentication" "semantic" 5
```

## Knowledge Hierarchy

The harness uses Local Memory's four-level knowledge hierarchy:

| Level | Name | Weight | Usage |
|-------|------|--------|-------|
| L0 | Observation | 0.0-1.0 | Session start, work items, blockers |
| L1 | Learning | 1.0-5.0 | Session summaries, problem solutions |
| L2 | Pattern | 5.0-9.0 | Recurring workflows (stored manually) |
| L3 | Schema | 9.0-10.0 | Architectural decisions (stored manually) |

## Tagging Convention

All harness memories use consistent tags:

- `agent-harness` - Primary tag for all harness memories
- `session-start` / `session-end` - Session lifecycle
- `work-item` - Individual work items
- `blocker` - Logged blockers
- `session-summary` - End-of-session summaries

## Graceful Degradation

Without Local Memory:
- Sessions still track state in `.claude/harness.local.md`
- Work items, blockers, and notes are preserved
- No cross-session context or recommendations
- No automatic observation → learning promotion

## Troubleshooting

### "Local Memory not available"

1. Check if binary is installed: `which local-memory`
2. Check if REST API is running: `curl http://localhost:3002/health`
3. Set explicit path: `export LOCAL_MEMORY_PATH=/path/to/local-memory`

### "Failed to bootstrap"

- Ensure Local Memory database is initialized
- Check for connection errors in Local Memory logs

### Observations Not Storing

- Verify Local Memory mode: Run `./scripts/harness.sh help` to see detected mode
- Check binary permissions: `ls -la $(which local-memory)`
