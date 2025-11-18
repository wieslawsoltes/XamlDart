# Phase 1.4 — Scope Lock & Milestone Charter

This charter synthesizes prior research, workshops, and non-functional requirements to finalize scope guardrails and release cadence, aligned with `docs/flutter_xaml_editor_spec.md`.

## 1. Product Scope
### 1.1 In-Scope (MVP/Beta)
- Tri-pane workspace (toolbox, canvas + overlays, property/binding grid) with persistent layouts.
- Drag-and-drop modeling for Flutter layouts, including stack/flex/grid behaviors and overlay editing.
- Binding inspector with sample data designer (REST/Firebase connectors) plus MVVM command scaffolding.
- `xaml_editor` package delivering AST, command bus, selection, validation, history services.
- `dart2xaml` bi-directional editing pipeline with round-trip fidelity and metadata annotations.
- Collaboration essentials: live cursors, node-level locks, inline comments.
- Export clean Flutter project + CLI preview/render tooling.

### 1.2 Out-of-Scope (Post-Beta / Future)
- Full animation timeline editor (basic animation property editors stay in scope).
- Extensive plugin marketplace (limited internal plugin hooks only).
- AI-assisted layout/data binding suggestions.
- On-prem enterprise deployment tooling (focus on cloud-hosted beta first).

## 2. Milestone Breakdown
| Milestone | Target | Scope Highlights | Exit Criteria |
| --- | --- | --- | --- |
| **Alpha (M1)** | +3 months | Core `xaml_editor` services, basic canvas with drag/drop, property grid, `dart2xaml` round-trip, sample data designer stub | Create simple CRUD app end-to-end with manual collaboration testing. |
| **Beta (M2)** | +6 months | Collaboration features, binding inspector, MVVM scaffolding, hot reload preview, telemetry hooks, REST/Firebase connectors | 5 pilot teams build real projects; meets perf targets; collaboration uptime 99.5%. |
| **Release Candidate (M3)** | +9 months | Plugin API foundations, golden tests, documentation set, CI/CD automation, marketplace preview | All P1 bugs resolved; docs/tutorials published; cross-platform builds pass smoke tests. |
| **GA (M4)** | +12 months | Marketplace enhancements, enterprise telemetry exports, animation roadmap kickoff | Satisfaction ≥4.5/5, adoption targets met, ready for public launch. |

## 3. Risk Registry & Mitigations
| Risk | Impact | Mitigation |
| --- | --- | --- |
| Bi-directional editing desync between text and canvas | High | Incremental AST diffing, conflict detection UI, early dogfooding. |
| Collaboration scaling issues | High | Prototype CRDT service during Alpha; stress tests with 20 users. |
| Metadata drift with Flutter releases | Medium | Automate schema ingestion per release (spec §4.4). |
| Performance regressions on large documents | Medium | Enforce telemetry gates in CI, lazy-load panels, profiling budget. |

## 4. Governance & Checkpoints
- Monthly steering reviews with PM, architect, UX, engineering leads.
- Entry criteria for each milestone: all preceding tasks completed, NFR metrics met, blockers resolved.
- Change control process: scope adjustments require steering approval and update to charter document.

## 5. Deliverables
- Updated roadmap (`docs/editor-roadmap.md`) reflecting milestones and release windows.
- Sprint backlog derived from Alpha scope items.
- Communication plan for pilot teams and feedback channels.
