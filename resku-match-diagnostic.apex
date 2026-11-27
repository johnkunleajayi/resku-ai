Id businessId = 'a1Paj0001ELr5TBEQZ';

Map<Id, ReskuIncidentMatchingService.MatchResult> results =
    ReskuIncidentMatchingService.preview(new Set<Id>{ businessId });

ReskuIncidentMatchingService.MatchResult result =
    results.get(businessId);

System.debug('RESKU_OUTCOME=' + result.outcome);
System.debug('RESKU_INCIDENT=' + result.incidentId);
System.debug('RESKU_EXPLANATION=' + result.explanation);
System.debug('RESKU_CANDIDATES=' + result.candidateIds);