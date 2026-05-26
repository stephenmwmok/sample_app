// Check Einstein setup and permissions
System.debug('=== Einstein Setup Check ===');

// Check current user permissions
Id userId = UserInfo.getUserId();
System.debug('Current User ID: ' + userId);
System.debug('Profile: ' + UserInfo.getProfileId());

// Check for Einstein-related permission set assignments
List<PermissionSetAssignment> psas = [
    SELECT PermissionSet.Name, PermissionSet.Label
    FROM PermissionSetAssignment
    WHERE AssigneeId = :userId
    AND PermissionSet.Name LIKE '%Einstein%'
];
System.debug('Einstein Permission Sets (' + psas.size() + '):');
for (PermissionSetAssignment psa : psas) {
    System.debug('  - ' + psa.PermissionSet.Label + ' (' + psa.PermissionSet.Name + ')');
}

// Check if GenAI permissions exist
List<PermissionSetAssignment> genAiPsas = [
    SELECT PermissionSet.Name, PermissionSet.Label
    FROM PermissionSetAssignment
    WHERE AssigneeId = :userId
    AND (PermissionSet.Name LIKE '%GenAI%' OR PermissionSet.Name LIKE '%Prompt%')
];
System.debug('GenAI/Prompt Permission Sets (' + genAiPsas.size() + '):');
for (PermissionSetAssignment psa : genAiPsas) {
    System.debug('  - ' + psa.PermissionSet.Label + ' (' + psa.PermissionSet.Name + ')');
}

// Try to list available prompt templates
try {
    List<SObject> templates = Database.query('SELECT Id, DeveloperName FROM GenAiPromptTemplate LIMIT 10');
    System.debug('Found ' + templates.size() + ' prompt templates');
} catch (Exception e) {
    System.debug('Cannot query GenAiPromptTemplate: ' + e.getMessage());
}
