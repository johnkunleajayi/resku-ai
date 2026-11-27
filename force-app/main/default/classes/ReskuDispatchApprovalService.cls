public with sharing class ReskuDispatchApprovalService {

    public class DispatchResult {
        @AuraEnabled public Id dispatchId { get; set; }
        @AuraEnabled public String message { get; set; }
    }

    @AuraEnabled
    public static DispatchResult approveDispatch(
        Id incidentId,
        Id teamId
    ) {
        if (incidentId == null || teamId == null) {
            throw new AuraHandledException(
                'Incident and response team are required.'
            );
        }

        // Lock the incident and team to prevent conflicting assignments.
        List<Resku_Incident__c> incidents = [
            SELECT Id, Incident_Status__c, Incident_Type__c,
                   Location__c
            FROM Resku_Incident__c
            WHERE Id = :incidentId
            FOR UPDATE
        ];

        if (incidents.isEmpty() ||
            incidents[0].Incident_Status__c == 'Resolved') {
            throw new AuraHandledException(
                'Incident is unavailable or already resolved.'
            );
        }

        List<Resku_Response_Team__c> teams = [
            SELECT Id, Team_Type__c, Availability__c,
                   Operating_Area__c
            FROM Resku_Response_Team__c
            WHERE Id = :teamId
            FOR UPDATE
        ];

        if (teams.isEmpty() ||
            teams[0].Availability__c != 'Available') {
            throw new AuraHandledException(
                'Response team is no longer available.'
            );
        }

        // Confirm the team still qualifies for this incident.
        Boolean recommended = false;

        for (ReskuDispatchRecommendationService.Recommendation item :
            ReskuDispatchRecommendationService.recommend(incidentId)) {

            if (item.teamId == teamId) {
                recommended = true;
                break;
            }
        }

        if (!recommended) {
            throw new AuraHandledException(
                'This team is not currently recommended for the incident.'
            );
        }

        Integer duplicates = [
            SELECT COUNT()
            FROM Resku_Dispatch__c
            WHERE Incident__c = :incidentId
            AND Response_Team__c = :teamId
            AND Dispatch_Status__c != 'Completed'
        ];

        if (duplicates > 0) {
            throw new AuraHandledException(
                'An active dispatch already exists for this incident and team.'
            );
        }

        Resku_Dispatch__c dispatch = new Resku_Dispatch__c(
            Name = 'ReskuAI Approved Dispatch',
            Incident__c = incidentId,
            Response_Team__c = teamId,
            Dispatch_Status__c = 'Assigned',
            Dispatched_At__c = System.now()
        );

        insert dispatch;

        Resku_Response_Team__c team = teams[0];
        team.Availability__c = 'Assigned';
        update team;

        ReskuDispatchEventService.recordEvent(
            dispatch.Id,
            'Assigned',
            dispatch.Dispatched_At__c,
            1,
            'Dispatch approved and response team assigned.'
        );

        DispatchResult result = new DispatchResult();
        result.dispatchId = dispatch.Id;
        result.message = 'Dispatch approved and response team assigned.';

        return result;
    }
}
