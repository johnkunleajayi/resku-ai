public with sharing class ReskuDispatchRecommendationService {

    public class Recommendation implements Comparable {
        @AuraEnabled public Id teamId { get; set; }
        @AuraEnabled public String teamName { get; set; }
        @AuraEnabled public String teamType { get; set; }
        @AuraEnabled public String operatingArea { get; set; }
        @AuraEnabled public Integer score { get; set; }
        @AuraEnabled public String explanation { get; set; }

        public Integer compareTo(Object other) {
            Recommendation item = (Recommendation) other;

            if (score == item.score) {
                return teamName.compareTo(item.teamName);
            }

            return score > item.score ? -1 : 1;
        }
    }

    private static String normalize(String value) {
        if (String.isBlank(value)) {
            return '';
        }

        return value.toLowerCase()
            .replaceAll('[^a-z0-9 ]', ' ')
            .replaceAll('\\s+', ' ')
            .trim();
    }

    private static Boolean areaMatches(
        String incidentLocation,
        String teamArea
    ) {
        String location = normalize(incidentLocation);
        String area = normalize(teamArea);

        if (area == 'nationwide nigeria') {
            return true;
        }

        if (location == '' || area == '') {
            return false;
        }

        if (location == area) {
            return true;
        }

        for (String token : area.split(' ')) {
            if (token.length() >= 5 &&
                (' ' + location + ' ').contains(' ' + token + ' ')) {
                return true;
            }
        }

        return false;
    }

    private static String expectedTeamType(String incidentType) {
        if (incidentType == 'Flood') {
            return 'Flood Response';
        }

        if (incidentType == 'Fire') {
            return 'Fire Response';
        }

        return null;
    }

    @AuraEnabled(cacheable=true)
    public static List<Recommendation> recommend(Id incidentId) {
        if (incidentId == null) {
            return new List<Recommendation>();
        }

        List<Resku_Incident__c> incidents = [
            SELECT Id, Incident_Type__c,
                   Incident_Status__c, Location__c
            FROM Resku_Incident__c
            WHERE Id = :incidentId
            WITH USER_MODE
            LIMIT 1
        ];

        if (incidents.isEmpty() ||
            incidents[0].Incident_Status__c == 'Resolved') {
            return new List<Recommendation>();
        }

        Resku_Incident__c incident = incidents[0];

        String requiredType =
            expectedTeamType(incident.Incident_Type__c);

        if (requiredType == null) {
            return new List<Recommendation>();
        }

        List<Recommendation> recommendations =
            new List<Recommendation>();

        for (Resku_Response_Team__c team : [
            SELECT Id, Name, Team_Type__c,
                   Availability__c, Operating_Area__c
            FROM Resku_Response_Team__c
            WHERE Availability__c = 'Available'
            AND Team_Type__c = :requiredType
            WITH USER_MODE
            ORDER BY Name
            LIMIT 500
        ]) {
            Recommendation item = new Recommendation();

            item.teamId = team.Id;
            item.teamName = team.Name;
            item.teamType = team.Team_Type__c;
            item.operatingArea = team.Operating_Area__c;

            Boolean localArea = areaMatches(
                incident.Location__c,
                team.Operating_Area__c
            );

            item.score = localArea ? 100 : 60;

            item.explanation = localArea
                ? 'Available team with matching response specialty and declared operating-area coverage.'
                : 'Available team with matching response specialty; operating area requires verification.';

            recommendations.add(item);
        }

        recommendations.sort();
        return recommendations;
    }
}