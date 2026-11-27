public with sharing class ReskuIncidentResolutionHistoryService {
    public class IncidentView {
        @AuraEnabled public Id incidentId { get; set; }
        @AuraEnabled public String status { get; set; }
        @AuraEnabled public Datetime resolvedAt { get; set; }
        @AuraEnabled public String resolvedBy { get; set; }
        @AuraEnabled public String notes { get; set; }
    }
    @AuraEnabled(cacheable=true)
    public static List<IncidentView> getIncidentResolutions() {
        List<IncidentView> result = new List<IncidentView>();
        for (Resku_Incident__c incident : [
            SELECT Id, Incident_Status__c, Resolved_At__c,
                   Resolved_By__r.Name, Resolution_Notes__c
            FROM Resku_Incident__c
            WITH USER_MODE
            ORDER BY LastModifiedDate DESC
            LIMIT 100
        ]) {
            IncidentView item = new IncidentView();
            item.incidentId = incident.Id;
            item.status = incident.Incident_Status__c;
            item.resolvedAt = incident.Resolved_At__c;
            item.resolvedBy = incident.Resolved_By__r == null ? null : incident.Resolved_By__r.Name;
            item.notes = incident.Resolution_Notes__c;
            result.add(item);
        }
        return result;
    }
}