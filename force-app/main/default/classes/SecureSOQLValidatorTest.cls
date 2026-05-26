@IsTest
private class SecureSOQLValidatorTest {

    @IsTest
    static void validate_acceptsSimpleSelect() {
        String result = SecureSOQLValidator.validate('SELECT Id, Name FROM Account LIMIT 10');
        System.assertEquals('SELECT Id, Name FROM Account LIMIT 10', result);
    }

    @IsTest
    static void validate_stripsTrailingSemicolon() {
        String result = SecureSOQLValidator.validate('SELECT Id FROM Account;');
        System.assertEquals('SELECT Id FROM Account', result);
    }

    @IsTest
    static void validate_rejectsBlank() {
        try {
            SecureSOQLValidator.validate('   ');
            System.assert(false, 'Expected exception');
        } catch (SecureSOQLValidator.ValidationException e) {
            System.assert(e.getMessage().contains('blank'));
        }
    }

    @IsTest
    static void validate_rejectsMultiStatement() {
        try {
            SecureSOQLValidator.validate('SELECT Id FROM Account; DELETE Account');
            System.assert(false, 'Expected exception');
        } catch (SecureSOQLValidator.ValidationException e) {
            System.assert(e.getMessage().contains('Multiple'));
        }
    }

    @IsTest
    static void validate_rejectsNonSelect() {
        try {
            SecureSOQLValidator.validate('UPDATE Account SET Name = X');
            System.assert(false, 'Expected exception');
        } catch (SecureSOQLValidator.ValidationException e) {
            System.assert(e.getMessage().contains('SELECT'));
        }
    }

    @IsTest
    static void validate_rejectsBannedKeyword() {
        try {
            SecureSOQLValidator.validate('SELECT Id FROM Account WHERE Name = \'X\' DELETE Account');
            System.assert(false, 'Expected exception');
        } catch (SecureSOQLValidator.ValidationException e) {
            System.assert(e.getMessage().contains('Disallowed'));
        }
    }

    @IsTest
    static void toCountQuery_stripsTailClauses() {
        String c = SecureSOQLValidator.toCountQuery(
            'SELECT Id, Name FROM Account WHERE CreatedDate = TODAY ORDER BY Name LIMIT 100 OFFSET 0'
        );
        System.assertEquals('SELECT COUNT() FROM Account WHERE CreatedDate = TODAY', c);
    }

    @IsTest
    static void toCountQuery_handlesGroupBy() {
        String c = SecureSOQLValidator.toCountQuery(
            'SELECT StageName, COUNT(Id) FROM Opportunity GROUP BY StageName HAVING COUNT(Id) > 1'
        );
        System.assertEquals('SELECT COUNT() FROM Opportunity', c);
    }

    @IsTest
    static void probeRowCount_returnsActualCount() {
        insert new Account(Name = 'Probe1');
        insert new Account(Name = 'Probe2');
        Test.startTest();
        Integer n = SecureSOQLValidator.probeRowCount('SELECT Id FROM Account');
        Test.stopTest();
        System.assert(n >= 2, 'Expected at least 2 accounts, got ' + n);
    }

    @IsTest
    static void probeRowCount_returnsNegativeOnError() {
        Integer n = SecureSOQLValidator.probeRowCount('SELECT Id FROM NoSuchObject__c');
        System.assertEquals(-1, n);
    }

    @IsTest
    static void estimateHeapBytes_computesProduct() {
        Integer bytes = SecureSOQLValidator.estimateHeapBytes(100, 5);
        System.assertEquals(100 * 5 * 80, bytes);
    }

    @IsTest
    static void estimateHeapBytes_handlesNulls() {
        System.assertEquals(0, SecureSOQLValidator.estimateHeapBytes(null, null));
    }

    @IsTest
    static void assertHeapHeadroom_throwsWhenOver() {
        try {
            SecureSOQLValidator.assertHeapHeadroom(1000000, 50);
            System.assert(false, 'Expected exception');
        } catch (SecureSOQLValidator.ValidationException e) {
            System.assert(e.getMessage().contains('heap'));
        }
    }

    @IsTest
    static void assertHeapHeadroom_passesForSmallQuery() {
        SecureSOQLValidator.assertHeapHeadroom(10, 5);
        // No exception expected
    }

    @IsTest
    static void enforceFLS_returnsRecords() {
        Account a = new Account(Name = 'FLS Test');
        insert a;
        List<SObject> result = SecureSOQLValidator.enforceFLS(new List<SObject>{ a });
        System.assertEquals(1, result.size());
    }

    @IsTest
    static void enforceFLS_handlesEmpty() {
        System.assertEquals(0, SecureSOQLValidator.enforceFLS(new List<SObject>()).size());
        System.assertEquals(null, SecureSOQLValidator.enforceFLS(null));
    }
}
