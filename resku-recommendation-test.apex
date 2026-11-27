Id incidentId = 'a1Qaj0000099W8LEAU';

List<ReskuDispatchRecommendationService.Recommendation> recommendations =
    ReskuDispatchRecommendationService.recommend(incidentId);

System.debug('RESKU_RECOMMENDATION_COUNT=' + recommendations.size());

for (ReskuDispatchRecommendationService.Recommendation item : recommendations) {
    System.debug('RESKU_TEAM=' + item.teamName);
    System.debug('RESKU_TEAM_ID=' + item.teamId);
    System.debug('RESKU_TEAM_TYPE=' + item.teamType);
    System.debug('RESKU_OPERATING_AREA=' + item.operatingArea);
    System.debug('RESKU_SCORE=' + item.score);
    System.debug('RESKU_EXPLANATION=' + item.explanation);
}