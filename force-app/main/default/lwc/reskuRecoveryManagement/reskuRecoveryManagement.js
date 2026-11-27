import { LightningElement } from 'lwc';
import getRecoveryDirectory from '@salesforce/apex/ReskuRecoveryManagementService.getRecoveryDirectory';
import getRecoveryBusinessDetail from '@salesforce/apex/ReskuRecoveryManagementService.getRecoveryBusinessDetail';
import changeRecoveryStatus from '@salesforce/apex/ReskuRecoveryManagementService.changeRecoveryStatus';
import LightningConfirm from 'lightning/confirm';
import { ShowToastEvent } from 'lightning/platformShowToastEvent';

const STAGES = ['Not Started', 'Assessment Stage', 'Recovery in Progress', 'Partially Recovered', 'Fully Recovered'];
const OPTIONS = [{ label: 'All recovery stages', value: '' }, ...STAGES.map(value => ({ label: value, value }))];

export default class ReskuRecoveryManagement extends LightningElement {
    records = [];
    selectedBusiness = null;
    selectedBusinessId = null;
    loading = true;
    detailLoading = false;
    errorMessage = '';
    detailError = '';
    busy = false;
    targetStatus = '';
    searchInput = '';
    searchTerm = '';
    recoveryFilter = '';
    pageNumber = 1;
    totalCount = 0;
    hasMore = false;
    nextCursorDate = null;
    nextCursorId = null;
    pageCursors = [{ date: null, id: null }];
    requestToken = 0;
    detailToken = 0;

    connectedCallback() { this.loadDirectory(); }
    get filterOptions() { return OPTIONS; }
    get hasRecords() { return this.records.length > 0; }
    get hasPrevious() { return this.pageNumber > 1; }
    get previousDisabled() { return this.loading || this.busy || !this.hasPrevious; }
    get nextDisabled() { return this.loading || this.busy || !this.hasMore; }
    get pageStart() { return this.totalCount ? (this.pageNumber - 1) * 10 + 1 : 0; }
    get pageEnd() { return Math.min(this.pageNumber * 10, this.totalCount); }
    get hasSelection() { return !!this.selectedBusiness; }
    get selectionHasAssessment() { return !!this.selectedBusiness?.assessmentId; }
    get selectionHasNext() { return !!this.selectedBusiness?.hasNext; }
    get selectionIsRecovered() { return !!this.selectedBusiness?.isRecovered; }
    get targetStageOptions() {
        const currentIndex = STAGES.indexOf(this.selectedBusiness?.recoveryStatus);
        return currentIndex < 0 ? [] : STAGES.slice(currentIndex + 1).map(value => ({ label: value, value }));
    }
    handleTargetStage(event) { this.targetStatus = event.detail.value; }

    formatBusiness(b) {
        const index = STAGES.indexOf(b.recoveryStatus);
        return {
            ...b,
            nextStatus: index >= 0 && index < STAGES.length - 1 ? STAGES[index + 1] : null,
            hasNext: index >= 0 && index < STAGES.length - 1,
            isRecovered: b.recoveryStatus === 'Fully Recovered',
            hasAssessment: !!b.assessmentId
        };
    }

    async loadDirectory() {
        const token = ++this.requestToken;
        this.loading = true;
        this.errorMessage = '';
        const cursor = this.pageCursors[this.pageNumber - 1];
        try {
            const page = await getRecoveryDirectory({
                searchTerm: this.searchTerm,
                recoveryStatus: this.recoveryFilter,
                cursorDate: cursor.date,
                cursorId: cursor.id
            });
            if (token !== this.requestToken) return;
            this.records = (page.items || []).map(b => ({
                ...b,
                rowClass: b.businessId === this.selectedBusinessId
                    ? 'directory-row directory-row-selected' : 'directory-row'
            }));
            this.totalCount = page.totalCount || 0;
            this.hasMore = !!page.hasMore;
            this.nextCursorDate = page.nextCursorDate;
            this.nextCursorId = page.nextCursorId;
            if (this.selectedBusinessId && !this.records.some(b => b.businessId === this.selectedBusinessId)) {
                this.selectedBusinessId = null;
                this.selectedBusiness = null;
                ++this.detailToken;
            }
        } catch (error) {
            if (token !== this.requestToken) return;
            this.errorMessage = error.body?.message || error.message || 'Unable to load businesses.';
            this.records = [];
        } finally {
            if (token === this.requestToken) this.loading = false;
        }
    }

    handleSearchInput(event) { this.searchInput = event.target.value || ''; }
    handleSearchKeydown(event) { if (event.key === 'Enter') this.handleSearch(); }
    handleSearch() {
        this.searchTerm = this.searchInput.trim();
        this.resetDirectory();
    }
    handleFilter(event) {
        this.recoveryFilter = event.detail.value;
        this.resetDirectory();
    }
    handleClear() {
        this.searchInput = '';
        this.searchTerm = '';
        this.recoveryFilter = '';
        this.resetDirectory();
    }
    resetDirectory() {
        this.pageNumber = 1;
        this.pageCursors = [{ date: null, id: null }];
        this.selectedBusinessId = null;
        this.selectedBusiness = null;
        ++this.detailToken;
        this.loadDirectory();
    }
    handleNext() {
        if (!this.hasMore || this.loading) return;
        this.pageCursors = [...this.pageCursors.slice(0, this.pageNumber),
            { date: this.nextCursorDate, id: this.nextCursorId }];
        this.pageNumber += 1;
        this.loadDirectory();
    }
    handlePrevious() {
        if (!this.hasPrevious || this.loading) return;
        this.pageNumber -= 1;
        this.loadDirectory();
    }
    async handleSelectBusiness(event) {
        const id = event.currentTarget.dataset.id;
        if (!id) return;
        if (id === this.selectedBusinessId) {
            this.selectedBusinessId = null;
            this.selectedBusiness = null;
            ++this.detailToken;
            this.markSelection();
            return;
        }
        this.selectedBusinessId = id;
        this.selectedBusiness = null;
        this.markSelection();
        await this.loadDetail(id);
    }
    markSelection() {
        this.records = this.records.map(b => ({ ...b,
            rowClass: b.businessId === this.selectedBusinessId
                ? 'directory-row directory-row-selected' : 'directory-row'
        }));
    }
    async loadDetail(id) {
        const token = ++this.detailToken;
        this.detailLoading = true;
        this.detailError = '';
        try {
            const result = await getRecoveryBusinessDetail({ businessId: id });
            if (token !== this.detailToken || id !== this.selectedBusinessId) return;
            this.selectedBusiness = this.formatBusiness(result);
            this.targetStatus = this.selectedBusiness.nextStatus || '';
        } catch (error) {
            if (token !== this.detailToken) return;
            this.detailError = error.body?.message || error.message || 'Unable to load assessment.';
        } finally {
            if (token === this.detailToken) this.detailLoading = false;
        }
    }
    async handleAdvance() {
        if (this.busy || !this.selectedBusiness?.hasNext) return;
        const selected = this.selectedBusiness;
        const target = this.targetStatus;
        const currentIndex = STAGES.indexOf(selected.recoveryStatus);
        const targetIndex = STAGES.indexOf(target);
        if (currentIndex < 0 || targetIndex <= currentIndex) {
            this.dispatchEvent(new ShowToastEvent({
                title: 'Select a Recovery Stage',
                message: 'Choose a later recovery stage before updating.',
                variant: 'warning'
            }));
            return;
        }
        const isFinal = target === 'Fully Recovered';
        const confirmed = await LightningConfirm.open({
            label: isFinal ? 'Confirm Full Business Recovery' : 'Confirm Recovery Stage Update',
            message: `Update ${selected.businessName} from ${selected.recoveryStatus} to ${target}? This is an operator-confirmed update using previously recorded evidence, not independent evidence verification. Incident status will not change.`,
            variant: 'header', theme: 'warning'
        });
        if (!confirmed || this.busy || this.selectedBusinessId !== selected.businessId) return;
        this.busy = true;
        try {
            await changeRecoveryStatus({ businessId: selected.businessId, nextStatus: target });
            this.dispatchEvent(new ShowToastEvent({
                title: 'Recovery Updated', message: `${selected.businessName}: ${target}`, variant: 'success'
            }));
            await Promise.all([this.loadDirectory(), this.loadDetail(selected.businessId)]);
            this.dispatchEvent(new CustomEvent('recoveryupdated'));
        } catch (error) {
            this.dispatchEvent(new ShowToastEvent({
                title: 'Recovery Update Failed',
                message: error.body?.message || error.message || 'Recovery update failed.', variant: 'error'
            }));
        } finally { this.busy = false; }
    }
}