public with sharing class ReskuRecoveryIntelligenceController {
    private static final String AGENT_NAME = 'ReskuAI_Recovery_Intelligence';

    public class AgentReply {
        @AuraEnabled public String response { get; set; }
        @AuraEnabled public String sessionId { get; set; }
    }

    @AuraEnabled
    public static AgentReply askAgent(
        Id businessId,
        String message,
        String sessionId
    ) {
        if (businessId == null) {
            throw new AuraHandledException('Select an affected business.');
        }

        if (String.isBlank(message) || message.length() > 4000) {
            throw new AuraHandledException(
                'Enter a question of no more than 4,000 characters.'
            );
        }

        if (businessId.getSObjectType() != Resku_Affected_Business__c.SObjectType) {
            throw new AuraHandledException('Invalid business identifier.');
        }

        List<Resku_Affected_Business__c> businesses = [
            SELECT Id, Name
            FROM Resku_Affected_Business__c
            WHERE Id = :businessId
            WITH USER_MODE
            LIMIT 1
        ];

        if (businesses.isEmpty()) {
            throw new AuraHandledException(
                'The selected business is unavailable or you do not have access.'
            );
        }

        String prompt =
            'You are assisting a ReskuAI recovery officer. ' +
            'Use the existing read-only recovery assessment and progress actions. ' +
            'Affected Business ID: ' + String.valueOf(businessId) + '. ' +
            'Affected Business Name: ' + businesses[0].Name + '. ' +
            'Clearly distinguish verified evidence from self-reported information. ' +
            'Do not claim that any recovery action, funding, approval, or record update ' +
            'has occurred. Do not use information from other businesses. ' +
            'Officer question: ' + message.trim();

        try {
            Invocable.Action action = Invocable.Action.createCustomAction(
                'generateAiAgentResponse',
                AGENT_NAME
            );

            action.setInvocationParameter('userMessage', prompt);

            if (!String.isBlank(sessionId)) {
                action.setInvocationParameter('sessionId', sessionId);
            }

            List<Invocable.Action.Result> results = action.invoke();

            if (results.isEmpty() || !results[0].isSuccess()) {
                throw new AuraHandledException(
                    'The recovery intelligence agent could not complete the request.'
                );
            }

            Map<String, Object> outputs = results[0].getOutputParameters();

            AgentReply reply = new AgentReply();

            Object responseValue = outputs.get('agentResponse');
            Object sessionValue = outputs.get('sessionId');

            reply.response = responseValue == null
                ? null : String.valueOf(responseValue);
            reply.sessionId = sessionValue == null
                ? sessionId : String.valueOf(sessionValue);

            if (String.isBlank(reply.response)) {
                throw new AuraHandledException(
                    'The agent returned an empty response.'
                );
            }

            return reply;
        } catch (AuraHandledException e) {
            throw e;
        } catch (Exception e) {
            System.debug(LoggingLevel.ERROR,
                'ReskuAI Agentforce invocation failed: ' + e.getMessage()
            );
            throw new AuraHandledException(
                'Recovery Intelligence is temporarily unavailable. ' +
                'Please try again or contact your Salesforce administrator.'
            );
        }
    }
}
