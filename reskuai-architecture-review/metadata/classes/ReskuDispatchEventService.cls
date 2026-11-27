public with sharing class ReskuDispatchEventService {

    public static void recordEvent(
        Id dispatchId,
        String status,
        Datetime occurredAt,
        Integer sequence,
        String notes
    ) {
        if (dispatchId == null ||
            String.isBlank(status) ||
            occurredAt == null ||
            sequence == null) {
            throw new AuraHandledException(
                'Dispatch event information is incomplete.'
            );
        }

        Set<String> validStatuses = new Set<String>{
            'Assigned', 'En Route', 'On Site', 'Completed'
        };

        if (!validStatuses.contains(status)) {
            throw new AuraHandledException(
                'Invalid dispatch event status.'
            );
        }

        Resku_Dispatch_Event__c eventRecord =
            new Resku_Dispatch_Event__c(
                Dispatch__c = dispatchId,
                Status__c = status,
                Occurred_At__c = occurredAt,
                Changed_By__c = UserInfo.getUserId(),
                Sequence__c = sequence,
                Notes__c = notes
            );

        insert eventRecord;
    }
}