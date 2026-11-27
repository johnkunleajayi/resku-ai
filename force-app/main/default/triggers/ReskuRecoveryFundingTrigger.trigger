trigger ReskuRecoveryFundingTrigger on Resku_Recovery_Assessment__c
    (before insert, before update, after insert, after update, after delete, after undelete) {

    if (Trigger.isBefore) {
        ReskuIncidentAutomation.processAssessments();
    }

    if (Trigger.isAfter) {
        Set<Id> businessIds = new Set<Id>();

        if (Trigger.isInsert || Trigger.isUndelete) {
            for (Resku_Recovery_Assessment__c record : Trigger.new) {
                if (record.Affected_Business__c != null) {
                    businessIds.add(record.Affected_Business__c);
                }
            }
        }

        if (Trigger.isUpdate) {
            for (Resku_Recovery_Assessment__c record : Trigger.new) {
                Resku_Recovery_Assessment__c previous =
                    Trigger.oldMap.get(record.Id);

                // A normal save is a controlled retry without changing financial
                // values. Reparenting still reconciles both affected businesses.
                if (record.Affected_Business__c != null) {
                    businessIds.add(record.Affected_Business__c);
                }
                if (previous.Affected_Business__c != null) {
                    businessIds.add(previous.Affected_Business__c);
                }
            }
        }

        if (Trigger.isDelete) {
            for (Resku_Recovery_Assessment__c record : Trigger.old) {
                if (record.Affected_Business__c != null) {
                    businessIds.add(record.Affected_Business__c);
                }
            }
        }

        if (!businessIds.isEmpty()) {
            ReskuFundingMatchingService.processBusinesses(businessIds);
        }
    }
}
