public with sharing class ReskuIncidentMatchingService {

    public class MatchResult {
        public String outcome;
        public Id incidentId;
        public List<Id> candidateIds = new List<Id>();
        public String explanation;
    }

    private static String normalize(String input) {
        if (String.isBlank(input)) {
            return '';
        }

        String value = input.toLowerCase().trim();
        value = value.replaceAll('[^a-z0-9 ]', ' ');
        value = value.replaceAll('\\s+', ' ');
        return value.trim();
    }

    private static Boolean sameLocation(
        String first,
        String second
    ) {
        String a = normalize(first);
        String b = normalize(second);

        return a != '' && a == b;
    }

    private static Boolean possibleLocation(
        String first,
        String second
    ) {
        String a = normalize(first);
        String b = normalize(second);

        if (a == '' || b == '') {
            return true;
        }

        if (a == b) {
            return true;
        }

        // Partial overlap is only a review signal,
        // never sufficient for automatic linking.
        return a.length() >= 12 && b.length() >= 12 &&
            (a.contains(b) || b.contains(a));
    }

    public static MatchResult evaluate(
        Resku_Affected_Business__c business,
        List<Resku_Incident__c> candidates
    ) {
        MatchResult result = new MatchResult();

        if (business.Incident__c != null) {
            result.outcome = 'ALREADY_LINKED';
            result.incidentId = business.Incident__c;
            result.explanation = 'Existing incident link preserved.';
            return result;
        }

        if (String.isBlank(business.Reported_Incident_Type__c) ||
            business.Reported_Incident_Date__c == null ||
            String.isBlank(business.Business_Location__c)) {

            result.outcome = 'INSUFFICIENT_DATA';
            result.explanation =
                'Incident type, date and location are required.';
            return result;
        }

        List<Resku_Incident__c> exactMatches =
            new List<Resku_Incident__c>();

        List<Resku_Incident__c> possibleMatches =
            new List<Resku_Incident__c>();

        for (Resku_Incident__c incident : candidates) {

            if (incident.Incident_Type__c !=
                business.Reported_Incident_Type__c) {
                continue;
            }

            if (incident.Incident_Date__c !=
                business.Reported_Incident_Date__c) {
                continue;
            }

            if (sameLocation(
                business.Business_Location__c,
                incident.Location__c
            )) {
                exactMatches.add(incident);
            }
            else if (possibleLocation(
                business.Business_Location__c,
                incident.Location__c
            )) {
                possibleMatches.add(incident);
            }
        }

        if (exactMatches.size() == 1 &&
            possibleMatches.isEmpty()) {

            result.outcome = 'MATCHED';
            result.incidentId = exactMatches[0].Id;
            result.explanation =
                'Exact incident type, date and normalized location.';
            return result;
        }

        if (!exactMatches.isEmpty() ||
            !possibleMatches.isEmpty()) {

            result.outcome = 'REVIEW_REQUIRED';
            result.explanation =
                'Multiple or uncertain incident candidates.';

            for (Resku_Incident__c item : exactMatches) {
                result.candidateIds.add(item.Id);
            }

            for (Resku_Incident__c item : possibleMatches) {
                result.candidateIds.add(item.Id);
            }

            return result;
        }

        result.outcome = 'NO_MATCH';
        result.explanation =
            'No matching incident candidate found.';

        return result;
    }

    public static Map<Id, MatchResult> preview(
        Set<Id> businessIds
    ) {
        Map<Id, MatchResult> results =
            new Map<Id, MatchResult>();

        if (businessIds == null || businessIds.isEmpty()) {
            return results;
        }

        List<Resku_Affected_Business__c> businesses = [
            SELECT Id, Name, Incident__c,
                   Reported_Incident_Type__c,
                   Reported_Incident_Date__c,
                   Business_Location__c
            FROM Resku_Affected_Business__c
            WHERE Id IN :businessIds
        ];

        Set<String> types = new Set<String>();
        Set<Date> dates = new Set<Date>();

        for (Resku_Affected_Business__c business : businesses) {
            if (business.Reported_Incident_Type__c != null) {
                types.add(business.Reported_Incident_Type__c);
            }
            if (business.Reported_Incident_Date__c != null) {
                dates.add(business.Reported_Incident_Date__c);
            }
        }

        List<Resku_Incident__c> candidates =
            new List<Resku_Incident__c>();

        if (!types.isEmpty() && !dates.isEmpty()) {
            candidates = [
                SELECT Id, Incident_Type__c,
                       Incident_Date__c, Location__c
                FROM Resku_Incident__c
                WHERE Incident_Type__c IN :types
                AND Incident_Date__c IN :dates
                LIMIT 50000
            ];
        }

        for (Resku_Affected_Business__c business : businesses) {
            results.put(
                business.Id,
                evaluate(business, candidates)
            );
        }

        return results;
    }
}