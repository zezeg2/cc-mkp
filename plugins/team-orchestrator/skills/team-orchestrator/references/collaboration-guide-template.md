# Collaboration Guide Template

Use this template to generate the team collaboration guide.
Save the generated guide to `docs/team_plan/{team-name}-guide.md` in the project directory.

Replace all `{placeholders}` with actual values.

---

## Template Start

```markdown
# {Team Name} - Collaboration Guide

> Generated: {date}
> Project: {project_name}
> Status: Active

## 1. Mission

{1-3 sentences describing what this team aims to accomplish}

### Success Criteria

- [ ] {criterion 1}
- [ ] {criterion 2}
- [ ] {criterion 3}

## 2. Team Composition

| Role | Agent Name | Type | Primary Responsibility |
|------|-----------|------|----------------------|
| {role} | `{name}` | {subagent_type} | {responsibility} |

### Equipped Skills

| Agent | Skills | Source |
|-------|--------|--------|
| `{agent_name}` | {skill_1}, {skill_2} | local / skills.sh |

> Each agent invokes assigned skills via the Skill tool before starting work.
> For additional expertise mid-task, run `npx skills find [keyword]`.

## 3. Task Breakdown

### Task Dependencies

{Use a simple text diagram showing task flow}

```
Task 1 (be-dev) ──→ Task 3 (fe-dev)
Task 2 (be-dev) ──→ Task 4 (fe-dev)
                 ──→ Task 5 (tester)
```

### Task List

#### Task {id}: {title}
- **Owner**: `{agent_name}`
- **Status**: pending
- **Blocked by**: {task_ids or "none"}
- **Description**: {detailed description of what to do}
- **Acceptance criteria**:
  - {criterion}
- **Files involved**: {file paths}

{Repeat for each task}

## 4. Communication Protocol

### Message Flow

| From | To | When | Content |
|------|----|------|---------|
| `{sender}` | `{receiver}` | {trigger condition} | {what to communicate} |

### Escalation Rules

- **Blocked task**: Message the blocking task owner directly
- **Interface mismatch**: Both parties message `lead` with their perspective
- **Scope change**: `lead` broadcasts to all affected teammates

## 5. Technical Context

### Project Structure

```
{relevant directory tree}
```

### Key Files

| File | Purpose | Owned by |
|------|---------|----------|
| {path} | {description} | `{agent_name}` |

### Conventions

- {coding convention 1}
- {coding convention 2}

## 6. Risk & Mitigation

| Risk | Impact | Mitigation |
|------|--------|------------|
| {risk description} | {high/medium/low} | {mitigation strategy} |

## 7. Completion Checklist

- [ ] All tasks marked completed
- [ ] Integration verified
- [ ] Tests passing
- [ ] No merge conflicts
- [ ] Team shutdown initiated
```

---

## Template Usage Notes

- Adjust sections based on team size; smaller teams (2 agents) may skip the Communication Protocol table
- The Task Dependencies diagram is critical for teams with 3+ tasks
- Include actual file paths in Technical Context when known
- Risk section may be minimal for straightforward feature work
- Keep the guide under 200 lines; it should be scannable, not exhaustive
