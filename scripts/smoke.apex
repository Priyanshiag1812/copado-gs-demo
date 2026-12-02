// Post-deploy smoke check for the Account Health Score.
// Creates an account with 3 open cases and no recent win, recalculates,
// expects a score of 50, then rolls everything back (nothing is left in the org).
Savepoint sp = Database.setSavepoint();
Account acc = new Account(Name = 'Smoke Test Account');
insert acc;
List<Case> cases = new List<Case>();
for (Integer i = 0; i < 3; i++) {
    cases.add(new Case(AccountId = acc.Id, Subject = 'Smoke case ' + i, Status = 'New', Origin = 'Phone'));
}
insert cases;
Account result = AccountHealthService.recalculate(acc.Id);
Integer expected = 50;
Integer actual = (result.Health_Score__c == null) ? null : result.Health_Score__c.intValue();
Database.rollback(sp);
if (actual != expected) {
    System.debug('SMOKE FAILED: expected health score ' + expected + ' but got ' + actual);
    throw new IllegalArgumentException('SMOKE FAILED: expected health score ' + expected + ' but got ' + actual);
}
System.debug('SMOKE PASSED: health score = ' + actual);
