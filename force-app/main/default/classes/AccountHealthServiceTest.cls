@IsTest
private class AccountHealthServiceTest {

    // Runs the tests as the current user with the Account_Health_User permission set,
    // so field-level security (user mode) is satisfied. No new user is created,
    // because Developer Edition orgs have very few user licenses.
    private static User healthUser() {
        Id userId = UserInfo.getUserId();
        PermissionSet ps = [SELECT Id FROM PermissionSet WHERE Name = 'Account_Health_User' LIMIT 1];
        Integer assigned = [
            SELECT COUNT() FROM PermissionSetAssignment
            WHERE AssigneeId = :userId AND PermissionSetId = :ps.Id
        ];
        if (assigned == 0) {
            insert new PermissionSetAssignment(AssigneeId = userId, PermissionSetId = ps.Id);
        }
        return new User(Id = userId);
    }

    private static Account accountWith(Integer openCases, Integer closedCases, Boolean recentWin) {
        Account acc = new Account(Name = 'Health Test Account');
        insert acc;
        List<Case> cases = new List<Case>();
        for (Integer i = 0; i < openCases; i++) {
            cases.add(new Case(AccountId = acc.Id, Subject = 'Open ' + i, Status = 'New', Origin = 'Phone'));
        }
        for (Integer i = 0; i < closedCases; i++) {
            cases.add(new Case(AccountId = acc.Id, Subject = 'Closed ' + i, Status = 'Closed', Origin = 'Phone'));
        }
        if (!cases.isEmpty()) {
            insert cases;
        }
        if (recentWin) {
            insert new Opportunity(AccountId = acc.Id, Name = 'Recent win', StageName = 'Closed Won', CloseDate = Date.today().addDays(-30));
        }
        return acc;
    }

    @IsTest
    static void healthyAccountScores100() {
        System.runAs(healthUser()) {
            Account acc = accountWith(0, 0, true);
            Test.startTest();
            Account result = AccountHealthService.recalculate(acc.Id);
            Test.stopTest();
            Assert.areEqual(100, result.Health_Score__c, 'No open cases and a recent win should score 100');
        }
    }

    @IsTest
    static void threeOpenCasesNoRecentWinScores50() {
        System.runAs(healthUser()) {
            Account acc = accountWith(3, 0, false);
            Test.startTest();
            Account result = AccountHealthService.recalculate(acc.Id);
            Test.stopTest();
            Assert.areEqual(50, result.Health_Score__c, 'AC7 example: 3 open cases and no recent win should score 50');
        }
    }

    @IsTest
    static void caseDeductionIsCappedAt50() {
        System.runAs(healthUser()) {
            Account acc = accountWith(7, 0, false);
            Test.startTest();
            Account result = AccountHealthService.recalculate(acc.Id);
            Test.stopTest();
            Assert.areEqual(30, result.Health_Score__c, 'Case deduction is capped at 50, so 100 - 50 - 20 = 30');
        }
    }

    @IsTest
    static void closedCasesAreIgnored() {
        System.runAs(healthUser()) {
            Account acc = accountWith(0, 2, true);
            Test.startTest();
            Account result = AccountHealthService.recalculate(acc.Id);
            Test.stopTest();
            Assert.areEqual(100, result.Health_Score__c, 'Closed cases must not reduce the score');
        }
    }

    @IsTest
    static void recalculateSavesTheTimestamp() {
        System.runAs(healthUser()) {
            Account acc = accountWith(1, 0, true);
            Test.startTest();
            AccountHealthService.recalculate(acc.Id);
            Test.stopTest();
            Account saved = [SELECT Health_Score__c, Health_Last_Calculated__c FROM Account WHERE Id = :acc.Id];
            Assert.areEqual(90, saved.Health_Score__c, 'One open case and a recent win should score 90');
            Assert.isNotNull(saved.Health_Last_Calculated__c, 'The last calculated time must be saved');
        }
    }

    @IsTest
    static void bulkCalculationHandlesManyAccounts() {
        System.runAs(healthUser()) {
            List<Account> accounts = new List<Account>();
            for (Integer i = 0; i < 200; i++) {
                accounts.add(new Account(Name = 'Bulk ' + i));
            }
            insert accounts;
            Set<Id> ids = new Map<Id, Account>(accounts).keySet();
            Test.startTest();
            Map<Id, Integer> scores = AccountHealthService.calculateScores(ids);
            Test.stopTest();
            Assert.areEqual(200, scores.size(), 'Every account should get a score');
            for (Integer s : scores.values()) {
                Assert.areEqual(80, s, 'No cases and no recent win should score 80');
            }
        }
    }

    @IsTest
    static void missingIdThrowsAnError() {
        System.runAs(healthUser()) {
            Boolean failed = false;
            try {
                AccountHealthService.recalculate(null);
            } catch (AuraHandledException e) {
                failed = true;
            }
            Assert.isTrue(failed, 'A null Id must raise an AuraHandledException');
        }
    }
}
