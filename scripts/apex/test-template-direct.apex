// Test direct template invocation
try {
    ConnectApi.EinsteinPromptTemplateGenerationsInput body = new ConnectApi.EinsteinPromptTemplateGenerationsInput();
    
    Map<String, ConnectApi.WrappedValue> inputs = new Map<String, ConnectApi.WrappedValue>();
    ConnectApi.WrappedValue nlV = new ConnectApi.WrappedValue();
    nlV.value = 'show me opportunities with amounts greater than 50000';
    inputs.put('Input:naturalLanguageDescription', nlV);
    
    ConnectApi.WrappedValue soV = new ConnectApi.WrappedValue();
    soV.value = 'Opportunity';
    inputs.put('Input:targetSObject', soV);
    
    ConnectApi.WrappedValue fV = new ConnectApi.WrappedValue();
    fV.value = 'Id,Name,Amount,StageName,CloseDate';
    inputs.put('Input:availableFields', fV);
    
    body.inputParams = inputs;
    body.isPreview = false;
    
    System.debug('Calling template...');
    ConnectApi.EinsteinPromptTemplateGenerationsRepresentation resp = 
        ConnectApi.EinsteinLLM.generateMessagesForPromptTemplate('Generate_Report_SOQL', body);
    
    System.debug('Response: ' + resp);
    if (resp != null && resp.generations != null && !resp.generations.isEmpty()) {
        System.debug('Generated SOQL: ' + resp.generations[0].text);
    }
} catch (Exception e) {
    System.debug('Error: ' + e.getMessage());
    System.debug('Type: ' + e.getTypeName());
    System.debug('Stack: ' + e.getStackTraceString());
}
