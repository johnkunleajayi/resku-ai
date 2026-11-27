
import { LightningElement, wire } from 'lwc';
import getBusinesses from '@salesforce/apex/ReskuRecoveryManagementService.getBusinesses';
import getEntries from '@salesforce/apex/ReskuRecoveryProgressService.getEntries';
import recordProgress from '@salesforce/apex/ReskuRecoveryProgressService.recordProgress';
import { refreshApex } from '@salesforce/apex';
import { ShowToastEvent } from 'lightning/platformShowToastEvent';

export default class ReskuRecoveryAssistance extends LightningElement {
    businesses = [];
    entries = [];
    selectedBusinessId = '';
    notes = '';
    evidence = '';
    assistanceType = '';
    assistanceValue = null;
    outstandingNeeds = '';
    busy = false;
    error = '';
    businessWire;
    entriesWire;

    @wire(getBusinesses)
    loadBusinesses(result) {
        this.businessWire = result;

        if (result.data) {
            this.businesses = result.data.map(b => ({
                label: `${b.businessName} - ${b.recoveryStatus}`,
                value: b.businessId
            }));

            if (!this.selectedBusinessId && this.businesses.length) {
                this.selectedBusinessId = this.businesses[0].value;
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
            e => e.businessId === this.selectedBusinessId
        );
    }

    get hasEntries() {
        return this.selectedEntries.length > 0;
    }

    get hasBusinesses() {
        return this.businesses.length > 0;
    }

    handleBusiness(event) {
        this.selectedBusinessId = event.detail.value;
    }

    handleField(event) {
        this[event.target.dataset.field] = event.detail.value;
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

            this.notes = '';
            this.evidence = '';
            this.assistanceType = '';
            this.assistanceValue = null;
            this.outstandingNeeds = '';

            this.template
                .querySelectorAll('lightning-input, lightning-textarea')
                .forEach(component => {
                    component.value = '';
                });

            await refreshApex(this.entriesWire);

            this.dispatchEvent(
                new ShowToastEvent({
                    title: 'Progress Recorded',
                    message: 'Evidence-backed recovery progress saved.',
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
