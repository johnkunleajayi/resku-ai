Id businessId = 'a1Paj0001EETacDEQT';

Map<Id, ReskuIncidentMatchingService.MatchResult> results =
    ReskuIncidentMatchingService.preview(new Set<Id>{businessId});

ReskuIncidentMatchingService.MatchResult result =
    results.get(businessId);

System.debug(LoggingLevel.ERROR, 'RESKU_MATCH_OUTCOME=' + result.outcome);
System.debug(LoggingLevel.ERROR, 'RESKU_MATCH_INCIDENT=' + result.incidentId);
System.debug(LoggingLevel.ERROR, 'RESKU_MATCH_CANDIDATES=' + result.candidateIds);
System.debug(LoggingLevel.ERROR, 'RESKU_MATCH_EXPLANATION=' + result.explanation);