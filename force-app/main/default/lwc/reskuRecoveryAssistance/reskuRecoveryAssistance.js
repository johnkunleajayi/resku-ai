import { LightningElement, api, wire } from 'lwc';
import getBusinesses from '@salesforce/apex/ReskuRecoveryManagementService.getBusinesses';
import getEntries from '@salesforce/apex/ReskuRecoveryProgressService.getEntries';
import recordProgress from '@salesforce/apex/ReskuRecoveryProgressService.recordProgress';
import { refreshApex } from '@salesforce/apex';
import { ShowToastEvent } from 'lightning/platformShowToastEvent';

const PROGRESS_TEMPLATES = [
    {
        label: 'Initial damage assessment documented',
        value: 'assessment',
        notes: 'Initial damage assessment documented for the affected business. Reported losses, operational disruption and immediate recovery requirements have been recorded.'
    },
    {
        label: 'Emergency assistance needs reviewed',
        value: 'needs',
        notes: 'Emergency assistance requirements reviewed with the affected business. Priority funding, inventory replacement and operational recovery needs have been documented.'
    },
    {
        label: 'Recovery support coordinated',
        value: 'support',
        notes: 'Recovery support coordination activities documented. Assistance requirements, responsible parties and outstanding recovery actions have been reviewed.'
    },
    {
        label: 'Business recovery progress reviewed',
        value: 'review',
        notes: 'Business recovery progress reviewed and documented. Current operational recovery activities, remaining challenges and follow-up requirements have been recorded.'
    },
    {
        label: 'Partial recovery assessment documented',
        value: 'partial',
        notes: 'Partial recovery assessment documented. Available information on restored operations, outstanding losses and remaining recovery requirements has been recorded.'
    },
    {
        label: 'Full recovery assessment documented',
        value: 'full',
        notes: 'Full recovery assessment documented for operator review. Available information on business operations, outstanding recovery requirements and supporting records has been recorded.'
    }
];

const EVIDENCE_OPTIONS = [
    {
        label: 'Enter a real evidence reference manually',
        value: 'manual'
    },
    {
        label: 'DEMO - Initial assessment record (unverified)',
        value: 'DEMO-ASSESSMENT-001'
    },
    {
        label: 'DEMO - Assistance needs record (unverified)',
        value: 'DEMO-NEEDS-001'
    },
    {
        label: 'DEMO - Recovery coordination record (unverified)',
        value: 'DEMO-SUPPORT-001'
    },
    {
        label: 'DEMO - Recovery progress record (unverified)',
        value: 'DEMO-PROGRESS-001'
    },
    {
        label: 'DEMO - Partial recovery record (unverified)',
        value: 'DEMO-PARTIAL-001'
    },
    {
        label: 'DEMO - Full recovery review (unverified)',
        value: 'DEMO-FULL-001'
    }
];

export default class ReskuRecoveryAssistance extends LightningElement {
    businesses = [];
    entries = [];
    selectedBusinessId = '';

    selectedTemplate = '';
    selectedEvidenceOption = 'manual';

    notes = '';
    evidence = '';
    assistanceType = '';
    assistanceValue = null;
    outstandingNeeds = '';

    busy = false;
    error = '';
    businessWire;
    entriesWire;

    progressTemplates = PROGRESS_TEMPLATES;
    evidenceOptions = EVIDENCE_OPTIONS;

    @wire(getBusinesses)
    loadBusinesses(result) {
        this.businessWire = result;

        if (result.data) {
            this.businesses = result.data.map(b => ({
                label: `${b.businessName} - ${b.recoveryStatus}`,
                value: b.businessId
            }));

            if (
                !this.selectedBusinessId &&
                this.businesses.length
            ) {
                this.selectedBusinessId =
                    this.businesses[0].value;
            }
        } else if (result.error) {
            this.error =
                result.error.body?.message ||
                'Unable to load businesses.';
        }
    }

    @wire(getEntries)
    loadEntries(result) {
        this.entriesWire = result;

        if (result.data) {
            this.entries = result.data;
        } else if (result.error) {
            this.error =
                result.error.body?.message ||
                'Unable to load progress history.';
        }
    }

    get selectedEntries() {
        return this.entries.filter(
            entry =>
                entry.businessId === this.selectedBusinessId
        );
    }

    get hasEntries() {
        return this.selectedEntries.length > 0;
    }

    get hasBusinesses() {
        return this.businesses.length > 0;
    }

    get isDemoEvidence() {
        return this.evidence.startsWith('DEMO-');
    }

    @api async refreshBusinesses() {
        if (!this.businessWire) return null;
        await refreshApex(this.businessWire);
        if (!this.businessWire.data) throw new Error('Business list refresh failed.');
        return this.businessWire.data.map(({ businessId, businessName, recoveryStatus }) => ({
            businessId, businessName, recoveryStatus
        }));
    }

    clearDraft() {
        this.selectedTemplate = '';
        this.selectedEvidenceOption = 'manual';
        this.notes = '';
        this.evidence = '';
        this.assistanceType = '';
        this.assistanceValue = null;
        this.outstandingNeeds = '';
        this.error = '';
    }

    handleBusiness(event) {
        const businessId = event.detail.value;
        if (this.busy || businessId === this.selectedBusinessId) return;
        this.clearDraft();
        this.selectedBusinessId = businessId;
    }

    handleTemplate(event) {
        this.selectedTemplate = event.detail.value;

        const selected = PROGRESS_TEMPLATES.find(
            template =>
                template.value === this.selectedTemplate
        );

        if (selected) {
            this.notes = selected.notes;
        }

        this.error = '';
    }

    handleEvidenceOption(event) {
        this.selectedEvidenceOption = event.detail.value;

        if (this.selectedEvidenceOption === 'manual') {
            this.evidence = '';
        } else {
            this.evidence = this.selectedEvidenceOption;
        }

        this.error = '';
    }

    handleField(event) {
        const field = event.target.dataset.field;
        this[field] = event.detail.value;

        if (field === 'evidence') {
            this.selectedEvidenceOption = 'manual';
        }

        if (field === 'notes') {
            this.selectedTemplate = '';
        }
    }

    async handleSave() {
        if (this.busy || !this.selectedBusinessId) {
            return;
        }

        if (
            (this.notes || '').trim().length < 20 ||
            (this.evidence || '').trim().length < 5
        ) {
            this.error =
                'Enter at least 20 characters of progress notes and a 5-character evidence reference.';
            return;
        }

        this.busy = true;
        this.error = '';

        try {
            await recordProgress({
                businessId: this.selectedBusinessId,
                notes: this.notes,
                evidence: this.evidence,
                assistanceType: this.assistanceType,
                assistanceValue:
                    this.assistanceValue === '' ||
                    this.assistanceValue == null
                        ? null
                        : Number(this.assistanceValue),
                outstandingNeeds: this.outstandingNeeds
            });

            this.clearDraft();

            await refreshApex(this.entriesWire);

            this.dispatchEvent(
                new ShowToastEvent({
                    title: 'Progress Recorded',
                    message:
                        'Recovery progress recorded. Evidence references remain operator-supplied and unverified.',
                    variant: 'success'
                })
            );
        } catch (err) {
            this.error =
                err.body?.message ||
                err.message ||
                'Unable to record progress.';
        } finally {
            this.busy = false;
        }
    }
}
