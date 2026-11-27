public with sharing class ReskuIncidentResolutionService {
    public class ResolutionResult {
        @AuraEnabled public Id incidentId { get; set; }
        @AuraEnabled public String message { get; set; }
    }
    @AuraEnabled
    public static ResolutionResult resolveIncident(Id incidentId, String notes) {
        if (incidentId == null || String.isBlank(notes) || notes.trim().length() < 10) {
            throw new AuraHandledException('Select an incident and enter resolution notes (at least 10 characters).');
        }
        if (notes.length() > 32000) {
            throw new AuraHandledException('Resolution notes are too long.');
        }
        if (!Schema.sObjectType.Resku_Incident__c.isUpdateable() ||
            !Schema.sObjectType.Resku_Incident__c.fields.Incident_Status__c.isUpdateable() ||
            !Schema.sObjectType.Resku_Incident__c.fields.Resolved_At__c.isUpdateable() ||
            !Schema.sObjectType.Resku_Incident__c.fields.Resolved_By__c.isUpdateable() ||
            !Schema.sObjectType.Resku_Incident__c.fields.Resolution_Notes__c.isUpdateable()) {
            throw new AuraHandledException('You do not have permission to resolve incidents.');
        }
        List<Resku_Incident__c> incidents = [
            SELECT Id, Incident_Status__c, Resolved_At__c
            FROM Resku_Incident__c WHERE Id = :incidentId FOR UPDATE
        ];
        if (incidents.isEmpty()) throw new AuraHandledException('Incident not found.');
        Resku_Incident__c incident = incidents[0];
        if (incident.Incident_Status__c == 'Resolved') {
            throw new AuraHandledException('This incident has already been resolved.');
        }
        Integer activeDispatches = [
            SELECT COUNT() FROM Resku_Dispatch__c
            WHERE Incident__c = :incidentId AND Dispatch_Status__c != 'Completed'
        ];
        if (activeDispatches != 0) {
            throw new AuraHandledException('Complete all active dispatches before resolving this incident.');
        }
        incident.Incident_Status__c = 'Resolved';
        incident.Resolved_At__c = System.now();
        incident.Resolved_By__c = UserInfo.getUserId();
        incident.Resolution_Notes__c = notes.trim();
        update incident;
        ResolutionResult result = new ResolutionResult();
        result.incidentId = incident.Id;
        result.message = 'Incident resolved. Business recovery remains independent and unchanged.';
        return result;
    }
}