Id businessId = 'a1Paj0001EETacDEQT';

ReskuIncidentAutomation.processBusinesses(
    new Set<Id>{businessId}
);

Resku_Affected_Business__c business = [
    SELECT Id, Name, Incident__c,
           Incident__r.Name,
           Incident__r.Incident_Status__c,
           Incident__r.Matching_Review_Status__c
    FROM Resku_Affected_Business__c
    WHERE Id = :businessId
    LIMIT 1
];

System.debug(
    LoggingLevel.ERROR,
    'RESKU_BUSINESS=' + business.Name
);

System.debug(
    LoggingLevel.ERROR,
    'RESKU_INCIDENT_ID=' + business.Incident__c
);

System.debug(
    LoggingLevel.ERROR,
    'RESKU_INCIDENT_NUMBER=' + business.Incident__r.Name
);

System.debug(
    LoggingLevel.ERROR,
    'RESKU_INCIDENT_STATUS=' +
    business.Incident__r.Incident_Status__c
);

System.debug(
    LoggingLevel.ERROR,
    'RESKU_REVIEW_STATUS=' +
    business.Incident__r.Matching_Review_Status__c
);

for (Resku_Recovery_Assessment__c assessment : [
    SELECT Id, Name, Incident__c
    FROM Resku_Recovery_Assessment__c
    WHERE Affected_Business__c = :businessId
]) {
    System.debug(
        LoggingLevel.ERROR,
        'RESKU_ASSESSMENT=' + assessment.Name +
        ' | INCIDENT=' + assessment.Incident__c
    );
}