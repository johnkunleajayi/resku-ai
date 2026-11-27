public with sharing class ReskuFundingMatchingService {

    private static Set<Id> processingBusinessIds = new Set<Id>();
    public class FundingAutomationException extends Exception {}

    public static void processBusinesses(Set<Id> businessIds) {
        Set<Id> allowedIds = assessmentTriggerBusinessIds();
        if (businessIds == null || businessIds.isEmpty()) {
            return;
        }
        if (!allowedIds.containsAll(businessIds)) {
            throw new FundingAutomationException('Funding scope must match the assessment trigger.');
        }

        Set<Id> pending = businessIds.clone();
        pending.removeAll(processingBusinessIds);
        if (pending.isEmpty()) return;

        processingBusinessIds.addAll(pending);
        Savepoint checkpoint = Database.setSavepoint();
        try {
            new TriggerMatchingWorker().processBusinesses(pending);
        } catch (Exception error) {
            Database.rollback(checkpoint);
            // Do not disclose record values or internal database errors to respondents.
            throw new FundingAutomationException(
                'Funding recommendations could not be updated. Contact the recovery administrator.'
            );
        } finally {
            processingBusinessIds.removeAll(pending);
        }
    }

    private static Set<Id> assessmentTriggerBusinessIds() {
        if (!Trigger.isExecuting || !Trigger.isAfter ||
            !(Trigger.isInsert || Trigger.isUpdate || Trigger.isDelete || Trigger.isUndelete)) {
            throw new FundingAutomationException('Funding automation requires its assessment trigger.');
        }
        List<SObject> rows = Trigger.isDelete ? Trigger.old : Trigger.new;
        Set<Id> allowedIds = new Set<Id>();
        for (SObject row : rows) {
            if (row.getSObjectType() != Resku_Recovery_Assessment__c.SObjectType) {
                throw new FundingAutomationException('Unexpected funding automation context.');
            }
            Resku_Recovery_Assessment__c assessment = (Resku_Recovery_Assessment__c) row;
            if (assessment.Affected_Business__c != null) allowedIds.add(assessment.Affected_Business__c);
            if (Trigger.isUpdate) {
                Resku_Recovery_Assessment__c previous =
                    (Resku_Recovery_Assessment__c) Trigger.oldMap.get(assessment.Id);
                if (previous.Affected_Business__c != null) allowedIds.add(previous.Affected_Business__c);
            }
        }
        return allowedIds;
    }

    // The worker cannot be called outside this class. Its only caller validates
    // the live assessment trigger and business scope before crossing sharing.
    private without sharing class TriggerMatchingWorker {
        public void processBusinesses(Set<Id> businessIds) {

            Map<Id, Resku_Affected_Business__c> businesses =
                new Map<Id, Resku_Affected_Business__c>([
                    SELECT Id, Reported_Incident_Type__c
                    FROM Resku_Affected_Business__c
                    WHERE Id IN :businessIds
                    FOR UPDATE
                ]);

            // Latest assessment determines the current funding requirement.
            Map<Id, Resku_Recovery_Assessment__c> latest =
                new Map<Id, Resku_Recovery_Assessment__c>();

            for (Resku_Recovery_Assessment__c assessment : [
                SELECT Id, Affected_Business__c,
                       Estimated_Recovery_Cost__c
                FROM Resku_Recovery_Assessment__c
                WHERE Affected_Business__c IN :businessIds
                ORDER BY CreatedDate DESC, Id DESC
            ]) {
                if (!latest.containsKey(assessment.Affected_Business__c)) {
                    latest.put(assessment.Affected_Business__c, assessment);
                }
            }

            List<Resku_Funding_Organization__c> organizations = [
                SELECT Id, Name, Minimum_Funding__c,
                       Maximum_Funding__c, Supported_Incident_Type__c
                FROM Resku_Funding_Organization__c
                WHERE Active__c = true
                ORDER BY Maximum_Funding__c ASC NULLS LAST,
                         Name ASC, Id ASC
            ];

            Map<Id, Resku_Funding_Match__c> existing =
                new Map<Id, Resku_Funding_Match__c>();

            List<Resku_Funding_Match__c> duplicates =
                new List<Resku_Funding_Match__c>();

            for (Resku_Funding_Match__c matchRecord : [
                SELECT Id, Affected_Business__c,
                       Funding_Organization__c,
                       Requested_Amount__c, Match_Status__c
                FROM Resku_Funding_Match__c
                WHERE Affected_Business__c IN :businessIds
                ORDER BY CreatedDate ASC, Id ASC
            ]) {
                if (!existing.containsKey(matchRecord.Affected_Business__c)) {
                    existing.put(matchRecord.Affected_Business__c, matchRecord);
                } else {
                    duplicates.add(matchRecord);
                }
            }

            List<Resku_Funding_Match__c> inserts =
                new List<Resku_Funding_Match__c>();

            List<Resku_Funding_Match__c> updates =
                new List<Resku_Funding_Match__c>();

            List<Resku_Funding_Match__c> removals =
                new List<Resku_Funding_Match__c>();
            removals.addAll(duplicates);

            for (Id businessId : businessIds) {
                Resku_Affected_Business__c business =
                    businesses.get(businessId);

                Resku_Recovery_Assessment__c assessment =
                    latest.get(businessId);

                Resku_Funding_Match__c current =
                    existing.get(businessId);

                Decimal amount = assessment == null
                    ? null : assessment.Estimated_Recovery_Cost__c;

                String incidentType = business == null
                    ? null : business.Reported_Incident_Type__c;

                Resku_Funding_Organization__c selected = null;

                if (amount != null && amount > 0 &&
                    (incidentType == 'Fire' || incidentType == 'Flood')) {

                    for (Resku_Funding_Organization__c org : organizations) {
                        if (org.Minimum_Funding__c == null ||
                            org.Maximum_Funding__c == null) {
                            continue;
                        }

                        if (org.Minimum_Funding__c <= amount &&
                            org.Maximum_Funding__c >= amount &&
                            (org.Supported_Incident_Type__c == 'Both' ||
                             org.Supported_Incident_Type__c == incidentType)) {
                            selected = org;
                            break;
                        }
                    }
                }

                if (selected == null) {
                    // Missing business/remaining assessment is also ineligible;
                    // retain the existing removal of obsolete recommendations.
                    // Never retain an outdated eligibility recommendation.
                    if (current != null) {
                        removals.add(current);
                    }
                    continue;
                }

                if (current == null) {
                    inserts.add(new Resku_Funding_Match__c(
                        Affected_Business__c = businessId,
                        Funding_Organization__c = selected.Id,
                        Requested_Amount__c = amount,
                        Match_Status__c = 'Matched',
                        Matched_Date__c = System.now()
                    ));
                } else if (
                    current.Funding_Organization__c != selected.Id ||
                    current.Requested_Amount__c != amount
                ) {
                    current.Funding_Organization__c = selected.Id;
                    current.Requested_Amount__c = amount;
                    current.Match_Status__c = 'Matched';
                    current.Matched_Date__c = System.now();
                    updates.add(current);
                }
            }

            if (!removals.isEmpty()) delete removals;
            if (!updates.isEmpty()) update updates;
            if (!inserts.isEmpty()) insert inserts;
        }
    }
}
