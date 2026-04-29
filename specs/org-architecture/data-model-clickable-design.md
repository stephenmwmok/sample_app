# Design - Clickable Data Model HTML

## Feature
Convert the OTIP data model slide into an interactive HTML page where users can click objects to view definitions, type (standard/custom), and key relationships.

## Requirements Source
- User-provided diagram image: templates/Sample Data Model.png
- Output path: specs/org-architecture/data-model-clickable.html
- Interactivity: Clickable nodes with popovers/details panel

## Backlog

### Features to Implement
- Recreate major object groupings from the source model as an interactive web diagram.
- Provide click interactions for each object node.
- Preserve the legend semantics for object category and object type.

### Technical Notes
- Use a single self-contained HTML file.
- Use Mermaid flowchart for topology readability and simple maintenance.
- Use custom color classes to match the source model groupings.
- Implement node click handling with a details panel and lightweight highlighting.
- Keep it static and framework-free.

### Metadata to Create/Modify and Order
- LWC/Apex/Object metadata: none (documentation-only artifact).
- Files:
  1. specs/org-architecture/data-model-clickable.html (new)

### Steps to Implement Features
- [ ] Build page layout with title, legend, and interactive diagram region.
- [ ] Recreate core entities and representative relationships from each group.
- [ ] Add click callbacks for nodes and render detail content in side panel.
- [ ] Add responsive styling for desktop/mobile and reduced motion support.
- [ ] Validate in browser and ensure diagram is readable/usable.

## Metadata Ownership Matrix
- Single-story implementation; no subagent split required.

## Dependency Order
1. Diagram structure
2. Styling/theme and legend
3. Click interactions and details panel
4. Final responsiveness and verification

## Risks
- The source slide has dense relationships; exact 1:1 edge replication may reduce readability.
- Mitigation: keep representative primary relationships and attach relationship notes in detail panel.
