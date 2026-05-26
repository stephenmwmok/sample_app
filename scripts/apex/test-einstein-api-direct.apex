// Test the Einstein API directly with minimal input
System.debug('=== Direct Einstein API Test ===');

try {
    // Create a minimal test input
    Map<String, ConnectApi.WrappedValue> inputs = new Map<String, ConnectApi.WrappedValue>();
    
    ConnectApi.WrappedValue testInput = new ConnectApi.WrappedValue();
    testInput.value = 'Generate a simple SOQL query: SELECT Id, Name FROM Account LIMIT 10';
    inputs.put('Input:naturalLanguageDescription', testInput);
    
    ConnectApi.WrappedValue sObjectInput = new ConnectApi.WrappedValue();
    sObjectInput.value = 'Account';
    inputs.put('Input:targetSObject', sObjectInput);
    
    ConnectApi.WrappedValue fieldsInput = new ConnectApi.WrappedValue();
    fieldsInput.value = 'Id,Name,Industry';
    inputs.put('Input:availableFields', fieldsInput);
    
    System.debug('Creating request body...');
    ConnectApi.EinsteinPromptTemplateGenerationsInput body = new ConnectApi.EinsteinPromptTemplateGenerationsInput();
    body.inputParams = inputs;
    body.isPreview = true;
    
    System.debug('Request body created. Calling generateMessagesForPromptTemplate...');
    System.debug('Template name: Generate_Report_SOQL');
    System.debug('isPreview: ' + body.isPreview);
    System.debug('Number of input params: ' + inputs.size());
    
    ConnectApi.EinsteinPromptTemplateGenerationsRepresentation resp =
        ConnectApi.EinsteinLLM.generateMessagesForPromptTemplate('Generate_Report_SOQL', body);
    
    System.debug('SUCCESS! Response received');
    System.debug('Response: ' + resp);
    if (resp.generations != null && !resp.generations.isEmpty()) {
        System.debug('Generated text: ' + resp.generations[0].text);
    } else {
        System.debug('No generations in response');
    }
    
} catch (Exception e) {
    System.debug('ERROR: ' + e.getMessage());
    System.debug('Error type: ' + e.getTypeName());
    System.debug('Stack trace: ' + e.getStackTraceString());
}
