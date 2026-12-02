// Removes every assignment of the Account_Health_User permission set,
// so the permission set can be deleted during a reset.
delete [SELECT Id FROM PermissionSetAssignment WHERE PermissionSet.Name = 'Account_Health_User'];
