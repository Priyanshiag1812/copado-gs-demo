// RE2 planted problem: no test class (0% coverage) and a query inside a loop.
// The release gate must BLOCK any release candidate that contains this class.
public with sharing class AccountHealthExport {
    public static List<String> exportLines(List<Id> accountIds) {
        List<String> lines = new List<String>();
        for (Id accId : accountIds) {
            Account acc = [SELECT Id, Name, Health_Score__c FROM Account WHERE Id = :accId];
            lines.add(acc.Name + ',' + acc.Health_Score__c);
        }
        return lines;
    }
}
