import { LightningElement, api, track } from 'lwc';
import { ShowToastEvent } from 'lightning/platformShowToastEvent';
import getDefinition from '@salesforce/apex/DynamicReportController.getDefinition';
import probeAllSources from '@salesforce/apex/DynamicReportController.probeAllSources';
import suggestReportPlan from '@salesforce/apex/DynamicReportController.suggestReportPlan';
import applyReportPlan from '@salesforce/apex/DynamicReportController.applyReportPlan';
import saveChartConfig from '@salesforce/apex/DynamicReportController.saveChartConfig';

const JOIN_TYPES = [
    { label: 'Inner', value: 'Inner' },
    { label: 'Left', value: 'Left' },
    { label: 'Outer', value: 'Outer' }
];

const AGGREGATIONS = [
    { label: 'Sum', value: 'Sum' },
    { label: 'Average', value: 'Avg' },
    { label: 'Count', value: 'Count' },
    { label: 'Min', value: 'Min' },
    { label: 'Max', value: 'Max' }
];

const CHART_TYPES = [
    { label: 'Bar', value: 'Bar' },
    { label: 'Line', value: 'Line' },
    { label: 'Pie', value: 'Pie' },
    { label: 'Doughnut', value: 'Doughnut' }
];

const EXECUTION_MODES = [
    { label: 'Auto (Recommended)', value: 'Auto' },
    { label: 'Force Server-Side', value: 'Server' },
    { label: 'Force Client-Side', value: 'Client' }
];

export default class ReportDefinitionBuilder extends LightningElement {
    @api recordId;

    @track currentStep = 0;
    @track loading = false;
    @track definition;
    @track probe;

    // Settings
    @track showSettings = false;
    @track chartType = 'Bar';
    @track executionMode = 'Auto';
    @track rowThresholdServer = 2000;
    @track rowThresholdReject = 50000;

    // Step 1 — Plan
    @track planNl = '';
    @track planSuggesting = false;
    @track planSources = [];   // [{ _key, name, primaryObject, soqlQuery, valid, validationMessage }]
    @track planJoins = [];     // [{ _key, leftSourceIndex, rightSourceIndex, leftKey, rightKey, joinType }]
    _keyCounter = 0;

    // Step 2 — Chart
    @track chartDimension = '';
    @track chartMeasure = '';
    @track chartAggregation = 'Sum';
    @track chartSeries = '';

    get isStep0() { return this.currentStep === 0; }
    get isStep1() { return this.currentStep === 1; }
    get isStep2() { return this.currentStep === 2; }

    get joinTypeOptions() { return JOIN_TYPES; }
    get aggregationOptions() { return AGGREGATIONS; }
    get chartTypeOptions() { return CHART_TYPES; }
    get executionModeOptions() { return EXECUTION_MODES; }
    get canGoNext() { return this.currentStep < 2; }
    get canGoBack() { return this.currentStep > 0; }
    get noPlanSources() { return this.planSources.length === 0; }
    get noPlanJoins() { return this.planJoins.length === 0; }
    get probeRationale() { return this.probe ? this.probe.rationale : ''; }
    get probeMode() { return this.probe ? this.probe.recommendedMode : ''; }
    get settingsIcon() { return this.showSettings ? 'utility:chevrondown' : 'utility:chevronright'; }

    /** Source options for join dropdowns — label = source name, value = index string */
    get planSourceOptions() {
        return this.planSources.map((s, i) => ({ label: s.name || ('Source ' + (i + 1)), value: String(i) }));
    }

    /** Enrich planJoins with derived left/right names for display */
    get planJoinsView() {
        return this.planJoins.map(j => ({
            ...j,
            leftName:  this.planSources[j.leftSourceIndex]  ? this.planSources[j.leftSourceIndex].name  : '?',
            rightName: this.planSources[j.rightSourceIndex] ? this.planSources[j.rightSourceIndex].name : '?',
            leftIndexStr:  String(j.leftSourceIndex),
            rightIndexStr: String(j.rightSourceIndex)
        }));
    }

    /** Extract all field names from SOQL queries for chart configuration dropdowns */
    get availableFields() {
        const fields = [];
        for (const source of this.planSources) {
            if (!source.soqlQuery) continue;
            const sourceLabel = source.primaryObject || source.name || 'Unknown';
            
            // Extract fields from SELECT clause
            const match = source.soqlQuery.match(/SELECT\s+(.*?)\s+FROM/i);
            if (match) {
                const fieldList = match[1];
                // Split by comma and clean each field
                fieldList.split(',').forEach(field => {
                    let cleaned = field.trim();
                    // Remove aliases (everything after AS)
                    cleaned = cleaned.replace(/\s+AS\s+.*/i, '');
                    // Remove aggregate functions (SUM, AVG, COUNT, etc.)
                    cleaned = cleaned.replace(/^(SUM|AVG|COUNT|MIN|MAX)\s*\(/i, '').replace(/\)$/, '');
                    // Remove subqueries
                    if (!cleaned.includes('(') && !cleaned.includes(')') && cleaned !== '*') {
                        const trimmed = cleaned.trim();
                        if (trimmed) {
                            fields.push({
                                label: `${sourceLabel} - ${trimmed}`,
                                value: trimmed
                            });
                        }
                    }
                });
            }
        }
        // Sort by label
        return fields.sort((a, b) => a.label.localeCompare(b.label));
    }

    connectedCallback() {
        if (this.recordId) this.loadDefinition();
    }

    async loadDefinition() {
        this.loading = true;
        try {
            this.definition = await getDefinition({ definitionId: this.recordId });
            
            // Load settings from definition
            this.chartType = this.definition.chartType || 'Bar';
            this.executionMode = this.definition.executionMode || 'Auto';
            this.rowThresholdServer = this.definition.rowThresholdServer || 2000;
            this.rowThresholdReject = this.definition.rowThresholdReject || 50000;
            
            // Pre-populate plan from existing sources/joins
            this.planSources = (this.definition.sources || []).map(s => ({
                _key:              this._nextKey(),
                name:              s.name,
                primaryObject:     s.primaryObject,
                soqlQuery:         s.soql,
                sourceId:          s.sourceId, // Store source ID for mapping joins
                valid:             true,
                validationMessage: ''
            }));
            
            // Map joins from sourceIds back to indices
            this.planJoins = (this.definition.joins || []).map(j => {
                const leftIdx = this.planSources.findIndex(s => s.sourceId === j.leftSourceId);
                const rightIdx = this.planSources.findIndex(s => s.sourceId === j.rightSourceId);
                
                // Only include join if both sources are found
                if (leftIdx >= 0 && rightIdx >= 0) {
                    return {
                        _key:             this._nextKey(),
                        leftSourceIndex:  leftIdx,
                        rightSourceIndex: rightIdx,
                        leftKey:          j.leftKey,
                        rightKey:         j.rightKey,
                        joinType:         j.joinType
                    };
                }
                return null;
            }).filter(j => j !== null); // Remove any null entries
        } catch (e) {
            this.toast('Error loading definition', this.err(e), 'error');
        } finally {
            this.loading = false;
        }
    }

    handleNext()      { if (this.canGoNext) this.currentStep++; }
    handleBack()      { if (this.canGoBack) this.currentStep--; }
    handleStep0Click() { this.currentStep = 0; }
    handleStep1Click() { this.currentStep = 1; }
    handleStep2Click() { this.currentStep = 2; }
    handleToggleSettings() { this.showSettings = !this.showSettings; }
    
    // ── Settings handlers ──────────────────────────────────────────────────
    
    handleChartTypeChange(e) { this.chartType = e.target.value; }
    handleExecutionModeChange(e) { this.executionMode = e.target.value; }
    handleRowThresholdServerChange(e) { this.rowThresholdServer = parseInt(e.target.value, 10) || 2000; }
    handleRowThresholdRejectChange(e) { this.rowThresholdReject = parseInt(e.target.value, 10) || 50000; }

    // ── Step 1: NL suggestion ──────────────────────────────────────────────

    handlePlanNlChange(e) { this.planNl = e.target.value; }

    async handleSuggestPlan() {
        if (!this.planNl) return this.toast('Missing input', 'Describe what you want to report on.', 'warning');
        this.planSuggesting = true;
        try {
            const plan = await suggestReportPlan({ nlDescription: this.planNl });
            this.planSources = (plan.sources || []).map(s => ({
                _key:              this._nextKey(),
                name:              s.name,
                primaryObject:     s.primaryObject,
                soqlQuery:         s.soqlQuery,
                valid:             s.valid !== false,
                validationMessage: s.validationMessage || ''
            }));
            this.planJoins = (plan.joins || []).map(j => ({
                _key:              this._nextKey(),
                leftSourceIndex:   j.leftSourceIndex  || 0,
                rightSourceIndex:  j.rightSourceIndex || 0,
                leftKey:           j.leftKey  || 'Id',
                rightKey:          j.rightKey || 'Id',
                joinType:          j.joinType || 'Inner'
            }));
        } catch (e) {
            this.toast('Suggestion failed', this.err(e), 'error');
        } finally {
            this.planSuggesting = false;
        }
    }

    // ── Source edits ──────────────────────────────────────────────────────

    handleSrcFieldChange(e) {
        const idx   = Number(e.currentTarget.dataset.index);
        const field = e.currentTarget.dataset.field;
        this.planSources = this.planSources.map((s, i) =>
            i === idx ? { ...s, [field]: e.target.value } : s
        );
    }

    handleAddSource() {
        this.planSources = [
            ...this.planSources,
            { _key: this._nextKey(), name: '', primaryObject: '', soqlQuery: '', valid: true, validationMessage: '' }
        ];
    }

    handleRemoveSource(e) {
        const idx = Number(e.currentTarget.dataset.index);
        this.planSources = this.planSources.filter((_, i) => i !== idx);
        // Fix up join indices (remove joins referencing this source, shift higher indices down)
        this.planJoins = this.planJoins
            .filter(j => j.leftSourceIndex !== idx && j.rightSourceIndex !== idx)
            .map(j => ({
                ...j,
                leftSourceIndex:  j.leftSourceIndex  > idx ? j.leftSourceIndex  - 1 : j.leftSourceIndex,
                rightSourceIndex: j.rightSourceIndex > idx ? j.rightSourceIndex - 1 : j.rightSourceIndex
            }));
    }

    // ── Join edits ────────────────────────────────────────────────────────

    handleJoinFieldChange(e) {
        const idx   = Number(e.currentTarget.dataset.index);
        const field = e.currentTarget.dataset.field;
        let value = e.target.value;
        // leftSourceIndex / rightSourceIndex come in as strings from combobox
        if (field === 'leftSourceIndex' || field === 'rightSourceIndex') value = Number(value);
        this.planJoins = this.planJoins.map((j, i) =>
            i === idx ? { ...j, [field]: value } : j
        );
    }

    handleAddJoin() {
        if (this.planSources.length < 2) {
            return this.toast('Need more sources', 'Add at least 2 sources before creating a join.', 'warning');
        }
        this.planJoins = [
            ...this.planJoins,
            { _key: this._nextKey(), leftSourceIndex: 0, rightSourceIndex: 1, leftKey: 'Id', rightKey: 'Id', joinType: 'Inner' }
        ];
    }

    handleRemoveJoin(e) {
        const idx = Number(e.currentTarget.dataset.index);
        this.planJoins = this.planJoins.filter((_, i) => i !== idx);
    }

    // ── Save plan ─────────────────────────────────────────────────────────

    async handleSavePlan() {
        if (this.planSources.length === 0) {
            return this.toast('No sources', 'Add at least one source before saving.', 'warning');
        }
        this.loading = true;
        try {
            const planJson = JSON.stringify({
                sources: this.planSources.map(s => ({
                    name: s.name, primaryObject: s.primaryObject, soqlQuery: s.soqlQuery
                })),
                joins: this.planJoins.map(j => ({
                    leftSourceIndex: j.leftSourceIndex, rightSourceIndex: j.rightSourceIndex,
                    leftKey: j.leftKey, rightKey: j.rightKey, joinType: j.joinType
                })),
                chartType: this.chartType,
                executionMode: this.executionMode,
                rowThresholdServer: this.rowThresholdServer,
                rowThresholdReject: this.rowThresholdReject
            });
            await applyReportPlan({ definitionId: this.recordId, planJson });
            await this.loadDefinition();
            this.toast('Plan saved', this.planSources.length + ' source(s) and ' + this.planJoins.length + ' join(s) saved.', 'success');
        } catch (e) {
            this.toast('Save failed', this.err(e), 'error');
        } finally {
            this.loading = false;
        }
    }

    // ── Step 2: Chart ─────────────────────────────────────────────────────

    handleChartDimChange(e)    { this.chartDimension  = e.detail.value; }
    handleChartMeasureChange(e){ this.chartMeasure    = e.detail.value; }
    handleChartAggChange(e)    { this.chartAggregation = e.detail.value; }
    handleChartSeriesChange(e) { this.chartSeries     = e.detail.value; }

    async handleSaveChart() {
        if (!this.chartDimension || !this.chartMeasure) {
            return this.toast('Missing fields', 'Dimension and Measure are required.', 'warning');
        }
        this.loading = true;
        try {
            await saveChartConfig({
                definitionId:   this.recordId,
                dimensionField: this.chartDimension,
                measureField:   this.chartMeasure,
                aggregation:    this.chartAggregation,
                seriesField:    this.chartSeries,
                colorPalette:   'Default'
            });
            await this.loadDefinition();
            this.toast('Chart config saved', 'Chart configuration saved.', 'success');
        } catch (e) {
            this.toast('Save failed', this.err(e), 'error');
        } finally {
            this.loading = false;
        }
    }

    // ── Step 3: Probe ─────────────────────────────────────────────────────

    async handleProbe() {
        this.loading = true;
        try {
            this.probe = await probeAllSources({ definitionId: this.recordId });
        } catch (e) {
            this.toast('Probe failed', this.err(e), 'error');
        } finally {
            this.loading = false;
        }
    }

    // ── Utilities ─────────────────────────────────────────────────────────

    _nextKey() { return String(++this._keyCounter); }

    toast(title, message, variant) {
        this.dispatchEvent(new ShowToastEvent({ title, message, variant }));
    }

    err(e) {
        if (e && e.body && e.body.message) return e.body.message;
        if (e && e.message) return e.message;
        return String(e);
    }
}