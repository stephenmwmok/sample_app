# Group Benefits Discovery Deliverable Templates

Use these templates to standardize outputs from all discovery sessions.

## 1) Architecture

### Purpose

Define the conceptual Salesforce target architecture and major cross-system dependencies.

### Template

#### Scope
- In-scope business capabilities:
- Out-of-scope capabilities:

#### Current State Summary
- Applications and platforms:
- Known constraints:

#### Future State Concept
- Salesforce role in landscape:
- Coexistence boundaries:
- System of record decisions:

#### Key Architecture Decisions
- Decision:
- Rationale:
- Implication:

#### Non-Functional Requirements
- Scalability:
- Reliability:
- Audit and observability:

#### Risks and Open Questions
- Risk:
- Mitigation:
- Owner:

#### Sign-off
- Reviewer:
- Date:
- Status:


## 2) Key Dependencies Register

### Purpose

Track dependencies impacting MVP scope and release timing.

### Template

| ID | Dependency | Type | Impacts | Owner | Needed By | Status | Mitigation |
|----|------------|------|---------|-------|-----------|--------|------------|
| DEP-001 |  | System |  |  |  | Open |  |


## 3) Data Model

### Purpose

Define target CRM entities, relationships, and ownership.

### Template

#### Entity Catalog
| Entity | Salesforce Object | Source System(s) | Master Owner | Notes |
|--------|-------------------|------------------|--------------|-------|
| Sponsor | Account |  |  |  |

#### Relationship Rules
- Parent-child rules:
- Cardinality considerations:
- Key lookup constraints:

#### Data Quality Considerations
- Duplicate risks:
- Mandatory field gaps:
- Standardization needs:

#### Decisions and Assumptions
- Decision:
- Assumption:


## 4) User Access Model

### Purpose

Define persona-based access, sharing, and approval boundaries.

### Template

#### Personas
| Persona | Team | Core Activities | Data Sensitivity | Notes |
|---------|------|-----------------|------------------|-------|
| Account Executive | Distribution |  |  |  |

#### Access Matrix
| Persona | Object | Read | Create | Edit | Delete | Special Constraints |
|---------|--------|------|--------|------|--------|---------------------|
|  | Opportunity | Y | Y | Y | N |  |

#### Sharing Model
- Role hierarchy assumptions:
- Team-based sharing assumptions:
- Exception rules:

#### Approval Authorities
- Approval type:
- Approver role:
- Trigger condition:


## 5) Release Strategy

### Purpose

Define MVP and subsequent wave sequencing.

### Template

#### Wave Plan
| Wave | Scope Summary | Entry Criteria | Exit Criteria | Dependencies |
|------|---------------|----------------|---------------|--------------|
| MVP |  |  |  |  |

#### Scope Decisions
- Included in MVP:
- Deferred to later wave:
- Removed from plan:

#### Risk-Adjusted Sequencing Notes
- Constraint:
- Impact:
- Decision:


## 6) Data Approach

### Purpose

Define how data will be prepared, transformed, validated, and loaded.

### Template

#### Migration Principles
- Minimum viable history:
- Data quality threshold:
- Validation approach:

#### Migration Strategy by Domain
| Domain | Source | Migration Type | Transform Needed | Validation Method |
|--------|--------|----------------|------------------|-------------------|
| Opportunities |  |  |  |  |

#### Responsibilities
- Business data cleansing owner:
- Technical load owner:
- Sign-off owner:


## 7) Data Inventory and Classification

### Purpose

Identify in-scope data sets, sensitivity, and migration disposition.

### Template

| Dataset | Source System | Business Owner | Sensitivity | Retention Need | MVP Disposition |
|---------|---------------|----------------|-------------|----------------|-----------------|
|  |  |  |  |  | Migrate / Integrate / Archive / Defer |


## 8) Integration Inventory

### Purpose

Document all interfaces needed for MVP and later phases.

### Template

| Interface | Direction | Source | Target | Pattern | Frequency | Criticality | Owner | MVP? |
|-----------|-----------|--------|--------|---------|-----------|-------------|-------|------|
|  | Inbound |  | Salesforce | API / Batch / File |  | High/Med/Low |  | Y/N |

#### Operational Considerations
- Monitoring approach:
- Error handling:
- Reconciliation method:


## 9) Environment and Deployment Plan

### Purpose

Define environment model and release mechanics needed for build execution.

### Template

#### Environment Model
| Environment | Purpose | Data Strategy | Access Model | Refresh Cadence |
|-------------|---------|---------------|--------------|-----------------|
| Dev |  |  |  |  |

#### Deployment Workflow
- Source control model:
- CI and validation assumptions:
- Promotion gates:

#### Cutover and Rollback Assumptions
- Cutover window assumptions:
- Rollback triggers:
- Communications model:


## 10) Prioritized Backlog

### Purpose

Translate discovery into actionable implementation work.

### Template

| Priority | Epic | Feature | Description | Dependencies | Acceptance Notes | Owner |
|----------|------|---------|-------------|--------------|------------------|-------|
| P1 |  |  |  |  |  |  |


## 11) Implementation Plan

### Purpose

Provide delivery sequencing, assumptions, and readiness checkpoints.

### Template

#### Plan Summary
- Objective:
- Delivery approach:
- Timeline assumptions:

#### Milestones
| Milestone | Target Date | Preconditions | Owner | Status |
|-----------|-------------|---------------|-------|--------|
| Discovery sign-off |  |  |  |  |

#### RAID Log
| Type | Description | Impact | Owner | Mitigation | Status |
|------|-------------|--------|-------|------------|--------|
| Risk |  |  |  |  | Open |

#### Readiness Checklist
- Scope signed off
- Dependencies baselined
- Environment assumptions approved
- Data migration approach approved
- Integration priorities confirmed


## Session-to-Deliverable Mapping

| Session | Primary Deliverable(s) |
|---------|------------------------|
| Architecture Baseline | Architecture, Key Dependencies Register |
| Data Workshops | Data Model, Data Approach, Data Inventory and Classification |
| Integration Workshops | Integration Inventory |
| Security Workshops | User Access Model |
| Release Planning | Release Strategy, Environment and Deployment Plan |
| Backlog Shaping | Prioritized Backlog, Implementation Plan |
