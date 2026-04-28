# Backlog for AG-1 Create Opportunity Update Component UI Only

## Features to Implement
Build a UI-only Lightning Web Component for the Account record page that displays mock Opportunity cards grouped by stage and supports drag-and-drop movement between stage columns with immediate visual updates and success toast feedback.

## Technical Notes
- Scope is mockup only: no Apex classes, no server calls, and no tests in this story.
- Use mock Opportunity data in the LWC JavaScript controller.
- Component should be desktop-first and placed in a new tab labeled Opportunities on Account_Record_Page_Three_Column.
- Keep stage columns explicit: Needs Analysis, Qualification, Negotiation, Closed Won, Closed Lost.
- Account_Record_Page_Three_Column was not found in agentscriptdev; implemented on SDO_Account_Default (Account record page) as closest valid target.

## Metadata to Create/Modify and the order to create them
- Lightning Web Components: opportunityStageBoard
- FlexiPages: SDO_Account_Default

## Steps to Implement Features
- [x] Step 1: Create new LWC bundle opportunityStageBoard with mock Opportunity dataset and stage-column model.
- [x] Step 2: Build LWC template with stage columns and Opportunity cards showing Name and Amount.
- [x] Step 3: Implement drag-and-drop handlers to move cards between columns and update the card stage in local state.
- [x] Step 4: Add success toast notification after drop and include visual drag-over feedback for valid drop zones.
- [x] Step 5: Expose LWC for Lightning App Builder with correct meta configuration.
- [x] Step 6: Update SDO_Account_Default to add a new Opportunities tab and place the component in that tab.
- [x] Step 7: Create/update manifest package.xml entries for modified metadata.
