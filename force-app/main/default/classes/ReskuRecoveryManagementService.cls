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
        if (currentIndex < 0 || nextIndex <= currentIndex) {
            throw new AuraHandledException('Select a later recovery stage. Refresh and try again.');
        }
        Integer documentedProgress = [
            SELECT COUNT() FROM Resku_Recovery_Progress__c
            WHERE Affected_Business__c = :businessId
            AND Evidence_Reference__c != null
        ];
        if (documentedProgress == 0) {
            throw new AuraHandledException(
                'Record recovery progress and an evidence reference before updating recovery stage.'
            );
        }
        // Both updates are in one transaction; failure rolls back the stage change.
        // Only the explicitly confirmed final recovery stage completes the assessment.
        if (nextStatus == 'Fully Recovered') {
            List<Resku_Recovery_Assessment__c> assessments = [
                SELECT Id, Assessment_Status__c
                FROM Resku_Recovery_Assessment__c
                WHERE Affected_Business__c = :businessId
                WITH USER_MODE
                ORDER BY CreatedDate DESC LIMIT 1
            ];
            if (assessments.isEmpty()) {
                throw new AuraHandledException(
                    'A linked recovery assessment is required before confirming full recovery.'
                );
            }
            Resku_Recovery_Assessment__c assessment = assessments[0];
            if (assessment.Assessment_Status__c != 'Completed') {
                assessment.Assessment_Status__c = 'Completed';
                update as user assessment;
            }
        }
        b.Recovery_Status__c = nextStatus;
        update as user b;
    }

    public class RecoveryDirectoryItem {
        @AuraEnabled public Id businessId { get; set; }
        @AuraEnabled public String businessName { get; set; }
        @AuraEnabled public String location { get; set; }
        @AuraEnabled public String recoveryStatus { get; set; }
        @AuraEnabled public String incidentStatus { get; set; }
        @AuraEnabled public Decimal estimatedLoss { get; set; }
        @AuraEnabled public Datetime createdAt { get; set; }
    }

    public class RecoveryDirectoryPage {
        @AuraEnabled public List<RecoveryDirectoryItem> items { get; set; }
        @AuraEnabled public Integer totalCount { get; set; }
        @AuraEnabled public Boolean hasMore { get; set; }
        @AuraEnabled public Datetime nextCursorDate { get; set; }
        @AuraEnabled public Id nextCursorId { get; set; }
    }

    @AuraEnabled
    public static RecoveryDirectoryPage getRecoveryDirectory(
        String searchTerm, String recoveryStatus, Datetime cursorDate, Id cursorId
    ) {
        List<String> stages = new List<String>{
            'Not Started', 'Assessment Stage', 'Recovery in Progress',
            'Partially Recovered', 'Fully Recovered'
        };
        if (String.isNotBlank(recoveryStatus) && !stages.contains(recoveryStatus)) {
            throw new AuraHandledException('Invalid recovery status filter.');
        }
        if ((cursorDate == null) != (cursorId == null)) {
            throw new AuraHandledException('Invalid pagination cursor.');
        }
        String term = String.isBlank(searchTerm) ? '' : searchTerm.trim();
        if (term.length() > 100) {
            throw new AuraHandledException('Search must be 100 characters or fewer.');
        }
        // Escape LIKE wildcards so the search treats user input as literal text.
        String pattern = '%' + term.replace('\\', '\\\\').replace('%', '\\%').replace('_', '\\_') + '%';
        Boolean filterStatus = String.isNotBlank(recoveryStatus);
        Boolean filterSearch = String.isNotBlank(term);
        String conditions = ' WHERE Id != null';
        if (filterStatus) conditions += ' AND Recovery_Status__c = :recoveryStatus';
        if (filterSearch) conditions += ' AND (Name LIKE :pattern OR Business_Location__c LIKE :pattern)';
        RecoveryDirectoryPage page = new RecoveryDirectoryPage();
        page.totalCount = Database.countQuery(
            'SELECT COUNT() FROM Resku_Affected_Business__c' + conditions + ' WITH USER_MODE'
        );
        String cursorCondition = '';
        if (cursorDate != null) {
            cursorCondition = ' AND (CreatedDate < :cursorDate OR (CreatedDate = :cursorDate AND Id < :cursorId))';
        }
        List<Resku_Affected_Business__c> rows = Database.query(
            'SELECT Id, Name, Business_Location__c, Recovery_Status__c, ' +
            'Incident__r.Incident_Status__c, Estimated_Loss__c, CreatedDate ' +
            'FROM Resku_Affected_Business__c' + conditions + cursorCondition +
            ' WITH USER_MODE ORDER BY CreatedDate DESC, Id DESC LIMIT 11'
        );
        page.hasMore = rows.size() > 10;
        page.items = new List<RecoveryDirectoryItem>();
        Integer sizeToShow = Math.min(10, rows.size());
        for (Integer i = 0; i < sizeToShow; i++) {
            Resku_Affected_Business__c b = rows[i];
            RecoveryDirectoryItem item = new RecoveryDirectoryItem();
            item.businessId = b.Id;
            item.businessName = b.Name;
            item.location = b.Business_Location__c;
            item.recoveryStatus = b.Recovery_Status__c;
            item.incidentStatus = b.Incident__r == null ? 'Not linked' : b.Incident__r.Incident_Status__c;
            item.estimatedLoss = b.Estimated_Loss__c;
            item.createdAt = b.CreatedDate;
            page.items.add(item);
        }
        if (!page.items.isEmpty()) {
            RecoveryDirectoryItem last = page.items[page.items.size() - 1];
            page.nextCursorDate = last.createdAt;
            page.nextCursorId = last.businessId;
        }
        return page;
    }

    @AuraEnabled
    public static BusinessView getRecoveryBusinessDetail(Id businessId) {
        if (businessId == null) {
            throw new AuraHandledException('Business is required.');
        }
        List<Resku_Affected_Business__c> rows = [
            SELECT Id, Name, Business_Location__c, Estimated_Loss__c,
                   Recovery_Status__c, Incident__c, Incident__r.Incident_Status__c
            FROM Resku_Affected_Business__c
            WHERE Id = :businessId WITH USER_MODE LIMIT 1
        ];
        if (rows.isEmpty()) throw new AuraHandledException('Business unavailable.');
        Resku_Affected_Business__c b = rows[0];
        BusinessView v = new BusinessView();
        v.businessId = b.Id;
        v.businessName = b.Name;
        v.location = b.Business_Location__c;
        v.estimatedLoss = b.Estimated_Loss__c;
        v.recoveryStatus = b.Recovery_Status__c;
        v.incidentId = b.Incident__c;
        v.incidentStatus = b.Incident__r == null ? 'Not linked' : b.Incident__r.Incident_Status__c;
        List<Resku_Recovery_Assessment__c> assessments = [
            SELECT Id, Assessment_Status__c, Estimated_Recovery_Cost__c,
                   Business_Interruption_Days__c, Damage_Description__c,
                   Immediate_Needs__c, Assistance_Urgency__c, Assistance_Received__c,
                   Recovery_Challenges__c, Additional_Recovery_Support__c
            FROM Resku_Recovery_Assessment__c
            WHERE Affected_Business__c = :businessId
            WITH USER_MODE ORDER BY CreatedDate DESC LIMIT 1
        ];
        if (!assessments.isEmpty()) {
            Resku_Recovery_Assessment__c a = assessments[0];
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
        return v;
    }
}