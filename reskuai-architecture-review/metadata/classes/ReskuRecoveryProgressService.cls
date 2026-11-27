public with sharing class ReskuRecoveryProgressService {
    public class Entry {
        @AuraEnabled public Id id { get; set; }
        @AuraEnabled public Id businessId { get; set; }
        @AuraEnabled public String stage { get; set; }
        @AuraEnabled public String notes { get; set; }
        @AuraEnabled public String evidence { get; set; }
        @AuraEnabled public String assistanceType { get; set; }
        @AuraEnabled public Decimal assistanceValue { get; set; }
        @AuraEnabled public String outstandingNeeds { get; set; }
        @AuraEnabled public Datetime recordedAt { get; set; }
        @AuraEnabled public String recordedBy { get; set; }
    }
    @AuraEnabled(cacheable=true)
    public static List<Entry> getEntries() {
        List<Entry> result = new List<Entry>();
        for (Resku_Recovery_Progress__c p : [
            SELECT Id, Affected_Business__c, Recovery_Stage__c, Progress_Notes__c,
                   Evidence_Reference__c, Assistance_Type__c, Assistance_Value__c,
                   Outstanding_Needs__c, Recorded_At__c, Recorded_By__r.Name
            FROM Resku_Recovery_Progress__c
            WITH USER_MODE
            ORDER BY Recorded_At__c DESC NULLS LAST LIMIT 200
        ]) {
            Entry e = new Entry();
            e.id = p.Id; e.businessId = p.Affected_Business__c;
            e.stage = p.Recovery_Stage__c; e.notes = p.Progress_Notes__c;
            e.evidence = p.Evidence_Reference__c; e.assistanceType = p.Assistance_Type__c;
            e.assistanceValue = p.Assistance_Value__c;
            e.outstandingNeeds = p.Outstanding_Needs__c; e.recordedAt = p.Recorded_At__c;
            e.recordedBy = p.Recorded_By__r == null ? 'Unknown' : p.Recorded_By__r.Name;
            result.add(e);
        }
        return result;
    }
    @AuraEnabled
    public static Id recordProgress(
        Id businessId, String notes, String evidence,
        String assistanceType, Decimal assistanceValue, String outstandingNeeds
    ) {
        if (businessId == null || String.isBlank(notes) || notes.trim().length() < 20) {
            throw new AuraHandledException('Progress notes must contain at least 20 characters.');
        }
        if (String.isBlank(evidence) || evidence.trim().length() < 5) {
            throw new AuraHandledException('Provide an evidence reference (at least 5 characters).');
        }
        if (assistanceValue != null && assistanceValue < 0) {
            throw new AuraHandledException('Assistance value cannot be negative.');
        }
        List<Resku_Affected_Business__c> businesses = [
            SELECT Id, Recovery_Status__c FROM Resku_Affected_Business__c
            WHERE Id = :businessId WITH USER_MODE FOR UPDATE
        ];
        if (businesses.isEmpty() || businesses[0].Recovery_Status__c == 'Fully Recovered') {
            throw new AuraHandledException('Business unavailable or already fully recovered.');
        }
        Resku_Recovery_Progress__c p = new Resku_Recovery_Progress__c(
            Affected_Business__c = businessId,
            Recovery_Stage__c = businesses[0].Recovery_Status__c,
            Progress_Notes__c = notes.trim(),
            Evidence_Reference__c = evidence.trim(),
            Assistance_Type__c = String.isBlank(assistanceType) ? null : assistanceType.trim(),
            Assistance_Value__c = assistanceValue,
            Outstanding_Needs__c = String.isBlank(outstandingNeeds) ? null : outstandingNeeds.trim(),
            Recorded_At__c = System.now(),
            Recorded_By__c = UserInfo.getUserId()
        );
        insert as user p;
        return p.Id;
    }
}