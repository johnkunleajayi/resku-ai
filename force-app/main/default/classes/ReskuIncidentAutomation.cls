public without sharing class ReskuIncidentAutomation {

    private static Boolean running = false;
    public class AutomationException extends Exception {}

    // System-mode work is restricted to the current records in these triggers.
    // This class has no Aura, REST or invocable entry point.
    private static void requireTriggerContext(
        Schema.SObjectType objectType, Boolean beforeSave
    ) {
        if (!Trigger.isExecuting || Trigger.isBefore != beforeSave ||
            Trigger.new == null || !(Trigger.isInsert || Trigger.isUpdate)) {
            throw new AutomationException('Incident automation requires its record trigger.');
        }
        for (SObject record : Trigger.new) {
            if (record.getSObjectType() != objectType) {
                throw new AutomationException('Unexpected incident automation context.');
            }
        }
    }

    public static void processBusinesses(Set<Id> businessIds) {
        if (running || businessIds == null || businessIds.isEmpty()) {
            return;
        }

        requireTriggerContext(Resku_Affected_Business__c.SObjectType, false);
        if (!Trigger.newMap.keySet().containsAll(businessIds)) {
            throw new AutomationException('Business scope must match the current trigger.');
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
                FOR UPDATE
            ];

            if (businesses.isEmpty()) {
                return;
            }

            // Read candidates here, not through the sharing-filtered public preview.
            // evaluate() is the existing pure matching logic and performs no SOQL.
            List<Resku_Incident__c> candidates = incidentCandidates(businesses);

            List<Resku_Incident__c> newIncidents =
                new List<Resku_Incident__c>();

            Map<Id, Resku_Incident__c> pendingLinks =
                new Map<Id, Resku_Incident__c>();

            Map<Id, Id> links = new Map<Id, Id>();

            for (Resku_Affected_Business__c business : businesses) {
                ReskuIncidentMatchingService.MatchResult match =
                    ReskuIncidentMatchingService.evaluate(business, candidates);

                if (match == null || String.isBlank(match.outcome)) {
                    throw new AutomationException('Incident matching returned no decision.');
                }

                if (match.outcome == 'ALREADY_LINKED' ||
                    (match.outcome == 'MATCHED' && match.incidentId != null)) {
                    links.put(business.Id, match.incidentId);
                }
                else if (match.outcome == 'MATCHED') {
                    // Reuse an exact incident planned earlier in this bulk operation.
                    Resku_Incident__c planned = plannedIncident(business, newIncidents);
                    pendingLinks.put(business.Id, planned);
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
                    candidates.add(incident);
                    pendingLinks.put(business.Id, incident);
                }
                else if (match.outcome != 'REVIEW_REQUIRED' &&
                         match.outcome != 'INSUFFICIENT_DATA') {
                    throw new AutomationException('Unexpected incident matching decision.');
                }
            }

            if (!newIncidents.isEmpty()) {
                insert newIncidents;

            }
            for (Id businessId : pendingLinks.keySet()) {
                links.put(businessId, pendingLinks.get(businessId).Id);
            }

            List<Resku_Affected_Business__c> updates =
                new List<Resku_Affected_Business__c>();

            for (Resku_Affected_Business__c business : businesses) {
                if (business.Incident__c == null && links.containsKey(business.Id)) {
                    updates.add(new Resku_Affected_Business__c(
                        Id = business.Id, Incident__c = links.get(business.Id)
                    ));
                }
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

    private static List<Resku_Incident__c> incidentCandidates(
        List<Resku_Affected_Business__c> businesses
    ) {
        Set<String> types = new Set<String>();
        Set<Date> dates = new Set<Date>();
        for (Resku_Affected_Business__c business : businesses) {
            if (business.Incident__c == null &&
                String.isNotBlank(business.Reported_Incident_Type__c) &&
                business.Reported_Incident_Date__c != null &&
                String.isNotBlank(business.Business_Location__c)) {
                types.add(business.Reported_Incident_Type__c);
                dates.add(business.Reported_Incident_Date__c);
            }
        }
        if (types.isEmpty()) return new List<Resku_Incident__c>();
        List<Resku_Incident__c> candidates = [
            SELECT Id, Incident_Type__c, Incident_Date__c, Location__c
            FROM Resku_Incident__c
            WHERE Incident_Type__c IN :types AND Incident_Date__c IN :dates
            LIMIT 10001
        ];
        // Never interpret a truncated candidate set as permission to create.
        if (candidates.size() > 10000) {
            throw new AutomationException('Incident candidate volume requires a narrower batch.');
        }
        return candidates;
    }

    private static Resku_Incident__c plannedIncident(
        Resku_Affected_Business__c business, List<Resku_Incident__c> planned
    ) {
        for (Resku_Incident__c incident : planned) {
            if (ReskuIncidentMatchingService.evaluate(
                business, new List<Resku_Incident__c>{ incident }
            ).outcome == 'MATCHED') {
                return incident;
            }
        }
        throw new AutomationException('Matched incident could not be resolved.');
    }

    // Before-save linkage uses current trigger rows, avoiding a recursive update.
    public static void processAssessments() {
        requireTriggerContext(Resku_Recovery_Assessment__c.SObjectType, true);
        List<Resku_Recovery_Assessment__c> assessments =
            (List<Resku_Recovery_Assessment__c>) Trigger.new;
        Set<Id> businessIds = new Set<Id>();
        for (Resku_Recovery_Assessment__c assessment : assessments) {
            if (assessment.Incident__c == null && assessment.Affected_Business__c != null) {
                businessIds.add(assessment.Affected_Business__c);
            }
        }
        if (businessIds.isEmpty()) return;
        // Serialize against business association so neither creation order loses linkage.
        Map<Id, Resku_Affected_Business__c> businesses =
            new Map<Id, Resku_Affected_Business__c>([
                SELECT Id, Incident__c FROM Resku_Affected_Business__c
                WHERE Id IN :businessIds FOR UPDATE
            ]);
        for (Resku_Recovery_Assessment__c assessment : assessments) {
            Resku_Affected_Business__c business = businesses.get(assessment.Affected_Business__c);
            if (assessment.Incident__c == null && business != null && business.Incident__c != null) {
                assessment.Incident__c = business.Incident__c;
            }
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
            FOR UPDATE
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
