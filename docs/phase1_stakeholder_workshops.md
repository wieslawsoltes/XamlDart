# Phase 1.2 — Stakeholder Workshops

Task 1.2 captures personas, pain points, and measurable success criteria that inform architecture decisions and align with `docs/flutter_xaml_editor_spec.md`.

## 1. Workshop Cadence & Participants
- **Sessions**: Three 2-hour workshops + asynchronous follow-ups.
- **Participants**:
  - UX designers (2) focused on visual fidelity and collaboration.
  - Flutter engineers (3) responsible for MVVM, `xaml_editor`, and `dart2xaml`.
  - QA/automation engineer (1) ensuring testing and reliability.
  - Product manager + architect to capture decisions and blockers.

## 2. Personas & Goals
### 2.1 Designer Persona — *“Visual Systems Lead”*
- **Goals**: Quickly iterate on layouts, maintain brand consistency, collaborate with engineers.
- **Needs**: Responsive canvas, design tokens, real-time feedback, comment threads, animation previews.
- **Pain points**: Tooling drift between design and code; slow property editing; unclear validation errors.

### 2.2 Developer Persona — *“Flutter MVVM Engineer”*
- **Goals**: Ensure generated XAML/Dart stays readable, integrate with existing CI/CD, customize via plugins.
- **Needs**: Clear MVVM contracts, extensible `xaml_editor` APIs, CLI automation, bi-directional editing reliability.
- **Pain points**: Merge conflicts in generated code, lack of undo/redo clarity, limited debugging for bindings.

### 2.3 QA Persona — *“Automation Analyst”*
- **Goals**: Validate flows across devices, ensure accessibility and performance budgets.
- **Needs**: Deterministic previews, telemetry hooks, diff-friendly project files for regression tracking.
- **Pain points**: Flaky previews, missing telemetry, difficult golden test management.

## 3. Key Workshop Outcomes
1. **Workspace Layout Validation**
   - Confirmed tri-pane layout (toolbox, canvas, property/binding grid) with resizable docking and saved layouts (spec §5.1).
   - Designers requested floating property inspectors when working dual-monitor; backlog item recorded for Phase 5.
2. **Collaboration Priorities**
   - Live cursors/comments are must-have for beta; version history acceptable by Phase 8.
   - Node-level locking rather than whole-document locking to support parallel editing.
3. **Data & Logic Integration**
   - Developers want visual action editor to emit MVVM commands, not opaque scripts.
   - Sample data designer must support REST + Firebase early; GraphQL can follow later.
4. **Testing & Reliability**
   - QA requires golden tests for property editors and AST round-trip tests; align with spec §10.
   - Performance targets reaffirmed: canvas interactions <16 ms, undo/redo <20 ms (spec §10).
5. **Accessibility & Internationalization**
   - WCAG targets for canvas overlays and menus; localization hooks for property grid labels.

## 4. Success Metrics
| Metric | Target | Measurement |
| --- | --- | --- |
| Canvas interaction latency | <16 ms per frame | Profiling harness across reference projects. |
| Undo/redo response | <20 ms for 95th percentile | `xaml_editor` telemetry instrumentation. |
| Code/Text round-trip fidelity | 100% equivalence for supported widgets | Automated AST regression suite from spec §4.1. |
| Collaborative editing uptime | 99.5% during beta | Real-time telemetry + alerting. |
| Designer satisfaction | ≥4.5/5 survey score post-beta | Quarterly UX surveys. |

## 5. Action Items & Owners
- [ ] Define live cursor protocol leveraging `CommandService` streams — *Engineer Lead*.
- [ ] Prototype floating property grid docking behavior — *UX Lead*.
- [ ] Draft sample data designer spec covering REST + Firebase connectors — *Product Manager*.
- [ ] Set up telemetry schema capturing latency metrics — *QA/Infra Engineer*.
- [ ] Document localization guidelines for property grid components — *Technical Writer*.

## 6. Dependencies & Risks
- Need finalized plugin API (Phase 8.3) before exposing third-party property editors.
- Collaboration features depend on CRDT design (Phase 8.2); early prototype needed to de-risk node-level locking.
- Designer floating inspectors may require separate Flutter windows; ensure multi-window support is feasible.

## 7. Next Steps
1. Feed success metrics into Phase 1.3 non-functional requirement catalog.
2. Translate action items into backlog tickets and assign owners.
3. Schedule monthly check-ins with stakeholder group to validate progress against metrics.
