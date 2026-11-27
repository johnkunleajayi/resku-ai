import { LightningElement, wire } from 'lwc';
import getBusinesses from '@salesforce/apex/ReskuRecoveryManagementService.getBusinesses';
import changeRecoveryStatus from '@salesforce/apex/ReskuRecoveryManagementService.changeRecoveryStatus';
import { refreshApex } from '@salesforce/apex';
import LightningConfirm from 'lightning/confirm';
import { ShowToastEvent } from 'lightning/platformShowToastEvent';
const STAGES = ['Not Started', 'Assessment Stage', 'Recovery in Progress', 'Partially Recovered', 'Fully Recovered'];
export default class ReskuRecoveryManagement extends LightningElement {
    records = [];
    loading = true;
    errorMessage = '';
    busy = false;
    wiredResult;
    @wire(getBusinesses)
    wiredBusinesses(result) {
        this.wiredResult = result;
        if (result.data) {
            this.records = result.data.map(b => {
                const index = STAGES.indexOf(b.recoveryStatus);
                return { ...b, nextStatus: index >= 0 && index < STAGES.length - 1 ? STAGES[index + 1] : null,
                    hasNext: index >= 0 && index < STAGES.length - 1,
                    isRecovered: b.recoveryStatus === 'Fully Recovered',
                    hasAssessment: !!b.assessmentId };
            });
            this.errorMessage = '';
            this.loading = false;
        } else if (result.error) {
            this.records = [];
            this.loading = false;
            this.errorMessage = result.error.body?.message || 'Unable to load business recovery data.';
        }
    }
    get hasRecords() { return this.records.length > 0; }
    async handleAdvance(event) {
        if (this.busy) return;
        const businessId = event.currentTarget.dataset.id;
        const selected = this.records.find(b => b.businessId === businessId);
        if (!selected || !selected.hasNext) return;
        const isFinal = selected.nextStatus === 'Fully Recovered';
        const confirmed = await LightningConfirm.open({
            label: isFinal ? 'Confirm Full Business Recovery' : 'Confirm Recovery Progress',
            message: isFinal
                ? `Confirm that ${selected.businessName} has fully recovered based on verified evidence? This does not change the incident status.`
                : `Advance ${selected.businessName} from ${selected.recoveryStatus} to ${selected.nextStatus}? This does not change the incident status.`,
            variant: 'header', theme: 'warning'
        });
        if (!confirmed) return;
        this.busy = true;
        try {
            await changeRecoveryStatus({ businessId, nextStatus: selected.nextStatus });
            this.dispatchEvent(new ShowToastEvent({ title: 'Recovery Updated', message: `${selected.businessName}: ${selected.nextStatus}`, variant: 'success' }));
            await refreshApex(this.wiredResult);
            this.dispatchEvent(new CustomEvent('recoveryupdated'));
        } catch (error) {
            this.dispatchEvent(new ShowToastEvent({ title: 'Recovery Update Failed', message: error.body?.message || error.message, variant: 'error' }));
        } finally { this.busy = false; }
    }
}