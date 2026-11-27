public with sharing class ReskuAgentforceAssessments {

    public class Input {
        @InvocableVariable(
            required=true
            label='Affected Business Id'
        )
        public String affectedBusinessId;
    }

    public class Output {
        @InvocableVariable(label='Assessments List')
        public String assessmentsList;
    }

    @InvocableMethod(
        label='Resku Get Recovery Assessments'
        description='Read-only recovery assessment retrieval for an affected business'
    )
    public static List<Output> retrieve(List<Input> inputs) {

        if (
            inputs == null ||
            inputs.isEmpty() ||
            inputs.size() > 20
        ) {
            throw new IllegalArgumentException(
                'Supply 1 to 20 business IDs'
            );
        }

        Set<Id> ids = new Set<Id>();
        List<Id> orderIds = new List<Id>();

        for (Input i : inputs) {

            if (
                i == null ||
                String.isBlank(i.affectedBusinessId)
            ) {
                throw new IllegalArgumentException(
                    'Business ID required'
                );
            }

            Id businessId;

            try {
                businessId = Id.valueOf(
                    i.affectedBusinessId.trim()
                );
            } catch (Exception e) {
                throw new IllegalArgumentException(
                    'Invalid business ID'
                );
            }

            if (
                businessId.getSObjectType() !=
                Resku_Affected_Business__c.SObjectType
            ) {
                throw new IllegalArgumentException(
                    'Expected affected business ID'
                );
            }

            ids.add(businessId);
            orderIds.add(businessId);
        }

        // Query affected businesses using the executing
        // user's record, object, and field permissions.

        Map<Id, Resku_Affected_Business__c> businesses =
            new Map<Id, Resku_Affected_Business__c>([
                SELECT
                    Id,
                    Name,
                    Business_Location__c,
                    Estimated_Loss__c,
                    Recovery_Status__c,
                    Incident__c
                FROM Resku_Affected_Business__c
                WHERE Id IN :ids
                WITH USER_MODE
            ]);

        // SECURITY:
        // Only retrieve assessments belonging to
        // affected businesses visible to this user.

        Set<Id> visibleIds = businesses.keySet();

        Map<Id, List<Object>> grouped =
            new Map<Id, List<Object>>();

        if (!visibleIds.isEmpty()) {

            for (Resku_Recovery_Assessment__c a : [
                SELECT
                    Id,
                    Name,
                    Affected_Business__c,
                    Incident__c,
                    Assessment_Status__c,
                    Business_Interruption_Days__c,
                    Damage_Description__c,
                    Estimated_Recovery_Cost__c,
                    Immediate_Needs__c,
                    Damage_Types__c,
                    Assistance_Urgency__c,
                    Assistance_Received__c,
                    Recovery_Challenges__c,
                    Additional_Recovery_Support__c
                FROM Resku_Recovery_Assessment__c
                WHERE Affected_Business__c IN :visibleIds
                WITH USER_MODE
                ORDER BY CreatedDate DESC
                LIMIT 200
            ]) {

                if (!grouped.containsKey(a.Affected_Business__c)) {
                    grouped.put(
                        a.Affected_Business__c,
                        new List<Object>()
                    );
                }

                grouped.get(a.Affected_Business__c).add(
                    new Map<String, Object>{
                        'id' => a.Id,
                        'name' => a.Name,
                        'incidentId' => a.Incident__c,
                        'assessmentStatus' =>
                            a.Assessment_Status__c,
                        'interruptionDays' =>
                            a.Business_Interruption_Days__c,
                        'damageDescription' =>
                            a.Damage_Description__c,
                        'estimatedRecoveryCostNGN' =>
                            a.Estimated_Recovery_Cost__c,
                        'immediateNeeds' =>
                            a.Immediate_Needs__c,
                        'damageTypes' =>
                            a.Damage_Types__c,
                        'assistanceUrgency' =>
                            a.Assistance_Urgency__c,
                        'assistanceReceivedReported' =>
                            a.Assistance_Received__c,
                        'recoveryChallenges' =>
                            a.Recovery_Challenges__c,
                        'additionalRecoverySupport' =>
                            a.Additional_Recovery_Support__c
                    }
                );
            }
        }

        List<Output> results = new List<Output>();

        for (Id idValue : orderIds) {

            Resku_Affected_Business__c b =
                businesses.get(idValue);

            Map<String, Object> data =
                new Map<String, Object>{
                    'affectedBusinessId' => idValue,
                    'found' => b != null,
                    'evidenceTier' =>
                        'Self-reported or recorded; not independently verified',
                    'assessments' =>
                        grouped.containsKey(idValue)
                            ? grouped.get(idValue)
                            : new List<Object>()
                };

            if (b != null) {

                data.put(
                    'business',
                    new Map<String, Object>{
                        'id' => b.Id,
                        'name' => b.Name,
                        'location' =>
                            b.Business_Location__c,
                        'estimatedLossNGN' =>
                            b.Estimated_Loss__c,
                        'recoveryStatus' =>
                            b.Recovery_Status__c,
                        'incidentId' =>
                            b.Incident__c
                    }
                );
            }

            Output output = new Output();

            output.assessmentsList =
                JSON.serialize(data);

            results.add(output);
        }

        return results;
    }
}