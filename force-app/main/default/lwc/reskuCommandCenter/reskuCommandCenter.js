import getIncidentResolutions from '@salesforce/apex/ReskuIncidentResolutionHistoryService.getIncidentResolutions';
import resolveIncident from '@salesforce/apex/ReskuIncidentResolutionService.resolveIncident';
import getDispatchHistory from '@salesforce/apex/ReskuDispatchHistoryService.getDispatchHistory';
import { LightningElement, wire } from 'lwc';
import getDashboardMetrics from '@salesforce/apex/ReskuCommandCenterController.getDashboardMetrics';
import getPriorityIncidents from '@salesforce/apex/ReskuCommandCenterController.getPriorityIncidents';
import getResponseTeams from '@salesforce/apex/ReskuCommandCenterController.getResponseTeams';
import getRecoveryMetrics from '@salesforce/apex/ReskuCommandCenterController.getRecoveryMetrics';
import getRecommendations from '@salesforce/apex/ReskuDispatchRecommendationService.recommend';
import approveDispatch from '@salesforce/apex/ReskuDispatchApprovalService.approveDispatch';
import getActiveDispatches from '@salesforce/apex/ReskuDispatchLifecycleService.getActiveDispatches';
import advanceDispatch from '@salesforce/apex/ReskuDispatchLifecycleService.advanceDispatch';
import { refreshApex } from '@salesforce/apex';
import LightningConfirm from 'lightning/confirm';
import { ShowToastEvent } from 'lightning/platformShowToastEvent';

export default class ReskuCommandCenter extends LightningElement {
    businessIncidentLabel(names, number) {
        const business = names.length === 1 ? names[0]
            : names.length > 1 ? `${names.length} affected businesses`
                : 'No accessible linked business';
        const reference = number && number !== '0' ? `Incident #${number}` : 'Incident number unavailable';
        return `${business} — ${reference}`;
    }

        // Command Center navigation. Existing operational state remains unchanged.
    activeTab = 'incident';

    recoveryRefreshInterval = null;
    recoveryRefreshInProgress = false;
    recoveryRefreshPromise = null;
    recoveryWorkspaceRefreshInProgress = false;
    recoveryWorkspaceRefreshPending = false;
    recoveryWorkspaceRefreshError = '';

    connectedCallback() {
        this.recoveryRefreshInterval = setInterval(() => {
            this.refreshRecoveryMetrics();
        }, 15000);
    }

    disconnectedCallback() {
        if (this.recoveryRefreshInterval) {
            clearInterval(this.recoveryRefreshInterval);
            this.recoveryRefreshInterval = null;
        }
    }

    refreshRecoveryMetrics() {
        if (!this.recoveryWireResult) return Promise.resolve();
        if (this.recoveryRefreshPromise) return this.recoveryRefreshPromise;
        this.recoveryRefreshInProgress = true;
        this.recoveryRefreshPromise = refreshApex(this.recoveryWireResult).catch(error => {
            console.error('ReskuAI automatic recovery refresh failed', error);
        }).finally(() => {
            this.recoveryRefreshInProgress = false;
            this.recoveryRefreshPromise = null;
        });
        return this.recoveryRefreshPromise;
    }

    async handleRecoveryUpdated() {
        this.recoveryWorkspaceRefreshPending = true;
        if (this.recoveryWorkspaceRefreshInProgress) return;
        this.recoveryWorkspaceRefreshInProgress = true;
        try {
            this.recoveryWorkspaceRefreshPending = false;
            this.recoveryWorkspaceRefreshError = '';
            // Finish an older poll first, then fetch post-mutation metrics.
            if (this.recoveryRefreshPromise) await this.recoveryRefreshPromise;
            const assistance = this.template.querySelector('c-resku-recovery-assistance');
            const results = await Promise.allSettled([
                this.refreshRecoveryMetrics(), assistance?.refreshBusinesses()
            ]);
            const businesses = results[1];
            if (businesses.status === 'fulfilled' && businesses.value) {
                // One shared business-list refresh serves both tools; no agent invocation.
                this.template.querySelector('c-resku-recovery-intelligence')?.updateBusinessOptions(businesses.value);
            } else {
                this.recoveryWorkspaceRefreshError = 'Recovery stage saved. Reload this page if business information has not refreshed.';
            }
        } finally {
            this.recoveryWorkspaceRefreshInProgress = false;
            if (this.recoveryWorkspaceRefreshPending) this.handleRecoveryUpdated();
        }
    }

    get incidentTabClass() {
        return this.activeTab === 'incident'
            ? 'resku-tab-panel is-active'
            : 'resku-tab-panel';
    }

    get recoveryTabClass() {
        return this.activeTab === 'recovery'
            ? 'resku-tab-panel is-active'
            : 'resku-tab-panel';
    }

    get historyTabClass() {
        return this.activeTab === 'history'
            ? 'resku-tab-panel is-active'
            : 'resku-tab-panel';
    }

    get incidentTabSelected() {
        return this.activeTab === 'incident';
    }

    get recoveryTabSelected() {
        return this.activeTab === 'recovery';
    }

    get historyTabSelected() {
        return this.activeTab === 'history';
    }

    handleTabChange(event) {
        const requestedTab = event.currentTarget.dataset.tab;

        if (['incident', 'recovery', 'history'].includes(requestedTab)) {
            this.activeTab = requestedTab;
        }
    }
    // Step 160G: independent, non-destructive card visibility.
    collapsedSections = {
        priority: true,
        teams: true,
        recommendations: true,
        dispatch: true,
        history: true,
        resolution: true,
        assistance: true,
        funding: false,
        management: true,
        monitoring: true
    };

    handleToggleSection(event) {
        const key = event.currentTarget.dataset.section;

        if (!Object.prototype.hasOwnProperty.call(this.collapsedSections, key)) {
            return;
        }

        this.collapsedSections = {
            ...this.collapsedSections,
            [key]: !this.collapsedSections[key]
        };
    }

    get priorityExpanded() {
        return !this.collapsedSections.priority;
    }

    get priorityBodyClass() {
        return this.collapsedSections.priority
            ? 'resku-collapse-body is-collapsed'
            : 'resku-collapse-body';
    }

    get teamsExpanded() {
        return !this.collapsedSections.teams;
    }

    get teamsBodyClass() {
        return this.collapsedSections.teams
            ? 'resku-collapse-body is-collapsed'
            : 'resku-collapse-body';
    }

    get recommendationsExpanded() {
        return !this.collapsedSections.recommendations;
    }

    get recommendationsBodyClass() {
        return this.collapsedSections.recommendations
            ? 'resku-collapse-body is-collapsed'
            : 'resku-collapse-body';
    }

    get dispatchExpanded() {
        return !this.collapsedSections.dispatch;
    }

    get dispatchBodyClass() {
        return this.collapsedSections.dispatch
            ? 'resku-collapse-body is-collapsed'
            : 'resku-collapse-body';
    }

    get historyExpanded() {
        return !this.collapsedSections.history;
    }

    get historyBodyClass() {
        return this.collapsedSections.history
            ? 'resku-collapse-body is-collapsed'
            : 'resku-collapse-body';
    }

    get resolutionExpanded() {
        return !this.collapsedSections.resolution;
    }

    get resolutionBodyClass() {
        return this.collapsedSections.resolution
            ? 'resku-collapse-body is-collapsed'
            : 'resku-collapse-body';
    }

    get assistanceExpanded() {
        return !this.collapsedSections.assistance;
    }

    get assistanceBodyClass() {
        return this.collapsedSections.assistance
            ? 'resku-collapse-body is-collapsed'
            : 'resku-collapse-body';
    }

    get fundingExpanded() {
        return !this.collapsedSections.funding;
    }

    get fundingBodyClass() {
        return this.collapsedSections.funding
            ? 'resku-collapse-body is-collapsed'
            : 'resku-collapse-body';
    }
    get managementExpanded() {
        return !this.collapsedSections.management;
    }

    get managementBodyClass() {
        return this.collapsedSections.management
            ? 'resku-collapse-body is-collapsed'
            : 'resku-collapse-body';
    }

    get monitoringExpanded() {
        return !this.collapsedSections.monitoring;
    }

    get monitoringBodyClass() {
        return this.collapsedSections.monitoring
            ? 'resku-collapse-body is-collapsed'
            : 'resku-collapse-body';
    }

    activeDispatches = [];
    dispatchesLoading = true;
    dispatchesError = false;
    dispatchTransitionInProgress = false;
    dispatchesWireResult;

    @wire(getActiveDispatches)
    wiredActiveDispatches(result) {
        this.dispatchesWireResult = result;
        const { data, error } = result;

        if (data) {
            this.activeDispatches = data.map(item => ({
                ...item,
                incidentLabel: this.businessIncidentLabel(item.businessNames || [], item.incidentName),
                businessNamesLabel: (item.businessNames || []).join(', '),
                actionLabel: item.nextStatus
                    ? `Move to ${item.nextStatus}`
                    : 'No Further Action'
            }));

            this.dispatchesLoading = false;
            this.dispatchesError = false;
        } else if (error) {
            this.activeDispatches = [];
            this.dispatchesLoading = false;
            this.dispatchesError = true;
            console.error('ReskuAI active dispatches error', error);
        }
    }

    get hasActiveDispatches() {
        return this.activeDispatches.length > 0;
    }

    async handleAdvanceDispatch(event) {
        if (this.dispatchTransitionInProgress) {
            return;
        }

        const dispatchId = event.currentTarget.dataset.dispatchId;
        const nextStatus = event.currentTarget.dataset.nextStatus;

        const selected = this.activeDispatches.find(
            item => item.dispatchId === dispatchId
        );

        if (!selected || !nextStatus) {
            return;
        }

        const confirmed = await LightningConfirm.open({
            label: 'Confirm Dispatch Status Change',
            message:
                `Move ${selected.teamName} from ${selected.status} ` +
                `to ${nextStatus}? ` +
                (nextStatus === 'Completed'
                    ? 'The team may become Available again.'
                    : 'The dispatch status will be updated.'),
            variant: 'header',
            theme: 'warning'
        });

        if (!confirmed || this.dispatchTransitionInProgress) {
            return;
        }

        this.dispatchTransitionInProgress = true;

        try {
            const result = await advanceDispatch({
                dispatchId,
                requestedStatus: nextStatus
            });

            this.dispatchEvent(
                new ShowToastEvent({
                    title: 'Dispatch Updated',
                    message: result.message,
                    variant: 'success'
                })
            );

            await Promise.all([
                refreshApex(this.dispatchesWireResult),
                this.refreshDispatchHistory(),
                refreshApex(this.metricsWireResult),
                refreshApex(this.teamsWireResult),
                refreshApex(this.recommendationsWireResult)
            ]);
        } catch (error) {
            const message = error?.body?.message ||
                error?.message ||
                'Unable to update dispatch status.';

            this.dispatchEvent(
                new ShowToastEvent({
                    title: 'Dispatch Update Failed',
                    message,
                    variant: 'error'
                })
            );
        } finally {
            this.dispatchTransitionInProgress = false;
        }
    }

    approvalInProgress = false;

    async handleApproveClick(event) {
        if (this.approvalInProgress) {
            return;
        }

        const incidentId = event.currentTarget.dataset.incidentId;
        const teamId = event.currentTarget.dataset.teamId;

        const recommendation = this.recommendations.find(
            item => item.incidentId === incidentId &&
                    item.teamId === teamId
        );

        if (!recommendation) {
            return;
        }

        const confirmed = await LightningConfirm.open({
            label: 'Confirm Response Team Dispatch',
            message:
                `Assign ${recommendation.teamName} to ` +
                `${recommendation.incidentLabel}? ` +
                'This creates a dispatch record and marks the team Assigned.',
            variant: 'header',
            theme: 'warning'
        });

        if (!confirmed || this.approvalInProgress) {
            return;
        }

        this.approvalInProgress = true;

        try {
            const result = await approveDispatch({
                incidentId,
                teamId
            });

            this.dispatchEvent(
                new ShowToastEvent({
                    title: 'Dispatch Approved',
                    message: result.message,
                    variant: 'success'
                })
            );

            await Promise.all([
                refreshApex(this.metricsWireResult),
                refreshApex(this.incidentsWireResult),
                refreshApex(this.dispatchesWireResult),
                this.refreshDispatchHistory(),
                refreshApex(this.teamsWireResult),
                refreshApex(this.recommendationsWireResult)
            ]);
        } catch (error) {
            const message = error?.body?.message ||
                error?.message ||
                'Unable to approve dispatch.';

            this.dispatchEvent(
                new ShowToastEvent({
                    title: 'Dispatch Approval Failed',
                    message,
                    variant: 'error'
                })
            );
        } finally {
            this.approvalInProgress = false;
        }
    }

    historyRecords = [];
    historyLoading = true;
    historyError = false;
    historySearch = '';
    historyOpen = false;
    selectedHistoryId = null;
    historyWireResult;

    @wire(getDispatchHistory)
    wiredHistory(result) {
        this.historyWireResult = result;
        const { data, error } = result;
        if (data) {
            this.historyRecords = data.map(item => ({
                ...item,
                storyLabel: (item.businesses || []).length === 1
                    ? item.businesses[0].businessName
                    : ((item.businesses || []).length > 1
                        ? `${item.businesses.length} affected businesses`
                        : (item.incidentLocation || 'Incident without linked business')),
                incidentLabel: item.incidentName && item.incidentName !== '0'
                    ? item.incidentName : 'Reported Incident',
                events: (item.events || []).map(event => ({
                    ...event,
                    key: event.eventId,
                    hasTime: Boolean(event.occurredAt)
                }))
            }));
            // Keep the selected report stable during refresh; select the newest completed dispatch initially.
            if (!this.historyRecords.some(item => item.dispatchId === this.selectedHistoryId)) {
                this.selectedHistoryId = this.latestCompletedDispatch?.dispatchId || this.historyRecords[0]?.dispatchId || null;
            }
            this.historyLoading = false;
            this.historyError = false;
        } else if (error) {
            this.historyLoading = false;
            this.historyError = true;
            console.error('ReskuAI dispatch history error', error);
        }
    }

    get latestCompletedDispatch() {
        const completed = this.historyRecords.filter(item => item.status === 'Completed');
        completed.sort((a, b) => {
            if (a.completedAt && b.completedAt) return new Date(b.completedAt) - new Date(a.completedAt);
            if (a.completedAt) return -1;
            if (b.completedAt) return 1;
            return new Date(b.dispatchedAt || 0) - new Date(a.dispatchedAt || 0);
        });
        return completed.length ? completed[0] : null;
    }

    get hasLatestCompletedDispatch() {
        return Boolean(this.latestCompletedDispatch);
    }

    get filteredHistory() {
        const q = (this.historySearch || '').trim().toLowerCase();
        return this.historyRecords.filter(item => !q || [
            item.dispatchName, item.incidentLabel, item.incidentLocation,
            item.teamName, item.status, item.storyLabel, item.incidentType,
            ...(item.businesses || []).map(b => b.businessName)
        ].some(value => String(value || '').toLowerCase().includes(q)));
    }

    get hasFilteredHistory() {
        return this.filteredHistory.length > 0;
    }

    get selectedHistory() {
        return this.historyRecords.find(item => item.dispatchId === this.selectedHistoryId) || null;
    }

    get hasSelectedHistory() {
        return Boolean(this.selectedHistory);
    }

    get selectedTimeline() {
        const item = this.selectedHistory;
        if (!item) return [];
        const stages = ['Assigned', 'En Route', 'On Site', 'Completed'];
        return stages.map((status, index) => {
            const event = item.events.find(e => e.status === status);
            const legacyAssigned = status === 'Assigned' && !event && item.dispatchedAt;
            return {
                key: `${item.dispatchId}-${index}`,
                status,
                occurredAt: event ? event.occurredAt : (legacyAssigned ? item.dispatchedAt : null),
                hasTime: Boolean(event?.occurredAt || legacyAssigned),
                operatorName: event ? event.operatorName : (legacyAssigned ? 'Not recorded (legacy)' : 'Not recorded'),
                note: event ? event.notes : (legacyAssigned ? 'Original dispatch timestamp' : 'No recorded event for this stage'),
                styleClass: event ? 'resku-timeline-step recorded' : 'resku-timeline-step missing'
            };
        });
    }

    handleHistorySearch(event) {
        this.historySearch = event.target.value;
    }

    handleToggleHistory() {
        this.historyOpen = !this.historyOpen;
    }

    handleSelectHistory(event) {
        this.selectedHistoryId = event.currentTarget.dataset.dispatchId;
        this.historyOpen = true;
    }

    async refreshDispatchHistory() {
        if (this.historyWireResult) await refreshApex(this.historyWireResult);
    }
    resolutionNotes = '';
    resolutionInProgress = false;

    handleResolutionNotes(event) {
        this.resolutionNotes = event.target.value;
    }

    get canResolveSelectedIncident() {
        return Boolean(this.selectedIncidentId) && !this.selectedIncidentIsResolved && !this.resolutionInProgress &&
            (this.resolutionNotes || '').trim().length >= 10;
    }

    async handleResolveIncident() {
        if (!this.canResolveSelectedIncident) return;
        const selectedId = this.selectedIncidentId;
        const incidentLabel = this.selectedIncidentLabel;
        const confirmed = await LightningConfirm.open({
            label: 'Confirm Incident Resolution',
            message: `Resolve ${incidentLabel}? All dispatches must be completed. This will not mark affected businesses as recovered.`,
            variant: 'header',
            theme: 'warning'
        });
        if (!confirmed || this.resolutionInProgress) return;
        this.resolutionInProgress = true;
        try {
            const result = await resolveIncident({ incidentId: selectedId, notes: this.resolutionNotes });
            this.resolutionNotes = '';
            this.dispatchEvent(new ShowToastEvent({ title: 'Incident Resolved', message: result.message, variant: 'success' }));
            await Promise.all([
                refreshApex(this.incidentsWireResult),
                refreshApex(this.metricsWireResult),
                refreshApex(this.recoveryWireResult),
                refreshApex(this.resolutionHistoryWireResult),
                this.refreshDispatchHistory()
            ]);
        } catch (error) {
            this.dispatchEvent(new ShowToastEvent({
                title: 'Resolution Failed',
                message: error?.body?.message || error?.message || 'Unable to resolve incident.',
                variant: 'error'
            }));
        } finally {
            this.resolutionInProgress = false;
        }
    }
    metrics = [
        { label: 'Active Incidents', value: '...', detail: 'Loading Salesforce data' },
        { label: 'Available Teams', value: '...', detail: 'Loading Salesforce data' },
        { label: 'Active Dispatches', value: '...', detail: 'Loading Salesforce data' },
        { label: 'Affected Businesses', value: '...', detail: 'Loading Salesforce data' }
    ];

    recommendations = [];
    recommendationsLoading = true;
    recommendationsError = false;
    selectedIncidentId = null;

    @wire(getRecommendations, { incidentId: '$selectedIncidentId' })
    wiredRecommendations(result) {
        this.recommendationsWireResult = result;
        const { data, error } = result;
        if (data) {
            this.recommendations = data.map(team => ({
                key: `${this.selectedIncidentId}-${team.teamId}`,
                incidentId: this.selectedIncidentId,
                teamId: team.teamId,
                teamName: team.teamName,
                teamType: team.teamType,
                operatingArea: team.operatingArea,
                score: team.score,
                explanation: team.explanation,
                incidentLabel: this.selectedIncidentLabel
            }));

            this.recommendationsLoading = false;
            this.recommendationsError = false;
        } else if (error) {
            this.recommendations = [];
            this.recommendationsLoading = false;
            this.recommendationsError = true;
            console.error('ReskuAI recommendations error', error);
        }
    }

    get hasRecommendations() {
        return this.recommendations.length > 0;
    }

    get selectedIncidentLabel() {
        const incident = this.incidents.find(
            item => item.id === this.selectedIncidentId
        );
        return incident ? incident.title : 'Selected Incident';
    }
    incidentResolutionRecords = [];
    resolutionHistoryLoading = true;
    resolutionHistoryError = false;
    resolutionHistoryWireResult;

    @wire(getIncidentResolutions)
    wiredIncidentResolutions(result) {
        this.resolutionHistoryWireResult = result;
        const { data, error } = result;
        if (data) {
            this.incidentResolutionRecords = data;
            this.resolutionHistoryLoading = false;
            this.resolutionHistoryError = false;
        } else if (error) {
            this.resolutionHistoryLoading = false;
            this.resolutionHistoryError = true;
            console.error('ReskuAI incident resolution history error', error);
        }
    }

    get incidentDisplayRecords() {
        return this.incidents.map(incident => {
            const detail = this.incidentResolutionRecords.find(item => item.incidentId === incident.id);
            const status = detail?.status || 'Status unavailable';
            return {
                ...incident,
                status
            };
        });
    }

    get selectedResolutionRecord() {
        return this.incidentResolutionRecords.find(item => item.incidentId === this.selectedIncidentId) || null;
    }

    get selectedIncidentIsResolved() {
        return this.selectedResolutionRecord?.status === 'Resolved';
    }

    get selectedIncidentStatus() {
        return this.selectedResolutionRecord?.status || 'Status unavailable';
    }

    get selectedResolutionHasTime() {
        return Boolean(this.selectedResolutionRecord?.resolvedAt);
    }

    get selectedResolutionOperator() {
        return this.selectedResolutionRecord?.resolvedBy || 'Not recorded';
    }

    get selectedResolutionNotes() {
        return this.selectedResolutionRecord?.notes || 'No resolution notes recorded';
    }
    incidentSearch = '';
incidentStatusFilter = 'active';

handleIncidentSearch(event) {
    this.incidentSearch = event.target.value || '';
}

handleIncidentStatusFilter(event) {
    this.incidentStatusFilter = event.target.value;
}

handleSelectIncident(event) {
    const incidentId = event.currentTarget.dataset.id;

    if (!incidentId || incidentId === this.selectedIncidentId) {
        return;
    }

    this.selectedIncidentId = incidentId;
    this.resolutionNotes = '';
    this.recommendations = [];
    this.recommendationsLoading = true;
}

get filteredIncidentRecords() {
    const query = this.incidentSearch.trim().toLowerCase();

    return this.incidentDisplayRecords
        .filter(item => {
            if (this.incidentStatusFilter === 'active') {
                return item.status !== 'Resolved';
            }

            if (this.incidentStatusFilter === 'resolved') {
                return item.status === 'Resolved';
            }

            return true;
        })
        .filter(item => {
            if (!query) return true;

            return [
                item.title,
                item.location,
                item.businessNames,
                item.type
            ].filter(Boolean).join(' ').toLowerCase().includes(query);
        })
        .map(item => ({
            ...item,
            selected: item.id === this.selectedIncidentId,
            cardClass: item.id === this.selectedIncidentId
                ? 'resku-incident-choice resku-incident-choice-selected'
                : 'resku-incident-choice'
        }));
}

get hasFilteredIncidents() {
    return this.filteredIncidentRecords.length > 0;
}
incidents = [];
    teams = [];

    incidentsLoading = true;
    teamsLoading = true;

    incidentsError = false;
    teamsError = false;

    @wire(getDashboardMetrics)
    wiredMetrics(result) {
        this.metricsWireResult = result;
        const { data, error } = result;
        if (data) {
            this.metrics = [
                {
                    label: 'Active Incidents',
                    value: String(data.activeIncidents),
                    detail: 'Unresolved incidents'
                },
                {
                    label: 'Available Teams',
                    value: String(data.availableTeams),
                    detail: 'Ready for assignment'
                },
                {
                    label: 'Active Dispatches',
                    value: String(data.activeDispatches),
                    detail: 'Not completed'
                },
                {
                    label: 'Affected Businesses',
                    value: String(data.affectedBusinesses),
                    detail: 'Registered businesses'
                }
            ];
        } else if (error) {
            this.metrics = this.metrics.map(item => ({
                ...item,
                value: '--',
                detail: 'Unable to load Salesforce data'
            }));

            console.error('ReskuAI dashboard metrics error', error);
        }
    }

    @wire(getPriorityIncidents)
    wiredIncidents(result) {
        this.incidentsWireResult = result;
        const { data, error } = result;
        if (data) {
            this.incidents = data.map(record => {
                const hasScore =
                    record.Urgency_Score__c !== null &&
                    record.Urgency_Score__c !== undefined;

                const score = hasScore
                    ? Number(record.Urgency_Score__c)
                    : null;

                let priority = 'NOT ASSESSED';
                let style = 'badge moderate';

                if (score !== null && score >= 80) {
                    priority = 'CRITICAL';
                    style = 'badge critical';
                } else if (score !== null && score >= 50) {
                    priority = 'HIGH';
                    style = 'badge high';
                } else if (score !== null) {
                    priority = 'MODERATE';
                }

                return {
                    id: record.Id,
                    title: this.businessIncidentLabel(
                        (record.AffectedBusinesses__r || []).map(business => business.Name), record.Name
                    ),
                    location: record.Location__c || 'Location not specified',
                    priority,
                    style,
                    status: record.Incident_Status__c || 'Unknown',
                    type: record.Incident_Type__c || '',
                    businessNames: (record.AffectedBusinesses__r || []).map(business => business.Name).join(', '),
                    hasMultipleBusinesses: (record.AffectedBusinesses__r || []).length > 1
                };
            });

            this.selectedIncidentId =
                this.incidents.find(item => item.id === this.selectedIncidentId)?.id ||
                this.incidents.find(item => item.status !== 'Resolved')?.id ||
                this.incidents[0]?.id ||
                null;

            if (!this.selectedIncidentId) {
                this.recommendations = [];
                this.recommendationsLoading = false;
            }
            this.incidentsLoading = false;
            this.incidentsError = false;
        } else if (error) {
incidents = [];
            this.selectedIncidentId = this.incidents.length
                ? this.incidents[0].id
                : null;

            if (!this.selectedIncidentId) {
                this.recommendations = [];
                this.recommendationsLoading = false;
            }
            this.incidentsLoading = false;
            this.incidentsError = true;

            console.error('ReskuAI incidents error', error);
        }
    }

    @wire(getResponseTeams)
    wiredTeams(result) {
        this.teamsWireResult = result;
        const { data, error } = result;
        if (data) {
            this.teams = data.map(record => {
                const status = record.Availability__c || 'Unknown';

                return {
                    id: record.Id,
                    name: record.Name,
                    area: record.Operating_Area__c || 'Area not specified',
                    status: status.toUpperCase(),
                    style: status === 'Available'
                        ? 'badge available'
                        : 'badge assigned'
                };
            });

            this.teamsLoading = false;
            this.teamsError = false;
        } else if (error) {
            this.teams = [];
            this.teamsLoading = false;
            this.teamsError = true;

            console.error('ReskuAI teams error', error);
        }
    }

        get incidentFilterOptions() {
        return [
            { label: 'Active', value: 'active' },
            { label: 'All incidents', value: 'all' },
            { label: 'Resolved', value: 'resolved' }
        ];
    }

    get filteredIncidentCount() {
        return this.filteredIncidentRecords.length;
    }

    get totalIncidentCount() {
        return this.incidents.length;
    }
get hasIncidents() {
        return this.incidents.length > 0;
    }

    get hasTeams() {
        return this.teams.length > 0;
    }

    get showEmptyIncidents() {
        return !this.incidentsLoading &&
            !this.incidentsError &&
            !this.hasIncidents;
    }

    get showEmptyTeams() {
        return !this.teamsLoading &&
            !this.teamsError &&
            !this.hasTeams;
    }

    recovery = {
        percentage: 0,
        total: 0,
        recovered: 0,
        remaining: 0,
        barStyle: 'width: 0%'
    };

    recoveryLoading = true;
    recoveryError = false;

    @wire(getRecoveryMetrics)
    wiredRecovery(result) {
        this.recoveryWireResult = result;
        const { data, error } = result;
        if (data) {
            const total = Number(data.totalBusinesses || 0);
            const recovered = Number(data.recoveredBusinesses || 0);
            const percentage = Number(data.recoveryPercentage || 0);

            this.recovery = {
                percentage,
                total,
                recovered,
                remaining: Math.max(0, total - recovered),
                barStyle: `width: ${Math.min(100, Math.max(0, percentage))}%`
            };

            this.recoveryLoading = false;
            this.recoveryError = false;
        } else if (error) {
            this.recoveryLoading = false;
            this.recoveryError = true;
            console.error('ReskuAI recovery metrics error', error);
        }
    }

    get recoveryPercentageLabel() {
        return `${this.recovery.percentage}%`;
    }

    get hasRecoveryData() {
        return this.recovery.total > 0;
    }
}
