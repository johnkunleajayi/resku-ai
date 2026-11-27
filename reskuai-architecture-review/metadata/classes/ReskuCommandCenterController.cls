public with sharing class ReskuCommandCenterController {

    public class DashboardMetrics {
        @AuraEnabled public Integer activeIncidents { get; set; }
        @AuraEnabled public Integer availableTeams { get; set; }
        @AuraEnabled public Integer activeDispatches { get; set; }
        @AuraEnabled public Integer affectedBusinesses { get; set; }
    }

    @AuraEnabled(cacheable=true)
    public static DashboardMetrics getDashboardMetrics() {

        DashboardMetrics result = new DashboardMetrics();

        result.activeIncidents = [
            SELECT COUNT()
            FROM Resku_Incident__c
            WHERE Incident_Status__c != 'Resolved'
            WITH USER_MODE
        ];

        result.availableTeams = [
            SELECT COUNT()
            FROM Resku_Response_Team__c
            WHERE Availability__c = 'Available'
            WITH USER_MODE
        ];

        result.activeDispatches = [
            SELECT COUNT()
            FROM Resku_Dispatch__c
            WHERE Dispatch_Status__c != 'Completed'
            WITH USER_MODE
        ];

        result.affectedBusinesses = [
            SELECT COUNT()
            FROM Resku_Affected_Business__c
            WITH USER_MODE
        ];

        return result;
    }

    @AuraEnabled(cacheable=true)
    public static List<Resku_Incident__c> getPriorityIncidents() {
        return [
            SELECT Id, Name, Incident_Type__c,
                   Incident_Status__c, Location__c,
                   Urgency_Score__c, Reported_At__c
            FROM Resku_Incident__c
            WITH USER_MODE
            ORDER BY Urgency_Score__c DESC NULLS LAST,
                     CreatedDate DESC
            LIMIT 2000
        ];
    }

    @AuraEnabled(cacheable=true)
    public static List<Resku_Response_Team__c> getResponseTeams() {
        return [
            SELECT Id, Name, Team_Type__c,
                   Availability__c, Operating_Area__c
            FROM Resku_Response_Team__c
            WITH USER_MODE
            ORDER BY Name ASC
            LIMIT 5
        ];
    }

    public class RecoveryMetrics {
        @AuraEnabled public Integer totalBusinesses { get; set; }
        @AuraEnabled public Integer recoveredBusinesses { get; set; }
        @AuraEnabled public Integer recoveryPercentage { get; set; }
    }

    @AuraEnabled(cacheable=true)
    public static RecoveryMetrics getRecoveryMetrics() {
        RecoveryMetrics result = new RecoveryMetrics();

        result.totalBusinesses = [
            SELECT COUNT()
            FROM Resku_Affected_Business__c
            WITH USER_MODE
        ];

        result.recoveredBusinesses = [
            SELECT COUNT()
            FROM Resku_Affected_Business__c
            WHERE Recovery_Status__c = 'Fully Recovered'
            WITH USER_MODE
        ];

        result.recoveryPercentage =
            result.totalBusinesses == 0
            ? 0
            : (result.recoveredBusinesses * 100) / result.totalBusinesses;

        return result;
    }
}