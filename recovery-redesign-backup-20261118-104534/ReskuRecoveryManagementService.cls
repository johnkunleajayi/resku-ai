public with sharing class ReskuRecoveryManagementService {
    public class BusinessView {
        @AuraEnabled public Id businessId { get; set; }
        @AuraEnabled public String businessName { get; set; }
        @AuraEnabled public String location { get; set; }
        @AuraEnabled public Decimal estimatedLoss { get; set; }
        @AuraEnabled public String recoveryStatus { get; set; }
        @AuraEnabled public Id incidentId { get; set; }
        @AuraEnabled public String incidentStatus { get; set; }
        @AuraEnabled public Id assessmentId { get; set; }
        @AuraEnabled public String assessmentStatus { get; set; }
        @AuraEnabled public Decimal recoveryCost { get; set; }
        @AuraEnabled public Decimal interruptionDays { get; set; }
        @AuraEnabled public String damageDescription { get; set; }
        @AuraEnabled public String immediateNeeds { get; set; }
        @AuraEnabled public String assistanceUrgency { get; set; }
        @AuraEnabled public String assistanceReceived { get; set; }
        @AuraEnabled public String recoveryChallenges { get; set; }
        @AuraEnabled public String additionalSupport { get; set; }
    }
    @AuraEnabled(cacheable=true)
    public static List<BusinessView> getBusinesses() {
        List<BusinessView> result = new List<BusinessView>();
        List<Resku_Affected_Business__c> businesses = [
            SELECT Id, Name, Business_Location__c, Estimated_Loss__c,
                   Recovery_Status__c, Incident__c, Incident__r.Incident_Status__c
            FROM Resku_Affected_Business__c
            WITH USER_MODE
            ORDER BY CreatedDate DESC LIMIT 100
        ];
        Set<Id> businessIds = new Set<Id>();
        for (Resku_Affected_Business__c b : businesses) businessIds.add(b.Id);
        Map<Id, Resku_Recovery_Assessment__c> assessments = new Map<Id, Resku_Recovery_Assessment__c>();
        if (!businessIds.isEmpty()) {
            for (Resku_Recovery_Assessment__c a : [
                SELECT Id, Affected_Business__c, Assessment_Status__c,
                       Estimated_Recovery_Cost__c, Business_Interruption_Days__c,
                       Damage_Description__c, Immediate_Needs__c,
                       Assistance_Urgency__c, Assistance_Received__c,
                       Recovery_Challenges__c, Additional_Recovery_Support__c
                FROM Resku_Recovery_Assessment__c
                WHERE Affected_Business__c IN :businessIds
                WITH USER_MODE
                ORDER BY CreatedDate DESC LIMIT 200
            ]) {
                if (!assessments.containsKey(a.Affected_Business__c)) {
                    assessments.put(a.Affected_Business__c, a);
                }
            }
        }
        for (Resku_Affected_Business__c b : businesses) {
            BusinessView v = new BusinessView();
            v.businessId = b.Id;
            v.businessName = b.Name;
            v.location = b.Business_Location__c;
            v.estimatedLoss = b.Estimated_Loss__c;
            v.recoveryStatus = b.Recovery_Status__c;
            v.incidentId = b.Incident__c;
            v.incidentStatus = b.Incident__r == null ? 'Not linked' : b.Incident__r.Incident_Status__c;
            Resku_Recovery_Assessment__c a = assessments.get(b.Id);
            if (a != null) {
                v.assessmentId = a.Id;
                v.assessmentStatus = a.Assessment_Status__c;
                v.recoveryCost = a.Estimated_Recovery_Cost__c;
                v.interruptionDays = a.Business_Interruption_Days__c;
                v.damageDescription = a.Damage_Description__c;
                v.immediateNeeds = a.Immediate_Needs__c;
                v.assistanceUrgency = a.Assistance_Urgency__c;
                v.assistanceReceived = a.Assistance_Received__c;
                v.recoveryChallenges = a.Recovery_Challenges__c;
                v.additionalSupport = a.Additional_Recovery_Support__c;
            }
            result.add(v);
        }
        return result;
    }
    @AuraEnabled
    public static void changeRecoveryStatus(Id businessId, String nextStatus) {
        if (businessId == null || String.isBlank(nextStatus)) {
            throw new AuraHandledException('Business and recovery status are required.');
        }
        List<String> allowed = new List<String>{
            'Not Started', 'Assessment Stage', 'Recovery in Progress',
            'Partially Recovered', 'Fully Recovered'
        };
        if (!allowed.contains(nextStatus)) {
            throw new AuraHandledException('Invalid recovery status.');
        }
        List<Resku_Affected_Business__c> records = [
            SELECT Id, Recovery_Status__c FROM Resku_Affected_Business__c
            WHERE Id = :businessId WITH USER_MODE FOR UPDATE
        ];
        if (records.isEmpty()) throw new AuraHandledException('Business unavailable.');
        Resku_Affected_Business__c b = records[0];
        Integer currentIndex = allowed.indexOf(b.Recovery_Status__c);
        Integer nextIndex = allowed.indexOf(nextStatus);
        if (currentIndex < 0 || nextIndex != currentIndex + 1) {
            throw new AuraHandledException('Recovery must advance one stage at a time. Refresh and try again.');
        }
        Integer documentedProgress = [
            SELECT COUNT() FROM Resku_Recovery_Progress__c
            WHERE Affected_Business__c = :businessId
            AND Recovery_Stage__c = :b.Recovery_Status__c
            AND Evidence_Reference__c != null
        ];
        if (documentedProgress == 0) {
            throw new AuraHandledException(
                'Record recovery progress and an evidence reference before advancing this stage.'
            );
        }
        b.Recovery_Status__c = nextStatus;
        update as user b;
    }
}