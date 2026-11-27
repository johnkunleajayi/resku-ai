trigger ReskuAffectedBusinessTrigger on Resku_Affected_Business__c
(after insert, after update) {

    Set<Id> businessIds = new Set<Id>();

    for (Resku_Affected_Business__c business : Trigger.new) {
        if (business.Incident__c == null) {
            businessIds.add(business.Id);
        }
    }

    if (!businessIds.isEmpty()) {
        ReskuIncidentAutomation.processBusinesses(businessIds);
    }
}
