# GitHub Issues Workflow

Agent Harness uses GitHub Issues as the primary feature tracking system, replacing the previous JSON-based `features.json` approach.

## Why GitHub Issues?

- **Single source of truth**: No sync issues between local files and GitHub
- **Collaboration**: Team members can see and update issues
- **Integration**: Works with GitHub Projects, PRs, and automation
- **History**: Full audit trail of changes and discussions

## Requirements

- GitHub CLI (`gh`) installed
- Authenticated: `gh auth login`

The harness works without `gh` but issue features are disabled.

## Branch Naming Convention

The harness auto-detects issue numbers from branch names:

| Branch Name | Detected Issue |
|-------------|----------------|
| `feature/42-add-search` | #42 |
| `fix/123-login-bug` | #123 |
| `issue-456-refactor` | #456 |
| `main` | None |
| `develop` | None |

Pattern: Any sequence of digits in the branch name is extracted.

## Workflow

### Starting Work on an Issue

```bash
# Create branch from issue
git checkout -b feature/42-implement-search

# Start harness session (auto-detects #42)
./scripts/harness.sh startup
```

### Creating a New Issue

```bash
# Create issue and link to session
./scripts/harness.sh issue create "Add search functionality"

# Or create with body
./scripts/harness.sh issue create "Add search" "Implement full-text search with filters"
```

### Linking to Existing Issue

```bash
./scripts/harness.sh issue link 42
```

### Listing Open Issues

```bash
./scripts/harness.sh issue list
```

## Session-to-Issue Relationship

Each harness session can be linked to one GitHub issue:

```yaml
---
session_id: "session_20260114_103045"
github_issue: 42
github_branch: "feature/42-implement-search"
---
```

## Commit Messages

End-of-session commits should reference the linked issue:

```
feat: implement search handler for #42

- Added SearchHandler with pagination
- Integrated vector embeddings
- Added parameter validation

Session: session_20260114_103045
Co-Authored-By: Claude <noreply@anthropic.com>
```

## Best Practices

### Issue Titles
- Use imperative mood: "Add search feature" not "Added search feature"
- Be specific: "Add full-text search to API" not "Search"

### Branch Names
- Include issue number: `feature/42-search`
- Use descriptive suffix: `feature/42-search-pagination`

### Work Tracking
- One issue per logical feature
- Break large features into multiple issues
- Link related issues in descriptions

## Without GitHub CLI

If `gh` is not available or not authenticated:

- Issue detection still works (from branch name)
- Issue create/link/list commands return errors
- Session tracking continues normally

To check status:
```bash
./scripts/harness.sh help
# Shows: GitHub CLI: not available
```
