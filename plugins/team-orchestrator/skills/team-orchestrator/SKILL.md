---
name: team-orchestrator
description: >
  This skill should be used when the user asks to "팀 구성", "compose a team", "build a team",
  "에이전트 팀", "agent team", "팀으로 작업", "team collaboration", "프론트-백엔드 협업",
  "cross-context collaboration", "멀티 에이전트 팀", "팀 빌드", "swarm",
  "split work across agents", "coordinate multiple agents", "여러 에이전트로 나눠서 작업",
  or describes a task requiring multiple agents with different contexts to collaborate
  (e.g., frontend-backend, designer-planner-developer, infra-backend). Also triggers when
  the user mentions needing coordination between different domain experts that a single
  agent or subagent cannot handle.
---

# Team Orchestrator

Orchestrate optimal agent teams for cross-context collaboration tasks. This skill transforms
ambiguous user intent into a structured team with roles, tasks, communication protocols,
and a documented collaboration guide.

## When to Use

Activate when a task requires **multiple agents working in separate contexts** that need
to communicate. Key indicators:

- Changes span multiple domains (frontend + backend, infra + app code)
- Different expertise needed simultaneously (design, planning, implementation)
- A single agent or subagent would lack context for part of the work
- The user explicitly requests team-based collaboration

## 7-Phase Workflow

### Phase 1: Intent Discovery (Q&A)

Conduct a focused interview to understand the task. Ask questions in batches of 2-3
to avoid overwhelming the user. If the user provides complete requirements upfront,
abbreviate this phase and move directly to confirmation.

Cover these areas:

**Required information:**
1. **Task description** - What needs to be built, fixed, or changed?
2. **Domains involved** - Which areas of expertise are needed?
3. **Codebase context** - What project, repo, or files are involved?
4. **Success criteria** - How to know the task is complete?

**Optional but valuable:**
5. **Constraints** - Technology choices, deadlines, existing patterns
6. **Dependencies** - Which parts must happen in order vs. parallel?
7. **Risk areas** - Known complexity or areas of concern

Conclude Phase 1 when enough information exists to determine team composition.
Present a summary of understood requirements and confirm with the user before proceeding.

### Phase 2: Team Design

Analyze the requirements from Phase 1 and design the optimal team composition.

**Selection process:**
1. Identify distinct contexts/domains from the requirements
2. Map each context to an agent role (see `references/team-templates.md`)
3. Determine the `subagent_type` for each role based on needed tools
4. Define inter-agent communication patterns
5. Establish task dependencies and execution order

**Agent type selection rules:**
- Agents needing to edit/write files or run commands → `general-purpose`
- Agents doing research, code search, or analysis only → `Explore` or `Plan`
- Custom agents from `.claude/agents/` → check their tool restrictions first

**Team size guidelines:**
- 2-3 agents: Most common, sufficient for dual-domain tasks
- 4-5 agents: Complex multi-domain projects
- 6+: Avoid; split into sequential smaller teams instead

Present the proposed team composition to the user for approval before proceeding.

### Phase 3: Skill Equipping

Before spawning teammates, identify and assign domain-specific skills to each role.
This ensures each agent starts with the expertise their role demands.

**Two-source discovery process (both MUST execute):**

1. **Local scan**: Scan installed plugins for skills matching each role
   - Read `~/.claude/plugins/installed_plugins.json` for installed plugin paths
   - Scan each plugin's `skills/*/SKILL.md` frontmatter (name + description)
   - Match skills to roles by keyword relevance (see `references/skill-discovery.md`)

2. **External search**: Run for EVERY role, regardless of local results
   - Run `npx skills find [role-keyword]` to search the skills.sh registry
   - Compare external candidates against local matches
   - Present consolidated results to user: "Local: X skills, External: Y candidates"
   - Install approved external skills with `npx skills add <package> -g -y`

**Skill assignment rules:**
- Each role receives 1-3 skills maximum (avoid context bloat)
- Prioritize workflow skills (TDD, debugging) + domain skills (frontend-design, etc.)
- Include skill invocation instructions in each teammate's spawn prompt
- The teammate prompt must list skills by name so the agent can invoke them via the `Skill` tool

For role-to-skill mapping and discovery details, consult `references/skill-discovery.md`.
For recommended skills per template role, see `references/team-templates.md`.

### Phase 4: Collaboration Guide Generation

Generate a markdown collaboration guide and save to `docs/team_plan/` in the project directory.

**File naming**: `docs/team_plan/{team-name}-guide.md`

The guide document structure follows `references/collaboration-guide-template.md`.

**Key sections to include:**
- Team overview and mission
- Role definitions with responsibilities
- Task breakdown with dependencies
- Communication protocol (who messages whom, when)
- Definition of done for each task
- Risk mitigation notes

### Phase 5: Team Execution

Execute the team plan using Claude Code Team tools:

1. **Create team**: `TeamCreate` with descriptive team name
2. **Create tasks**: `TaskCreate` for each work item from the guide
3. **Set dependencies**: `TaskUpdate` to set `blocks`/`blockedBy` relationships
4. **Spawn teammates**: `Task` tool with `team_name` and appropriate `subagent_type`
5. **Assign initial tasks**: `TaskUpdate` with `owner` for unblocked tasks
6. **Coordinate**: Monitor progress, reassign work, resolve blockers
7. **Shutdown**: `SendMessage` with `shutdown_request` when all tasks complete
8. **Cleanup**: `TeamDelete` after all teammates have shut down

**Teammate prompt template** (include all of the following):
```
Role: {role_name}
Responsibilities: {responsibilities}

## Equipped Skills
Before starting work, invoke these skills via the Skill tool:
- {skill_1_name}: {why this skill helps your role}
- {skill_2_name}: {why this skill helps your role}

If additional expertise is needed, run `npx skills find [keyword]` to discover
and install relevant skills.

## Context
- Collaboration guide: {docs/team_plan/guide_path}
- Communicate with: {teammate_names}
- Read TaskList for assigned tasks. Mark tasks completed via TaskUpdate.
```

**Critical execution rules:**
- Include equipped skill names in every teammate's spawn prompt
- Include the collaboration guide path in each teammate's prompt
- Set task dependencies before assigning any tasks
- Prefer assigning tasks in ID order (lowest first)
- Do not manually check teammate status; messages arrive automatically

### Phase 6: Communication Log

After team execution completes (before or after TeamDelete), compile the full
communication log from the session and save to `docs/team_plan/`.

**File naming**: `docs/team_plan/{team-name}-comms-log.md`

**Log structure:**
- Chronological record of all inter-agent messages (sender, receiver, timestamp, summary)
- Task state transitions (pending → in_progress → completed, with owner and timestamp)
- Key decisions and interface agreements (API specs, protocol handshakes)
- Blockers encountered and how they were resolved

**Capture sources:**
- SendMessage calls (DMs and broadcasts)
- TaskUpdate state changes
- Teammate idle/shutdown notifications
- Integration fixes applied during T21-equivalent tasks

For the log template, consult `references/completion-report-template.md`.

### Phase 7: Completion Report

Generate a final work report summarizing the entire team effort and save to `docs/team_plan/`.

**File naming**: `docs/team_plan/{team-name}-report.md`

**Report sections:**

1. **Executive Summary** — What was built, team size, total duration
2. **Team Roster** — Agent names, roles, equipped skills, task counts
3. **Task Completion Matrix** — All tasks with status, owner, phase, key commits
4. **Test Results** — Total tests per package, pass/fail counts
5. **Integration Fixes** — Issues found during integration and how they were resolved
6. **Communication Stats** — Message count per agent, broadcast count, key handoff points
7. **Skill Usage** — Which skills were equipped, which were actually invoked, external skills discovered
8. **Artifacts** — List of all generated documents (design doc, plan, guide, comms log)
9. **Lessons Learned** — What worked well, what could improve for next team run

For the report template, consult `references/completion-report-template.md`.

## Quick Reference: Team Templates

| Template | Roles | Use Case |
|----------|-------|----------|
| Frontend-Backend | fe-dev, be-dev | API + UI feature work |
| Full-Stack | fe-dev, be-dev, reviewer | Feature with code review |
| Design-Dev | designer, fe-dev, planner | UI/UX driven features |
| Infra-App | infra-eng, be-dev, fe-dev | Infrastructure + app changes |
| Debug Squad | investigator, fixer, tester | Complex bug resolution |

For detailed templates, consult `references/team-templates.md`.

## Additional Resources

### Reference Files

- **`references/team-templates.md`** - Detailed team composition templates with role definitions, agent types, recommended skills, and communication patterns
- **`references/skill-discovery.md`** - Skill discovery process: local scanning, external search, role-to-skill mapping
- **`references/collaboration-guide-template.md`** - Markdown template for the collaboration guide document
- **`references/team-api-workflow.md`** - Detailed Team API usage: TeamCreate, TaskCreate, SendMessage, shutdown flow
- **`references/completion-report-template.md`** - Templates for communication log and final completion report
