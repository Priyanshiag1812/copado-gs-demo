/**
 * Calculates and saves the Account Health Score (GS-1).
 *
 * Scoring rule: start at 100, subtract 10 per open case (at most 50),
 * subtract 20 if the account has no Closed Won opportunity with a close date
 * in the last 365 days. The score is never below 0.
 *
 * Runs with sharing and in user mode, so sharing and field-level security apply.
 */
public with sharing class AccountHealthService {

    @TestVisible private static final Integer MAX_SCORE = 100;
    @TestVisible private static final Integer PENALTY_PER_OPEN_CASE = 10;
    @TestVisible private static final Integer MAX_OPEN_CASE_PENALTY = 50;
    @TestVisible private static final Integer NO_RECENT_WIN_PENALTY = 20;
    @TestVisible private static final Integer RECENT_WIN_DAYS = 365;

    /**
     * Recalculates the health score of one account, saves Health_Score__c and
     * Health_Last_Calculated__c, and returns the updated account.
     * @param accountId Id of the account to recalculate.
     * @return The account with the new Health_Score__c and Health_Last_Calculated__c.
     */
    @AuraEnabled
    public static Account recalculate(Id accountId) {
        if (accountId == null || accountId.getSobjectType() != Account.SObjectType) {
            throw newAuraException('A valid Account Id is required.');
        }

        List<Account> accounts = [
            SELECT Id
            FROM Account
            WHERE Id = :accountId
            WITH USER_MODE
            LIMIT 1
        ];
        if (accounts.isEmpty()) {
            throw newAuraException('Account not found or you do not have access to it.');
        }

        Integer openCases = [
            SELECT COUNT()
            FROM Case
            WHERE AccountId = :accountId AND IsClosed = false
            WITH USER_MODE
        ];

        Date today = Date.today();
        Date windowStart = today.addDays(-RECENT_WIN_DAYS);
        Integer recentWins = [
            SELECT COUNT()
            FROM Opportunity
            WHERE AccountId = :accountId
                AND IsWon = true
                AND CloseDate >= :windowStart
                AND CloseDate <= :today
            WITH USER_MODE
        ];

        Account acc = new Account(
            Id = accountId,
            Health_Score__c = calculateScore(openCases, recentWins > 0),
            Health_Last_Calculated__c = System.now()
        );
        Database.update(acc, AccessLevel.USER_MODE);
        return acc;
    }

    /**
     * Pure scoring rule, kept separate so it can be tested without data.
     * @param openCases Number of open cases on the account.
     * @param hasRecentWin True if the account has a Closed Won opportunity in the last 365 days.
     * @return The health score, from 0 to 100.
     */
    @TestVisible
    private static Integer calculateScore(Integer openCases, Boolean hasRecentWin) {
        Integer cases = (openCases == null || openCases < 0) ? 0 : openCases;
        Integer score = MAX_SCORE - Math.min(cases * PENALTY_PER_OPEN_CASE, MAX_OPEN_CASE_PENALTY);
        if (hasRecentWin != true) {
            score -= NO_RECENT_WIN_PENALTY;
        }
        return Math.max(score, 0);
    }

    private static AuraHandledException newAuraException(String message) {
        AuraHandledException ex = new AuraHandledException(message);
        ex.setMessage(message);
        return ex;
    }
}
