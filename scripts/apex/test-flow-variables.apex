// Test direct flow invocation and inspect all variables
String nl = 'list all accounts with opportunities amount over 100';
String sObj = 'Opportunity';
String fields = 'Id,Name,Amount';

Map<String, Object> flowInputs = new Map<String, Object>();
flowInputs.put('varNaturalLanguageDescription', nl);
flowInputs.put('varTargetSObject', sObj);
flowInputs.put('varAvailableFields', fields);

System.debug('=== Invoking Flow ===');
Flow.Interview flowInterview = Flow.Interview.createInterview('Invoke_Prompt_Template_SOQL', flowInputs);
flowInterview.start();

System.debug('=== Flow Completed ===');
System.debug('All variable values:');

// Try different variable name patterns
String[] varNames = new String[]{
    'varGeneratedSOQL',
    'Generate_Report_SOQL_Action',
    'Generate_Report_SOQL_Action.promptResponse',
    'promptResponse',
    'Generate_Report_SOQL_Action_promptResponse'
};

for (String varName : varNames) {
    try {
        Object val = flowInterview.getVariableValue(varName);
        System.debug('  ' + varName + ' = ' + val);
    } catch (Exception e) {
        System.debug('  ' + varName + ' = ERROR: ' + e.getMessage());
    }
}
