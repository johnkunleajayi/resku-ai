public with sharing class ReskuDispatchHistoryService {
    public class EventView {
        @AuraEnabled public Id eventId { get; set; }
        @AuraEnabled public String status { get; set; }
        @AuraEnabled public Datetime occurredAt { get; set; }
        @AuraEnabled public String operatorName { get; set; }
        @AuraEnabled public Integer sequence { get; set; }
        @AuraEnabled public String notes { get; set; }
    }
    public class HistoryView {
        @AuraEnabled public Id dispatchId { get; set; }
        @AuraEnabled public String dispatchName { get; set; }
        @AuraEnabled public String incidentName { get; set; }
        @AuraEnabled public String incidentLocation { get; set; }
        @AuraEnabled public String teamName { get; set; }
        @AuraEnabled public String status { get; set; }
        @AuraEnabled public Datetime dispatchedAt { get; set; }
        @AuraEnabled public Datetime completedAt { get; set; }
        @AuraEnabled public List<EventView> events { get; set; }
    }
    @AuraEnabled(cacheable=true)
    public static List<HistoryView> getDispatchHistory() {
        List<HistoryView> result = new List<HistoryView>();
        Map<Id, HistoryView> byId = new Map<Id, HistoryView>();
        for (Resku_Dispatch__c d : [
            SELECT Id, Name, Incident__r.Name, Incident__r.Location__c,
                   Response_Team__r.Name, Dispatch_Status__c, Dispatched_At__c
            FROM Resku_Dispatch__c
            WITH USER_MODE
            ORDER BY LastModifiedDate DESC
            LIMIT 100
        ]) {
            HistoryView item = new HistoryView();
            item.dispatchId = d.Id;
            item.dispatchName = d.Name;
            item.incidentName = d.Incident__r == null ? 'Incident unavailable' : d.Incident__r.Name;
            item.incidentLocation = d.Incident__r == null ? '' : d.Incident__r.Location__c;
            item.teamName = d.Response_Team__r == null ? 'Team unavailable' : d.Response_Team__r.Name;
            item.status = d.Dispatch_Status__c;
            item.dispatchedAt = d.Dispatched_At__c;
            item.events = new List<EventView>();
            result.add(item);
            byId.put(d.Id, item);
        }
        if (byId.isEmpty()) return result;
        for (Resku_Dispatch_Event__c e : [
            SELECT Id, Dispatch__c, Status__c, Occurred_At__c,
                   Changed_By__r.Name, Sequence__c, Notes__c
            FROM Resku_Dispatch_Event__c
            WHERE Dispatch__c IN :byId.keySet()
            WITH USER_MODE
            ORDER BY Occurred_At__c ASC, Sequence__c ASC
        ]) {
            HistoryView parent = byId.get(e.Dispatch__c);
            if (parent == null) continue;
            EventView ev = new EventView();
            ev.eventId = e.Id;
            ev.status = e.Status__c;
            ev.occurredAt = e.Occurred_At__c;
            ev.operatorName = e.Changed_By__r == null ? 'Unknown operator' : e.Changed_By__r.Name;
            ev.sequence = e.Sequence__c == null ? null : e.Sequence__c.intValue();
            ev.notes = e.Notes__c;
            parent.events.add(ev);
            if (e.Status__c == 'Completed') parent.completedAt = e.Occurred_At__c;
        }
        return result;
    }
}