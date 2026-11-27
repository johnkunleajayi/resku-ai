System.debug('RESKU_ALL=' + [
    SELECT COUNT()
    FROM Resku_Affected_Business__c
    WITH USER_MODE
]);

System.debug('RESKU_RECOVERED_USER_MODE=' + [
    SELECT COUNT()
    FROM Resku_Affected_Business__c
    WHERE Recovery_Status__c = 'Fully Recovered'
    WITH USER_MODE
]);

System.debug('RESKU_RECOVERED_DEFAULT=' + [
    SELECT COUNT()
    FROM Resku_Affected_Business__c
    WHERE Recovery_Status__c = 'Fully Recovered'
]);

for (Resku_Affected_Business__c business : [
    SELECT Id, Name, Recovery_Status__c
    FROM Resku_Affected_Business__c
    WHERE Name = 'ReskuAI Test Business 001'
    WITH USER_MODE
]) {
    System.debug('RESKU_BUSINESS=' + JSON.serialize(business));
}
