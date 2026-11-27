Set<Id> businessIds = new Set<Id>();

for (Resku_Affected_Business__c business : [
    SELECT Id
    FROM Resku_Affected_Business__c
    WHERE Incident__c = null
    AND Reported_Incident_Type__c IN ('Flood', 'Fire')
    AND Reported_Incident_Date__c != null
    AND Business_Location__c != null
    LIMIT 200
]) {
    businessIds.add(business.Id);
}

System.debug('RESKU_BUSINESSES_TO_PROCESS=' + businessIds.size());

if (!businessIds.isEmpty()) {
    ReskuIncidentAutomation.processBusinesses(businessIds);
}

Integer linkedCount = 0;
Integer unlinkedCount = 0;

for (Resku_Affected_Business__c business : [
    SELECT Id, Name, Incident__c
    FROM Resku_Affected_Business__c
    WHERE Id IN :businessIds
]) {
    if (business.Incident__c != null) {
        linkedCount++;
        System.debug('RESKU_LINKED=' + business.Name + '|' + business.Incident__c);
    } else {
        unlinkedCount++;
        System.debug('RESKU_REVIEW_REQUIRED=' + business.Name);
    }
}

System.debug('RESKU_LINKED_COUNT=' + linkedCount);
System.debug('RESKU_UNLINKED_COUNT=' + unlinkedCount);