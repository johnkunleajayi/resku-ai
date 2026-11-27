public without sharing class ReskuIncidentAutomation {

    private static Boolean running = false;

    public static void processBusinesses(Set<Id> businessIds) {
        if (running || businessIds == null || businessIds.isEmpty()) {
            return;
        }

        running = true;

        try {
            List<Resku_Affected_Business__c> businesses = [
                SELECT Id, Name, Incident__c,
                       Business_Location__c,
                       Reported_Incident_Type__c,
                       Reported_Incident_Date__c
                FROM Resku_Affected_Business__c
                WHERE Id IN :businessIds
                AND Incident__c = null
                FOR UPDATE
            ];

            if (businesses.isEmpty()) {
                return;
            }

            Map<Id, ReskuIncidentMatchingService.MatchResult> matches =
                ReskuIncidentMatchingService.preview(businessIds);

            List<Resku_Incident__c> newIncidents =
                new List<Resku_Incident__c>();

            List<Resku_Affected_Business__c> newIncidentBusinesses =
                new List<Resku_Affected_Business__c>();

            Map<Id, Id> links = new Map<Id, Id>();

            for (Resku_Affected_Business__c business : businesses) {
                ReskuIncidentMatchingService.MatchResult match =
                    matches.get(business.Id);

                if (match == null) {
                    continue;
                }

                if (match.outcome == 'MATCHED') {
                    links.put(business.Id, match.incidentId);
                }
                else if (match.outcome == 'NO_MATCH') {
                    Resku_Incident__c incident = new Resku_Incident__c(
                        Incident_Type__c = business.Reported_Incident_Type__c,
                        Incident_Date__c = business.Reported_Incident_Date__c,
                        Incident_Status__c = 'Reported',
                        Location__c = business.Business_Location__c,
                        Reported_At__c = System.now(),
                        Description__c =
                            'Incident reported through ReskuAI business assessment.',
                        Matching_Review_Status__c = 'Pending Review',
                        Matching_Review_Notes__c =
                            'Automatically created. Human triage required.'
                    );

                    newIncidents.add(incident);
                    newIncidentBusinesses.add(business);
                }
            }

            if (!newIncidents.isEmpty()) {
                insert newIncidents;

                for (Integer i = 0; i < newIncidents.size(); i++) {
                    links.put(
                        newIncidentBusinesses[i].Id,
                        newIncidents[i].Id
                    );
                }
            }

            List<Resku_Affected_Business__c> updates =
                new List<Resku_Affected_Business__c>();

            for (Id businessId : links.keySet()) {
                updates.add(new Resku_Affected_Business__c(
                    Id = businessId,
                    Incident__c = links.get(businessId)
                ));
            }

            if (!updates.isEmpty()) {
                update updates;
            }

            linkAssessments(links);
        }
        finally {
            running = false;
        }
    }

    public static void processAssessments(Set<Id> assessmentIds) {
        if (assessmentIds == null || assessmentIds.isEmpty()) {
            return;
        }

        List<Resku_Recovery_Assessment__c> assessments = [
            SELECT Id, Affected_Business__c, Incident__c,
                   Affected_Business__r.Incident__c
            FROM Resku_Recovery_Assessment__c
            WHERE Id IN :assessmentIds
            AND Incident__c = null
        ];

        List<Resku_Recovery_Assessment__c> updates =
            new List<Resku_Recovery_Assessment__c>();

        for (Resku_Recovery_Assessment__c assessment : assessments) {
            if (assessment.Affected_Business__c != null &&
                assessment.Affected_Business__r.Incident__c != null) {

                updates.add(new Resku_Recovery_Assessment__c(
                    Id = assessment.Id,
                    Incident__c =
                        assessment.Affected_Business__r.Incident__c
                ));
            }
        }

        if (!updates.isEmpty()) {
            update updates;
        }
    }

    private static void linkAssessments(Map<Id, Id> links) {
        if (links.isEmpty()) {
            return;
        }

        List<Resku_Recovery_Assessment__c> updates =
            new List<Resku_Recovery_Assessment__c>();

        for (Resku_Recovery_Assessment__c assessment : [
            SELECT Id, Affected_Business__c
            FROM Resku_Recovery_Assessment__c
            WHERE Affected_Business__c IN :links.keySet()
            AND Incident__c = null
        ]) {
            updates.add(new Resku_Recovery_Assessment__c(
                Id = assessment.Id,
                Incident__c = links.get(assessment.Affected_Business__c)
            ));
        }

        if (!updates.isEmpty()) {
            update updates;
        }
    }
}
