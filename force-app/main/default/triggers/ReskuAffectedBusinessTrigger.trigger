trigger ReskuAffectedBusinessTrigger on Resku_Affected_Business__c
(after insert, after update) {

    Set<Id> businessIds = new Set<Id>();

    for (Resku_Affected_Business__c business : Trigger.new) {
        if (business.Incident__c == null || Trigger.isInsert ||
            business.Incident__c != Trigger.oldMap.get(business.Id).Incident__c) {
            businessIds.add(business.Id);
        }
    }

    if (!businessIds.isEmpty()) {
        ReskuIncidentAutomation.processBusinesses(businessIds);
    }
}
