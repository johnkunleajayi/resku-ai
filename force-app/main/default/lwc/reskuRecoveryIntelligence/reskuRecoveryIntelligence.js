import { LightningElement, api, wire } from 'lwc';
import getBusinesses from '@salesforce/apex/ReskuRecoveryManagementService.getBusinesses';
import askAgent from '@salesforce/apex/ReskuRecoveryIntelligenceController.askAgent';

const SUGGESTIONS = [
    {
        label: 'Assess recovery',
        prompt: 'Analyze the latest recovery assessment, urgency, business losses, and evidence gaps.'
    },
    {
        label: 'Review progress',
        prompt: 'Review current recovery progress, outstanding needs, and verification status.'
    },
    {
        label: 'Recommend priorities',
        prompt: 'Recommend evidence-based recovery priorities and next steps for the officer.'
    }
];

export default class ReskuRecoveryIntelligence extends LightningElement {
    expanded = false;
    businesses = [];
    selectedBusinessId = '';
    question = '';
    messages = [];
    sessionId = null;
    busy = false;
    error = '';
    loadingBusinesses = true;
    suggestions = SUGGESTIONS;

    @wire(getBusinesses)
    wiredBusinesses({ data, error }) {
        this.loadingBusinesses = false;

        if (data) {
            this.updateBusinessOptions(data);
        } else if (error) {
            this.error = this.errorMessage(error);
        }
    }

    @api updateBusinessOptions(data) {
        this.businesses = data.map(b => ({
            label: `${b.businessName} (${b.recoveryStatus || 'Unspecified'})`,
            value: b.businessId
        }));
    }

    get expandedLabel() { return this.expanded ? 'Collapse' : 'Open Intelligence'; }

    get hasBusiness() {
        return Boolean(this.selectedBusinessId);
    }

    get hasMessages() {
        return this.messages.length > 0;
    }

    get cannotSend() {
        return this.busy || !this.hasBusiness || !this.question.trim();
    }

    get statusLabel() {
        return this.busy ? 'Analyzing recovery evidence...' : 'Read-only AI advisory';
    }

    togglePanel() {
        this.expanded = !this.expanded;
    }

    handleBusinessChange(event) {
        const nextId = event.detail.value;
        if (nextId !== this.selectedBusinessId) {
            this.selectedBusinessId = nextId;
            this.resetConversation();
        }
    }

    handleQuestionChange(event) {
        this.question = event.detail.value || '';
    }

    handleSuggestion(event) {
        const index = Number(event.currentTarget.dataset.index);
        this.question = this.suggestions[index]?.prompt || '';
    }

    resetConversation() {
        this.messages = [];
        this.sessionId = null;
        this.question = '';
        this.error = '';
    }

    async handleSend() {
        if (this.cannotSend) return;

        const message = this.question.trim();
        const businessId = this.selectedBusinessId;

        this.busy = true;
        this.error = '';
        this.question = '';

        this.messages = [
            ...this.messages,
            {
                id: `user-${this.messages.length}`,
                text: message,
                role: 'Officer',
                cssClass: 'message officer'
            }
        ];

        try {
            const result = await askAgent({
                businessId,
                message,
                sessionId: this.sessionId
            });

            if (businessId !== this.selectedBusinessId) return;

            this.sessionId = result.sessionId || this.sessionId;

            this.messages = [
                ...this.messages,
                {
                    id: `agent-${this.messages.length}`,
                    text: this.formatAgentResponse(result.response),
                    role: 'ReskuAI Intelligence',
                    cssClass: 'message agent'
                }
            ];
        } catch (error) {
            this.error = this.errorMessage(error);
        } finally {
            this.busy = false;
        }
    }

    formatAgentResponse(raw) {
        if (!raw) return '';

        if (typeof raw !== 'string') {
            return String(raw);
        }

        try {
            const parsed = JSON.parse(raw);

            if (
                parsed &&
                parsed.type === 'Text' &&
                typeof parsed.value === 'string'
            ) {
                return parsed.value;
            }
        } catch (error) {
            // Plain-text responses require no JSON parsing.
        }

        return raw;
    }
    errorMessage(error) {
        return error?.body?.message ||
            error?.message ||
            'The request could not be completed.';
    }
}

