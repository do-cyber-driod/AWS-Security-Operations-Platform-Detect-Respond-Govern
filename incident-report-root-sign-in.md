# Incident Report: Root Account Sign-In Alarm

**Detection exercise on an AWS multi-account platform**

> **Note:** This was a controlled test in my own lab environment. I signed in as the root user on purpose to prove the detection pipeline works. It is written as an incident report to practise the format and to show how I triage and document an alert. Fields marked `[FILL IN]` come from my CloudTrail evidence.

---

## Summary

| | |
|---|---|
| **Date** | 2 December 2026 |
| **Environment** | Management account of an AWS Organization (organization trail, CloudWatch alarms) |
| **Region** | us-east-1 |
| **Detection source** | CloudWatch metric filter and alarm on the organization trail's log group |
| **Alarm name** | Signed in to root |
| **Severity if real** | High (my assessment: unexpected root use should be treated as a possible compromise) |
| **Severity in this test** | Informational (planned activity) |
| **Impact** | None |
| **Status** | Detected and alerted. No containment needed because the activity was mine |
| **Alarm fired at** | 08:24:46 UTC |

---

## Timeline (UTC)

| Time | Event | Source |
|---|---|---|
| `[FILL IN]` | Root console sign-in | CloudTrail |
| 08:19:00 | Alarm datapoint counts **5** matching root events | CloudWatch alarm email |
| 08:24:46 | Alarm changes from OK to ALARM | CloudWatch alarm email |
| ~08:24 | Alert email received | SNS |

The delay between the sign-in and the alert is made up of CloudTrail delivery to CloudWatch Logs plus the alarm's 5-minute evaluation period.

---

## Detection

The organization trail streams API activity to a CloudWatch Logs group in the management account. A metric filter matches any activity by the root identity, and an alarm notifies me when it sees at least one match in 5 minutes.

```
{ $.userIdentity.type = "Root" && $.userIdentity.invokedBy NOT EXISTS && $.eventType != "AwsServiceEvent" }
```

The email reported a datapoint value of 5.0 against a threshold of 1.0. Because the log group receives events from every account in the organization, the same alarm would also catch root activity in the member accounts.

---

## Investigation

I checked the alert against the raw audit trail in Athena:

```sql
SELECT eventtime, eventname, eventsource, sourceipaddress,
       json_extract_scalar(additionaleventdata, '$.MFAUsed') AS mfa_used
FROM security_logs.cloudtrail_logs
WHERE useridentity.type = 'Root'
  AND eventtime BETWEEN '2026-12-02T08:10:00Z' AND '2026-12-02T08:30:00Z'
  AND "timestamp" >= '2026/12/02'
ORDER BY eventtime;
```

| Question | Answer |
|---|---|
| Who was it? | The root user of the management account |
| When did the sign-in happen? | `[FILL IN]` |
| What source location? | Operator's own location (IP redacted) |
| Was MFA used? | `[FILL IN: MFAUsed value]` |
| What did root do? | `[FILL IN: the 5 event names, e.g. ConsoleLogin plus follow-up calls]` |

**Why 5 alerts from one sign-in:** the filter matches any root-attributed event, not only the login. A console session usually produces a sign-in event plus follow-up API calls, which the query above confirms.

---

## Assessment

The activity was expected, because I did it myself, so no escalation was needed. If this had been unexpected, I would have treated it as a likely compromise:

1. Confirm with the account owner whether the sign-in was authorised.
2. Review every root event in the window and anything changed in IAM, the organization, or billing.
3. Reset the root password and MFA device, and check for any access keys on the root user.
4. Look at GuardDuty and CloudTrail for follow-on activity from the same source.
5. Document, and tighten the controls that allowed it.

---

## MITRE ATT&CK mapping

This is my own assessment, not a mapping published by AWS.

| Tactic | Technique | Reasoning |
|---|---|---|
| Initial Access, Persistence, Privilege Escalation | T1078 Valid Accounts (Cloud Accounts) | Use of the most privileged account in the environment |

---

## Gaps and recommendations

| Priority | Gap | Action |
|---|---|---|
| High | Detection only. Nothing prevents root use in member accounts | Add an SCP that denies actions by the root principal in member accounts, and evaluate AWS's centralised root access management for them |
| High | Root account hardening not tied to the alarm | Keep MFA on the root user, with no access keys, and use root only for the few tasks that require it |
| Medium | The filter matches every root event, so one session raises several counts | Keep it for safety, but add context to the alert, such as the event name and source IP |
| Medium | Email-only notification and no runbook | Route alerts to a ticketing or chat channel and link a written response runbook |
| Low | Alert latency of several minutes | Acceptable for this event, but an EventBridge rule on the sign-in event would be faster |

---

## Lessons learned

- A metric filter is simple to build but only as good as its pattern. This one is deliberately broad, which suits root activity, where any use is worth a look.
- Alert counts don't equal incidents. One sign-in produced five datapoints, so I read the raw events before deciding what happened.
- An organization trail gives one alarm coverage across every account, but the alarm itself lives in a single account, so protecting that account matters.
- Detection tells you something happened. Preventing it, with an SCP and MFA, is the stronger control.

---

## Evidence

- CloudWatch alarm notification email (state change to ALARM)
- The alarm and metric filter configuration
- Athena results listing the root events in the window

*Account IDs and IP addresses are redacted in all screenshots.*
