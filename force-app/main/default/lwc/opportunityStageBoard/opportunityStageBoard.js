import { LightningElement, track } from 'lwc';
import { ShowToastEvent } from 'lightning/platformShowToastEvent';

const STAGES = [
    'Needs Analysis',
    'Qualification',
    'Negotiation',
    'Closed Won',
    'Closed Lost'
];

const MOCK_OPPORTUNITIES = [
    { id: 'opp-001', name: 'Acme Renewal', amount: 145000, stage: 'Needs Analysis' },
    { id: 'opp-002', name: 'Global Logistics Expansion', amount: 320000, stage: 'Qualification' },
    { id: 'opp-003', name: 'Northwind Security Upgrade', amount: 98000, stage: 'Qualification' },
    { id: 'opp-004', name: 'Universal Media Platform', amount: 410000, stage: 'Negotiation' },
    { id: 'opp-005', name: 'Pilot Mobility Rollout', amount: 72000, stage: 'Closed Won' },
    { id: 'opp-006', name: 'Legacy Migration Discovery', amount: 56000, stage: 'Closed Lost' }
];

export default class OpportunityStageBoard extends LightningElement {
    @track opportunities = MOCK_OPPORTUNITIES;
    draggedOpportunityId;

    get columns() {
        return STAGES.map((stageName) => {
            const stageOpportunities = this.opportunities
                .filter((opportunity) => opportunity.stage === stageName)
                .map((opportunity) => ({
                    ...opportunity,
                    amountDisplay: this.formatAmount(opportunity.amount)
                }));

            return {
                stageName,
                opportunities: stageOpportunities,
                hasOpportunities: stageOpportunities.length > 0
            };
        });
    }

    handleDragStart(event) {
        this.draggedOpportunityId = event.currentTarget.dataset.id;
        event.dataTransfer.effectAllowed = 'move';
        event.dataTransfer.setData('text/plain', this.draggedOpportunityId);
    }

    handleDragEnd() {
        this.draggedOpportunityId = null;
        this.clearDropZoneHighlight();
    }

    handleDragOver(event) {
        event.preventDefault();
        event.currentTarget.classList.add('drop-zone-active');
    }

    handleDragLeave(event) {
        event.currentTarget.classList.remove('drop-zone-active');
    }

    handleDrop(event) {
        event.preventDefault();
        this.clearDropZoneHighlight();

        const targetStage = event.currentTarget.dataset.stage;
        const droppedId = this.draggedOpportunityId || event.dataTransfer.getData('text/plain');

        if (!droppedId || !targetStage) {
            return;
        }

        const currentOpportunity = this.opportunities.find((item) => item.id === droppedId);
        if (!currentOpportunity || currentOpportunity.stage === targetStage) {
            this.draggedOpportunityId = null;
            return;
        }

        this.opportunities = this.opportunities.map((opportunity) => {
            if (opportunity.id === droppedId) {
                return {
                    ...opportunity,
                    stage: targetStage
                };
            }
            return opportunity;
        });

        this.draggedOpportunityId = null;

        this.dispatchEvent(
            new ShowToastEvent({
                title: 'Stage updated',
                message: `${currentOpportunity.name} moved to ${targetStage}.`,
                variant: 'success'
            })
        );
    }

    clearDropZoneHighlight() {
        this.template.querySelectorAll('.drop-zone').forEach((zoneElement) => {
            zoneElement.classList.remove('drop-zone-active');
        });
    }

    formatAmount(amount) {
        return new Intl.NumberFormat('en-US', {
            style: 'currency',
            currency: 'USD',
            maximumFractionDigits: 0
        }).format(amount);
    }
}
