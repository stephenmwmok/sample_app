# Technical Design - Org Architecture Overview

## Objective
Provide a mid-level target-state architecture overview of the org represented by this repository, focused on Account experience composition and custom UI extension points.

## Design Decisions
- Use a layered architecture model to separate Experience, Custom Presentation, Data/Platform, and Delivery concerns.
- Ground the diagram in existing metadata from this repo (FlexiPages, LWC bundle, and package manifests).
- Show current-state behavior (mock client-side board) and target-state direction (server-backed data services).
- Deliver both narrative and topology in one artifact through styled HTML + Mermaid.

## Source Metadata Anchors
- force-app/main/default/flexipages/SDO_Account_Default.flexipage-meta.xml
- force-app/main/default/flexipages/SDO_Experience_ChannelSalesAccount.flexipage-meta.xml
- force-app/main/default/flexipages/SDO_HVS_Account.flexipage-meta.xml
- force-app/main/default/flexipages/SDO_Sales_Account_Partner_Account.flexipage-meta.xml
- force-app/main/default/flexipages/SDO_SCOM_Account_Record_Page.flexipage-meta.xml
- force-app/main/default/lwc/opportunityStageBoard/opportunityStageBoard.js
- force-app/main/default/lwc/opportunityStageBoard/opportunityStageBoard.html
- force-app/main/default/lwc/opportunityStageBoard/opportunityStageBoard.js-meta.xml
- manifest/package.xml
- manifest/ag-1-package.xml

## Architecture Diagram

```mermaid
flowchart TB
    subgraph EXP[Experience Layer]
      A1[Account Record Page\nSDO_Account_Default]
      A2[Main Tabset\nSales Service Commerce]
      A3[Sidebar Tabset\nActivity Feed Einstein Maps]
    end

    subgraph CUST[Custom Presentation Layer]
      B1[opportunityStageBoard LWC]
      B2[Drag and Drop Stage Board]
      B3[Toast Feedback]
    end

    subgraph DATA[Data and Platform Layer]
      C1[Account Record Context]
      C2[Related Lists\nOpportunities Cases Orders]
      C3[Target State\nApex or UI API Data Service]
    end

    subgraph DEV[Delivery Layer]
      D1[sfdx-project source structure]
      D2[manifest/package.xml]
      D3[manifest/ag-1-package.xml]
    end

    A1 --> A2
    A1 --> A3
    A2 --> B1
    B1 --> B2
    B2 --> B3
    A1 --> C1
    A2 --> C2
    B1 -. replace mock data with .-> C3
    D1 --> D2
    D1 --> D3
    D2 -. deploys .-> A1
    D2 -. deploys .-> B1
```

## Implementation Notes
- No deployable metadata changes were required for this architecture deliverable.
- The architecture overview is published as specs/org-architecture/org-architecture-diagram.html.
