# CloudWatch metric filters

Applied to the organization trail's log group in the management account. Each filter feeds an alarm
(Sum, 5-minute period, threshold of at least 1) that notifies an SNS topic by email.

## Root account usage
```
{ $.userIdentity.type = "Root" && $.userIdentity.invokedBy NOT EXISTS && $.eventType != "AwsServiceEvent" }
```

## Unauthorized API calls
```
{ ($.errorCode = "*UnauthorizedOperation") || ($.errorCode = "AccessDenied*") }
```

## IAM policy and role changes
```
{ ($.eventName=DeleteGroupPolicy) || ($.eventName=DeleteRolePolicy) || ($.eventName=DeleteUserPolicy) || ($.eventName=PutGroupPolicy) || ($.eventName=PutRolePolicy) || ($.eventName=PutUserPolicy) || ($.eventName=CreatePolicy) || ($.eventName=DeletePolicy) || ($.eventName=CreatePolicyVersion) || ($.eventName=DeletePolicyVersion) || ($.eventName=AttachRolePolicy) || ($.eventName=DetachRolePolicy) || ($.eventName=AttachUserPolicy) || ($.eventName=DetachUserPolicy) || ($.eventName=AttachGroupPolicy) || ($.eventName=DetachGroupPolicy) || ($.eventName=PutRolePermissionsBoundary) || ($.eventName=DeleteRolePermissionsBoundary) || ($.eventName=PutUserPermissionsBoundary) || ($.eventName=DeleteUserPermissionsBoundary) || ($.eventName=CreateRole) || ($.eventName=DeleteRole) || ($.eventName=UpdateAssumeRolePolicy) }
```

## Notes
- Set "treat missing data as not breaching" so alarms return to OK on their own.
- These filters are deliberately broad. In production, tune them by excluding known service roles
  and adding context (actor, event name, source IP) to the notification.
