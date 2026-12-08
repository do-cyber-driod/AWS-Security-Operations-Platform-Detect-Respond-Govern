# Policies

Sanitised copies of the policies used in this project. Placeholders replace real identifiers.

| File | Where it is used |
|---|---|
| `scp-protect-s3-block-public-access.json` | SCP on the Workloads OU. Denies changes to S3 Block Public Access except for the remediation Lambda's role |
| `log-bucket-policy.json` | Central log bucket in the security account. Allows only CloudTrail to write and denies non-TLS access |
| `kms-key-policy.json` | Customer-managed key encrypting the organization trail. `DescribeKey` is a separate, unconditioned statement |
| `lambda-execution-role-policy.json` | Inline policy for the remediation Lambda, scoped to the lab bucket prefix and one SNS topic |
| `eventbridge-event-pattern.json` | Matches the GuardDuty finding type that triggers remediation |
| `permission-boundary-s3-readonly.json` | Boundary used to cap an AdministratorAccess test role |
| `mfa-role-trust-policy.json` | Trust policy for the audit role. Requires MFA and names one user |
| `sqs-org-scoped-policy.json` | The fix applied to the deliberately public test queue |

## Placeholders

| Placeholder | Replace with |
|---|---|
| `<MGMT_ACCOUNT_ID>`, `<SECURITY_ACCOUNT_ID>`, `<WORKLOAD_ACCOUNT_ID>` | 12-digit account IDs |
| `<ORG_ID>` | Organization ID (`o-...`). Copy it from the Organizations console |
| `<LOG_BUCKET>` | Name of the central log bucket |
| `<TRAIL_NAME>` | Name of the organization trail |
| `<USER_NAME>` | IAM user allowed to assume the audit role |
| `<QUEUE_NAME>` | Name of the test SQS queue |
