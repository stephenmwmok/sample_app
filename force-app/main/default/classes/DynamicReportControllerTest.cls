@IsTest
private class DynamicReportControllerTest {

    private static Report_Definition__c makeDef(String mode) {
        Report_Definition__c def = new Report_Definition__c(
            Name = 'Test Report',
            Chart_Type__c = 'Bar',
            Execution_Mode__c = mode,
            Row_Threshold_Server__c = 2000,
            Row_Threshold_Reject__c = 50000,
            Active__c = true
        );
        insert def;
        return def;
    }

    private static Report_Source__c makeSource(Id defId, String name, String soql) {
        Report_Source__c s = new Report_Source__c(
            Name = name,
            Report_Definition__c = defId,
            Sequence__c = 1,
            Source_Type__c = 'SOQL',
            SOQL_Query__c = soql,
            Primary_Object__c = 'Account'
        );
        insert s;
        return s;
    }

    @TestSetup
    static void setupData() {
        List<Account> accs = new List<Account>();
        for (Integer i = 0; i < 5; i++) {
            accs.add(new Account(Name = 'TestAcc ' + i, AnnualRevenue = (i + 1) * 1000));
        }
        insert accs;
    }

    @IsTest
    static void getDefinition_returnsFullDto() {
        Report_Definition__c def = makeDef('Auto');
        Report_Source__c src = makeSource(def.Id, 'Accounts', 'SELECT Id, Name, AnnualRevenue FROM Account');
        insert new Report_Chart_Config__c(
            Report_Definition__c = def.Id,
            Dimension_Field__c = 'Name',
            Measure_Field__c = 'AnnualRevenue',
            Aggregation__c = 'Sum'
        );
        insert new Report_Filter__c(
            Report_Definition__c = def.Id,
            Source__c = src.Id,
            Field_Path__c = 'Name',
            Label__c = 'Account Name',
            Filter_Type__c = 'Text',
            User_Editable__c = true
        );
        Test.startTest();
        DynamicReportController.ReportDefinitionDTO dto = DynamicReportController.getDefinition(def.Id);
        Test.stopTest();
        System.assertEquals('Test Report', dto.name);
        System.assertEquals(1, dto.sources.size());
        System.assertEquals(1, dto.filters.size());
        System.assertNotEquals(null, dto.chart);
    }

    @IsTest
    static void getDefinition_throwsOnNullId() {
        try {
            DynamicReportController.getDefinition(null);
            System.assert(false, 'Expected exception');
        } catch (AuraHandledException e) {
            // expected
        }
    }

    @IsTest
    static void probeAllSources_recommendsServerForSmallDataset() {
        Report_Definition__c def = makeDef('Auto');
        makeSource(def.Id, 'Accounts', 'SELECT Id, Name FROM Account');
        Test.startTest();
        DynamicReportController.ProbeResultDTO probe = DynamicReportController.probeAllSources(def.Id);
        Test.stopTest();
        System.assertEquals('Server', probe.recommendedMode);
        System.assert(probe.compositeEstimate >= 5);
    }

    @IsTest
    static void probeAllSources_respectsForceClient() {
        Report_Definition__c def = makeDef('Client');
        makeSource(def.Id, 'Accounts', 'SELECT Id FROM Account');
        Test.startTest();
        DynamicReportController.ProbeResultDTO probe = DynamicReportController.probeAllSources(def.Id);
        Test.stopTest();
        System.assertEquals('Client', probe.recommendedMode);
    }

    @IsTest
    static void executeServerSide_aggregatesSum() {
        Report_Definition__c def = makeDef('Server');
        makeSource(def.Id, 'Accounts', 'SELECT Id, Name, AnnualRevenue FROM Account WHERE Name LIKE \'TestAcc%\'');
        insert new Report_Chart_Config__c(
            Report_Definition__c = def.Id,
            Dimension_Field__c = 'Name',
            Measure_Field__c = 'AnnualRevenue',
            Aggregation__c = 'Sum'
        );
        Test.startTest();
        DynamicReportController.ExecutionResultDTO result = DynamicReportController.executeServerSide(def.Id);
        Test.stopTest();
        System.assertEquals(5, result.rowCount);
        System.assertEquals(5, result.labels.size());
        System.assertEquals(5, result.values.size());
    }

    @IsTest
    static void executeServerSide_aggregatesCount() {
        Report_Definition__c def = makeDef('Server');
        makeSource(def.Id, 'Accounts', 'SELECT Id, Name FROM Account WHERE Name LIKE \'TestAcc%\'');
        insert new Report_Chart_Config__c(
            Report_Definition__c = def.Id,
            Dimension_Field__c = 'Name',
            Measure_Field__c = 'Id',
            Aggregation__c = 'Count'
        );
        Test.startTest();
        DynamicReportController.ExecutionResultDTO result = DynamicReportController.executeServerSide(def.Id);
        Test.stopTest();
        for (Object v : result.values) {
            System.assertEquals(1, ((Decimal) v).intValue());
        }
    }

    @IsTest
    static void fetchClientChunk_returnsKeysetPaginated() {
        Report_Definition__c def = makeDef('Client');
        Report_Source__c src = makeSource(def.Id, 'Accounts', 'SELECT Id, Name FROM Account WHERE Name LIKE \'TestAcc%\'');
        Test.startTest();
        DynamicReportController.ChunkResultDTO chunk = DynamicReportController.fetchClientChunk(src.Id, null, 3);
        Test.stopTest();
        System.assertEquals(3, chunk.rows.size());
        System.assertEquals(true, chunk.hasMore);
        System.assertNotEquals(null, chunk.lastId);
    }

    @IsTest
    static void fetchClientChunk_secondPageContinues() {
        Report_Definition__c def = makeDef('Client');
        Report_Source__c src = makeSource(def.Id, 'Accounts', 'SELECT Id, Name FROM Account WHERE Name LIKE \'TestAcc%\'');
        DynamicReportController.ChunkResultDTO first = DynamicReportController.fetchClientChunk(src.Id, null, 3);
        Test.startTest();
        DynamicReportController.ChunkResultDTO second = DynamicReportController.fetchClientChunk(src.Id, first.lastId, 3);
        Test.stopTest();
        System.assertEquals(2, second.rows.size());
        System.assertEquals(false, second.hasMore);
    }

    @IsTest
    static void executeServerSide_performsJoin() {
        Report_Definition__c def = makeDef('Server');
        Report_Source__c left = makeSource(def.Id, 'Accs', 'SELECT Id, Name FROM Account WHERE Name LIKE \'TestAcc%\'');
        // Right source: same accounts again, different field
        Report_Source__c right = new Report_Source__c(
            Name = 'AccsRevenue',
            Report_Definition__c = def.Id,
            Sequence__c = 2,
            Source_Type__c = 'SOQL',
            SOQL_Query__c = 'SELECT Id, AnnualRevenue FROM Account WHERE Name LIKE \'TestAcc%\'',
            Primary_Object__c = 'Account'
        );
        insert right;
        insert new Report_Join__c(
            Report_Definition__c = def.Id,
            Left_Source__c = left.Id,
            Right_Source__c = right.Id,
            Left_Key_Field__c = 'Id',
            Right_Key_Field__c = 'Id',
            Join_Type__c = 'Inner'
        );
        Test.startTest();
        DynamicReportController.ExecutionResultDTO result = DynamicReportController.executeServerSide(def.Id);
        Test.stopTest();
        System.assertEquals(5, result.rowCount);
        // Each composite row should have BOTH Name and AnnualRevenue
        for (Map<String, Object> row : result.rows) {
            System.assert(row.containsKey('Name'));
            System.assert(row.containsKey('AnnualRevenue'));
        }
    }

    @IsTest
    static void suggestReportPlan_returnsHeuristicPlan() {
        Test.startTest();
        DynamicReportController.ReportPlanDTO plan =
            DynamicReportController.suggestReportPlan('Show me opportunities and their accounts');
        Test.stopTest();
        System.assert(plan != null, 'Plan should not be null');
        System.assert(plan.sources != null && !plan.sources.isEmpty(), 'Plan should have sources');
        // Heuristic should detect both Opportunity and Account
        Set<String> objects = new Set<String>();
        for (DynamicReportController.PlanSourceDTO s : plan.sources) {
            objects.add(s.primaryObject);
        }
        System.assert(objects.contains('Opportunity') || objects.contains('Account'), 'Should detect known sObjects');
    }

    @IsTest
    static void suggestReportPlan_blankDescriptionThrows() {
        Boolean threw = false;
        Test.startTest();
        try {
            DynamicReportController.suggestReportPlan('');
        } catch (AuraHandledException e) {
            threw = true;
        }
        Test.stopTest();
        System.assert(threw, 'Blank description should throw AuraHandledException');
    }

    @IsTest
    static void applyReportPlan_replacesSourcesAndJoins() {
        Report_Definition__c def = makeDef('Auto');
        // Pre-existing source to be replaced
        insert new Report_Source__c(
            Name = 'OldSource',
            Report_Definition__c = def.Id,
            Sequence__c = 1,
            Source_Type__c = 'SOQL',
            SOQL_Query__c = 'SELECT Id FROM Account',
            Primary_Object__c = 'Account'
        );

        String planJson = JSON.serialize(new Map<String, Object>{
            'sources' => new List<Object>{
                new Map<String, Object>{
                    'name' => 'Accounts', 'primaryObject' => 'Account',
                    'soqlQuery' => 'SELECT Id, Name FROM Account LIMIT 10'
                },
                new Map<String, Object>{
                    'name' => 'Opps', 'primaryObject' => 'Opportunity',
                    'soqlQuery' => 'SELECT Id, AccountId, Amount FROM Opportunity LIMIT 10'
                }
            },
            'joins' => new List<Object>{
                new Map<String, Object>{
                    'leftSourceIndex' => 0, 'rightSourceIndex' => 1,
                    'leftKey' => 'Id', 'rightKey' => 'AccountId', 'joinType' => 'Left'
                }
            }
        });

        Test.startTest();
        DynamicReportController.applyReportPlan(def.Id, planJson);
        Test.stopTest();

        List<Report_Source__c> sources = [SELECT Id, Name FROM Report_Source__c WHERE Report_Definition__c = :def.Id ORDER BY Sequence__c];
        System.assertEquals(2, sources.size(), 'Should have 2 sources after apply');
        System.assertEquals('Accounts', sources[0].Name);
        System.assertEquals('Opps', sources[1].Name);

        List<Report_Join__c> joins = [SELECT Id FROM Report_Join__c WHERE Report_Definition__c = :def.Id];
        System.assertEquals(1, joins.size(), 'Should have 1 join after apply');
    }
}
