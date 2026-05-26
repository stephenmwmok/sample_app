# Dynamic Reporting Framework — Technical Design

**Branch:** `feature/dynamic-reporting-framework`
**Manifest:** [manifest/dynamic-reporting-framework-package.xml](manifest/dynamic-reporting-framework-package.xml)
**Backlog:** [specs/dynamic-reporting-framework/backlog.md](specs/dynamic-reporting-framework/backlog.md)

## What was built

A config-driven reporting framework that lets admins author multi-source reports — including AI-generated SOQL via Prompt Builder — and renders them in a single reusable LWC. The framework auto-routes between Apex-side and browser-side join based on row volume to defend Apex heap limits.

## Architecture

```mermaid
flowchart TB
    subgraph Config["Configuration Layer (Custom Objects)"]
        RD[Report_Definition__c]
        RS[Report_Source__c]
        RJ[Report_Join__c]
        RF[Report_Filter__c]
        RC[Report_Chart_Config__c]
        RD --> RS
        RD --> RJ
        RD --> RF
        RD --> RC
        RJ -.->|Left/Right Lookup| RS
        RF -.->|Source Lookup| RS
    end

    subgraph Admin["Admin Experience"]
        BUILDER[reportDefinitionBuilder LWC]
        PB[Prompt Builder<br/>Generate_Report_SOQL]
        BUILDER -->|generateSOQL| PSG[PromptSOQLGenerator.cls]
        PSG -->|invokes| PB
        PSG -->|validates| SV[SecureSOQLValidator.cls]
    end

    subgraph User["Runtime Experience"]
        DR[dynamicReport LWC]
        CJ[Chart.js Static Resource]
        DR -->|loadScript| CJ
    end

    subgraph Apex["Server Layer"]
        DRC[DynamicReportController.cls]
        DRC -->|validate + FLS| SV
        DRC -->|getDefinition| RD
        DRC -->|probeAllSources<br/>COUNT probe| SV
        DRC -->|executeServerSide<br/>Map join + aggregate| SV
        DRC -->|fetchClientChunk<br/>keyset pagination| SV
    end

    BUILDER --> DRC
    DR --> DRC
    BUILDER -.->|placed on| RD
```

## Smart routing logic

| Condition | Recommended Mode | Path |
|-----------|------------------|------|
| `Execution_Mode__c = Server` | Server | `executeServerSide` Apex |
| `Execution_Mode__c = Client` | Client | parallel `fetchClientChunk` + JS join |
| `Auto`, composite ≤ `Row_Threshold_Server__c` (default 2000) | Server | `executeServerSide` |
| `Auto`, composite > server threshold and ≤ `Row_Threshold_Reject__c` (default 50000) | Client | parallel `fetchClientChunk` + JS join |
| `Auto`, composite > reject threshold | **Reject** | UX prompts user to refine filters |

Probe is performed on every render via cached `@AuraEnabled(cacheable=true) probeAllSources`, which runs `SELECT COUNT()` per source.

## Heap defense

`SecureSOQLValidator.assertHeapHeadroom(rowCount, fieldCount)` checks current `Limits.getHeapSize()` against a 4 MB sync / 8 MB async budget. Throws before query execution if the estimate exceeds budget — Apex falls through to recommend client-side mode.

## Pagination strategy

`fetchClientChunk` uses **keyset pagination** (`WHERE Id > :afterId ORDER BY Id ASC LIMIT :n`), not `OFFSET` (which is capped at 2000 in SOQL). Default chunk size is 2000 rows. The LWC pulls chunks sequentially per source and joins in JS using a `Map`-indexed lookup (O(n+m)).

## Security posture

- All Apex classes use `with sharing`
- All SOQL goes through `SecureSOQLValidator.validate()` — rejects multi-statement, non-SELECT, banned DML/DDL keywords
- All record results go through `Security.stripInaccessible(AccessType.READABLE)` for FLS
- Dynamic SOQL queries use `WITH USER_MODE` and `Database.queryWithBinds(..., AccessLevel.USER_MODE)`
- Bound variables only — no string concatenation of user input into SOQL

## Components delivered

### Custom Objects (5)
- `Report_Definition__c` — top-level config (chart type, execution mode, thresholds)
- `Report_Source__c` (master-detail) — SOQL or Prompt-generated source query
- `Report_Join__c` (master-detail) — left/right source + key fields + join type
- `Report_Filter__c` (master-detail) — user-editable filters
- `Report_Chart_Config__c` (master-detail) — dimension/measure/aggregation

### Apex (3 classes + 3 test classes)
- `SecureSOQLValidator` — validation, COUNT probe, heap estimate, FLS strip
- `DynamicReportController` — `getDefinition`, `probeAllSources`, `executeServerSide`, `fetchClientChunk`
- `PromptSOQLGenerator` — Prompt Builder wrapper with deterministic stub fallback for tests/dev

### LWC (2)
- `dynamicReport` — runtime component, exposed on App/Record/Home/Community pages, includes CSV + PNG export
- `reportDefinitionBuilder` — admin tool placed on `Report_Definition__c` record page (AI SOQL generation + probe)

### Static Resource
- `ChartJs` — **placeholder** — replace contents with real Chart.js v4 UMD bundle from cdnjs (instructions in the file header)

### Permission Sets
- `Dynamic_Reporting_Admin` — full CRUD on all 5 objects + Apex access to all 3 classes
- `Dynamic_Reporting_User` — Read on all 5 objects + Apex access to controller only

## Manual setup required

1. **Replace Chart.js placeholder** — overwrite [force-app/main/default/staticresources/ChartJs.js](force-app/main/default/staticresources/ChartJs.js) with the real Chart.js v4 UMD build, then re-deploy `StaticResource:ChartJs`
2. **Create Prompt Builder template** — in Setup → Prompt Builder, create a new Sales Email or Field Generation template named `Generate_Report_SOQL` with input variables `naturalLanguageDescription`, `targetSObject`, `availableFields`, output instruction "Return ONLY a valid SOQL SELECT statement, no markdown". Until this exists the framework gracefully falls back to a deterministic stub query
3. **Assign permission sets** — `Dynamic_Reporting_Admin` to admins, `Dynamic_Reporting_User` to consumers

## Open items deferred from backlog

- Multi-currency / multi-language support
- Scheduled snapshots / subscriptions
- Row-level chart drill-down navigation
- Sample reports (deferred — admin can create the first sample manually using the builder LWC)
