# Group Benefits Salesforce Migration Discovery Design

## Overview

This discovery plan is designed for a legacy-to-Salesforce Sales Cloud migration for Group Benefits. It is grounded in the kickoff deck's stated pain points, proposed phased onboarding approach, and target discovery deliverables.

The discovery should produce enough detail to support scope alignment, delivery estimation, release sequencing, and an implementation-ready backlog for an MVP centered on Sales Cloud for Group Benefits.

## Source Context

The kickoff deck indicates the following current-state themes:

- Opportunity, proposal, and client information is fragmented across GroupLinks, Excel, email, chat, calls, and other manual processes.
- Reporting requires manual manipulation in Excel and Power BI.
- Salesforce is intended to become the system of engagement for opportunity management, collaboration, risk profiling, reporting, and sponsor visibility.
- The proposed phased approach references selective migration from GroupLinks, Starbase, and AIM, plus future integration considerations.
- GroupLinks is expected to remain in use for some in-force sponsor management scenarios, which means coexistence and integration decisions are required.

## Discovery Objectives

- Define the target Sales Cloud scope for the first release.
- Baseline the current-state application, data, integration, and security landscape.
- Identify business and technical dependencies that affect MVP scope.
- Produce a prioritized release strategy and delivery plan.
- Convert discovery findings into an executable backlog.

## Proposed Discovery Workstreams

### 1. Architecture and Platform Strategy

Purpose:
Establish the target-state Salesforce architecture, application boundaries, and key dependencies across legacy systems and enterprise platforms.

Core topics:

- Target business capabilities for Sales Cloud MVP
- System-of-record versus system-of-engagement decisions
- Coexistence model with GroupLinks and any retained legacy platforms
- Salesforce org strategy and environment assumptions
- Customization versus configuration boundaries
- Reporting and analytics dependencies, including downstream consumers such as Manulytics
- Non-functional requirements, including auditability, scalability, and support model

Primary attendees:

- Enterprise architecture
- Salesforce architecture
- Integration architecture
- Business product owner
- Reporting or analytics leads

Target deliverables:

- Conceptual future-state architecture
- Key dependency register
- Solution boundary decisions
- Architecture risks and open questions log

### 2. Current-State Systems and Process Landscape

Purpose:
Understand how sellers, product teams, winning and retention teams, and operations currently execute the lifecycle across legacy tools and manual processes.

Core topics:

- Lead, account, contact, opportunity, proposal, renewal, and risk workflows
- Current handoffs across Distribution, Product, Winning and Retention, and Service teams
- Manual workarounds performed in Excel, email, chat, and Power BI
- Existing approvals, notifications, and governance checkpoints
- Pain points by segment: Corporate, Midmarket, and Small Business if applicable

Primary attendees:

- Business SMEs
- Operations leads
- Salesforce process analyst
- Product owner

Target deliverables:

- Current-state process inventory
- Swimlane-level journey summary
- Capability pain-point matrix
- Candidate MVP process scope

### 3. Data Model and Data Approach

Purpose:
Define the CRM data foundation, migration scope, and data governance needed to stand up Sales Cloud without reproducing legacy fragmentation.

Core topics:

- Canonical business entities: sponsors, contacts, policies, opportunities, products, proposals, activities, risk indicators, and notes
- Source systems for each entity and data ownership
- Data quality issues, duplicates, enrichment gaps, and archival rules
- Historical data needs versus day-one minimum viable migration
- Reference data, code sets, and classification needs
- Data retention, privacy, and sensitivity considerations

Primary attendees:

- Data architect
- Salesforce architect
- Source system SMEs
- Data governance or compliance leads
- Business SMEs who own critical data definitions

Target deliverables:

- Target data model outline
- Data inventory and classification
- Migration scope by object and source
- Data cleansing and enrichment responsibilities
- Data conversion assumptions and risks

### 4. Integration Inventory and Interface Strategy

Purpose:
Identify all inbound and outbound interfaces required for MVP and later phases, including whether each should be migrated, deferred, or replaced.

Core topics:

- Source and destination systems, including GroupLinks, Starbase, AIM, analytics/reporting platforms, and any proposal or marketing tools mentioned in the deck
- Event timing and frequency needs: real-time, near-real-time, batch
- Data contracts and ownership
- API, file, middleware, and manual integration patterns currently in use
- Reconciliation, monitoring, error handling, and support ownership
- Dependencies on enterprise integration tooling

Primary attendees:

- Integration architect
- Legacy system owners
- Salesforce architect
- Middleware or platform engineering
- Reporting and analytics stakeholders

Target deliverables:

- Integration inventory
- Interface prioritization matrix
- MVP integration strategy
- Interface risk and dependency log

### 5. Security, Access, and Operating Model

Purpose:
Define who needs access to what, how visibility should work, and which governance constraints must be designed into the solution.

Core topics:

- User groups and personas across Distribution, Product, Winning and Retention, Service, Operations, and leadership
- Role hierarchy, territory or team-based access, and record sharing patterns
- Sensitive data handling and segmentation constraints
- Approval authority model
- Audit and compliance expectations
- Support model, admin ownership, and release governance

Primary attendees:

- Security architect
- Salesforce architect
- Product owner
- Compliance or risk stakeholders
- Business operations leads

Target deliverables:

- User access model
- Persona-to-capability matrix
- Security assumptions and constraints log
- Operating model summary

### 6. Release Strategy and Environment Planning

Purpose:
Translate discovery findings into phased delivery, environment readiness, and deployment planning.

Core topics:

- MVP scope boundaries and deferral decisions
- Phase 1, Phase 2, and Phase 3 sequencing from the deck
- Environment strategy for development, testing, UAT, training, and production
- Release governance, cutover expectations, and dependency timing
- Definition of done for discovery versus build readiness
- Test strategy assumptions for functional, integration, and data migration validation

Primary attendees:

- Delivery lead
- Salesforce architect
- DevOps or platform owner
- Product owner
- Business leads for release readiness

Target deliverables:

- Release strategy
- Environment and deployment plan
- Discovery-to-delivery entry criteria
- High-level migration timeline assumptions

### 7. Backlog and Build Readiness

Purpose:
Break the target solution into implementation-ready epics, features, dependencies, and decision points.

Core topics:

- MVP functional slices
- Technical enablers and spikes
- Data migration work packages
- Integration work packages
- Security and reporting work packages
- Dependency sequencing and acceptance criteria framing

Primary attendees:

- Salesforce architect
- Delivery lead
- Product owner
- Analysts
- Engineering leads

Target deliverables:

- Prioritized backlog
- Implementation plan
- Dependency-aware work sequencing
- Initial sizing assumptions and delivery risks

## Recommended Session Structure

### Week 0: Mobilization

- Confirm discovery scope, stakeholders, working norms, and source document inventory.
- Finalize the discovery calendar and deliverable definitions.

### Week 1: Current State

- Architecture overview session
- Business process and pain-point walkthroughs
- Source system inventory session

### Week 2: Data and Integration Deep Dives

- Data model and migration workshop
- Integration inventory and interface strategy workshop
- Analytics and reporting dependency workshop

### Week 3: Security and MVP Design

- User access and operating model workshop
- Future-state solution design workshop
- MVP scope and release decision session

### Week 4: Readout and Build Readiness

- Backlog shaping workshop
- Delivery planning workshop
- Final readout with decision log, risks, and next-step approvals

## Session-by-Session Output Expectations

- Every session should end with explicit decisions, assumptions, open questions, owners, and due dates.
- Every workstream should maintain a RAID-style log for risks, assumptions, issues, and dependencies.
- Discovery outputs should be versioned and reviewed iteratively, not assembled only at the end.

## Draft Deliverables Package

- Architecture
- Key dependencies register
- Data model outline
- User access model
- Release strategy
- Data approach
- Data inventory and classification
- Integration inventory
- Environment and deployment plan
- Prioritized backlog
- Implementation plan

## Suggested Acceptance Criteria for Discovery Completion

- Leadership agrees on MVP scope and major deferrals.
- Each in-scope legacy system has a documented disposition: migrate, integrate, coexist, or retire.
- Core business entities have agreed target ownership and migration approach.
- Required user personas and visibility rules are documented.
- Environment, release, and dependency assumptions are sufficiently defined to start implementation planning.
- Backlog is detailed enough to support estimation and sequencing.

## Open Questions

- Which exact legacy platforms beyond GroupLinks, Starbase, and AIM remain in scope after stakeholder confirmation?
- Is proposal management in scope for discovery or intentionally deferred to a later phase?
- Will reporting remain split between Salesforce reporting and external analytics platforms?
- What level of historical sponsor, policy, and opportunity data is required at cutover?
- Which enterprise security or compliance policies materially constrain the access model?