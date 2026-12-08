# Incident Report: S3 Block Public Access Disabled

**Detection and automated remediation exercise on an AWS multi-account platform**

> **Note:** This was a controlled test in my own lab environment. I deliberately disabled Block Public Access on an empty test bucket to exercise the detection and response pipeline end to end. It is written as a real incident report to practise the format and to show how I investigate and document events.

---

## Summary

| | |
|---|---|
| **Date** | 2 December 2026 |
| **Environment** | AWS Organization: management, security-logging (GuardDuty delegated administrator), and workload accounts |
| **Region** | us-east-1 |
| **Detection source** | Amazon GuardDuty, finding type `Policy:S3/BucketBlockPublicAccessDisabled` |
| **GuardDuty severity** | Low |
| **Resource affected** | One empty S3 test bucket in the workload account |
| **Impact** | None. No data in the bucket and no public policy or ACL |
| **Status** | Contained automatically. Block Public Access was restored |
| **Time to detect** | 6 min 35 sec |
| **Time from finding to fix** | 10 sec |
| **Total exposure window** | 6 min 45 sec |

---

## Timeline (UTC)

| Time | Event | Source |
|---|---|---|
| 12:27:59 | Block Public Access disabled on the test bucket (`PutBucketPublicAccessBlock`) | CloudTrail, GuardDuty "First seen" |
| 12:34:34 | GuardDuty creates the finding | GuardDuty "Created at" |
| 12:34:44 | Lambda re-enables Block Public Access on the bucket | CloudTrail (actor is the Lambda's execution role) |
| ~12:34 | Remediation email received | SNS |

The detection delay is almost entirely GuardDuty's own processing time, not the response code. Once the finding existed, the automation acted within 10 seconds.

---

## Detection

GuardDuty, enabled organization-wide with the security account as delegated administrator, raised a finding from activity in the workload account. The finding was visible centrally in the security account, without logging in to the workload account.

| Finding field | Value |
|---|---|
| Type | `Policy:S3/BucketBlockPublicAccessDisabled` |
| Severity | Low |
| API called | `PutBucketPublicAccessBlock` |
| Caller | An assumed-role session of `OrganizationAccountAccessRole` |
| Caller type | Remote IP |
| Geolocation | Lagos, Nigeria (consistent with the operator's location) |

---

## Investigation

I confirmed the finding against the raw audit trail with Athena, querying the organization-wide CloudTrail archive:

```sql
SELECT eventtime,
       regexp_replace(useridentity.arn, '[0-9]{12}', '************') AS actor,
       eventname,
       json_extract_scalar(requestparameters, '$.bucketName') AS bucket
FROM security_logs.cloudtrail_logs
WHERE eventname = 'PutBucketPublicAccessBlock'
  AND json_extract_scalar(requestparameters, '$.bucketName') = 'dh-cyber-fake-bucket-2'
  AND "timestamp" >= '2026/12/01'
ORDER BY eventtime;
```

**Findings**
- The API call that disabled the protection came from a human session (an assumed `OrganizationAccountAccessRole` session), and the timestamp matched GuardDuty's "First seen" time exactly.
- The source location matched the operator's own, so the activity was expected and not a sign of compromised credentials.
- Turning off Block Public Access on its own exposes nothing. Data is only reachable if a public bucket policy or ACL also exists. The test bucket had neither and contained no objects.
- The same query shows the fix: a later `PutBucketPublicAccessBlock` call whose actor is the Lambda function's execution role. The audit trail therefore attributes the remediation to the automation, not to a person.

---

## Containment

An automated response ran with no human action:

1. **EventBridge** matched the GuardDuty finding on its type.
2. A **Lambda function** called `PutBucketPublicAccessBlock` to switch all four settings back on.
3. **SNS** emailed the outcome (`REMEDIATED`, bucket name, severity).

The function's IAM role is deliberately narrow: it can change Block Public Access only on buckets matching the lab naming pattern, and publish to one SNS topic.

Verification: the bucket's Block Public Access settings showed all four options enabled again, and CloudTrail recorded the Lambda's call.

---

## MITRE ATT&CK mapping

GuardDuty does not publish an ATT&CK mapping for this finding, so this is my own assessment of the closest techniques if the activity had been malicious.

| Tactic | Technique | Reasoning |
|---|---|---|
| Defense Evasion | T1562 Impair Defenses | Weakens a protective control on a storage resource |
| Collection | T1530 Data from Cloud Storage | Not performed here, but this change is a common first step before exposing a bucket through a public policy or ACL |

---

## Root cause and gaps

The event was a deliberate test, but it exposed real weaknesses that would apply in production:

1. **No preventive control.** Any sufficiently privileged role can disable Block Public Access. Nothing stops it, so the system relies on detection and cleanup.
2. **Detection delay of about 6.5 minutes.** GuardDuty is not instant. For a control this important, that gap is meaningful.
3. **Low severity can be ignored.** GuardDuty rates this finding Low, so a team that only alerts on high severity would miss it. I matched the rule on finding type instead.
4. **Blind remediation.** The Lambda re-enables Block Public Access on every matching bucket, so it would break a legitimately public bucket such as a static website.
5. **Single region and single finding type.** Only us-east-1 is covered, and only this one finding triggers a response.

---

## Recommendations

| Priority | Action |
|---|---|
| High | Add an SCP denying changes to bucket and account-level Block Public Access, except for an approved break-glass role. This prevents the event instead of reacting to it. **Implemented after this test:** the SCP is attached to the Workloads OU, with only the remediation role exempted. A break-glass role is still to do |
| High | Trigger the Lambda directly from the CloudTrail API event through EventBridge, which would cut detection from minutes to seconds. Keep GuardDuty as the backup detector |
| Medium | Add an exemption mechanism, such as a resource tag, so approved public buckets are not changed |
| Medium | Add an AWS Config rule for public-access-block checks as a second detective control |
| Low | Extend to other approved regions and add further finding types to the automation |

---

## Lessons learned

- **Layered controls matter.** Prevention (SCPs), detection (GuardDuty), investigation (CloudTrail and Athena), and response (Lambda) each cover a different weakness. This test used the last three, and the first is the clearest gap.
- **Centralised logging made the investigation quick.** One query in the security account answered who, what, when, and from where, across accounts.
- **Automation must be attributable.** Because the Lambda acts under its own role, the audit trail separates human actions from automated ones.
- **Test the automation with real events.** A manual test with a synthetic event proved the function worked, but only a genuine finding proved the whole chain, including cross-account detection and event routing.
- **Least privilege applies to the automation too.** Scoping the Lambda's role to specific buckets limits the damage if the function were ever abused.

---

## Evidence

- GuardDuty finding details (overview, action, actor sections)
- EventBridge rule configuration
- Lambda invocation log
- SNS remediation email
- Bucket Block Public Access settings after remediation
- Athena query results showing the disable and fix events

*Account IDs, IP addresses, and location details are redacted in all screenshots.*
