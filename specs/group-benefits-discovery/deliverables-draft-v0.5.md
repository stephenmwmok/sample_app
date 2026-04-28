# Group Benefits Discovery Deliverables Draft v0.5

This draft pre-populates the discovery deliverables from the kickoff deck and should be validated in workshops.

## 1) Architecture

### Scope
- In-scope business capabilities: Account and Contact Management, Opportunity and Activity Management, reporting and dashboard enablement, visibility and collaboration across Distribution, Product, and Winning and Retention.
- Out-of-scope capabilities (initial): enterprise-wide marketing orchestration, full proposal platform replacement, and non-prioritized phase 2 to phase 3 enhancements unless explicitly pulled in.

### Current State Summary
- Applications and platforms: GroupLinks, Starbase, AIM, Excel, email and chat workflows, Power BI for reporting manipulation, existing Salesforce usage in parts of Small and Midmarket service workflows.
- Known constraints: fragmented data ownership, duplicated manual data entry, poor shared pipeline visibility, and historically blocked migration conversations due to data integration and migration complexity.

### Future State Concept
- Salesforce role in landscape: primary system of engagement for Group Benefits sales lifecycle and product collaboration.
- Coexistence boundaries: GroupLinks likely remains in use for in-force sponsor management in early phases.
- System of record decisions:
  - Opportunity pipeline: Salesforce target owner.
  - Sponsor and contact relationship management: Salesforce target owner with legacy coexistence during migration.
  - In-force sponsor servicing details: expected to remain partially in GroupLinks in initial phases.

### Key Architecture Decisions (Draft)
- Decision: Use phased onboarding by segment (Corporate, Midmarket, Small Business).
- Rationale: aligns with deck assumptions and reduces migration risk.
- Implication: release and backlog must segment capabilities and dependencies by wave.

- Decision: Prioritize core CRM standardization before broader enhancement backlog.
- Rationale: immediate value from visibility, collaboration, and task automation.
- Implication: advanced capabilities are deferred and tracked as post-MVP backlog.

### Non-Functional Requirements (Draft)
- Scalability: support all Group Benefits teams over phased rollout.
- Reliability: pipeline and client data must be available for pre-meeting triage and leadership reporting.
- Audit and observability: decision, approval, and integration outcomes need traceability.

### Risks and Open Questions
- Risk: unresolved system-of-record boundaries may drive scope creep.
- Mitigation: architecture decision log with explicit ownership and due dates.
- Owner: Enterprise and Salesforce architecture leads.


## 2) Key Dependencies Register

| ID | Dependency | Type | Impacts | Owner | Needed By | Status | Mitigation |
|----|------------|------|---------|-------|-----------|--------|------------|
| DEP-001 | Product owner availability at high allocation | People | Decision velocity and workshop throughput | Business sponsor | Mobilization complete | Open | Confirm named owner and backup delegate |
| DEP-002 | Source data extraction from GroupLinks | Data | Data profiling and migration planning | Legacy system owner | Week 2 | Open | Time-box extraction and profile sample datasets early |
| DEP-003 | Starbase and AIM field mapping clarity | Data | Target data model and migration scope | Data lead | Week 2 | Open | Run focused mapping workshop |
| DEP-004 | Integration pattern decision for GroupLinks coexistence | Integration | MVP scope, release sequencing | Integration architect | Week 3 | Open | Define MVP interface matrix and defer low-value interfaces |
| DEP-005 | Reporting dependency with analytics teams | Reporting | Dashboard strategy and KPI definitions | Analytics lead | Week 1 | Open | Align KPI ownership and data source by metric |
| DEP-006 | Security and compliance constraints for sponsor data | Security | Access model and sharing design | Security lead | Week 3 | Open | Run dedicated access and compliance session |


## 3) Data Model

### Entity Catalog (Draft)
| Entity | Salesforce Object | Source System(s) | Master Owner | Notes |
|--------|-------------------|------------------|--------------|-------|
| Sponsor | Account | GroupLinks, Starbase, AIM | Business data owner (TBD) | Requires survivorship and duplicate rules |
| Sponsor Contact | Contact | GroupLinks, Starbase, AIM | Business data owner (TBD) | Relationship hierarchy to be validated |
| Opportunity | Opportunity | Excel, legacy trackers | Sales operations lead | Stage model and velocity metrics needed |
| Activities | Task, Event | Email and manual notes | Distribution teams | Automation opportunities identified |
| Product Exposure | Custom object (TBD) | Legacy and manual files | Product team | Needed for cross-sell and upsell visibility |
| Risk Profile | Custom object or Account extension (TBD) | Service history and manual indicators | Winning and Retention lead | Time-series history requirement noted |

### Relationship Rules (Draft)
- One sponsor can have multiple contacts and opportunities.
- Opportunity should map to sponsor, key contacts, and relevant product interests.
- Risk profile may need historical snapshots rather than current-state overwrite.

### Data Quality Considerations
- High duplicate risk for sponsors and contacts.
- Inconsistent opportunity stage semantics across manual trackers.
- Missing standardized values for reason won and reason lost.

### Decisions and Assumptions
- Assumption: business team performs cleansing and enrichment with implementation support templates.
- Assumption: only selected historical data migrates in MVP.


## 4) User Access Model

### Personas (Draft)
| Persona | Team | Core Activities | Data Sensitivity | Notes |
|---------|------|-----------------|------------------|-------|
| Account Executive | Distribution | Manage opportunities, activities, sponsor engagement | High | Primary user group for MVP |
| Product Manager | Product | Review pipeline and product deployment | Medium to High | Requires visibility to distribution pipeline |
| Winning and Retention Specialist | Winning and Retention | Track risk indicators and intervention actions | High | Needs risk and service context |
| Service Team User | Service | Contribute service issue context | Medium to High | Visibility requirements vary by segment |
| Leadership | Sales and business leadership | Forecasting, dashboards, coaching | Aggregated high | Read-heavy with selective approve actions |

### Access Matrix (Draft)
| Persona | Object | Read | Create | Edit | Delete | Special Constraints |
|---------|--------|------|--------|------|--------|---------------------|
| Account Executive | Account | Y | Y | Y | N | Segment-based visibility rules |
| Account Executive | Opportunity | Y | Y | Y | N | Ownership and team-sharing model |
| Product Manager | Opportunity | Y | N | Limited | N | Product-relevant field edits only |
| Winning and Retention Specialist | Risk Profile | Y | Y | Y | N | Restricted to assigned sponsor portfolio |
| Leadership | Dashboards and Reports | Y | N | N | N | Broad read across business units |

### Sharing Model (Draft)
- Baseline role hierarchy by team and management chain.
- Team-based sharing for cross-functional pursuit collaboration.
- Exception rules for sensitive sponsors and restricted data.

### Approval Authorities (Draft)
- Large deal escalation approvals: leadership approver group.
- Exception handling approvals: operations and leadership depending on process.


## 5) Release Strategy

### Wave Plan (Draft)
| Wave | Scope Summary | Entry Criteria | Exit Criteria | Dependencies |
|------|---------------|----------------|---------------|--------------|
| MVP (Phase 1) | Core CRM for target distribution segment, account and contact management, opportunity and activity management, dashboards, select migration and automation | Discovery sign-off, prioritized backlog, architecture and data approach approval | Users can run end-to-end pipeline and reporting in Salesforce for in-scope segment | Data extracts, access model, critical integrations |
| Phase 2 | Midmarket expansion, service visibility enhancements, prioritized MVP enhancements | MVP stabilization and adoption targets | Phase 2 user groups active with agreed KPI tracking | GroupLinks integration strategy, training readiness |
| Phase 3 | Small business rollout and broader integrations and enhancements | Phase 2 completion and dependency closure | Enterprise rollout baseline complete | External integration and roadmap funding |

### Scope Decisions (Draft)
- Included in MVP: standardized opportunity lifecycle, collaboration visibility, reporting foundations, selective migration.
- Deferred to later waves: broad proposal platform replacement, advanced marketing and AI-enabled workflows unless explicitly approved.
- Removed from current plan: none yet.

### Risk-Adjusted Sequencing Notes
- Constraint: historical migration complexity.
- Impact: schedule risk and data quality rework.
- Decision: selective migration with clear object-level disposition.


## 6) Data Approach

### Migration Principles
- Minimum viable history to support active pipeline, renewal, and key sponsor context.
- Quality threshold set by mandatory fields, deduplication criteria, and key business validations.
- Validation approach combines automated data checks and SME sign-off on sampled records.

### Migration Strategy by Domain (Draft)
| Domain | Source | Migration Type | Transform Needed | Validation Method |
|--------|--------|----------------|------------------|-------------------|
| Sponsors | GroupLinks, Starbase | Initial load plus incremental updates (if needed) | Deduplicate and standardize identifiers | Reconcile counts and sampled sponsor validation |
| Contacts | GroupLinks, AIM | Initial load | Normalize contact fields and role mappings | Contact sample review by segment owners |
| Opportunities | Excel and legacy trackers | Selective historical plus active pipeline | Stage mapping and owner normalization | Pipeline parity checks with business owners |
| Activities | Email and manual logs | Selective | Date and interaction type normalization | Spot checks for key accounts |

### Responsibilities (Draft)
- Business data cleansing owner: Group Benefits data SMEs.
- Technical load owner: delivery team data engineering stream.
- Sign-off owner: product owner with process SMEs.


## 7) Data Inventory and Classification

| Dataset | Source System | Business Owner | Sensitivity | Retention Need | MVP Disposition |
|---------|---------------|----------------|-------------|----------------|-----------------|
| Sponsor master data | GroupLinks | Distribution leadership | High | Long-term | Migrate |
| Contact data | GroupLinks, AIM | Distribution leadership | High | Long-term | Migrate |
| Active opportunities | Excel trackers | Sales operations | High | Medium to long-term | Migrate |
| Closed opportunity history | Excel trackers, legacy records | Sales operations | Medium | Variable | Defer (except strategic subset) |
| Product deployment indicators | Starbase and manual files | Product team | Medium | Medium | Integrate or selective migrate |
| Service issue summaries | Service tools (TBD) | Service lead | High | Medium | Integrate (MVP subset) |


## 8) Integration Inventory

| Interface | Direction | Source | Target | Pattern | Frequency | Criticality | Owner | MVP? |
|-----------|-----------|--------|--------|---------|-----------|-------------|-------|------|
| Sponsor data feed | Inbound | GroupLinks | Salesforce | Batch or API (TBD) | Daily (TBD) | High | Integration lead | Y |
| Product and policy context feed | Inbound | Starbase and AIM | Salesforce | Batch (TBD) | Daily or weekly (TBD) | Medium | Integration lead | Y |
| Salesforce reporting export | Outbound | Salesforce | Analytics platform (Manulytics and BI) | Data extract or API (TBD) | Daily | High | Analytics lead | Y |
| Service context sync | Inbound and outbound | Service system (TBD) | Salesforce | API or scheduled batch (TBD) | Near real-time preferred | Medium | Service integration owner | N (candidate for phase 2) |

### Operational Considerations (Draft)
- Monitoring approach: centralized interface health dashboard with ownership rotation.
- Error handling: retry policy, dead-letter handling, and weekly reconciliation reporting.
- Reconciliation method: record count and key-field parity checks per interface.


## 9) Environment and Deployment Plan

### Environment Model (Draft)
| Environment | Purpose | Data Strategy | Access Model | Refresh Cadence |
|-------------|---------|---------------|--------------|-----------------|
| Dev | Build and unit verification | Synthetic and masked samples | Delivery team only | On demand |
| SIT | End-to-end integration and system testing | Representative masked subset | Delivery plus technical SMEs | Sprint-based |
| UAT | Business validation and training rehearsal | Curated business-representative data | Business SMEs and leads | Per release cycle |
| Prod | Live operations | Full production data | Role and sharing controlled | N/A |

### Deployment Workflow (Draft)
- Source control model: branch-based with controlled promotion path.
- CI and validation assumptions: metadata validation and regression checks per promotion.
- Promotion gates: architecture sign-off, data validation, integration checks, and UAT approval.

### Cutover and Rollback Assumptions (Draft)
- Cutover window assumptions: weekend or low-volume business window.
- Rollback triggers: critical data corruption risk, integration failure, or severe access defects.
- Communications model: command center updates with business and technical stakeholders.


## 10) Prioritized Backlog (Draft)

| Priority | Epic | Feature | Description | Dependencies | Acceptance Notes | Owner |
|----------|------|---------|-------------|--------------|------------------|-------|
| P1 | Core CRM Foundation | Account and Contact baseline | Establish sponsor and contact model, page layouts, governance fields | Data model decisions, access model | Users can create, find, and maintain sponsor and contact records reliably | Salesforce build lead |
| P1 | Pipeline Management | Opportunity lifecycle standardization | Implement stage model, activity tracking, and required fields | Process mapping, reporting needs | Pipeline stages and velocity visible and consistent | Sales process lead |
| P1 | Reporting | Leadership dashboards | Build essential dashboards and reports for pipeline and risk insights | KPI alignment, data availability | Leadership can self-serve core operational reporting | Analytics lead |
| P1 | Data Migration | Selective migration | Migrate agreed sponsor, contact, and active opportunity data | Source extracts, cleansing complete | Data migration validation thresholds met | Data lead |
| P1 | Integrations | MVP data interfaces | Enable critical inbound and outbound interfaces for MVP | Integration inventory and pattern decisions | Interface SLAs and reconciliation checks in place | Integration lead |
| P2 | Collaboration and Automation | Approvals and notifications | Add prioritized automation for tasking and escalation | Security model and process approvals | Alerts and approvals reduce manual coordination overhead | Product owner |
| P2 | Risk and Retention | Risk profiling enhancements | Add risk indicators and historical tracking model | Data model extension decisions | Risk trend visibility available for targeted accounts | Winning and Retention lead |


## 11) Implementation Plan

### Plan Summary
- Objective: launch a phased Sales Cloud modernization with minimal disruption and clear business value.
- Delivery approach: phase-based, dependency-aware implementation beginning with core CRM and pipeline visibility.
- Timeline assumptions: discovery complete, MVP build and validation planned as next phase.

### Milestones (Draft)
| Milestone | Target Date | Preconditions | Owner | Status |
|-----------|-------------|---------------|-------|--------|
| Discovery sign-off | TBD | Deliverables accepted by leadership | Product owner | Open |
| MVP scope freeze | TBD | Backlog prioritized and dependencies agreed | Delivery lead | Open |
| Build start | TBD | Environment readiness and team staffing confirmed | Engineering lead | Open |
| SIT complete | TBD | MVP build and integration test pass criteria met | QA and engineering leads | Open |
| UAT sign-off | TBD | Business validation complete | Business sponsor | Open |

### RAID Log (Initial)
| Type | Description | Impact | Owner | Mitigation | Status |
|------|-------------|--------|-------|------------|--------|
| Risk | Data quality and dedupe effort underestimated | High | Data lead | Run early profiling and enforce cleansing gates | Open |
| Risk | Coexistence complexity with GroupLinks | High | Architecture lead | Define strict boundary decisions by week 3 | Open |
| Assumption | Product owner capacity remains high through discovery and build planning | High | Sponsor | Confirm coverage and delegate model | Open |
| Issue | Full legacy system inventory not yet confirmed beyond named systems | Medium | Discovery lead | Validate inventory in mobilization | Open |
| Dependency | Security policy decisions needed before access finalization | High | Security lead | Schedule dedicated security workshop | Open |

### Readiness Checklist (Draft)
- Scope signed off: No
- Dependencies baselined: In progress
- Environment assumptions approved: No
- Data migration approach approved: In progress
- Integration priorities confirmed: In progress


## Validation Notes for Workshop Teams

- All TBD fields should be resolved during discovery workshops.
- Any scope changes should be reflected in architecture, dependencies, release strategy, and backlog together.
- Decision logs should include owner and date for every accepted assumption.