public with sharing class ReskuFundingDashboardController {

    public class FundingPage {
        @AuraEnabled public Integer totalCount { get; set; }
        @AuraEnabled public Decimal totalAmount { get; set; }
        @AuraEnabled public Integer organizationCount { get; set; }
        @AuraEnabled public List<Resku_Funding_Match__c> records { get; set; }
        @AuraEnabled public Boolean hasMore { get; set; }
    }

    @AuraEnabled(cacheable=true)
    public static FundingPage getFundingPage(
        String searchTerm,
        String statusFilter,
        Integer pageSize,
        String cursorDate,
        String cursorId
    ) {
        Integer limitSize = pageSize == null ? 10 : pageSize;
        if (limitSize < 1 || limitSize > 25) {
            limitSize = 10;
        }

        String searchValue = String.isBlank(searchTerm)
            ? null
            : '%' + searchTerm.trim() + '%';

        String statusValue = String.isBlank(statusFilter) ||
            statusFilter == 'All'
            ? null
            : statusFilter;

        if (statusValue != null &&
            !new Set<String>{'Matched', 'Referred', 'Accepted', 'Declined'}
                .contains(statusValue)) {
            throw new AuraHandledException('Invalid funding status.');
        }

        FundingPage result = new FundingPage();
        result.records = new List<Resku_Funding_Match__c>();

        String conditions = ' WHERE Id != null';

        if (searchValue != null) {
            conditions +=
                ' AND (Affected_Business__r.Name LIKE :searchValue' +
                ' OR Funding_Organization__r.Name LIKE :searchValue)';
        }

        if (statusValue != null) {
            conditions += ' AND Match_Status__c = :statusValue';
        }

        String countQuery =
            'SELECT COUNT() FROM Resku_Funding_Match__c' +
            conditions + ' WITH USER_MODE';

        result.totalCount = Database.countQuery(countQuery);

        // Metrics represent all accessible matches, not just the current page.
        AggregateResult[] totals = [
            SELECT COUNT(Id) totalMatches,
                   SUM(Requested_Amount__c) totalFunding
            FROM Resku_Funding_Match__c
            WITH USER_MODE
        ];

        result.totalAmount = totals.isEmpty() ||
            totals[0].get('totalFunding') == null
            ? 0
            : (Decimal) totals[0].get('totalFunding');

        Set<Id> organizationIds = new Set<Id>();
        for (AggregateResult item : [
            SELECT Funding_Organization__c organizationId
            FROM Resku_Funding_Match__c
            WHERE Funding_Organization__c != null
            WITH USER_MODE
            GROUP BY Funding_Organization__c
        ]) {
            organizationIds.add((Id) item.get('organizationId'));
        }
        result.organizationCount = organizationIds.size();

        // Keyset pagination avoids OFFSET's 2,000-record limit.
        Datetime cursorTime;
        Id lastId;

        if (!String.isBlank(cursorDate) && !String.isBlank(cursorId)) {
            try {
                cursorTime = Datetime.valueOfGmt(cursorDate);
                lastId = (Id) cursorId;
            } catch (Exception ex) {
                throw new AuraHandledException('Invalid pagination cursor.');
            }

            conditions +=
                ' AND (CreatedDate < :cursorTime' +
                ' OR (CreatedDate = :cursorTime AND Id < :lastId))';
        }

        Integer fetchSize = limitSize + 1;

        String dataQuery =
            'SELECT Id, CreatedDate,' +
            ' Affected_Business__r.Name,' +
            ' Affected_Business__r.Reported_Incident_Type__c,' +
            ' Funding_Organization__r.Name,' +
            ' Funding_Organization__r.Organization_Type__c,' +
            ' Funding_Organization__r.Minimum_Funding__c,' +
            ' Funding_Organization__r.Maximum_Funding__c,' +
            ' Requested_Amount__c, Match_Status__c, Matched_Date__c' +
            ' FROM Resku_Funding_Match__c' +
            conditions +
            ' WITH USER_MODE' +
            ' ORDER BY CreatedDate DESC, Id DESC' +
            ' LIMIT :fetchSize';

        List<Resku_Funding_Match__c> fetched =
            Database.query(dataQuery);

        result.hasMore = fetched.size() > limitSize;

        for (Integer i = 0;
             i < fetched.size() && i < limitSize;
             i++) {
            result.records.add(fetched[i]);
        }

        return result;
    }
}