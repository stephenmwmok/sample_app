/**
 * FlowPromptInvoker
 * Test wrapper to see if Prompt templates work when invoked via InvocableMethod
 * from a Flow context vs direct Apex calls.
 */
public with sharing class FlowPromptInvoker {

    public class PromptRequest {
        @InvocableVariable(label='Natural Language Description' required=true)
        public String naturalLanguageDescription;
        
        @InvocableVariable(label='Target SObject' required=true)
        public String targetSObject;
        
        @InvocableVariable(label='Available Fields' required=true)
        public String availableFields;
    }
    
    public class PromptResult {
        @InvocableVariable(label='Generated SOQL')
        public String generatedSOQL;
        
        @InvocableVariable(label='Success')
        public Boolean success;
        
        @InvocableVariable(label='Error Message')
        public String errorMessage;
    }
    
    @InvocableMethod(label='Invoke Prompt Template via ConnectApi' 
                     description='Calls the Generate_Report_SOQL prompt template using ConnectApi'
                     category='Einstein')
    public static List<PromptResult> invokePromptTemplate(List<PromptRequest> requests) {
        List<PromptResult> results = new List<PromptResult>();
        
        for (PromptRequest req : requests) {
            PromptResult result = new PromptResult();
            result.success = false;
            
            try {
                // Build enriched input
                String enrichedNl =
                    'Generate a SOQL SELECT query for the ' + req.targetSObject + ' sObject.\n' +
                    'User request: "' + req.naturalLanguageDescription + '"\n' +
                    'Instructions:\n' +
                    '- Extract all filter conditions from the request and include them as WHERE predicates.\n' +
                    '- Select only the most relevant fields from the available fields list.\n' +
                    '- Include LIMIT 2000.\n' +
                    '- Return ONLY the SOQL query, no markdown, no explanation.';
                
                // Create ConnectApi inputs
                Map<String, ConnectApi.WrappedValue> inputs = new Map<String, ConnectApi.WrappedValue>();
                
                ConnectApi.WrappedValue nlV = new ConnectApi.WrappedValue();
                nlV.value = enrichedNl;
                inputs.put('Input:naturalLanguageDescription', nlV);
                
                ConnectApi.WrappedValue soV = new ConnectApi.WrappedValue();
                soV.value = req.targetSObject;
                inputs.put('Input:targetSObject', soV);
                
                ConnectApi.WrappedValue fV = new ConnectApi.WrappedValue();
                fV.value = req.availableFields;
                inputs.put('Input:availableFields', fV);
                
                // Call the template
                ConnectApi.EinsteinPromptTemplateGenerationsInput body = 
                    new ConnectApi.EinsteinPromptTemplateGenerationsInput();
                body.inputParams = inputs;
                body.isPreview = true;
                
                System.debug('FlowPromptInvoker: Calling template with isPreview=true');
                ConnectApi.EinsteinPromptTemplateGenerationsRepresentation resp =
                    ConnectApi.EinsteinLLM.generateMessagesForPromptTemplate('Generate_Report_SOQL', body);
                
                if (resp != null && resp.generations != null && !resp.generations.isEmpty()) {
                    String raw = resp.generations[0].text.trim();
                    result.generatedSOQL = raw;
                    result.success = true;
                    System.debug('FlowPromptInvoker: SUCCESS - Generated: ' + raw);
                } else {
                    result.errorMessage = 'No generations returned from template';
                    System.debug(LoggingLevel.WARN, 'FlowPromptInvoker: No generations in response');
                }
            } catch (Exception e) {
                result.errorMessage = e.getMessage();
                System.debug(LoggingLevel.ERROR, 'FlowPromptInvoker: ERROR - ' + e.getMessage());
                System.debug(LoggingLevel.ERROR, 'Stack: ' + e.getStackTraceString());
            }
            
            results.add(result);
        }
        
        return results;
    }
}
