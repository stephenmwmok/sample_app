// Test 1: Numeric filter (should extract WHERE clause)
String nl1 = 'show me all accounts with opportunity amounts greater than 100';
PromptSOQLGenerator.GenerationResult result1 = PromptSOQLGenerator.generateSOQL(nl1, 'Opportunity');
System.debug('=== Test 1: Opportunity with Amount > 100 ===');
System.debug('Query: ' + result1.soql);
System.debug('Valid: ' + result1.valid);
System.debug('Has WHERE: ' + result1.soql.toUpperCase().contains(' WHERE '));
System.debug('');

// Test 2: Same query on Account (should have no WHERE since Account has no Amount field)
PromptSOQLGenerator.GenerationResult result2 = PromptSOQLGenerator.generateSOQL(nl1, 'Account');
System.debug('=== Test 2: Account with same query ===');
System.debug('Query: ' + result2.soql);
System.debug('Valid: ' + result2.valid);
System.debug('Has WHERE: ' + result2.soql.toUpperCase().contains(' WHERE '));
System.debug('');

// Test 3: Open opportunities (should extract status filter)
String nl3 = 'show me all open opportunities';
PromptSOQLGenerator.GenerationResult result3 = PromptSOQLGenerator.generateSOQL(nl3, 'Opportunity');
System.debug('=== Test 3: Open Opportunities ===');
System.debug('Query: ' + result3.soql);
System.debug('Valid: ' + result3.valid);
System.debug('Has WHERE: ' + result3.soql.toUpperCase().contains(' WHERE '));
System.debug('');

// Test 4: Date range (should extract date filter)
String nl4 = 'show me opportunities created last 30 days';
PromptSOQLGenerator.GenerationResult result4 = PromptSOQLGenerator.generateSOQL(nl4, 'Opportunity');
System.debug('=== Test 4: Opportunities from last 30 days ===');
System.debug('Query: ' + result4.soql);
System.debug('Valid: ' + result4.valid);
System.debug('Has WHERE: ' + result4.soql.toUpperCase().contains(' WHERE '));
System.debug('');

// Test 5: Accounts with revenue filter
String nl5 = 'accounts with annual revenue greater than 1000000';
PromptSOQLGenerator.GenerationResult result5 = PromptSOQLGenerator.generateSOQL(nl5, 'Account');
System.debug('=== Test 5: Accounts with Revenue > 1M ===');
System.debug('Query: ' + result5.soql);
System.debug('Valid: ' + result5.valid);
System.debug('Has WHERE: ' + result5.soql.toUpperCase().contains(' WHERE '));
