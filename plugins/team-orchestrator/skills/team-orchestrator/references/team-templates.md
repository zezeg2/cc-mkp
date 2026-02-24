# Team Composition Templates

Predefined team structures for common cross-context collaboration scenarios.
Each template defines roles, agent types, responsibilities, and communication flow.

## Template 1: Frontend-Backend

**Use case**: API + UI feature development, endpoint integration, data flow changes

| Role | Name | Agent Type | Responsibilities |
|------|------|------------|-----------------|
| Team Lead | `lead` | general-purpose | Coordinate, review integration points, resolve conflicts |
| Frontend Dev | `fe-dev` | general-purpose | UI components, state management, API client calls |
| Backend Dev | `be-dev` | general-purpose | API endpoints, business logic, database queries |

**Recommended skills per role:**
- `lead`: `verification-before-completion`
- `fe-dev`: `frontend-design`, `test-driven-development`
- `be-dev`: `test-driven-development`, `ast-refactor`

**Communication flow:**
- `be-dev` → `fe-dev`: API contract (endpoints, request/response shapes)
- `fe-dev` → `be-dev`: UI data requirements, edge cases discovered
- `lead`: Monitors both, resolves interface mismatches

**Task ordering:**
1. `be-dev`: Define API contract and implement endpoints
2. `fe-dev`: Implement UI consuming the API (may start in parallel with mock data)
3. Both: Integration testing

---

## Template 2: Full-Stack with Review

**Use case**: Feature implementation with quality gate

| Role | Name | Agent Type | Responsibilities |
|------|------|------------|-----------------|
| Team Lead | `lead` | general-purpose | Coordinate, final integration |
| Frontend Dev | `fe-dev` | general-purpose | UI implementation |
| Backend Dev | `be-dev` | general-purpose | Server-side implementation |
| Reviewer | `reviewer` | general-purpose | Code review, test verification |

**Recommended skills per role:**
- `lead`: `verification-before-completion`
- `fe-dev`: `frontend-design`, `test-driven-development`
- `be-dev`: `test-driven-development`, `ast-refactor`
- `reviewer`: `code-review`, `verification-before-completion`

**Communication flow:**
- `fe-dev`/`be-dev` → `reviewer`: Notify when task complete for review
- `reviewer` → `fe-dev`/`be-dev`: Review feedback, required changes
- `lead`: Monitors progress, assigns review tasks

**Task ordering:**
1. `be-dev` + `fe-dev`: Parallel implementation
2. `reviewer`: Review each completed piece
3. `lead`: Final integration and verification

---

## Template 3: Design-Development Pipeline

**Use case**: UI/UX driven features, new screens, design system work

| Role | Name | Agent Type | Responsibilities |
|------|------|------------|-----------------|
| Team Lead | `lead` | general-purpose | Coordinate, ensure design fidelity |
| Planner | `planner` | Plan | Requirements analysis, component breakdown |
| Designer | `designer` | general-purpose | Design specs, component structure, styling |
| Frontend Dev | `fe-dev` | general-purpose | Implementation from design specs |

**Recommended skills per role:**
- `lead`: `verification-before-completion`
- `planner`: `brainstorming`, `writing-plans`, `mermaid-diagrams`
- `designer`: `frontend-design`, `create-design-system-rules`
- `fe-dev`: `frontend-design`, `implement-design`, `test-driven-development`

**Communication flow:**
- `planner` → `designer`: Component requirements, user flow specs
- `designer` → `fe-dev`: Design specs, styling tokens, component hierarchy
- `fe-dev` → `designer`: Implementation questions, feasibility concerns

**Task ordering:**
1. `planner`: Analyze requirements, produce component breakdown
2. `designer`: Create design specs from breakdown
3. `fe-dev`: Implement from specs
4. `designer` + `fe-dev`: Review fidelity

---

## Template 4: Infrastructure-Application

**Use case**: Infrastructure changes with application impact (deployment, scaling, migration)

| Role | Name | Agent Type | Responsibilities |
|------|------|------------|-----------------|
| Team Lead | `lead` | general-purpose | Coordinate, risk assessment |
| Infra Engineer | `infra-eng` | general-purpose | Infrastructure config, deployment, CI/CD |
| Backend Dev | `be-dev` | general-purpose | Application changes for infra requirements |
| Frontend Dev | `fe-dev` | general-purpose | Client-side changes (env config, API URLs) |

**Recommended skills per role:**
- `lead`: `verification-before-completion`, `writing-plans`
- `infra-eng`: `systematic-debugging`, `verification-before-completion`
- `be-dev`: `test-driven-development`, `ast-refactor`
- `fe-dev`: `frontend-design`

**Communication flow:**
- `infra-eng` → `be-dev`: Infrastructure constraints, env variables, service endpoints
- `infra-eng` → `fe-dev`: CDN config, build pipeline changes
- `be-dev` → `infra-eng`: Application requirements (ports, health checks, scaling needs)

**Task ordering:**
1. `infra-eng`: Set up infrastructure baseline
2. `be-dev`: Adapt application to infrastructure
3. `fe-dev`: Update client configuration
4. All: Integration verification

---

## Template 5: Debug Squad

**Use case**: Complex bug resolution requiring investigation, fixing, and verification

| Role | Name | Agent Type | Responsibilities |
|------|------|------------|-----------------|
| Team Lead | `lead` | general-purpose | Coordinate investigation, prioritize hypotheses |
| Investigator | `investigator` | Explore | Root cause analysis, log analysis, code tracing |
| Fixer | `fixer` | general-purpose | Implement fix based on investigation findings |
| Tester | `tester` | general-purpose | Write and run tests, verify fix, check regressions |

**Recommended skills per role:**
- `lead`: `systematic-debugging`, `verification-before-completion`
- `investigator`: `systematic-debugging`, `log-analyzer`
- `fixer`: `systematic-debugging`, `test-driven-development`, `ast-refactor`
- `tester`: `test-driven-development`, `verification-before-completion`

**Communication flow:**
- `investigator` → `fixer`: Root cause findings, affected code paths
- `fixer` → `tester`: Fix description, areas to test
- `tester` → `lead`: Test results, regression check results

**Task ordering:**
1. `investigator`: Reproduce and trace the bug
2. `fixer`: Implement fix based on findings
3. `tester`: Verify fix and check regressions

---

## Template 6: Custom Team

When none of the above templates fit, compose a custom team:

**Design principles:**
- Each role maps to a **distinct context or domain** the task requires
- Prefer `general-purpose` for agents that need to edit files
- Use `Explore` for read-only research/investigation roles
- Use `Plan` for roles that design but don't implement
- Keep team size to 2-5 agents; split larger teams into phases
- Define explicit communication channels (who talks to whom)
- Establish clear task dependencies to prevent conflicts

**Naming conventions:**
- Use descriptive, lowercase, hyphenated names: `fe-dev`, `be-dev`, `infra-eng`
- Avoid generic names like `agent-1`, `worker-2`
- Role name should indicate domain expertise

**Agent prompt guidelines:**
Each spawned teammate prompt should include:
1. Their specific role and responsibilities
2. **Equipped skills** with invocation instructions (see `references/skill-discovery.md`)
3. The collaboration guide file path
4. Which teammates they should communicate with
5. Their assigned tasks and priority order
6. The project's coding conventions and constraints
7. Fallback instruction: "If additional expertise is needed, run `npx skills find [keyword]`"
