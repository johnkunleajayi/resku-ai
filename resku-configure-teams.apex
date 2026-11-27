Resku_Response_Team__c floodTeam = [
    SELECT Id, Name, Team_Type__c,
           Availability__c, Operating_Area__c
    FROM Resku_Response_Team__c
    WHERE Id = 'a1Saj00000Gp0ZREAZ'
    LIMIT 1
];

floodTeam.Name = 'ReskuAI Flood Response Team';
floodTeam.Team_Type__c = 'Flood Response';
floodTeam.Availability__c = 'Available';
floodTeam.Operating_Area__c = 'Nationwide, Nigeria';
update floodTeam;

List<Resku_Response_Team__c> fireTeams = [
    SELECT Id, Name
    FROM Resku_Response_Team__c
    WHERE Team_Type__c = 'Fire Response'
    LIMIT 1
];

Resku_Response_Team__c fireTeam;

if (fireTeams.isEmpty()) {
    fireTeam = new Resku_Response_Team__c(
        Name = 'ReskuAI Fire Response Team',
        Team_Type__c = 'Fire Response',
        Availability__c = 'Available',
        Operating_Area__c = 'Nationwide, Nigeria'
    );
    insert fireTeam;
} else {
    fireTeam = fireTeams[0];
    fireTeam.Name = 'ReskuAI Fire Response Team';
    fireTeam.Availability__c = 'Available';
    fireTeam.Operating_Area__c = 'Nationwide, Nigeria';
    update fireTeam;
}

System.debug('RESKU_FLOOD_TEAM_ID=' + floodTeam.Id);
System.debug('RESKU_FIRE_TEAM_ID=' + fireTeam.Id);
System.debug('RESKU_TEAMS_CONFIGURED=SUCCESS');