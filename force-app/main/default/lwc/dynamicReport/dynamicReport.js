import { LightningElement, api, track, wire } from 'lwc';
import { ShowToastEvent } from 'lightning/platformShowToastEvent';
import { loadScript } from 'lightning/platformResourceLoader';
import CHART_JS from '@salesforce/resourceUrl/ChartJs';
import getDefinition from '@salesforce/apex/DynamicReportController.getDefinition';
import probeAllSources from '@salesforce/apex/DynamicReportController.probeAllSources';
import executeServerSide from '@salesforce/apex/DynamicReportController.executeServerSide';
import fetchClientChunk from '@salesforce/apex/DynamicReportController.fetchClientChunk';

const CHUNK_SIZE = 2000;
const PARALLEL_CHUNKS = 5;

export default class DynamicReport extends LightningElement {
    @api definitionId;
    @api height = 400;

    _showFilters = true;
    @api get showFilters() { return this._showFilters; }
    set showFilters(v) { this._showFilters = v !== false && v !== 'false'; }

    _showDataTable = true;
    @api get showDataTable() { return this._showDataTable; }
    set showDataTable(v) { this._showDataTable = v !== false && v !== 'false'; }

    _allowExport = true;
    @api get allowExport() { return this._allowExport; }
    set allowExport(v) { this._allowExport = v !== false && v !== 'false'; }

    @track loading = true;
    @track error;
    @track statusMessage;
    @track definition;
    @track probe;
    @track rows = [];
    @track aggregated;

    chart;
    chartJsLoaded = false;

    get reportTitle() {
        return this.definition?.name || 'Dynamic Report';
    }

    // ---------- Lifecycle ----------

    connectedCallback() {
        if (!this.definitionId) {
            this.error = 'definitionId is required.';
            this.loading = false;
            return;
        }
        this.bootstrap();
    }

    async bootstrap() {
        try {
            this.loading = true;
            await this.loadChartJs();
            this.definition = await getDefinition({ definitionId: this.definitionId });
            this.probe = await probeAllSources({ definitionId: this.definitionId });
            this.statusMessage = `${this.probe.compositeEstimate} rows estimated • ${this.probe.recommendedMode} mode`;
            await this.execute();
        } catch (e) {
            this.error = this.extractError(e);
        } finally {
            this.loading = false;
        }
    }

    async loadChartJs() {
        if (this.chartJsLoaded) return;
        try {
            await loadScript(this, CHART_JS);
            this.chartJsLoaded = true;
        } catch (e) {
            // Chart.js optional - allows the data table to still render
            // eslint-disable-next-line no-console
            console.warn('Chart.js failed to load', e);
        }
    }

    // ---------- Execution ----------

    async execute() {
        if (this.probe.recommendedMode === 'Reject') {
            this.error = this.probe.rationale;
            return;
        }
        if (this.probe.recommendedMode === 'Server') {
            const result = await executeServerSide({ definitionId: this.definitionId });
            this.rows = result.rows || [];
            this.aggregated = { labels: result.labels, values: result.values };
        } else {
            await this.executeClient();
        }
        this.renderChart();
    }

    async executeClient() {
        // Fetch each source independently with chunked keyset pagination, then JS-join.
        if (!this.definition?.sources) return;
        
        const allSourceRows = {};
        for (const source of this.definition.sources) {
            allSourceRows[source.sourceId] = await this.fetchAllChunks(source.sourceId);
        }
        // Apply joins in order
        let composite = this.definition.sources.length
            ? allSourceRows[this.definition.sources[0].sourceId]
            : [];
        for (const j of (this.definition.joins || [])) {
            composite = this.joinSources(
                composite,
                allSourceRows[j.rightSourceId] || [],
                j.leftKey,
                j.rightKey,
                j.joinType
            );
        }
        this.rows = composite;
        this.aggregated = this.aggregate(composite);
    }

    async fetchAllChunks(sourceId) {
        const all = [];
        let lastId = null;
        let hasMore = true;
        while (hasMore) {
            // Fire PARALLEL_CHUNKS in parallel only when we have a stable cursor.
            // First request must be sequential; subsequent ones could parallelize
            // in future once we know cursor stride. Keeping sequential for safety.
            // eslint-disable-next-line no-await-in-loop
            const chunk = await fetchClientChunk({
                sourceId,
                afterId: lastId,
                chunkSize: CHUNK_SIZE
            });
            all.push(...(chunk.rows || []));
            lastId = chunk.lastId;
            hasMore = chunk.hasMore;
            if (all.length > 100000) {
                // hard safety stop
                break;
            }
        }
        return all;
    }

    joinSources(left, right, leftKey, rightKey, type = 'Inner') {
        const idx = new Map();
        for (const r of right) {
            const k = r[rightKey];
            if (k == null) continue;
            const arr = idx.get(k);
            if (arr) arr.push(r); else idx.set(k, [r]);
        }
        const out = [];
        for (const l of left) {
            const matches = idx.get(l[leftKey]);
            if (matches && matches.length) {
                for (const m of matches) out.push({ ...l, ...m });
            } else if (type === 'Left' || type === 'Outer') {
                out.push({ ...l });
            }
        }
        return out;
    }

    aggregate(rows) {
        const chart = this.definition?.chart;
        if (!chart || !chart.dimensionField) {
            return { labels: [], values: [] };
        }
        const sums = new Map();
        const counts = new Map();
        const mins = new Map();
        const maxs = new Map();
        for (const r of rows) {
            const dim = r[chart.dimensionField] == null ? '(blank)' : String(r[chart.dimensionField]);
            const m = Number(r[chart.measureField]) || 0;
            sums.set(dim, (sums.get(dim) || 0) + m);
            counts.set(dim, (counts.get(dim) || 0) + 1);
            if (!mins.has(dim) || m < mins.get(dim)) mins.set(dim, m);
            if (!maxs.has(dim) || m > maxs.get(dim)) maxs.set(dim, m);
        }
        const labels = [...sums.keys()];
        const values = labels.map(l => {
            switch (chart.aggregation) {
                case 'Avg': return sums.get(l) / counts.get(l);
                case 'Count': return counts.get(l);
                case 'Min': return mins.get(l);
                case 'Max': return maxs.get(l);
                default: return sums.get(l);
            }
        });
        return { labels, values };
    }

    // ---------- Rendering ----------

    renderChart() {
        if (!this.chartJsLoaded || !this.aggregated) return;
        const canvas = this.template.querySelector('canvas.chart');
        if (!canvas) return;
        const Chart = window.Chart;
        if (!Chart) return;
        if (this.chart) this.chart.destroy();

        const type = this.mapChartType(this.definition.chartType);
        this.chart = new Chart(canvas, {
            type,
            data: {
                labels: this.aggregated.labels,
                datasets: [{
                    label: this.definition.chart ? this.definition.chart.measureField : 'Value',
                    data: this.aggregated.values,
                    backgroundColor: this.palette(this.aggregated.labels.length)
                }]
            },
            options: {
                responsive: true,
                maintainAspectRatio: false,
                plugins: { legend: { display: type === 'pie' || type === 'doughnut' } }
            }
        });
    }

    mapChartType(t) {
        switch (t) {
            case 'StackedBar':
            case 'Bar': return 'bar';
            case 'Line': return 'line';
            case 'Pie': return 'pie';
            case 'Doughnut': return 'doughnut';
            case 'Scatter': return 'scatter';
            default: return 'bar';
        }
    }

    palette(n) {
        const base = ['#1589EE','#04844B','#FFB75D','#C23934','#706E6B','#16325C','#9C27B0','#FF6B6B','#52B788','#3D348B'];
        const out = [];
        for (let i = 0; i < n; i++) out.push(base[i % base.length]);
        return out;
    }

    extractError(e) {
        if (!e) return 'Unknown error';
        if (e.body && e.body.message) return e.body.message;
        if (e.message) return e.message;
        return String(e);
    }

    // ---------- Export handlers ----------

    handleExportCsv() {
        if (!this.rows || this.rows.length === 0) return;
        const cols = Object.keys(this.rows[0]);
        const lines = [cols.join(',')];
        for (const r of this.rows) {
            lines.push(cols.map(c => this.csvEscape(r[c])).join(','));
        }
        this.downloadBlob(lines.join('\n'), 'text/csv', `${this.definition.name || 'report'}.csv`);
    }

    handleExportPng() {
        const canvas = this.template.querySelector('canvas.chart');
        if (!canvas) return;
        canvas.toBlob(blob => {
            const url = URL.createObjectURL(blob);
            const a = document.createElement('a');
            a.href = url;
            a.download = `${this.definition.name || 'report'}.png`;
            a.click();
            URL.revokeObjectURL(url);
        });
    }

    csvEscape(v) {
        if (v == null) return '';
        const s = String(v);
        return /[",\n]/.test(s) ? `"${s.replace(/"/g, '""')}"` : s;
    }

    downloadBlob(content, type, filename) {
        const blob = new Blob([content], { type });
        const url = URL.createObjectURL(blob);
        const a = document.createElement('a');
        a.href = url;
        a.download = filename;
        a.click();
        URL.revokeObjectURL(url);
    }

    handleRefresh() {
        this.bootstrap();
    }

    // ---------- Getters ----------

    get hasData() {
        return this.rows && this.rows.length > 0;
    }

    get tableColumns() {
        if (!this.hasData) return [];
        return Object.keys(this.rows[0]).map(k => ({ label: k, fieldName: k, type: 'text' }));
    }

    get chartContainerStyle() {
        return `position:relative;height:${this.height}px;width:100%`;
    }
}
