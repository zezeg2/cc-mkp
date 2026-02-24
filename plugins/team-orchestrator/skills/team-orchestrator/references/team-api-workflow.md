# Team API Workflow Reference

Detailed reference for using Claude Code's Team tools to execute a team plan.

## Complete Lifecycle

```
TeamCreate → TaskCreate (x N) → TaskUpdate (dependencies) → Task (spawn teammates)
→ TaskUpdate (assign) → [work cycle] → SendMessage (shutdown) → TeamDelete
```

## Step 1: Create Team

```
TeamCreate:
  team_name: "feature-auth-system"
  description: "Implement authentication with frontend login and backend API"
  agent_type: "team-lead"
```

This creates:
- `~/.claude/teams/feature-auth-system/config.json`
- `~/.claude/tasks/feature-auth-system/`

## Step 2: Create Tasks

Create all tasks before spawning teammates. Tasks start as `pending` with no owner.

```
TaskCreate:
  subject: "Implement auth API endpoints"
  description: "Create /login, /logout, /refresh endpoints with JWT tokens..."
  activeForm: "Implementing auth API endpoints"
```

Repeat for each task in the collaboration guide.

## Step 3: Set Dependencies

Use TaskUpdate to establish task ordering:

```
TaskUpdate:
  task_id: "3"
  blockedBy: ["1", "2"]
```

This ensures Task 3 cannot start until Tasks 1 and 2 are complete.

## Step 4: Spawn Teammates

Use the Task tool with `team_name` to spawn agents that join the team:

```
Task:
  subagent_type: "general-purpose"
  team_name: "feature-auth-system"
  name: "be-dev"
  description: "Backend developer"
  prompt: |
    Role: Backend Developer for auth system

    Responsibilities:
    - Implement API endpoints for authentication
    - Handle JWT token generation and validation

    Collaboration guide: docs/team_plan/feature-auth-system-guide.md

    Read your assigned tasks via TaskList.
    Communicate with fe-dev when API contracts are ready.
    Mark tasks completed via TaskUpdate when done.
```

**Agent type selection:**
- `general-purpose`: Full tool access (edit, write, bash)
- `Explore`: Read-only (search, read files, web search)
- `Plan`: Planning only (no file modifications)
- Custom agents from `.claude/agents/`: Check their descriptions

## Step 5: Assign Tasks

After teammates are spawned, assign unblocked tasks:

```
TaskUpdate:
  task_id: "1"
  owner: "be-dev"
  status: "in_progress"
```

## Step 6: Work Cycle

During execution, the team lead:
- Receives automatic messages from teammates (no polling needed)
- Reassigns tasks as they complete
- Resolves blockers and interface conflicts
- Creates new tasks if scope expands

**Teammate idle state**: Normal behavior. Teammates go idle after each turn.
Sending a message wakes them up. Do not treat idle as an error.

**Message types:**
```
SendMessage:
  type: "message"
  recipient: "fe-dev"
  content: "API endpoints are ready. Schema: {details}"
  summary: "API endpoints ready for integration"
```

Use `broadcast` only for critical team-wide issues.

## Step 7: Shutdown

When all tasks are complete:

```
SendMessage:
  type: "shutdown_request"
  recipient: "be-dev"
  content: "All tasks complete. Shutting down team."
```

Repeat for each teammate. Wait for shutdown responses.

## Step 8: Cleanup

After all teammates have shut down:

```
TeamDelete
```

This removes team and task directories.

## Error Handling

### Teammate not responding
- Check if teammate is idle (normal) vs. stuck
- Send a message to wake up idle teammates
- If truly stuck, create a new teammate to take over

### Task conflict
- Two agents editing the same file: Assign file ownership in the collaboration guide
- Use git worktrees (`isolation: "worktree"`) for agents working on overlapping files

### Scope expansion
- Create new tasks with TaskCreate
- Assign to existing or new teammates
- Update the collaboration guide if significant

## Best Practices

1. **Always create tasks before spawning teammates** - Teammates need work to find
2. **Set dependencies before assigning tasks** - Prevents premature starts
3. **Include collaboration guide path in every teammate prompt** - Shared reference
4. **Use descriptive teammate names** - `fe-dev` not `agent-1`
5. **Assign tasks in ID order** - Earlier tasks often unblock later ones
6. **Let teammates self-organize** - They can read TaskList and claim work
7. **Use worktrees for file conflict prevention** - `isolation: "worktree"` in Task tool
8. **Monitor but don't micromanage** - Messages arrive automatically
