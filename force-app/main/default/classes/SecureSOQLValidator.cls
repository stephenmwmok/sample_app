/**
 * SecureSOQLValidator
 * Centralized defense layer for all dynamic SOQL execution paths in the
 * Dynamic Reporting Framework.
 *
 * Responsibilities:
 *  - Reject anything that isn't a single SELECT statement
 *  - Block DML / DDL keywords smuggled into the query
 *  - Provide a COUNT() probe variant for governor preflight
 *  - Heuristic heap estimation
 *  - Strip inaccessible fields per running user FLS
 */
public with sharing class SecureSOQLValidator {

    public class ValidationException extends Exception {}

    // Keywords that must NEVER appear as standalone tokens in a report SOQL string.
    private static final Set<String> BANNED_TOKENS = new Set<String>{
        'INSERT','UPDATE','UPSERT','DELETE','UNDELETE','MERGE',
        'CREATE','DROP','ALTER','EXEC','EXECUTE','GRANT','REVOKE',
        'COMMIT','ROLLBACK','SAVEPOINT'
    };

    // Sync heap budget we'll consider safe (Apex sync limit is 6 MB).
    @TestVisible private static final Integer SYNC_HEAP_BUDGET_BYTES = 4 * 1024 * 1024;
    // Async heap budget (Apex async limit is 12 MB).
    @TestVisible private static final Integer ASYNC_HEAP_BUDGET_BYTES = 8 * 1024 * 1024;
    // Conservative average bytes per field per row.
    @TestVisible private static final Integer AVG_BYTES_PER_FIELD = 80;

    /**
     * Validate a SOQL string. Returns the trimmed, single-statement query.
     * Throws ValidationException on anything suspicious.
     */
    public static String validate(String soql) {
        if (String.isBlank(soql)) {
            throw new ValidationException('SOQL is blank.');
        }
        String trimmed = soql.trim();
        // Strip trailing semicolon
        if (trimmed.endsWith(';')) {
            trimmed = trimmed.substring(0, trimmed.length() - 1).trim();
        }
        // Reject multi-statement
        if (trimmed.contains(';')) {
            throw new ValidationException('Multiple statements are not allowed.');
        }
        // Must start with SELECT
        String upper = trimmed.toUpperCase();
        if (!upper.startsWith('SELECT')) {
            throw new ValidationException('Only SELECT statements are permitted.');
        }
        // Tokenize on non-word boundary and check banned keywords
        for (String tok : upper.split('[^A-Z_]+')) {
            if (BANNED_TOKENS.contains(tok)) {
                throw new ValidationException('Disallowed keyword detected: ' + tok);
            }
        }
        return trimmed;
    }

    /**
     * Convert a SELECT ... FROM X [WHERE ...] [GROUP BY ...] etc. into
     * SELECT COUNT() FROM X [WHERE ...]. Used to probe row counts cheaply.
     * Strips ORDER BY / LIMIT / OFFSET / GROUP BY clauses.
     */
    public static String toCountQuery(String soql) {
        String validated = validate(soql);
        Pattern fromPat = Pattern.compile('(?i)\\sFROM\\s');
        Matcher m = fromPat.matcher(validated);
        if (!m.find()) {
            throw new ValidationException('SOQL has no FROM clause.');
        }
        String afterFrom = validated.substring(m.start()).trim(); // "FROM X WHERE ..."
        // Drop ORDER/LIMIT/OFFSET/GROUP/HAVING from the tail
        for (String clause : new List<String>{
            '(?i)\\sGROUP\\s+BY\\s',
            '(?i)\\sHAVING\\s',
            '(?i)\\sORDER\\s+BY\\s',
            '(?i)\\sLIMIT\\s',
            '(?i)\\sOFFSET\\s'
        }) {
            Matcher cm = Pattern.compile(clause).matcher(afterFrom);
            if (cm.find()) {
                afterFrom = afterFrom.substring(0, cm.start());
            }
        }
        return 'SELECT COUNT() ' + afterFrom.trim();
    }

    /**
     * Run COUNT() probe. Returns -1 on any query exception (caller decides UX).
     */
    public static Integer probeRowCount(String soql) {
        try {
            String countQ = toCountQuery(soql);
            return Database.countQuery(countQ);
        } catch (Exception e) {
            // COUNT() failed (likely due to subquery complexity).
            // Fall back to running the actual query with LIMIT 1 to verify it's valid,
            // then return -1 to indicate "unknown but valid"
            try {
                String limitedQ = soql;
                // Replace existing LIMIT with LIMIT 1 for minimal cost
                if (limitedQ.toUpperCase().contains(' LIMIT ')) {
                    limitedQ = limitedQ.replaceAll('(?i)\\sLIMIT\\s+\\d+', ' LIMIT 1');
                } else {
                    limitedQ += ' LIMIT 1';
                }
                Database.query(limitedQ);
                // Query is valid, just couldn't COUNT it - return -1 to indicate "unknown"
                return -1;
            } catch (Exception e2) {
                // Query itself is invalid - return -1 with the actual error logged
                System.debug(LoggingLevel.WARN, 'Query probe failed: ' + e2.getMessage());
                return -1;
            }
        }
    }

    /**
     * Heuristic heap-cost estimate.
     */
    public static Integer estimateHeapBytes(Integer rowCount, Integer fieldCount) {
        Integer rows = rowCount == null ? 0 : rowCount;
        Integer fields = fieldCount == null ? 1 : fieldCount;
        return rows * fields * AVG_BYTES_PER_FIELD;
    }

    /**
     * Throws if estimated cost would push us past safe heap headroom.
     */
    public static void assertHeapHeadroom(Integer rowCount, Integer fieldCount) {
        Integer estimate = estimateHeapBytes(rowCount, fieldCount);
        Integer budget = System.isBatch() || System.isFuture() || System.isQueueable() || System.isScheduled()
            ? ASYNC_HEAP_BUDGET_BYTES
            : SYNC_HEAP_BUDGET_BYTES;
        Integer alreadyUsed = Limits.getHeapSize();
        if ((estimate + alreadyUsed) > budget) {
            throw new ValidationException(
                'Estimated heap (' + estimate + ' bytes) plus current usage exceeds budget (' + budget + ' bytes). ' +
                'Switch to client-side execution or apply more selective filters.'
            );
        }
    }

    /**
     * FLS strip wrapper. Returns only fields the running user can READ.
     */
    public static List<SObject> enforceFLS(List<SObject> records) {
        if (records == null || records.isEmpty()) {
            return records;
        }
        SObjectAccessDecision decision = Security.stripInaccessible(AccessType.READABLE, records);
        return decision.getRecords();
    }
}
