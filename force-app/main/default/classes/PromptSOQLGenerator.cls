/**
 * PromptSOQLGenerator
 * Wraps a Prompt Builder template that converts natural language -> SOQL,
 * then runs the result through SecureSOQLValidator before returning.
 *
 * The Prompt Builder template name is configurable. Until the template is
 * deployed to the org, callers can pass an override or the method falls
 * back to a deterministic stub used for tests and dev.
 */
public with sharing class PromptSOQLGenerator {

    public class GenerationResult {
        @AuraEnabled public String soql;
        @AuraEnabled public Boolean valid;
        @AuraEnabled public String validationMessage;
    }

    @TestVisible private static String stubResponse;

    @AuraEnabled
    public static GenerationResult generateSOQL(String nlDescription, String sObjectName) {
        if (String.isBlank(nlDescription) || String.isBlank(sObjectName)) {
            throw new AuraHandledException('nlDescription and sObjectName are required.');
        }
        // Resolve available fields for the target sObject (helps the LLM stay grounded).
        List<String> fieldNames = new List<String>();
        Schema.SObjectType t = Schema.getGlobalDescribe().get(sObjectName);
        if (t == null) {
            throw new AuraHandledException('Unknown sObject: ' + sObjectName);
        }
        for (Schema.SObjectField f : t.getDescribe().fields.getMap().values()) {
            Schema.DescribeFieldResult d = f.getDescribe();
            if (d.isAccessible()) fieldNames.add(d.getName());
        }

        String generated = invokePromptTemplate(nlDescription, sObjectName, String.join(fieldNames, ','));

        GenerationResult result = new GenerationResult();
        result.soql = generated;
        try {
            result.soql = SecureSOQLValidator.validate(generated);
            result.valid = true;
        } catch (SecureSOQLValidator.ValidationException ve) {
            result.valid = false;
            result.validationMessage = ve.getMessage();
        }
        return result;
    }

    /**
     * Calls the Prompt Builder template via ConnectApi. Falls back to a
     * deterministic stub when running in a test context or when the template
     * isn't available (so dev orgs still work end-to-end).
     */
    private static String invokePromptTemplate(String nl, String sObjectName, String fields) {
        Set<String> accessibleFields = new Set<String>(fields.split(','));

        if (Test.isRunningTest()) {
            return stubResponse != null
                ? stubResponse
                : buildHeuristicSoql(nl, sObjectName, accessibleFields);
        }

        // Wrap the raw NL with explicit extraction instructions so the LLM
        // applies filters even when the template body is minimal.
        String enrichedNl =
            'Generate a SOQL SELECT query for the ' + sObjectName + ' sObject.\n' +
            'User request: "' + nl + '"\n' +
            'Instructions:\n' +
            '- Query ONLY the ' + sObjectName + ' object - extract filter conditions that apply specifically to ' + sObjectName + ' fields.\n' +
            '- If the user mentions other objects (e.g., "accounts and contacts"), those are SEPARATE data sources - do not add unnecessary subquery joins.\n' +
            '- Use semi-join subqueries (WHERE Id IN (SELECT...)) ONLY when the user explicitly requests filtering THIS object by criteria from a related object.\n' +
            '- Example: For Opportunity object with request "opportunities with amounts over 100" → use WHERE Amount > 100 (direct filter).\n' +
            '- Example: For Account object with request "accounts with opportunity amounts over 100" → use WHERE Id IN (SELECT AccountId FROM Opportunity WHERE Amount > 100) (related object filter).\n' +
            '- CRITICAL: Do NOT include ORDER BY or LIMIT inside subqueries - Salesforce does not support them there.\n' +
            '- Select only the most relevant fields from the available fields list.\n' +
            '- Do NOT add LIMIT clauses - the framework handles pagination and chunking automatically.\n' +
            '- Return ONLY the SOQL query, no markdown, no explanation.';


        String templateResult = null;
        try {
            // Invoke the Flow that calls the Prompt Builder template
            Map<String, Object> flowInputs = new Map<String, Object>();
            flowInputs.put('varNaturalLanguageDescription', enrichedNl);
            flowInputs.put('varTargetSObject', sObjectName);
            flowInputs.put('varAvailableFields', fields);

            Flow.Interview flowInterview = Flow.Interview.createInterview('Invoke_Prompt_Template_SOQL', flowInputs);
            flowInterview.start();

            // Get the output variable that was explicitly assigned in the Flow
            String raw = (String) flowInterview.getVariableValue('varGeneratedSOQL');
            
            if (String.isNotBlank(raw) && raw.toUpperCase().startsWith('SELECT')) {
                templateResult = raw.trim();
                System.debug(LoggingLevel.INFO, 'Flow-based template invocation succeeded: ' + templateResult);
            } else {
                System.debug(LoggingLevel.WARN, 'Flow returned empty or invalid response: ' + raw);
            }
        } catch (Exception e) {
            System.debug(LoggingLevel.WARN, 'Flow-based prompt template invocation failed: ' + e.getMessage());
            System.debug(LoggingLevel.WARN, 'Stack trace: ' + e.getStackTraceString());
        }

        // Always build the rule-based result so we can compare quality:
        //   1. Template returned SOQL with WHERE  → trust the AI (it extracted conditions)
        //   2. Heuristic detected WHERE conditions → template missed them, use rules
        //   3. Neither has conditions → prefer template, fall back to heuristic
        String heuristicResult = buildHeuristicSoql(nl, sObjectName, accessibleFields);
        Boolean templateHasWhere  = templateResult  != null && templateResult.toUpperCase().contains(' WHERE ');
        Boolean heuristicHasWhere = heuristicResult.toUpperCase().contains(' WHERE ');

        if (templateHasWhere)  return templateResult;
        if (heuristicHasWhere) return heuristicResult;
        return templateResult != null ? templateResult : heuristicResult;
    }

    /**
     * Rule-based SOQL builder used when the Prompt Builder template is unavailable.
     * Parses the most common patterns from the NL description:
     *   - Numeric comparisons  (amount greater than 100, revenue < 50000)
     *   - Open / closed status (open opportunities, closed won)
     *   - Stage name           (stage is Prospecting)
     *   - Relative date range  (last 30 days / 3 months / 2 years)
     *   - This year / quarter  (created this year)
     * Selects a useful default field set per sObject.
     */
    @TestVisible
    private static String buildHeuristicSoql(String nl, String sObjectName, Set<String> accessibleFields) {
        List<String> conditions = new List<String>();
        String lower = nl.toLowerCase();

        // ── Numeric comparisons ────────────────────────────────────────────
        // Map common English nouns to Salesforce API field names
        Map<String, String> nounToField = new Map<String, String>{
            'amount'   => 'Amount',          'revenue'  => 'AnnualRevenue',
            'price'    => 'UnitPrice',        'cost'     => 'UnitPrice',
            'quantity' => 'Quantity',         'budget'   => 'Amount',
            'salary'   => 'AnnualSalary__c',  'count'    => 'NumberOfEmployees'
        };

        for (String noun : nounToField.keySet()) {
            String apiField = nounToField.get(noun);
            if (!accessibleFields.contains(apiField)) continue;

            Matcher mGt = Pattern.compile(
                '(?i)\\b' + noun + 's?\\b[\\w\\s]{0,30}(?:greater\\s+than|more\\s+than|above|over|>)\\s*([0-9][0-9,]*(?:\\.[0-9]+)?)'
            ).matcher(nl);
            if (mGt.find()) { conditions.add(apiField + ' > ' + mGt.group(1).replace(',','')); continue; }

            Matcher mLt = Pattern.compile(
                '(?i)\\b' + noun + 's?\\b[\\w\\s]{0,30}(?:less\\s+than|under|below|<)\\s*([0-9][0-9,]*(?:\\.[0-9]+)?)'
            ).matcher(nl);
            if (mLt.find()) { conditions.add(apiField + ' < ' + mLt.group(1).replace(',','')); continue; }

            Matcher mEq = Pattern.compile(
                '(?i)\\b' + noun + 's?\\b[\\w\\s]{0,30}(?:equals?|equal\\s+to|of|=)\\s*([0-9][0-9,]*(?:\\.[0-9]+)?)'
            ).matcher(nl);
            if (mEq.find()) { conditions.add(apiField + ' = ' + mEq.group(1).replace(',','')); }
        }

        // ── Open / closed status ───────────────────────────────────────────
        if (accessibleFields.contains('IsClosed')) {
            if (lower.contains('open ') || lower.contains(' open') || lower.startsWith('open')) {
                conditions.add('IsClosed = false');
            } else if (lower.contains('closed won')) {
                conditions.add('StageName = \'Closed Won\'');
            } else if (lower.contains('closed lost')) {
                conditions.add('StageName = \'Closed Lost\'');
            } else if (lower.contains('closed')) {
                conditions.add('IsClosed = true');
            }
        }

        // ── Explicit stage name ────────────────────────────────────────────
        if (accessibleFields.contains('StageName')) {
            Matcher mStage = Pattern.compile(
                '(?i)stage\\s+(?:is\\s+)?["\']?([A-Za-z][A-Za-z\\s]{1,30}?)["\']?(?:\\s|$|,)'
            ).matcher(nl);
            if (mStage.find()) {
                String stageName = mStage.group(1).trim();
                // Only add if not already expressed via IsClosed
                if (!lower.contains('closed won') && !lower.contains('closed lost')) {
                    conditions.add('StageName = \'' + String.escapeSingleQuotes(stageName) + '\'');
                }
            }
        }

        // ── Active / inactive status ───────────────────────────────────────
        if (accessibleFields.contains('IsActive')) {
            if (lower.contains('active')) conditions.add('IsActive = true');
            else if (lower.contains('inactive')) conditions.add('IsActive = false');
        }

        // ── Date range: last N days / weeks / months / years ──────────────
        if (accessibleFields.contains('CreatedDate')) {
            Matcher mLast = Pattern.compile(
                '(?i)last\\s+(\\d+)\\s+(day|week|month|year)s?'
            ).matcher(nl);
            if (mLast.find()) {
                Integer n = Integer.valueOf(mLast.group(1));
                String unit = mLast.group(2).toUpperCase();
                String fn = unit == 'DAY'   ? 'LAST_N_DAYS:'  :
                            unit == 'WEEK'  ? 'LAST_N_WEEKS:' :
                            unit == 'MONTH' ? 'LAST_N_MONTHS:' : 'LAST_N_YEARS:';
                conditions.add('CreatedDate = ' + fn + n);
            } else if (lower.contains('this year')) {
                conditions.add('CreatedDate = THIS_YEAR');
            } else if (lower.contains('this quarter')) {
                conditions.add('CreatedDate = THIS_QUARTER');
            } else if (lower.contains('this month')) {
                conditions.add('CreatedDate = THIS_MONTH');
            } else if (lower.contains('today')) {
                conditions.add('CreatedDate = TODAY');
            }
        }

        // ── Build SELECT list ──────────────────────────────────────────────
        // Prefer a richer field set per sObject; always include Id and Name when accessible
        Map<String, List<String>> defaultFields = new Map<String, List<String>>{
            'Opportunity' => new List<String>{ 'Id','Name','AccountId','Amount','StageName','CloseDate','OwnerId','Type' },
            'Account'     => new List<String>{ 'Id','Name','Industry','AnnualRevenue','Type','OwnerId','NumberOfEmployees' },
            'Contact'     => new List<String>{ 'Id','Name','AccountId','Email','Phone','Title','Department' },
            'Case'        => new List<String>{ 'Id','CaseNumber','AccountId','Subject','Status','Priority','OwnerId' },
            'Lead'        => new List<String>{ 'Id','Name','Company','Email','Status','LeadSource','AnnualRevenue' },
            'Order'       => new List<String>{ 'Id','OrderNumber','AccountId','TotalAmount','Status','EffectiveDate' }
        };
        List<String> preferred = defaultFields.containsKey(sObjectName)
            ? defaultFields.get(sObjectName)
            : new List<String>{ 'Id', 'Name' };
        List<String> usable = new List<String>();
        for (String f : preferred) {
            if (accessibleFields.contains(f)) usable.add(f);
        }
        if (usable.isEmpty()) usable.add('Id');

        String soql = 'SELECT ' + String.join(usable, ', ') + ' FROM ' + sObjectName;
        if (!conditions.isEmpty()) {
            soql += ' WHERE ' + String.join(conditions, ' AND ');
        }
        return soql;
    }
}
