import { LightningElement } from 'lwc';
import getFundingPage from '@salesforce/apex/ReskuFundingDashboardController.getFundingPage';

const PAGE_SIZE = 10;

export default class ReskuFundingMatches extends LightningElement {
    records = [];
    totalCount = 0;
    totalAmount = 0;
    organizationCount = 0;
    hasMore = false;
    loading = true;
    errorMessage = '';
    searchTerm = '';
    statusFilter = 'All';
    pageNumber = 1;
    selectedId = null;

    cursorStack = [null];
    refreshTimer;
    requestVersion = 0;
    searchTimeout;

    connectedCallback() {
        this.loadPage();

        this.refreshTimer = setInterval(() => {
            this.loadPage();
        }, 15000);
    }

    disconnectedCallback() {
        this.requestVersion++;

        if (this.refreshTimer) {
            clearInterval(this.refreshTimer);
            this.refreshTimer = null;
        }

        if (this.searchTimeout) {
            clearTimeout(this.searchTimeout);
            this.searchTimeout = null;
        }
    }

    async loadPage() {
        const version = ++this.requestVersion;
        this.loading = true;
        this.errorMessage = '';

        const cursor = this.cursorStack[this.pageNumber - 1];

        try {
            const result = await getFundingPage({
                searchTerm: this.searchTerm,
                statusFilter: this.statusFilter,
                pageSize: PAGE_SIZE,
                cursorDate: cursor?.date || null,
                cursorId: cursor?.id || null
            });

            if (version !== this.requestVersion) return;

            this.totalCount = result.totalCount || 0;
            this.totalAmount = result.totalAmount || 0;
            this.organizationCount = result.organizationCount || 0;
            this.hasMore = Boolean(result.hasMore);

            this.records = (result.records || []).map(item => ({
                id: item.Id,
                business: item.Affected_Business__r?.Name || 'Unknown business',
                incident: item.Affected_Business__r?.Reported_Incident_Type__c || 'Not specified',
                organization: item.Funding_Organization__r?.Name || 'Not available',
                organizationType: item.Funding_Organization__r?.Organization_Type__c || '',
                minimum: item.Funding_Organization__r?.Minimum_Funding__c,
                maximum: item.Funding_Organization__r?.Maximum_Funding__c,
                amount: item.Requested_Amount__c,
                status: item.Match_Status__c,
                matchedDate: item.Matched_Date__c,
                createdDate: item.CreatedDate,
                expanded: item.Id === this.selectedId
            }));

            if (this.hasMore && this.records.length) {
                const last = this.records[this.records.length - 1];

                this.cursorStack[this.pageNumber] = {
                    date: this.toApexDatetime(last.createdDate),
                    id: last.id
                };
            }

            if (!this.hasMore && this.pageNumber > 1 && !this.records.length) {
                this.pageNumber--;
                this.cursorStack = this.cursorStack.slice(0, this.pageNumber);
                await this.loadPage();
            }
        } catch (error) {
            if (version !== this.requestVersion) return;

            this.errorMessage =
                error?.body?.message ||
                error?.message ||
                'Unable to load funding matches.';
        } finally {
            if (version === this.requestVersion) {
                this.loading = false;
            }
        }
    }

    toApexDatetime(value) {
        if (!value) return null;

        return value.replace('T', ' ').replace(/Z$/, '');
    }

    handleSearch(event) {
        const value = event.target.value;

        if (this.searchTimeout) clearTimeout(this.searchTimeout);

        this.searchTimeout = setTimeout(() => {
            this.searchTerm = value;
            this.resetPagination();
        }, 350);
    }

    handleStatus(event) {
        this.statusFilter = event.detail.value;
        this.resetPagination();
    }

    resetPagination() {
        this.pageNumber = 1;
        this.cursorStack = [null];
        this.selectedId = null;
        this.loadPage();
    }

    handleNext() {
        if (!this.hasMore || this.loading) return;

        this.pageNumber++;
        this.selectedId = null;
        this.loadPage();
    }

    handlePrevious() {
        if (this.pageNumber <= 1 || this.loading) return;

        this.pageNumber--;
        this.selectedId = null;
        this.loadPage();
    }

    handleToggleDetails(event) {
        const id = event.currentTarget.dataset.id;
        this.selectedId = this.selectedId === id ? null : id;

        this.records = this.records.map(item => ({
            ...item,
            expanded: item.id === this.selectedId
        }));
    }

    handleRefresh() {
        this.loadPage();
    }

    get statusOptions() {
        return [
            { label: 'All statuses', value: 'All' },
            { label: 'Matched', value: 'Matched' },
            { label: 'Referred', value: 'Referred' },
            { label: 'Accepted', value: 'Accepted' },
            { label: 'Declined', value: 'Declined' }
        ];
    }

    get hasRecords() {
        return this.records.length > 0;
    }

    get hasPrevious() {
        return this.pageNumber > 1;
    }

    get previousDisabled() {
        return !this.hasPrevious || this.loading;
    }

    get nextDisabled() {
        return !this.hasMore || this.loading;
    }

    get showingFrom() {
        return this.hasRecords ? (this.pageNumber - 1) * PAGE_SIZE + 1 : 0;
    }

    get showingTo() {
        return (this.pageNumber - 1) * PAGE_SIZE + this.records.length;
    }
}