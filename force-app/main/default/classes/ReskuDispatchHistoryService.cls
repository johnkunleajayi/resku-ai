public with sharing class ReskuDispatchHistoryService {
    public class EventView {
        @AuraEnabled public Id eventId { get; set; }
        @AuraEnabled public String status { get; set; }
        @AuraEnabled public Datetime occurredAt { get; set; }
        @AuraEnabled public String operatorName { get; set; }
        @AuraEnabled public Integer sequence { get; set; }
        @AuraEnabled public String notes { get; set; }
    }
    public class BusinessStory {
        @AuraEnabled public Id businessId { get; set; }
        @AuraEnabled public String businessName { get; set; }
        @AuraEnabled public String location { get; set; }
        @AuraEnabled public Decimal estimatedLoss { get; set; }
        @AuraEnabled public String recoveryStatus { get; set; }
        @AuraEnabled public String assessmentStatus { get; set; }
        @AuraEnabled public Decimal recoveryCost { get; set; }
        @AuraEnabled public Decimal interruptionDays { get; set; }
        @AuraEnabled public String damage { get; set; }
        @AuraEnabled public String immediateNeeds { get; set; }
        @AuraEnabled public String assistanceUrgency { get; set; }
        @AuraEnabled public String assistanceReceived { get; set; }
        @AuraEnabled public String challenges { get; set; }
        @AuraEnabled public String additionalSupport { get; set; }
        @AuraEnabled public Integer progressCount { get; set; }
        @AuraEnabled public String latestEvidence { get; set; }
        @AuraEnabled public String latestProgressNotes { get; set; }
        @AuraEnabled public String latestRecoveryStage { get; set; }
        @AuraEnabled public String outstandingNeeds { get; set; }
    }
    public class HistoryView {
        @AuraEnabled public Id dispatchId { get; set; }
        @AuraEnabled public String dispatchName { get; set; }
        @AuraEnabled public Id incidentId { get; set; }
        @AuraEnabled public String incidentName { get; set; }
        @AuraEnabled public String incidentLocation { get; set; }
        @AuraEnabled public String incidentType { get; set; }
        @AuraEnabled public String incidentStatus { get; set; }
        @AuraEnabled public String incidentDescription { get; set; }
        @AuraEnabled public String resolutionNotes { get; set; }
        @AuraEnabled public String teamName { get; set; }
        @AuraEnabled public String status { get; set; }
        @AuraEnabled public Datetime dispatchedAt { get; set; }
        @AuraEnabled public Datetime completedAt { get; set; }
        @AuraEnabled public List<EventView> events { get; set; }
        @AuraEnabled public List<BusinessStory> businesses { get; set; }
    }
    @AuraEnabled(cacheable=true)
    public static List<HistoryView> getDispatchHistory() {
        List<HistoryView> result = new List<HistoryView>();
        Map<Id, HistoryView> byId = new Map<Id, HistoryView>();
        Set<Id> incidentIds = new Set<Id>();
        for (Resku_Dispatch__c d : [
            SELECT Id, Name, Incident__c, Incident__r.Name, Incident__r.Location__c,
                   Incident__r.Incident_Type__c, Incident__r.Incident_Status__c,
                   Incident__r.Description__c, Incident__r.Resolution_Notes__c,
                   Response_Team__r.Name, Dispatch_Status__c, Dispatched_At__c
            FROM Resku_Dispatch__c WITH USER_MODE
            ORDER BY LastModifiedDate DESC LIMIT 100
        ]) {
            HistoryView h = new HistoryView();
            h.dispatchId = d.Id;
            h.dispatchName = d.Name;
            h.incidentId = d.Incident__c;
            h.incidentName = d.Incident__r == null ? 'Incident unavailable' : d.Incident__r.Name;
            h.incidentLocation = d.Incident__r == null ? null : d.Incident__r.Location__c;
            h.incidentType = d.Incident__r == null ? null : d.Incident__r.Incident_Type__c;
            h.incidentStatus = d.Incident__r == null ? null : d.Incident__r.Incident_Status__c;
            h.incidentDescription = d.Incident__r == null ? null : d.Incident__r.Description__c;
            h.resolutionNotes = d.Incident__r == null ? null : d.Incident__r.Resolution_Notes__c;
            h.teamName = d.Response_Team__r == null ? 'Team unavailable' : d.Response_Team__r.Name;
            h.status = d.Dispatch_Status__c;
            h.dispatchedAt = d.Dispatched_At__c;
            h.events = new List<EventView>();
            h.businesses = new List<BusinessStory>();
            result.add(h);
            byId.put(d.Id, h);
            if (d.Incident__c != null) incidentIds.add(d.Incident__c);
        }
        if (byId.isEmpty()) return result;
        for (Resku_Dispatch_Event__c e : [
            SELECT Id, Dispatch__c, Status__c, Occurred_At__c,
                   Changed_By__r.Name, Sequence__c, Notes__c
            FROM Resku_Dispatch_Event__c
            WHERE Dispatch__c IN :byId.keySet()
            WITH USER_MODE ORDER BY Occurred_At__c ASC, Sequence__c ASC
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
        Map<Id, List<BusinessStory>> storiesByIncident = new Map<Id, List<BusinessStory>>();
        Map<Id, BusinessStory> storiesByBusiness = new Map<Id, BusinessStory>();
        if (!incidentIds.isEmpty()) {
            for (Resku_Affected_Business__c b : [
                SELECT Id, Name, Incident__c, Business_Location__c,
                       Estimated_Loss__c, Recovery_Status__c
                FROM Resku_Affected_Business__c
                WHERE Incident__c IN :incidentIds
                WITH USER_MODE ORDER BY CreatedDate DESC LIMIT 500
            ]) {
                BusinessStory story = new BusinessStory();
                story.businessId = b.Id;
                story.businessName = b.Name;
                story.location = b.Business_Location__c;
                story.estimatedLoss = b.Estimated_Loss__c;
                story.recoveryStatus = b.Recovery_Status__c;
                story.progressCount = 0;
                storiesByBusiness.put(b.Id, story);
                if (!storiesByIncident.containsKey(b.Incident__c))
                    storiesByIncident.put(b.Incident__c, new List<BusinessStory>());
                storiesByIncident.get(b.Incident__c).add(story);
            }
        }
        if (!storiesByBusiness.isEmpty()) {
            Set<Id> businessIds = storiesByBusiness.keySet();
            Set<Id> assessed = new Set<Id>();
            for (Resku_Recovery_Assessment__c assessment : [
                SELECT Affected_Business__c, Assessment_Status__c,
                       Estimated_Recovery_Cost__c, Business_Interruption_Days__c,
                       Damage_Description__c, Immediate_Needs__c,
                       Assistance_Urgency__c, Assistance_Received__c,
                       Recovery_Challenges__c, Additional_Recovery_Support__c
                FROM Resku_Recovery_Assessment__c
                WHERE Affected_Business__c IN :businessIds
                WITH USER_MODE ORDER BY CreatedDate DESC LIMIT 500
            ]) {
                Id bid = assessment.Affected_Business__c;
                if (assessed.contains(bid)) continue;
                assessed.add(bid);
                BusinessStory story = storiesByBusiness.get(bid);
                story.assessmentStatus = assessment.Assessment_Status__c;
                story.recoveryCost = assessment.Estimated_Recovery_Cost__c;
                story.interruptionDays = assessment.Business_Interruption_Days__c;
                story.damage = assessment.Damage_Description__c;
                story.immediateNeeds = assessment.Immediate_Needs__c;
                story.assistanceUrgency = assessment.Assistance_Urgency__c;
                story.assistanceReceived = assessment.Assistance_Received__c;
                story.challenges = assessment.Recovery_Challenges__c;
                story.additionalSupport = assessment.Additional_Recovery_Support__c;
            }
            for (AggregateResult ar : [
                SELECT Affected_Business__c businessId, COUNT(Id) total
                FROM Resku_Recovery_Progress__c
                WHERE Affected_Business__c IN :businessIds
                WITH USER_MODE GROUP BY Affected_Business__c
            ]) {
                Id bid = (Id) ar.get('businessId');
                if (storiesByBusiness.containsKey(bid))
                    storiesByBusiness.get(bid).progressCount = (Integer) ar.get('total');
            }
            Set<Id> documented = new Set<Id>();
            for (Resku_Recovery_Progress__c progress : [
                SELECT Affected_Business__c, Evidence_Reference__c,
                       Progress_Notes__c, Recovery_Stage__c, Outstanding_Needs__c
                FROM Resku_Recovery_Progress__c
                WHERE Affected_Business__c IN :businessIds
                WITH USER_MODE ORDER BY Recorded_At__c DESC NULLS LAST, CreatedDate DESC
                LIMIT 500
            ]) {
                Id bid = progress.Affected_Business__c;
                if (documented.contains(bid)) continue;
                documented.add(bid);
                BusinessStory story = storiesByBusiness.get(bid);
                story.latestEvidence = progress.Evidence_Reference__c;
                story.latestProgressNotes = progress.Progress_Notes__c;
                story.latestRecoveryStage = progress.Recovery_Stage__c;
                story.outstandingNeeds = progress.Outstanding_Needs__c;
            }
        }
        for (HistoryView h : result) {
            if (storiesByIncident.containsKey(h.incidentId))
                h.businesses = storiesByIncident.get(h.incidentId);
        }
        return result;
    }
}
