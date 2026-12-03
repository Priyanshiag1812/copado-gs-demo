/**
 * Account Health Score.
 * Score = 100, minus 10 per open case (max 50), minus 20 if the account has
 * no Closed Won opportunity with a close date in the last 365 days. Never below 0.
 */
public with sharing class AccountHealthService {

    @TestVisible private static final Integer START_SCORE = 100;
    @TestVisible private static final Integer POINTS_PER_OPEN_CASE = 10;
    @TestVisible private static final Integer MAX_CASE_DEDUCTION = 50;
    @TestVisible private static final Integer NO_RECENT_WIN_DEDUCTION = 20;

    /**
     * Recalculates the score for one account, saves it and returns the updated values.
     * Runs in user mode, so sharing and field-level security are respected.
     */
    @AuraEnabled
    public static Account recalculate(Id accountId) {
        if (accountId == null) {
            throw new AuraHandledException('An Account Id is required.');
        }
        Map<Id, Integer> scores = calculateScores(new Set<Id>{ accountId });
        Account acc = new Account(
            Id = accountId,
            Health_Score__c = scores.get(accountId),
            Health_Last_Calculated__c = System.now()
        );
        update as user acc;
        return [
            SELECT Id, Health_Score__c, Health_Last_Calculated__c
            FROM Account
            WHERE Id = :accountId
            WITH USER_MODE
        ];
    }

    /**
     * Calculates scores for many accounts with two queries (bulk safe).
     */
    public static Map<Id, Integer> calculateScores(Set<Id> accountIds) {
        Map<Id, Integer> openCases = new Map<Id, Integer>();
        for (AggregateResult ar : [
            SELECT AccountId accId, COUNT(Id) total
            FROM Case
            WHERE AccountId IN :accountIds AND IsClosed = false
            WITH USER_MODE
            GROUP BY AccountId
        ]) {
            openCases.put((Id) ar.get('accId'), (Integer) ar.get('total'));
        }

        Set<Id> recentWins = new Set<Id>();
        for (AggregateResult ar : [
            SELECT AccountId accId
            FROM Opportunity
            WHERE AccountId IN :accountIds AND IsWon = true AND CloseDate = LAST_N_DAYS:365
            WITH USER_MODE
            GROUP BY AccountId
        ]) {
            recentWins.add((Id) ar.get('accId'));
        }

        Map<Id, Integer> scores = new Map<Id, Integer>();
        for (Id accId : accountIds) {
            Integer caseCount = openCases.containsKey(accId) ? openCases.get(accId) : 0;
            Integer score = START_SCORE - Math.min(caseCount * POINTS_PER_OPEN_CASE, MAX_CASE_DEDUCTION);
            if (!recentWins.contains(accId)) {
                score -= NO_RECENT_WIN_DEDUCTION;
            }
            scores.put(accId, Math.max(score, 0));
        }
        return scores;
    }
}
