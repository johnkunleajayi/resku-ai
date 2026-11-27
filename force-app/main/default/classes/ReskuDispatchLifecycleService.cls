public with sharing class ReskuDispatchLifecycleService {

    public class DispatchView {
        @AuraEnabled public Id dispatchId { get; set; }
        @AuraEnabled public String dispatchName { get; set; }
        @AuraEnabled public Id incidentId { get; set; }
        @AuraEnabled public String incidentName { get; set; }
        @AuraEnabled public String incidentLocation { get; set; }
        @AuraEnabled public List<String> businessNames { get; set; }
        @AuraEnabled public Id teamId { get; set; }
        @AuraEnabled public String teamName { get; set; }
        @AuraEnabled public String status { get; set; }
        @AuraEnabled public String nextStatus { get; set; }
        @AuraEnabled public Datetime dispatchedAt { get; set; }
    }

    public class TransitionResult {
        @AuraEnabled public Id dispatchId { get; set; }
        @AuraEnabled public String status { get; set; }
        @AuraEnabled public String message { get; set; }
    }

    @AuraEnabled(cacheable=true)
    public static List<DispatchView> getActiveDispatches() {
        List<DispatchView> result = new List<DispatchView>();

        for (Resku_Dispatch__c dispatch : [
            SELECT Id, Name, Incident__c, Incident__r.Name,
                   Incident__r.Location__c,
                   Response_Team__c, Response_Team__r.Name,
                   Dispatch_Status__c, Dispatched_At__c
            FROM Resku_Dispatch__c
            WHERE Dispatch_Status__c != 'Completed'
            WITH USER_MODE
            ORDER BY Dispatched_At__c DESC NULLS LAST
            LIMIT 50
        ]) {
            DispatchView item = new DispatchView();

            item.dispatchId = dispatch.Id;
            item.dispatchName = dispatch.Name;
            item.incidentId = dispatch.Incident__c;
            item.incidentName = dispatch.Incident__r == null
                ? 'Incident unavailable'
                : dispatch.Incident__r.Name;
            item.incidentLocation = dispatch.Incident__r == null
                ? ''
                : dispatch.Incident__r.Location__c;
            item.teamId = dispatch.Response_Team__c;
            item.teamName = dispatch.Response_Team__r == null
                ? 'Team unavailable'
                : dispatch.Response_Team__r.Name;
            item.status = dispatch.Dispatch_Status__c;
            item.dispatchedAt = dispatch.Dispatched_At__c;

            if (item.status == 'Assigned') {
                item.nextStatus = 'En Route';
            } else if (item.status == 'En Route') {
                item.nextStatus = 'On Site';
            } else if (item.status == 'On Site') {
                item.nextStatus = 'Completed';
            }

            result.add(item);
        }

        Set<Id> incidentIds = new Set<Id>();
        for (DispatchView item : result) {
            item.businessNames = new List<String>();
            if (item.incidentId != null) incidentIds.add(item.incidentId);
        }
        Map<Id, List<String>> namesByIncident = new Map<Id, List<String>>();
        if (!incidentIds.isEmpty()) {
            for (Resku_Affected_Business__c business : [
                SELECT Id, Name, Incident__c FROM Resku_Affected_Business__c
                WHERE Incident__c IN :incidentIds
                WITH USER_MODE ORDER BY Name, Id
            ]) {
                if (!namesByIncident.containsKey(business.Incident__c)) {
                    namesByIncident.put(business.Incident__c, new List<String>());
                }
                namesByIncident.get(business.Incident__c).add(business.Name);
            }
        }
        for (DispatchView item : result) {
            if (namesByIncident.containsKey(item.incidentId)) {
                item.businessNames = namesByIncident.get(item.incidentId);
            }
        }
        return result;
    }

    @AuraEnabled
    public static TransitionResult advanceDispatch(
        Id dispatchId,
        String requestedStatus
    ) {
        if (dispatchId == null || String.isBlank(requestedStatus)) {
            throw new AuraHandledException(
                'Dispatch and requested status are required.'
            );
        }

        // Lock the dispatch and its team before updating.
        List<Resku_Dispatch__c> records = [
            SELECT Id, Dispatch_Status__c, Response_Team__c
            FROM Resku_Dispatch__c
            WHERE Id = :dispatchId
            FOR UPDATE
        ];

        if (records.isEmpty()) {
            throw new AuraHandledException(
                'Dispatch not found.'
            );
        }

        Resku_Dispatch__c dispatch = records[0];

        String expectedStatus;

        if (dispatch.Dispatch_Status__c == 'Assigned') {
            expectedStatus = 'En Route';
        } else if (dispatch.Dispatch_Status__c == 'En Route') {
            expectedStatus = 'On Site';
        } else if (dispatch.Dispatch_Status__c == 'On Site') {
            expectedStatus = 'Completed';
        } else {
            throw new AuraHandledException(
                'Dispatch is already completed or has an invalid status.'
            );
        }

        if (requestedStatus != expectedStatus) {
            throw new AuraHandledException(
                'Invalid dispatch transition. Expected: ' +
                expectedStatus
            );
        }

        Resku_Response_Team__c team;

        if (dispatch.Response_Team__c != null) {
            List<Resku_Response_Team__c> teams = [
                SELECT Id, Availability__c
                FROM Resku_Response_Team__c
                WHERE Id = :dispatch.Response_Team__c
                FOR UPDATE
            ];

            if (!teams.isEmpty()) {
                team = teams[0];
            }
        }

        dispatch.Dispatch_Status__c = expectedStatus;
        update dispatch;

        if (expectedStatus == 'Completed' && team != null) {
            Integer otherActive = [
                SELECT COUNT()
                FROM Resku_Dispatch__c
                WHERE Response_Team__c = :team.Id
                AND Id != :dispatch.Id
                AND Dispatch_Status__c != 'Completed'
            ];

            if (otherActive == 0 &&
                team.Availability__c == 'Assigned') {
                team.Availability__c = 'Available';
                update team;
            }
        }

        Integer eventSequence;

        if (expectedStatus == 'En Route') {
            eventSequence = 2;
        } else if (expectedStatus == 'On Site') {
            eventSequence = 3;
        } else {
            eventSequence = 4;
        }

        ReskuDispatchEventService.recordEvent(
            dispatch.Id,
            expectedStatus,
            System.now(),
            eventSequence,
            'Dispatch advanced to ' + expectedStatus + '.'
        );

        TransitionResult result = new TransitionResult();
        result.dispatchId = dispatch.Id;
        result.status = expectedStatus;
        result.message = 'Dispatch advanced to ' + expectedStatus + '.';

        return result;
    }
}
