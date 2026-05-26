@IsTest
private class PromptSOQLGeneratorTest {

    @IsTest
    static void generateSOQL_returnsValidatedQuery() {
        PromptSOQLGenerator.stubResponse = 'SELECT Id, Name FROM Account LIMIT 50';
        Test.startTest();
        PromptSOQLGenerator.GenerationResult r = PromptSOQLGenerator.generateSOQL('top accounts', 'Account');
        Test.stopTest();
        System.assertEquals(true, r.valid);
        System.assertEquals('SELECT Id, Name FROM Account LIMIT 50', r.soql);
    }

    @IsTest
    static void generateSOQL_flagsInvalid() {
        PromptSOQLGenerator.stubResponse = 'DELETE FROM Account';
        Test.startTest();
        PromptSOQLGenerator.GenerationResult r = PromptSOQLGenerator.generateSOQL('bad', 'Account');
        Test.stopTest();
        System.assertEquals(false, r.valid);
        System.assertNotEquals(null, r.validationMessage);
    }

    @IsTest
    static void generateSOQL_rejectsBadInputs() {
        try {
            PromptSOQLGenerator.generateSOQL('', 'Account');
            System.assert(false, 'Expected exception');
        } catch (AuraHandledException e) { /* expected */ }
        try {
            PromptSOQLGenerator.generateSOQL('hi', '');
            System.assert(false, 'Expected exception');
        } catch (AuraHandledException e) { /* expected */ }
    }

    @IsTest
    static void generateSOQL_rejectsUnknownSObject() {
        try {
            PromptSOQLGenerator.generateSOQL('hi', 'NoSuchObject__c');
            System.assert(false, 'Expected exception');
        } catch (AuraHandledException e) { /* expected */ }
    }

    @IsTest
    static void buildHeuristicSoql_appliesAmountGreaterThan() {
        Set<String> fields = new Set<String>{ 'Id', 'Name', 'AccountId', 'Amount', 'StageName', 'CloseDate' };
        String soql = PromptSOQLGenerator.buildHeuristicSoql(
            'show me opportunities with amount greater than 100', 'Opportunity', fields
        );
        System.assert(soql.containsIgnoreCase('WHERE Amount > 100'), 'Expected amount filter, got: ' + soql);
    }

    @IsTest
    static void buildHeuristicSoql_appliesAmountLessThan() {
        Set<String> fields = new Set<String>{ 'Id', 'Name', 'AccountId', 'Amount', 'StageName' };
        String soql = PromptSOQLGenerator.buildHeuristicSoql(
            'opportunities with amount less than 50000', 'Opportunity', fields
        );
        System.assert(soql.containsIgnoreCase('Amount < 50000'), 'Expected amount filter, got: ' + soql);
    }

    @IsTest
    static void buildHeuristicSoql_appliesOpenFilter() {
        Set<String> fields = new Set<String>{ 'Id', 'Name', 'AccountId', 'Amount', 'StageName', 'IsClosed' };
        String soql = PromptSOQLGenerator.buildHeuristicSoql(
            'all open opportunities', 'Opportunity', fields
        );
        System.assert(soql.containsIgnoreCase('IsClosed = false'), 'Expected open filter, got: ' + soql);
    }

    @IsTest
    static void buildHeuristicSoql_appliesLastNDaysFilter() {
        Set<String> fields = new Set<String>{ 'Id', 'Name', 'CreatedDate' };
        String soql = PromptSOQLGenerator.buildHeuristicSoql(
            'accounts created in the last 30 days', 'Account', fields
        );
        System.assert(soql.containsIgnoreCase('LAST_N_DAYS:30'), 'Expected date filter, got: ' + soql);
    }

    @IsTest
    static void buildHeuristicSoql_noFilterWhenNoMatch() {
        Set<String> fields = new Set<String>{ 'Id', 'Name' };
        String soql = PromptSOQLGenerator.buildHeuristicSoql(
            'show me all accounts', 'Account', fields
        );
        System.assert(!soql.containsIgnoreCase('WHERE'), 'Expected no WHERE clause, got: ' + soql);
        System.assert(soql.startsWithIgnoreCase('SELECT Id'), 'Expected SELECT Id, got: ' + soql);
    }

    @IsTest
    static void generateSOQL_heuristicUsedWhenNoStub() {
        // No stubResponse set — test path should now use heuristic, not bare SELECT Id, Name
        PromptSOQLGenerator.stubResponse = null;
        Test.startTest();
        PromptSOQLGenerator.GenerationResult r = PromptSOQLGenerator.generateSOQL(
            'open opportunities with amount greater than 500', 'Opportunity'
        );
        Test.stopTest();
        System.assert(r.soql.containsIgnoreCase('Amount'), 'Heuristic should include Amount field');
    }
}
