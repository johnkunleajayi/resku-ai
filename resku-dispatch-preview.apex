Id incidentId = 'a1Qaj0000098465EAA';

List<ReskuDispatchRecommendationService.Recommendation> results =
    ReskuDispatchRecommendationService.recommend(incidentId);

System.debug(
    LoggingLevel.ERROR,
    'RESKU_RECOMMENDATION_COUNT=' + results.size()
);

for (ReskuDispatchRecommendationService.Recommendation item : results) {
    System.debug(
        LoggingLevel.ERROR,
        'RESKU_RECOMMENDATION=' +
        item.teamName +
        ' | SCORE=' + item.score +
        ' | AREA=' + item.operatingArea +
        ' | REASON=' + item.explanation
    );
}