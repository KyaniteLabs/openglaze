/**
 * PredictionMarket - Prediction form, AI comparison display
 */
class PredictionMarket {
    constructor(container) {
        this.container = container;
        this.element = null;
        this.combos = [];
        this.render();
        this.loadCombos();
        this.loadLeaderboard();
    }

    _isAttached() {
        return Boolean(this.element && this.element.isConnected);
    }

    render() {
        this.element = document.createElement('div');
        this.element.className = 'prediction-market';

        this.element.innerHTML = `
            <div class="pred-header">
                <h3 class="pred-title">Prediction Market</h3>
                <p class="pred-subtitle">Predict glaze outcomes — can you beat the AI?</p>
            </div>
            <div class="pred-form" id="pred-form">
                <div class="form-group">
                    <label>Combination</label>
                    <select id="pred-combo-select" class="pred-select">
                        <option value="">Loading combinations...</option>
                    </select>
                </div>
                <div class="form-group">
                    <label>Predicted Outcome</label>
                    <select id="pred-outcome" class="pred-select">
                        <option value="success">Will work well</option>
                        <option value="partial">Partially — mixed results</option>
                        <option value="fail">Will have issues</option>
                        <option value="surprise">Surprise — unexpected result</option>
                    </select>
                </div>
                <div class="form-group">
                    <label>Confidence: <span id="pred-confidence-val">50</span>%</label>
                    <input type="range" id="pred-confidence" min="10" max="100" value="50"
                           class="pred-confidence-slider">
                </div>
                <button class="btn btn-primary pred-submit">Submit Prediction</button>
                <div class="pred-result" id="pred-result" style="display:none;"></div>
            </div>
            <div class="pred-leaderboard-section">
                <h4 class="pred-section-title">Leaderboard</h4>
                <div id="pred-leaderboard">
                    <div class="gam-loading">Loading...</div>
                </div>
            </div>
        `;
        this.element.__market = this;
        const slider = this.element.querySelector('#pred-confidence');
        const confidenceVal = this.element.querySelector('#pred-confidence-val');
        if (slider && confidenceVal) {
            slider.addEventListener('input', () => {
                confidenceVal.textContent = slider.value;
            });
        }
        this.element.querySelector('.pred-submit').addEventListener('click', () => this.submit());
        this.container.appendChild(this.element);
    }

    async loadCombos() {
        const combos = await API.getPredictionCombos();
        if (!this._isAttached()) return;
        const select = this.element.querySelector('#pred-combo-select');
        if (!select) return;
        if (!combos) {
            select.innerHTML = '<option value="">Unable to load combinations</option>';
            return;
        }
        this.combos = combos;
        if (!this.combos.length) {
            select.innerHTML = '<option value="">No hypothesis combos available</option>';
            return;
        }
        select.innerHTML = '';
        const placeholder = document.createElement('option');
        placeholder.value = '';
        placeholder.textContent = 'Select a combination...';
        select.appendChild(placeholder);
        this.combos.forEach(c => {
            const opt = document.createElement('option');
            opt.value = String(parseInt(c.id, 10));
            opt.textContent = `${c.base} over ${c.top}`;
            select.appendChild(opt);
        });
    }

    async submit() {
        const comboId = this.element.querySelector('#pred-combo-select').value;
        const outcome = this.element.querySelector('#pred-outcome').value;
        const confidence = parseInt(this.element.querySelector('#pred-confidence').value, 10);
        const resultEl = this.element.querySelector('#pred-result');

        if (!comboId) {
            resultEl.style.display = 'block';
            resultEl.className = 'pred-result pred-error';
            resultEl.textContent = 'Please select a combination';
            return;
        }

        const submitBtn = this.element.querySelector('.pred-submit');
        submitBtn.disabled = true;
        submitBtn.textContent = 'Submitting...';

        try {
            const data = await API.createPrediction(parseInt(comboId, 10), outcome, confidence);
            if (!this._isAttached()) return;
            if (data) {
                resultEl.style.display = 'block';
                resultEl.className = 'pred-result pred-success';
                resultEl.innerHTML = `
                    Prediction submitted!<br>
                    <strong>AI predicts:</strong> ${escapeHTML(data.ai_prediction || 'N/A')} (${escapeHTML(data.ai_confidence || 0)}%)
                `;
                this.loadLeaderboard();
            } else {
                resultEl.style.display = 'block';
                resultEl.className = 'pred-result pred-error';
                resultEl.textContent = 'Failed to submit prediction';
            }
        } catch (e) {
            if (!this._isAttached()) return;
            resultEl.style.display = 'block';
            resultEl.className = 'pred-result pred-error';
            resultEl.textContent = 'Network error';
        } finally {
            if (this._isAttached()) {
                submitBtn.disabled = false;
                submitBtn.textContent = 'Submit Prediction';
            }
        }
    }

    async loadLeaderboard() {
        const lbEl = this.element.querySelector('#pred-leaderboard');
        const data = await API.getPredictionLeaderboard();
        if (!this._isAttached() || !lbEl) return;
        if (!data) {
            lbEl.innerHTML = '<div class="gam-empty">Not available</div>';
            return;
        }
        this.renderLeaderboard(data);
    }

    renderLeaderboard(data) {
        if (!this._isAttached()) return;
        const lbEl = this.element.querySelector('#pred-leaderboard');
        if (!lbEl) return;
        const user = data.user || { correct: 0, total: 0, accuracy: 0, points: 0 };
        const ai = data.ai || { correct: 0, total: 0, accuracy: 0, points: 0 };

        lbEl.innerHTML = `
            <table class="pred-lb-table">
                <thead>
                    <tr><th></th><th>Correct</th><th>Total</th><th>Accuracy</th><th>Points</th></tr>
                </thead>
                <tbody>
                    <tr class="pred-lb-you">
                        <td><strong>You</strong></td>
                        <td>${escapeHTML(user.correct ?? 0)}</td>
                        <td>${escapeHTML(user.total ?? 0)}</td>
                        <td>${escapeHTML(user.accuracy ?? 0)}%</td>
                        <td>${escapeHTML(user.points ?? 0)}</td>
                    </tr>
                    <tr class="pred-lb-ai">
                        <td><strong>AI (Kama)</strong></td>
                        <td>${escapeHTML(ai.correct ?? 0)}</td>
                        <td>${escapeHTML(ai.total ?? 0)}</td>
                        <td>${escapeHTML(ai.accuracy ?? 0)}%</td>
                        <td>${escapeHTML(ai.points ?? 0)}</td>
                    </tr>
                </tbody>
            </table>
        `;
    }
}
