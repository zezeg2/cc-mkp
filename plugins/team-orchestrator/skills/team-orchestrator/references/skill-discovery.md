# Skill Discovery & Equipping

Detailed guide for discovering, evaluating, and assigning skills to team agent roles.

## Discovery Process

### Step 1: Local Skill Scan

Scan installed plugins to find skills matching each team role.

**Registry location**: `~/.claude/plugins/installed_plugins.json`

**Scan procedure:**
1. Read `installed_plugins.json` to get all installed plugin paths
2. For each plugin's `installPath`, scan `skills/*/SKILL.md`
3. Extract YAML frontmatter: `name` and `description` fields
4. Match against role keywords using the Role-to-Keyword Mapping below

**Example scan logic:**
```
For role "fe-dev":
  keywords: ["frontend", "design", "UI", "component", "CSS", "React", "styling"]
  → Scan all SKILL.md descriptions for these keywords
  → Match: "frontend-design" (description mentions "web components, pages, applications")
  → Match: "implement-design" (description mentions "Figma designs into code")
```

### Step 2: External Skill Search

Run for EVERY role regardless of local scan results. This ensures no superior
external skills are missed and provides a complete skill landscape for the user.

**Command**: `npx skills find [query]`
**Registry**: https://skills.sh/

**Search strategy:**
- Use role-specific keywords: `npx skills find "frontend react"`
- Use task-specific keywords: `npx skills find "API testing"`
- Combine domain + action: `npx skills find "database migration"`

**Install after user approval:**
```bash
npx skills add <owner/repo@skill> -g -y
```

The `-g` flag installs globally (available to all sessions).
The `-y` flag skips confirmation prompts.

### Step 3: Present Consolidated Results

Present local and external results side-by-side to the user for each role:

```
Role: fe-dev
  Local skills found:
    - frontend-design (frontend-design plugin) — production-grade UI creation
    - test-driven-development (superpowers) — TDD workflow
  External candidates (npx skills find "frontend react"):
    - owner/repo@react-patterns — React component patterns [NEW]
    - owner/repo@css-architecture — CSS architecture guide [NEW]
  Recommendation: frontend-design + test-driven-development (local sufficient)
```

The user approves or modifies the assignment per role. Install any approved
external skills before proceeding.

### Step 4: Evaluate and Assign

**Evaluation criteria:**
- Does the skill match the agent's primary responsibilities?
- Is the skill actionable (provides workflow) vs. purely informational?
- Will the skill fit within context budget? (prefer lean skills with references/)

**Assignment limits:**
- 1-3 skills per agent maximum
- Prioritize: 1 workflow skill + 1-2 domain skills
- Workflow skills (TDD, debugging, code-review) provide methodology
- Domain skills (frontend-design, figma, etc.) provide expertise

## Role-to-Keyword Mapping

Use these keywords to match skills to roles during local scanning.

### Frontend Developer (`fe-dev`)

**Keywords**: frontend, design, UI, UX, component, CSS, styling, React, Vue, Angular,
responsive, accessibility, animation, web, HTML, layout, Tailwind

**Commonly matched local skills:**
- `frontend-design` - Production-grade UI creation
- `implement-design` - Figma-to-code translation (if Figma context exists)
- `create-design-system-rules` - Design token extraction
- `test-driven-development` - TDD workflow for components

### Backend Developer (`be-dev`)

**Keywords**: backend, API, server, database, endpoint, REST, GraphQL, authentication,
middleware, ORM, migration, query, schema, microservice, cache

**Commonly matched local skills:**
- `test-driven-development` - TDD for API endpoints
- `systematic-debugging` - Root cause analysis for server issues
- `ast-refactor` - Code refactoring with AST precision

### Infrastructure Engineer (`infra-eng`)

**Keywords**: infrastructure, deploy, CI/CD, Docker, Kubernetes, cloud, AWS, GCP, Azure,
Terraform, monitoring, scaling, networking, security, pipeline, container

**Commonly matched local skills:**
- `systematic-debugging` - Infrastructure issue diagnosis
- `verification-before-completion` - Verify infra changes before claiming done

### Designer (`designer`)

**Keywords**: design, Figma, wireframe, mockup, prototype, color, typography, spacing,
layout, design system, visual, brand, icon, illustration

**Commonly matched local skills:**
- `frontend-design` - Design creation with code
- `implement-design` - Figma integration
- `create-design-system-rules` - Design system formalization
- `brainstorming` - Creative exploration before design

### Planner (`planner`)

**Keywords**: plan, requirement, specification, architecture, scope, user story, flow,
diagram, breakdown, estimate, priority, roadmap

**Commonly matched local skills:**
- `brainstorming` - Requirement exploration
- `writing-plans` - Structured plan creation
- `mermaid-diagrams` - Visual architecture diagrams

### Investigator (`investigator`)

**Keywords**: debug, trace, log, analyze, root cause, reproduce, investigate, profile,
monitor, error, exception, stack trace

**Commonly matched local skills:**
- `systematic-debugging` - 4-phase debugging methodology
- `log-analyzer` - Log filtering and analysis

### Reviewer (`reviewer`)

**Keywords**: review, quality, lint, test, coverage, standard, convention, security,
vulnerability, best practice, code smell

**Commonly matched local skills:**
- `code-review` - Structured code review process
- `requesting-code-review` - Review dispatch
- `verification-before-completion` - Evidence-based verification

### Tester (`tester`)

**Keywords**: test, testing, unit test, integration test, e2e, coverage, assertion,
mock, fixture, regression, TDD, spec

**Commonly matched local skills:**
- `test-driven-development` - Red-green-refactor workflow
- `verification-before-completion` - Verify before marking done

### Fixer (`fixer`)

**Keywords**: fix, patch, resolve, implement, refactor, migrate, update, upgrade

**Commonly matched local skills:**
- `systematic-debugging` - Understand before fixing
- `test-driven-development` - Write test for bug, then fix
- `ast-refactor` - Safe code transformations

## Teammate Prompt Integration

When including skill instructions in a teammate's spawn prompt, use this format:

```
## Equipped Skills

Before starting work, invoke these skills via the Skill tool to gain domain expertise:

1. **frontend-design**: Invoke with `Skill(skill: "frontend-design")` before creating UI
   components. Provides production-grade design patterns and avoids generic aesthetics.

2. **test-driven-development**: Invoke with `Skill(skill: "superpowers:test-driven-development")`
   before implementing features. Follow red-green-refactor cycle strictly.

If you encounter a task outside your equipped skills, search for additional skills:
- Run `npx skills find [keyword]` via Bash tool to search the skills.sh registry
- Present candidates to the team lead before installing
```

**Key rules:**
- Use fully qualified skill names when ambiguous (e.g., `superpowers:test-driven-development`)
- Include a one-line explanation of WHY each skill helps the role
- Always add the fallback instruction for discovering new skills mid-task

## Skill Categories Quick Reference

| Category | Skills | Best For Roles |
|----------|--------|---------------|
| Workflow | TDD, debugging, code-review, verification | All implementation roles |
| Frontend | frontend-design, implement-design, design-system | fe-dev, designer |
| Refactoring | ast-refactor | be-dev, fixer |
| Planning | brainstorming, writing-plans, mermaid-diagrams | planner, lead |
| Analysis | log-analyzer, systematic-debugging | investigator, infra-eng |
| Quality | code-review, verification-before-completion | reviewer, tester |
