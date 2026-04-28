# Org Architecture Overview Design

## Context
- Goal: Produce a target-state system architecture overview for this Salesforce org repository.
- Audience: Developers and architects.
- Output: Both a styled HTML overview and an embedded Mermaid architecture diagram.
- Depth: Mid-level technical view.

## Requirements Summary
- Document architecture grounded in metadata currently present in this workspace.
- Show relationships among Salesforce UI layer, custom UI layer, and data interactions.
- Include major page-composition components visible in Account record experience.
- Provide a future-friendly target-state perspective, not only current implementation details.

## Backlog

### Features to Implement
Create an architecture artifact that explains the current Account experience composition and a target-state pathway for evolving from mock UI behavior toward production-grade data integration.

### Technical Notes
- Current custom functionality is centered on the opportunityStageBoard LWC embedded in the Account record page.
- Current LWC behavior is mock-data driven and client-side only.
- Account page metadata shows a tabbed, multi-domain layout with standard platform components.
- Diagram should separate present-state components from target-state extension points.

### Metadata to Create/Modify and Order
1. Specs Documentation
   - specs/org-architecture/org-architecture-diagram.html
2. No Salesforce metadata deployment changes required for this deliverable.

### Steps to Implement Features
- [ ] Step 1: Inventory and classify existing metadata into architecture layers.
- [ ] Step 2: Define target-state component boundaries and data-flow narrative.
- [ ] Step 3: Build a self-contained HTML architecture overview with visual hierarchy.
- [ ] Step 4: Add Mermaid topology diagram for component relationships and flow.
- [ ] Step 5: Validate readability on desktop and mobile and open in browser.

## Metadata Ownership Matrix
- Main agent: specs/org-architecture/design.md
- Main agent: specs/org-architecture/org-architecture-diagram.html

## Dependency Order
1. Analyze source metadata and manifest scope.
2. Finalize architecture framing and relationship map.
3. Generate visual artifact.

## Proposed Architecture Scope

### Layer 1: Experience Layer
- Account Record Page (SDO_Account_Default FlexiPage)
- Tabsets for business domains (Sales, Service, Commerce, etc.)
- Standard Lightning components (detail panel, related lists, activity/feed)

### Layer 2: Custom Presentation Layer
- opportunityStageBoard LWC (record/app/home targets)
- Drag-and-drop board interaction for Opportunity stage visualization
- Toast-driven interaction feedback

### Layer 3: Data and Platform Services Layer
- Account context from record page host
- Opportunity and related object surfaces currently represented in page related lists
- Target-state extension point: replace mock data with server-backed retrieval and persistence

### Layer 4: Delivery and Packaging Layer
- package.xml and ag-1-package.xml manifest boundaries
- Source-driven metadata lifecycle in SFDX project structure

## Open Questions Resolved
- Jira creation: skipped per user request.
- Branch creation: skipped per user request.

## Ready-to-Build Decision
- If approved, Phase 4 will generate:
  - specs/org-architecture/org-architecture-diagram.html
  - Mermaid architecture diagram embedded in the HTML artifact