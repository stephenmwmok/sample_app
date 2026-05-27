/**
 * DynamicReportController
 *
 * AuraEnabled entry points used by the dynamicReport (runtime) and
 * reportDefinitionBuilder (admin) LWCs.
 *
 * Three execution paths:
 *   1. probeAllSources        - cheap COUNT() per source -> recommends a mode
 *   2. executeServerSide      - runs all sources in Apex, joins via Map, aggregates
 *   3. fetchClientChunk       - keyset-paginated single-source fetch for browser-side join
 */
public with sharing class DynamicReportController {

    // ---------- DTOs ----------

    public class ReportDefinitionDTO {
        @AuraEnabled public Id definitionId;
        @AuraEnabled public String name;
        @AuraEnabled public String description;
        @AuraEnabled public String chartType;
        @AuraEnabled public String executionMode;
        @AuraEnabled public Integer rowThresholdServer;
        @AuraEnabled public Integer rowThresholdReject;
        @AuraEnabled public List<SourceDTO> sources;
        @AuraEnabled public List<JoinDTO> joins;
        @AuraEnabled public List<FilterDTO> filters;
        @AuraEnabled public ChartDTO chart;
    }

    public class SourceDTO {
        @AuraEnabled public Id sourceId;
        @AuraEnabled public String name;
        @AuraEnabled public Integer sequence;
        @AuraEnabled public String sourceType;
        @AuraEnabled public String soql;
        @AuraEnabled public String primaryObject;
        @AuraEnabled public Integer estimatedRowCount;
    }

    public class JoinDTO {
        @AuraEnabled public Id leftSourceId;
        @AuraEnabled public Id rightSourceId;
        @AuraEnabled public String leftKey;
        @AuraEnabled public String rightKey;
        @AuraEnabled public String joinType;
    }

    public class FilterDTO {
        @AuraEnabled public Id sourceId;
        @AuraEnabled public String fieldPath;
        @AuraEnabled public String label;
        @AuraEnabled public String filterType;
        @AuraEnabled public String defaultValue;
        @AuraEnabled public Boolean userEditable;
    }

    public class ChartDTO {
        @AuraEnabled public String dimensionField;
        @AuraEnabled public String measureField;
        @AuraEnabled public String aggregation;
        @AuraEnabled public String seriesField;
        @AuraEnabled public String colorPalette;
    }

    public class ProbeResultDTO {
        @AuraEnabled public Map<Id, Integer> rowCountsBySource = new Map<Id, Integer>();
        @AuraEnabled public Integer compositeEstimate;
        @AuraEnabled public String recommendedMode;     // 'Server' | 'Client' | 'Reject'
        @AuraEnabled public String rationale;
        @AuraEnabled public List<String> warnings = new List<String>();
    }

    public class ExecutionResultDTO {
        @AuraEnabled public List<Map<String, Object>> rows = new List<Map<String, Object>>();
        @AuraEnabled public List<String> labels = new List<String>();
        @AuraEnabled public List<Object> values = new List<Object>();
        @AuraEnabled public Map<String, List<Object>> series = new Map<String, List<Object>>();
        @AuraEnabled public Integer rowCount;
    }

    public class ChunkResultDTO {
        @AuraEnabled public List<Map<String, Object>> rows = new List<Map<String, Object>>();
        @AuraEnabled public Id lastId;
        @AuraEnabled public Boolean hasMore;
    }

    /** Returned by suggestReportPlan — not persisted until applyReportPlan is called. */
    public class ReportPlanDTO {
        @AuraEnabled public List<PlanSourceDTO> sources = new List<PlanSourceDTO>();
        @AuraEnabled public List<PlanJoinDTO> joins    = new List<PlanJoinDTO>();
        @AuraEnabled public String chartType;
        @AuraEnabled public String executionMode;
        @AuraEnabled public Integer rowThresholdServer;
        @AuraEnabled public Integer rowThresholdReject;
    }

    public class PlanSourceDTO {
        @AuraEnabled public String name;
        @AuraEnabled public String primaryObject;
        @AuraEnabled public String soqlQuery;
        @AuraEnabled public Boolean valid;
        @AuraEnabled public String validationMessage;
    }

    public class PlanJoinDTO {
        @AuraEnabled public Integer leftSourceIndex;
        @AuraEnabled public Integer rightSourceIndex;
        @AuraEnabled public String leftKey;
        @AuraEnabled public String rightKey;
        @AuraEnabled public String joinType;
    }

    // ---------- Entry points ----------

    @AuraEnabled(cacheable=true)
    public static ReportDefinitionDTO getDefinition(Id definitionId) {
        if (definitionId == null) {
            throw new AuraHandledException('definitionId is required.');
        }
        Report_Definition__c def = [
            SELECT Id, Name, Chart_Type__c, Execution_Mode__c,
                   Row_Threshold_Server__c, Row_Threshold_Reject__c
            FROM Report_Definition__c
            WHERE Id = :definitionId AND Active__c = true
            WITH USER_MODE
            LIMIT 1
        ];

        ReportDefinitionDTO dto = new ReportDefinitionDTO();
        dto.definitionId = def.Id;
        dto.name = def.Name;
        dto.chartType = def.Chart_Type__c;
        dto.executionMode = def.Execution_Mode__c;
        dto.rowThresholdServer = def.Row_Threshold_Server__c == null ? 2000 : def.Row_Threshold_Server__c.intValue();
        dto.rowThresholdReject = def.Row_Threshold_Reject__c == null ? 50000 : def.Row_Threshold_Reject__c.intValue();

        dto.sources = new List<SourceDTO>();
        for (Report_Source__c s : [
            SELECT Id, Name, Sequence__c, Source_Type__c, SOQL_Query__c,
                   Primary_Object__c, Estimated_Row_Count__c
            FROM Report_Source__c
            WHERE Report_Definition__c = :definitionId
            WITH USER_MODE
            ORDER BY Sequence__c ASC NULLS LAST
        ]) {
            SourceDTO sd = new SourceDTO();
            sd.sourceId = s.Id;
            sd.name = s.Name;
            sd.sequence = s.Sequence__c == null ? 0 : s.Sequence__c.intValue();
            sd.sourceType = s.Source_Type__c;
            sd.soql = s.SOQL_Query__c;
            sd.primaryObject = s.Primary_Object__c;
            sd.estimatedRowCount = s.Estimated_Row_Count__c == null ? null : s.Estimated_Row_Count__c.intValue();
            dto.sources.add(sd);
        }

        dto.joins = new List<JoinDTO>();
        for (Report_Join__c j : [
            SELECT Left_Source__c, Right_Source__c, Left_Key_Field__c, Right_Key_Field__c, Join_Type__c
            FROM Report_Join__c
            WHERE Report_Definition__c = :definitionId
            WITH USER_MODE
        ]) {
            JoinDTO jd = new JoinDTO();
            jd.leftSourceId = j.Left_Source__c;
            jd.rightSourceId = j.Right_Source__c;
            jd.leftKey = j.Left_Key_Field__c;
            jd.rightKey = j.Right_Key_Field__c;
            jd.joinType = j.Join_Type__c;
            dto.joins.add(jd);
        }

        dto.filters = new List<FilterDTO>();
        for (Report_Filter__c f : [
            SELECT Source__c, Field_Path__c, Label__c, Filter_Type__c, Default_Value__c, User_Editable__c
            FROM Report_Filter__c
            WHERE Report_Definition__c = :definitionId
            WITH USER_MODE
        ]) {
            FilterDTO fd = new FilterDTO();
            fd.sourceId = f.Source__c;
            fd.fieldPath = f.Field_Path__c;
            fd.label = f.Label__c;
            fd.filterType = f.Filter_Type__c;
            fd.defaultValue = f.Default_Value__c;
            fd.userEditable = f.User_Editable__c;
            dto.filters.add(fd);
        }

        List<Report_Chart_Config__c> chartCfgs = [
            SELECT Dimension_Field__c, Measure_Field__c, Aggregation__c, Series_Field__c, Color_Palette__c
            FROM Report_Chart_Config__c
            WHERE Report_Definition__c = :definitionId
            WITH USER_MODE
            LIMIT 1
        ];
        if (!chartCfgs.isEmpty()) {
            Report_Chart_Config__c c = chartCfgs[0];
            ChartDTO cd = new ChartDTO();
            cd.dimensionField = c.Dimension_Field__c;
            cd.measureField = c.Measure_Field__c;
            cd.aggregation = c.Aggregation__c;
            cd.seriesField = c.Series_Field__c;
            cd.colorPalette = c.Color_Palette__c;
            dto.chart = cd;
        }
        return dto;
    }

    @AuraEnabled(cacheable=true)
    public static ProbeResultDTO probeAllSources(Id definitionId) {
        ReportDefinitionDTO def = getDefinition(definitionId);
        ProbeResultDTO r = new ProbeResultDTO();
        Integer composite = 0;
        List<String> warnings = new List<String>();

        if (def.sources.isEmpty()) {
            warnings.add('No Report Source records found for this definition.');
        }

        for (SourceDTO s : def.sources) {
            if (String.isBlank(s.soql)) {
                warnings.add('Source "' + s.name + '" has no SOQL query set.');
                r.rowCountsBySource.put(s.sourceId, 0);
                continue;
            }
            Integer n = SecureSOQLValidator.probeRowCount(s.soql);
            r.rowCountsBySource.put(s.sourceId, n);
            if (n == -1) {
                warnings.add('Source "' + s.name + '": COUNT() probe failed (likely complex query with subquery). Query is valid but row count unknown.');
            } else if (n >= 0) {
                composite += n;
            }
        }
        r.compositeEstimate = composite;

        if (def.executionMode == 'Server') {
            r.recommendedMode = 'Server';
            r.rationale = 'Forced by definition (Execution_Mode__c=Server).';
        } else if (def.executionMode == 'Client') {
            r.recommendedMode = 'Client';
            r.rationale = 'Forced by definition (Execution_Mode__c=Client).';
        } else if (composite > def.rowThresholdReject) {
            r.recommendedMode = 'Reject';
            r.rationale = 'Estimated ' + composite + ' rows exceeds reject threshold ' + def.rowThresholdReject + '. Apply more selective filters.';
        } else if (composite > def.rowThresholdServer) {
            r.recommendedMode = 'Client';
            r.rationale = 'Estimated ' + composite + ' rows exceeds server threshold ' + def.rowThresholdServer + '. Browser-side execution recommended.';
        } else {
            r.recommendedMode = 'Server';
            r.rationale = 'Small dataset (' + composite + ' rows). Apex-side execution recommended.';
        }
        r.warnings = warnings;
        if (!warnings.isEmpty()) {
            r.rationale += ' | Warnings: ' + String.join(warnings, '; ');
        }
        return r;
    }

    @AuraEnabled(cacheable=true)
    public static ExecutionResultDTO executeServerSide(Id definitionId) {
        ReportDefinitionDTO def = getDefinition(definitionId);

        // Pre-flight heap check using cached estimates
        Integer estimatedRows = 0;
        for (SourceDTO s : def.sources) {
            if (s.estimatedRowCount != null) estimatedRows += s.estimatedRowCount;
        }
        if (estimatedRows > 0) {
            SecureSOQLValidator.assertHeapHeadroom(estimatedRows, 8);
        }

        // Fetch each source
        Map<Id, List<SObject>> resultsBySource = new Map<Id, List<SObject>>();
        for (SourceDTO s : def.sources) {
            String safeSoql = SecureSOQLValidator.validate(s.soql);
            List<SObject> raw = Database.query(safeSoql);
            resultsBySource.put(s.sourceId, SecureSOQLValidator.enforceFLS(raw));
        }

        // Convert each source into List<Map<String,Object>> via JSON round-trip
        // (handles relationship/aggregate fields uniformly).
        Map<Id, List<Map<String, Object>>> rowsBySource = new Map<Id, List<Map<String, Object>>>();
        for (Id sId : resultsBySource.keySet()) {
            String serialized = JSON.serialize(resultsBySource.get(sId));
            List<Object> rawList = (List<Object>) JSON.deserializeUntyped(serialized);
            List<Map<String, Object>> typedRows = new List<Map<String, Object>>();
            for (Object obj : rawList) {
                typedRows.add((Map<String, Object>) obj);
            }
            rowsBySource.put(sId, typedRows);
        }

        // Apply joins left-to-right (single pass; assumes joins are ordered by admin)
        List<Map<String, Object>> composite;
        if (def.sources.isEmpty()) {
            composite = new List<Map<String, Object>>();
        } else {
            composite = rowsBySource.get(def.sources[0].sourceId);
            if (composite == null) composite = new List<Map<String, Object>>();
        }

        for (JoinDTO j : def.joins) {
            List<Map<String, Object>> right = rowsBySource.get(j.rightSourceId);
            if (right == null) continue;
            // Index right side by key
            Map<String, List<Map<String, Object>>> rightIdx = new Map<String, List<Map<String, Object>>>();
            for (Map<String, Object> r : right) {
                String k = String.valueOf(r.get(j.rightKey));
                if (k == null) continue;
                if (!rightIdx.containsKey(k)) rightIdx.put(k, new List<Map<String, Object>>());
                rightIdx.get(k).add(r);
            }
            List<Map<String, Object>> next = new List<Map<String, Object>>();
            for (Map<String, Object> l : composite) {
                String k = String.valueOf(l.get(j.leftKey));
                List<Map<String, Object>> matches = rightIdx.get(k);
                if (matches != null && !matches.isEmpty()) {
                    for (Map<String, Object> m : matches) {
                        Map<String, Object> merged = new Map<String, Object>(l);
                        merged.putAll(m);
                        next.add(merged);
                    }
                } else if (j.joinType == 'Left' || j.joinType == 'Outer') {
                    next.add(new Map<String, Object>(l));
                }
            }
            composite = next;
        }

        // Aggregate per chart config
        ExecutionResultDTO out = new ExecutionResultDTO();
        out.rows = composite;
        out.rowCount = composite.size();

        if (def.chart != null && String.isNotBlank(def.chart.dimensionField)) {
            aggregate(composite, def.chart, out);
        }
        return out;
    }

    @AuraEnabled(cacheable=true)
    public static ChunkResultDTO fetchClientChunk(Id sourceId, Id afterId, Integer chunkSize) {
        if (chunkSize == null || chunkSize <= 0 || chunkSize > 2000) chunkSize = 2000;

        Report_Source__c src = [
            SELECT Id, SOQL_Query__c
            FROM Report_Source__c
            WHERE Id = :sourceId
            WITH USER_MODE
            LIMIT 1
        ];
        String soql = SecureSOQLValidator.validate(src.SOQL_Query__c);

        // Inject keyset pagination. We require the source SOQL to NOT already have ORDER/LIMIT.
        // Strip any tail clauses defensively.
        String upper = soql.toUpperCase();
        Integer cutAt = soql.length();
        for (String marker : new List<String>{ ' ORDER BY ', ' LIMIT ', ' OFFSET ' }) {
            Integer idx = upper.indexOf(marker);
            if (idx > 0 && idx < cutAt) cutAt = idx;
        }
        String base = soql.substring(0, cutAt);
        String whereClause = upper.contains(' WHERE ') ? ' AND Id > :afterId ' : ' WHERE Id > :afterId ';
        String paged = base + whereClause + ' ORDER BY Id ASC LIMIT ' + chunkSize;

        Id afterIdParam = afterId == null ? '000000000000000' : afterId;
        // Bind via Database.queryWithBinds for safety
        Map<String, Object> binds = new Map<String, Object>{ 'afterId' => afterIdParam };
        List<SObject> raw = Database.queryWithBinds(paged, binds, AccessLevel.USER_MODE);
        List<SObject> safe = SecureSOQLValidator.enforceFLS(raw);

        ChunkResultDTO result = new ChunkResultDTO();
        String serialized = JSON.serialize(safe);
        result.rows = (List<Map<String, Object>>) JSON.deserializeUntyped(serialized);
        result.hasMore = safe.size() == chunkSize;
        if (!safe.isEmpty()) {
            result.lastId = safe[safe.size() - 1].Id;
        }
        return result;
    }

    // ---------- Builder DML methods ----------

    @AuraEnabled
    public static Id saveSource(String name, Id definitionId, Integer sequence,
                                String sourceType, String soqlQuery, String primaryObject) {
        String validatedSoql = String.isBlank(soqlQuery) ? null : SecureSOQLValidator.validate(soqlQuery);
        Report_Source__c src = new Report_Source__c(
            Name               = name,
            Report_Definition__c = definitionId,
            Sequence__c        = sequence,
            Source_Type__c     = sourceType,
            SOQL_Query__c      = validatedSoql,
            Primary_Object__c  = primaryObject
        );
        upsert src;
        return src.Id;
    }

    @AuraEnabled
    public static void deleteSource(Id sourceId) {
        delete [SELECT Id FROM Report_Source__c WHERE Id = :sourceId WITH USER_MODE LIMIT 1];
    }

    @AuraEnabled
    public static Id saveJoin(Id definitionId, Id leftSourceId, Id rightSourceId,
                              String leftKey, String rightKey, String joinType) {
        Report_Join__c j = new Report_Join__c(
            Report_Definition__c = definitionId,
            Left_Source__c       = leftSourceId,
            Right_Source__c      = rightSourceId,
            Left_Key_Field__c    = leftKey,
            Right_Key_Field__c   = rightKey,
            Join_Type__c         = joinType
        );
        upsert j;
        return j.Id;
    }

    @AuraEnabled
    public static void deleteJoin(Id joinId) {
        delete [SELECT Id FROM Report_Join__c WHERE Id = :joinId WITH USER_MODE LIMIT 1];
    }

    @AuraEnabled
    public static Id saveChartConfig(Id definitionId, String dimensionField, String measureField,
                                     String aggregation, String seriesField, String colorPalette) {
        List<Report_Chart_Config__c> existing = [
            SELECT Id FROM Report_Chart_Config__c WHERE Report_Definition__c = :definitionId WITH USER_MODE LIMIT 1
        ];
        Report_Chart_Config__c cfg = existing.isEmpty()
            ? new Report_Chart_Config__c(Report_Definition__c = definitionId)
            : existing[0];
        cfg.Dimension_Field__c = dimensionField;
        cfg.Measure_Field__c   = measureField;
        cfg.Aggregation__c     = aggregation;
        cfg.Series_Field__c    = seriesField;
        cfg.Color_Palette__c   = colorPalette;
        upsert cfg;
        return cfg.Id;
    }

    /**
     * Call the Generate_Report_Plan Prompt Builder template (or fall back to a
     * heuristic) and return a suggested list of sources + joins for user review.
     * Nothing is written to the database until applyReportPlan is called.
     */
    @AuraEnabled
    public static ReportPlanDTO suggestReportPlan(String nlDescription) {
        if (String.isBlank(nlDescription)) {
            throw new AuraHandledException('nlDescription is required.');
        }
        ReportPlanDTO plan = invokePlanTemplate(nlDescription);
        for (PlanSourceDTO s : plan.sources) {
            if (String.isBlank(s.soqlQuery)) {
                s.valid = false;
                s.validationMessage = 'No SOQL generated.';
                continue;
            }
            try {
                s.soqlQuery = SecureSOQLValidator.validate(s.soqlQuery);
                s.valid = true;
            } catch (SecureSOQLValidator.ValidationException e) {
                s.valid = false;
                s.validationMessage = e.getMessage();
            }
        }
        return plan;
    }

    /**
     * Delete all existing sources and joins for the definition, then bulk-insert
     * the confirmed plan. Sources are inserted first so joins can reference their Ids.
     */
    @AuraEnabled
    public static void applyReportPlan(Id definitionId, String planJson) {
        if (definitionId == null || String.isBlank(planJson)) {
            throw new AuraHandledException('definitionId and planJson are required.');
        }
        ReportPlanDTO plan = (ReportPlanDTO) JSON.deserialize(planJson, ReportPlanDTO.class);

        // Update definition settings
        Report_Definition__c def = [SELECT Id FROM Report_Definition__c WHERE Id = :definitionId WITH USER_MODE LIMIT 1];
        def.Chart_Type__c = plan.chartType;
        def.Execution_Mode__c = plan.executionMode;
        def.Row_Threshold_Server__c = plan.rowThresholdServer;
        def.Row_Threshold_Reject__c = plan.rowThresholdReject;
        update def;

        // Delete existing in dependency order
        delete [SELECT Id FROM Report_Join__c   WHERE Report_Definition__c = :definitionId WITH USER_MODE];
        delete [SELECT Id FROM Report_Source__c WHERE Report_Definition__c = :definitionId WITH USER_MODE];

        // Insert sources
        List<Report_Source__c> sourceRecords = new List<Report_Source__c>();
        for (Integer i = 0; i < plan.sources.size(); i++) {
            PlanSourceDTO s = plan.sources[i];
            String validatedSoql = String.isBlank(s.soqlQuery) ? null : SecureSOQLValidator.validate(s.soqlQuery);
            sourceRecords.add(new Report_Source__c(
                Name                 = s.name,
                Report_Definition__c = definitionId,
                Sequence__c          = i + 1,
                Source_Type__c       = 'SOQL',
                SOQL_Query__c        = validatedSoql,
                Primary_Object__c    = s.primaryObject
            ));
        }
        insert sourceRecords;

        // Insert joins using index references
        List<Report_Join__c> joinRecords = new List<Report_Join__c>();
        for (PlanJoinDTO j : plan.joins) {
            if (j.leftSourceIndex == null || j.rightSourceIndex == null) continue;
            if (j.leftSourceIndex >= sourceRecords.size() || j.rightSourceIndex >= sourceRecords.size()) continue;
            joinRecords.add(new Report_Join__c(
                Report_Definition__c = definitionId,
                Left_Source__c       = sourceRecords[j.leftSourceIndex].Id,
                Right_Source__c      = sourceRecords[j.rightSourceIndex].Id,
                Left_Key_Field__c    = j.leftKey,
                Right_Key_Field__c   = j.rightKey,
                Join_Type__c         = j.joinType
            ));
        }
        if (!joinRecords.isEmpty()) insert joinRecords;
    }

    // ---------- Plan template helpers ----------

    private static ReportPlanDTO invokePlanTemplate(String nlDescription) {
        if (Test.isRunningTest()) {
            return buildFallbackPlan(nlDescription);
        }
        try {
            Map<String, ConnectApi.WrappedValue> inputs = new Map<String, ConnectApi.WrappedValue>();
            ConnectApi.WrappedValue nlV = new ConnectApi.WrappedValue();
            nlV.value = nlDescription;
            inputs.put('Input:naturalLanguageDescription', nlV);

            ConnectApi.EinsteinPromptTemplateGenerationsInput body = new ConnectApi.EinsteinPromptTemplateGenerationsInput();
            body.inputParams = new Map<String, ConnectApi.WrappedValue>(inputs);
            body.isPreview = false;

            ConnectApi.EinsteinPromptTemplateGenerationsRepresentation resp =
                ConnectApi.EinsteinLLM.generateMessagesForPromptTemplate('Generate_Report_Plan', body);

            if (resp != null && resp.generations != null && !resp.generations.isEmpty()) {
                String raw = resp.generations[0].text;
                Integer startIdx = raw.indexOf('{');
                Integer endIdx   = raw.lastIndexOf('}');
                if (startIdx >= 0 && endIdx > startIdx) {
                    return (ReportPlanDTO) JSON.deserialize(raw.substring(startIdx, endIdx + 1), ReportPlanDTO.class);
                }
            }
        } catch (Exception e) {
            // Fall through to AI-powered per-object plan
        }
        // Use the already-deployed Generate_Report_SOQL template per detected object
        return buildAiPlan(nlDescription);
    }

    /**
     * Detect sObject names in the NL description (handles plurals), then call
     * PromptSOQLGenerator.generateSOQL for each so the AI applies the full
     * description — including filters, field selection, and conditions.
     */
    private static ReportPlanDTO buildAiPlan(String nlDescription) {
        List<String> objectNames = detectObjectNames(nlDescription);
        if (objectNames.isEmpty()) objectNames.add('Account');

        Map<String, String> childToParentKey = new Map<String, String>{
            'Opportunity' => 'AccountId',
            'Contact'     => 'AccountId',
            'Case'        => 'AccountId',
            'Contract'    => 'AccountId'
        };

        List<PlanSourceDTO> sources = new List<PlanSourceDTO>();
        for (String obj : objectNames) {
            PlanSourceDTO s = new PlanSourceDTO();
            s.name = obj + 's';
            s.primaryObject = obj;
            try {
                PromptSOQLGenerator.GenerationResult r = PromptSOQLGenerator.generateSOQL(nlDescription, obj);
                s.soqlQuery = r.soql;
                s.valid = r.valid;
                s.validationMessage = r.validationMessage;
            } catch (Exception e) {
                s.soqlQuery = 'SELECT Id, Name FROM ' + obj + ' LIMIT 2000';
                s.valid = true;
            }
            sources.add(s);
        }

        // Auto-suggest joins from Account to known child objects
        List<PlanJoinDTO> joins = new List<PlanJoinDTO>();
        Integer acctIndex = -1;
        for (Integer i = 0; i < sources.size(); i++) {
            if (sources[i].primaryObject == 'Account') { acctIndex = i; break; }
        }
        if (acctIndex >= 0) {
            for (Integer i = 0; i < sources.size(); i++) {
                if (i == acctIndex) continue;
                String childKey = childToParentKey.get(sources[i].primaryObject);
                if (childKey != null) {
                    PlanJoinDTO j = new PlanJoinDTO();
                    j.leftSourceIndex  = acctIndex;
                    j.rightSourceIndex = i;
                    j.leftKey          = 'Id';
                    j.rightKey         = childKey;
                    j.joinType         = 'Left';
                    joins.add(j);
                }
            }
        }

        ReportPlanDTO plan = new ReportPlanDTO();
        plan.sources = sources;
        plan.joins   = joins;
        return plan;
    }

    /**
     * Detect standard Salesforce sObject names in a text string (handles plurals,
     * case-insensitive). Returns unique API names in order of first mention.
     */
    private static List<String> detectObjectNames(String text) {
        String upper = text.toUpperCase();
        // Ordered pairs: [token to match, API name]. Plural forms first so
        // "Opportunities" matches before "Opportunity" would short-circuit.
        List<String[]> candidates = new List<String[]>{
            new String[]{ 'OPPORTUNITIES', 'Opportunity' },
            new String[]{ 'OPPORTUNITY',   'Opportunity' },
            new String[]{ 'ACCOUNTS',      'Account' },
            new String[]{ 'ACCOUNT',       'Account' },
            new String[]{ 'CONTACTS',      'Contact' },
            new String[]{ 'CONTACT',       'Contact' },
            new String[]{ 'CASES',         'Case' },
            new String[]{ 'CASE',          'Case' },
            new String[]{ 'LEADS',         'Lead' },
            new String[]{ 'LEAD',          'Lead' },
            new String[]{ 'TASKS',         'Task' },
            new String[]{ 'TASK',          'Task' },
            new String[]{ 'EVENTS',        'Event' },
            new String[]{ 'EVENT',         'Event' },
            new String[]{ 'CONTRACTS',     'Contract' },
            new String[]{ 'CONTRACT',      'Contract' },
            new String[]{ 'ORDERS',        'Order' },
            new String[]{ 'ORDER',         'Order' },
            new String[]{ 'PRODUCTS',      'Product2' },
            new String[]{ 'PRODUCT',       'Product2' }
        };
        List<String> detected = new List<String>();
        Set<String> seen = new Set<String>();
        for (String[] pair : candidates) {
            String api = pair[1];
            if (upper.contains(pair[0]) && !seen.contains(api)) {
                detected.add(api);
                seen.add(api);
            }
        }
        return detected;
    }

    /** Simple deterministic plan used only in test context (no AI calls). */
    @TestVisible
    private static ReportPlanDTO buildFallbackPlan(String nlDescription) {
        List<String> objectNames = detectObjectNames(nlDescription);
        if (objectNames.isEmpty()) objectNames.add('Account');

        List<PlanSourceDTO> sources = new List<PlanSourceDTO>();
        for (String obj : objectNames) {
            PlanSourceDTO s = new PlanSourceDTO();
            s.name = obj + 's';
            s.primaryObject = obj;
            s.soqlQuery = 'SELECT Id, Name FROM ' + obj + ' LIMIT 2000';
            s.valid = true;
            sources.add(s);
        }

        Map<String, String> childKey = new Map<String, String>{
            'Opportunity' => 'AccountId', 'Contact' => 'AccountId',
            'Case' => 'AccountId', 'Contract' => 'AccountId'
        };
        List<PlanJoinDTO> joins = new List<PlanJoinDTO>();
        Integer acctIdx = -1;
        for (Integer i = 0; i < sources.size(); i++) {
            if (sources[i].primaryObject == 'Account') { acctIdx = i; break; }
        }
        if (acctIdx >= 0) {
            for (Integer i = 0; i < sources.size(); i++) {
                if (i == acctIdx) continue;
                String k = childKey.get(sources[i].primaryObject);
                if (k != null) {
                    PlanJoinDTO j = new PlanJoinDTO();
                    j.leftSourceIndex = acctIdx; j.rightSourceIndex = i;
                    j.leftKey = 'Id'; j.rightKey = k; j.joinType = 'Left';
                    joins.add(j);
                }
            }
        }
        ReportPlanDTO plan = new ReportPlanDTO();
        plan.sources = sources;
        plan.joins   = joins;
        return plan;
    }

    // ---------- Aggregation helper ----------

    private static void aggregate(List<Map<String, Object>> rows, ChartDTO chart, ExecutionResultDTO out) {
        Map<String, Decimal> sums = new Map<String, Decimal>();
        Map<String, Integer> counts = new Map<String, Integer>();
        Map<String, Decimal> mins = new Map<String, Decimal>();
        Map<String, Decimal> maxs = new Map<String, Decimal>();

        for (Map<String, Object> row : rows) {
            Object dimVal = row.get(chart.dimensionField);
            String dim = dimVal == null ? '(blank)' : String.valueOf(dimVal);
            Object measVal = row.get(chart.measureField);
            Decimal m = 0;
            if (measVal instanceof Decimal) m = (Decimal) measVal;
            else if (measVal instanceof Integer) m = (Integer) measVal;
            else if (measVal instanceof Double) m = Decimal.valueOf((Double) measVal);
            else if (measVal != null) {
                try { m = Decimal.valueOf(String.valueOf(measVal)); } catch (Exception e) { m = 0; }
            }

            sums.put(dim, (sums.containsKey(dim) ? sums.get(dim) : 0) + m);
            counts.put(dim, (counts.containsKey(dim) ? counts.get(dim) : 0) + 1);
            if (!mins.containsKey(dim) || m < mins.get(dim)) mins.put(dim, m);
            if (!maxs.containsKey(dim) || m > maxs.get(dim)) maxs.put(dim, m);
        }

        out.labels = new List<String>(sums.keySet());
        out.values = new List<Object>();
        for (String label : out.labels) {
            Decimal v;
            if (chart.aggregation == 'Avg')      v = sums.get(label) / counts.get(label);
            else if (chart.aggregation == 'Count') v = counts.get(label);
            else if (chart.aggregation == 'Min') v = mins.get(label);
            else if (chart.aggregation == 'Max') v = maxs.get(label);
            else                                 v = sums.get(label);
            out.values.add(v);
        }
    }
}
