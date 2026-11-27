/**
 * ProgressTracker - Progress bar, combo status breakdown, stats summary
 */
class ProgressTracker {
    constructor(container) {
        this.container = container;
        this.element = null;
        this.render();
        this.fetch();
    }

    render() {
        this.element = document.createElement('div');
        this.element.className = 'progress-tracker';

        this.element.innerHTML = `
            <div class="pt-header">
                <h3 class="pt-title">Progress Dashboard</h3>
            </div>
            <div class="pt-progress-bar" id="pt-progress-bar">
                <div class="pt-bar-track">
                    <div class="pt-bar-fill" id="pt-bar-fill" style="width: 0%"></div>
                </div>
                <div class="pt-bar-label">
                    <span id="pt-bar-text">Loading...</span>
                </div>
            </div>
            <div class="pt-stats-grid" id="pt-stats">
                <div class="pt-stat-card">
                    <span class="pt-stat-value" id="pt-total">--</span>
                    <span class="pt-stat-label">Total Combos</span>
                </div>
                <div class="pt-stat-card">
                    <span class="pt-stat-value" id="pt-tested">--</span>
                    <span class="pt-stat-label">Tested</span>
                </div>
                <div class="pt-stat-card">
                    <span class="pt-stat-value" id="pt-research">--</span>
                    <span class="pt-stat-label">Research-Backed</span>
                </div>
                <div class="pt-stat-card">
                    <span class="pt-stat-value" id="pt-predictions">--</span>
                    <span class="pt-stat-label">Predictions</span>
                </div>
            </div>
            <div class="pt-stages" id="pt-stages">
                <h4 class="gam-section-title">By Stage</h4>
                <div id="pt-stage-list" class="pt-stage-list">
                    <div class="gam-loading">Loading...</div>
                </div>
            </div>
        `;
        this.container.appendChild(this.element);
    }

    async fetch() {
        const data = await API.getProgress();
        if (data) {
            this.renderData(data);
        } else {
            this.renderUnavailable();
        }
    }

    // The fetch can resolve after the user has navigated to another view; never
    // touch a detached panel (its child nodes are gone from the document).
    _isAttached() {
        return Boolean(this.element && this.element.isConnected);
    }

    _query(selector) {
        return this.element.querySelector(selector);
    }

    _setText(selector, value) {
        const el = this._query(selector);
        if (el) el.textContent = value;
    }

    renderUnavailable() {
        if (!this._isAttached()) return;
        const barFill = this._query('#pt-bar-fill');
        if (barFill) barFill.style.width = '0%';
        this._setText('#pt-bar-text', 'Progress data unavailable');
        const stageEl = this._query('#pt-stage-list');
        if (stageEl) stageEl.innerHTML = '<div class="gam-empty">Progress data unavailable</div>';
    }

    renderData(data) {
        if (!this._isAttached()) return;

        const total = data.total_combos || 0;
        const tested = data.tested_combos || 0;
        const pct = total > 0 ? Math.round((tested / total) * 100) : 0;

        // Progress bar
        const barFill = this._query('#pt-bar-fill');
        if (barFill) barFill.style.width = pct + '%';
        this._setText('#pt-bar-text', `${tested} / ${total} tested (${pct}%)`);

        // Stats
        this._setText('#pt-total', total);
        this._setText('#pt-tested', tested);
        this._setText('#pt-research', data.research_combos || 0);
        this._setText('#pt-predictions', data.prediction_combos || 0);

        // Stage breakdown — built as DOM nodes so stage keys stay inert text.
        const stageEl = this._query('#pt-stage-list');
        if (!stageEl) return;
        stageEl.innerHTML = '';

        const stageColors = {
            idea: 'var(--amber)',
            predicting: 'var(--coral)',
            testing: 'var(--terracotta)',
            fired: 'var(--terracotta)',
            documented: 'var(--celadon)',
            hypothesis: 'var(--coral)',
            tested: 'var(--terracotta)',
            proven: 'var(--terracotta)',
            confirmed: 'var(--celadon)',
        };
        const stages = Object.entries(data.stage_breakdown || {});
        if (!stages.length) {
            stageEl.innerHTML = '<div class="gam-empty">No combinations yet</div>';
            return;
        }
        stages.forEach(([stage, count]) => {
            const row = document.createElement('div');
            row.className = 'pt-stage-row';

            const dot = document.createElement('span');
            dot.className = 'pt-stage-dot';
            dot.style.background = stageColors[stage] || 'var(--border)';

            const name = document.createElement('span');
            name.className = 'pt-stage-name';
            name.textContent = stage;

            const value = document.createElement('span');
            value.className = 'pt-stage-count';
            value.textContent = String(count);

            row.append(dot, name, value);
            stageEl.appendChild(row);
        });
    }
}
