# Dynamic Reporting Framework — Backlog

**Branch:** `feature/dynamic-reporting-framework`
**Scope:** Full vision — config-driven LWC reporting framework with Prompt Builder SOQL generation, smart server/client routing, async pagination, multi-chart support, and dual admin/user UX.

---

## Architecture Overview

```
┌──────────────────────────────────────────────────────────────┐
│  ADMIN: Report_Definition__c (record page builder)           │
│   ├─ Sources (SOQL or Prompt Builder generated)              │
│   ├─ Joins (key + type)                                      │
│   ├─ Chart config (type, dimensions, measures)               │
│   ├─ Execution mode (auto | server | client)                 │
│   └─ User-exposed filters                                    │
└──────────────────────────────────────────────────────────────┘
                          ▼
┌──────────────────────────────────────────────────────────────┐
│  USER: dynamicReport LWC (placed on any page/app/community)  │
│   ├─ @api recordId / definitionId                            │
│   ├─ Renders user-exposed filters                            │
│   ├─ Calls DynamicReportController                           │
│   └─ Renders Chart.js from static resource                   │
└──────────────────────────────────────────────────────────────┘
                          ▼
┌──────────────────────────────────────────────────────────────┐
│  APEX: DynamicReportController                               │
│   ├─ probeRowCounts() → COUNT() per source                   │
│   ├─ executeServerSide() → Apex Map join, return aggregated  │
│   ├─ executeClientChunk() → keyset paginated chunk           │
│   └─ SecureSOQLValidator (FLS, injection, governor preflight)│
└──────────────────────────────────────────────────────────────┘
                          ▼
┌──────────────────────────────────────────────────────────────┐
│  PROMPT BUILDER: Custom prompt template                      │
│   "Generate SOQL for: {natural_lang} on {sObject}"           │
│   → returns SOQL string → validated before save              │
└──────────────────────────────────────────────────────────────┘
```

---

## Story 1: Foundation Data Model

**Goal:** Custom objects to persist report definitions, sources, joins, and filter exposures.

### Metadata
- `Report_Definition__c` (Master object)
  - `Name` (Text)
  - `Description__c` (LongTextArea)
  - `Chart_Type__c` (Picklist: Bar, Line, Pie, Doughnut, Scatter, Stacked Bar, Heatmap)
  - `Execution_Mode__c` (Picklist: Auto, Server, Client) — default Auto
  - `Row_Threshold_Server__c` (Number, default 2000)
  - `Row_Threshold_Reject__c` (Number, default 50000)
  - `Active__c` (Checkbox)
  - `Owner` (standard)
- `Report_Source__c` (Detail of Report_Definition__c)
  - `Name` (e.g., "Opportunities")
  - `Sequence__c` (Number)
  - `Source_Type__c` (Picklist: SOQL, Prompt_Generated, Apex_Method)
  - `SOQL_Query__c` (LongTextArea, 32k)
  - `Prompt_NL_Description__c` (LongTextArea — input to Prompt Builder)
  - `Primary_Object__c` (Text — sObject API name)
  - `Estimated_Row_Count__c` (Number — last probe result)
  - `Last_Probed__c` (DateTime)
- `Report_Join__c` (Detail of Report_Definition__c)
  - `Left_Source__c` (Lookup → Report_Source__c)
  - `Right_Source__c` (Lookup → Report_Source__c)
  - `Left_Key_Field__c` (Text)
  - `Right_Key_Field__c` (Text)
  - `Join_Type__c` (Picklist: Inner, Left, Outer)
- `Report_Filter__c` (Detail of Report_Definition__c)
  - `Source__c` (Lookup → Report_Source__c)
  - `Field_Path__c` (Text)
  - `Label__c` (Text)
  - `Filter_Type__c` (Picklist: Text, Picklist, Date Range, Number Range, Multi-Picklist)
  - `Default_Value__c` (Text)
  - `User_Editable__c` (Checkbox)
- `Report_Chart_Config__c` (Detail, 1:1 logical)
  - `Dimension_Field__c` (Text — SOQL field path or alias)
  - `Measure_Field__c` (Text)
  - `Aggregation__c` (Picklist: Sum, Avg, Count, Min, Max)
  - `Series_Field__c` (Text — optional grouping)
  - `Color_Palette__c` (Picklist or Text)

---

## Story 2: SOQL Validator & Governor Preflight Apex

**Goal:** Reusable utility that all execution paths call. Defends against injection, enforces FLS, estimates governor cost.

### Metadata
- `SecureSOQLValidator.cls`
  - `validate(String soql, Schema.sObjectType expected)` — parse, reject DML keywords, ensure SELECT only
  - `enforceFLS(SObject[] records)` — wraps `Security.stripInaccessible` AccessType.READABLE
  - `probeRowCount(String soql)` — converts to `SELECT COUNT() FROM ...` preserving WHERE
  - `estimateHeapBytes(Integer rowCount, Integer fieldCount)` — heuristic
  - `assertGovernorHeadroom()` — checks `Limits.getQueries()`, `Limits.getHeapSize()` against limits with 30% buffer
- `SecureSOQLValidator_Test.cls` (90%+ coverage)

---

## Story 3: Apex Controller — Server & Client Execution Paths

**Goal:** AuraEnabled methods powering the LWC. Two execution paths share validator + FLS.

### Metadata
- `DynamicReportController.cls`
  - `@AuraEnabled(cacheable=true) getDefinition(Id definitionId)` — returns config DTO
  - `@AuraEnabled(cacheable=true) probeAllSources(Id definitionId, Map<String,Object> userFilters)` — returns row count per source + recommended mode
  - `@AuraEnabled(cacheable=true) executeServerSide(Id definitionId, Map<String,Object> userFilters)` — runs all sources, joins via `Map<Object, SObject>` lookups, aggregates per chart config, returns chart-ready DTO
  - `@AuraEnabled(cacheable=true) fetchClientChunk(Id sourceId, Map<String,Object> userFilters, Id afterId, Integer chunkSize)` — keyset pagination using `WHERE Id > :afterId ORDER BY Id LIMIT :chunkSize`
- `DynamicReportControllerTest.cls`

### Key implementation notes
- **Server-side join:** Build `Map<Object, SObject>` keyed on join field for the smaller right-side source, iterate left source, emit composite rows. O(n+m).
- **Heap defense:** Before each query, call `assertGovernorHeadroom()`. If estimated bytes > 4 MB sync / 8 MB async, throw `AuraHandledException("Switch to client-side mode")`.
- **Chunking:** Default chunk = 2000 rows (under SOQL `OFFSET` cap and serialization headroom). LWC fires up to 5 parallel chunks, then sequential.

---

## Story 4: Prompt Builder Integration

**Goal:** Admin types natural language, Prompt Builder returns SOQL, validator gates it before save.

### Metadata
- `GenAiPromptTemplate` — `Generate_Report_SOQL`
  - Input: `naturalLanguageDescription` (Text), `targetSObject` (Text), `availableFields` (Text — comma list)
  - Output: SOQL string only, no markdown
  - System instruction: enforce SELECT only, no DML, must include `WHERE` if any filter mentioned
- `PromptSOQLGenerator.cls`
  - `@AuraEnabled generateSOQL(String nlDesc, String sObjectName)` — invokes prompt template via `ConnectApi.EinsteinLLM`, runs through `SecureSOQLValidator.validate()`, returns SOQL or validation errors
- `PromptSOQLGeneratorTest.cls` (mock the LLM call)

---

## Story 5: Admin Builder LWC

**Goal:** Guided UI on `Report_Definition__c` record page to add sources, joins, filters, chart config, and preview.

### Metadata
- LWC `reportDefinitionBuilder`
  - 5-step wizard: Sources → Joins → Filters → Chart → Preview
  - "Generate SOQL with AI" button per source → calls `PromptSOQLGenerator`
  - "Probe row counts" button → calls `probeAllSources`, displays per-source counts + auto-suggested execution mode with rationale
  - "Preview" tab → renders the actual `dynamicReport` LWC inline
- `reportDefinitionBuilder.js-meta.xml` — `lightning__RecordPage` for `Report_Definition__c`
- FlexiPage `Report_Definition_Record_Page.flexipage-meta.xml`

---

## Story 6: Runtime LWC — `dynamicReport`

**Goal:** Templated, reusable LWC that any user/admin drops on any page. Renders filters, chart, table view.

### Metadata
- LWC `dynamicReport`
  - `@api definitionId` (required)
  - `@api height` (optional, default 400)
  - `@api showFilters` (optional, default true)
  - `@api showDataTable` (optional, default true)
  - `@api allowExport` (optional, default true) — exposes Export CSV / Export PNG buttons
  - On connect: `getDefinition` → render filter UI from `Report_Filter__c` records where `User_Editable__c = true`
  - On filter apply / load: `probeAllSources` → decide path
    - **Server path:** call `executeServerSide`, render chart
    - **Client path:** for each source, fire parallel `fetchClientChunk` requests using keyset pagination, accumulate, perform join in JS using `Map`, aggregate, render
    - **Reject path:** show "Refine filters — too many rows" message
  - Chart.js from static resource `ChartJs` (existing or new)
  - Manual override: spinner shows current mode + row counts
- `dynamicReport.js-meta.xml` targets: `lightning__AppPage`, `lightning__RecordPage`, `lightning__HomePage`, `lightningCommunity__Page`
- Static resource `ChartJs` (Chart.js v4 minified)

### JS join algorithm
```js
function joinSources(left, right, leftKey, rightKey, type='inner') {
  const rightMap = new Map();
  for (const r of right) {
    const k = r[rightKey];
    if (!rightMap.has(k)) rightMap.set(k, []);
    rightMap.get(k).push(r);
  }
  const out = [];
  for (const l of left) {
    const matches = rightMap.get(l[leftKey]) || [];
    if (matches.length) {
      for (const m of matches) out.push({ ...l, ...m });
    } else if (type === 'left' || type === 'outer') {
      out.push({ ...l });
    }
  }
  return out;
}
```

---

## Story 7: Permission Set & Sample Reports

**Goal:** Access metadata + 2 working sample reports to validate the framework end-to-end.

### Metadata
- Permission Set `Dynamic_Reporting_Admin`
  - CRUD on all 5 custom objects
  - FLS on all custom fields
  - Apex class access: `DynamicReportController`, `PromptSOQLGenerator`, `SecureSOQLValidator`
- Permission Set `Dynamic_Reporting_User`
  - Read on Report_Definition__c, Read on Report_Source__c (for filter rendering)
  - Apex class access: `DynamicReportController` only
- Sample 1: "Opportunity Pipeline by Owner" (server-side, single source)
- Sample 2: "Account + Opportunity Composite View" (client-side join, demonstrates chunked fetch)

---

## Cross-Story Dependencies

| Story | Depends On |
|-------|-----------|
| 1 Data Model | — |
| 2 Validator | 1 |
| 3 Controller | 1, 2 |
| 4 Prompt Builder | 2 |
| 5 Admin Builder LWC | 1, 3, 4 |
| 6 Runtime LWC | 1, 3 |
| 7 Permissions + Samples | 1, 3, 5, 6 |

**Build order:** 1 → 2 → 3 (parallel: 4) → 6 → 5 → 7

---

## Heap & Performance Decision Matrix

| Total composite rows | Recommended mode | Rationale |
|---|---|---|
| < 2,000 | **Server-side** | One Apex call, low payload, simple |
| 2,000 – 20,000 | **Client-side, parallel chunks** | Avoid Apex heap; browser handles join |
| 20,000 – 50,000 | **Client-side, sequential chunks + warning** | Payload + memory pressure on slower devices |
| > 50,000 | **Reject + force filter** | UX/perf wall; report should be summarized at source |

Auto-suggest UI shows: *"Source A: 1,200 rows • Source B: 8,400 rows • Composite estimate: ~9,600 rows → Recommended: Client-side. [Override]"*

---

## Open Questions

1. Multi-currency / multi-language handling — defer to v2?
2. Export to CSV / PNG — include in Story 6 or separate story?
3. Subscriptions / scheduled snapshots — out of scope for this framework?
4. Row-level security (sharing) — `with sharing` on all Apex classes confirmed?
