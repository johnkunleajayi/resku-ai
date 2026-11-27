Id businessId = 'a1Paj0001ELr5TBEQZ';

Resku_Affected_Business__c business = [
    SELECT Id, Name, Incident__c
    FROM Resku_Affected_Business__c
    WHERE Id = :businessId
    LIMIT 1
];

if (business.Incident__c != null) {
    System.debug('RESKU_RESULT=ALREADY_LINKED');
    System.debug('RESKU_INCIDENT_ID=' + business.Incident__c);
} else {
    business.Name = business.Name;
    update business;

    Resku_Affected_Business__c updatedBusiness = [
        SELECT Id, Name, Incident__c, Recovery_Status__c
        FROM Resku_Affected_Business__c
        WHERE Id = :businessId
        LIMIT 1
    ];

    System.debug('RESKU_RESULT=' +
        (updatedBusiness.Incident__c != null ? 'LINKED' : 'STILL_UNLINKED'));
    System.debug('RESKU_INCIDENT_ID=' + updatedBusiness.Incident__c);
    System.debug('RESKU_RECOVERY_STATUS=' + updatedBusiness.Recovery_Status__c);
}