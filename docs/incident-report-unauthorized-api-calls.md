# Incident Report: Unauthorized API Calls Alarm

**Detection exercise on an AWS multi-account platform**

> **Note:** This was a controlled test in my own lab environment. I made access-denied API calls on purpose to prove the detection pipeline works. It is written as an incident report to practise the format and to show how I triage and document an alert. Fields marked `[FILL IN]` come from my CloudTrail evidence.

---

## Summary

| | |
|---|---|
| **Date** | 2 December 2026 |
| **Environment** | Management account of an AWS Organization (organization trail, CloudWatch alarms) |
| **Region** | us-east-1 |
| **Detection source** | CloudWatch metric filter and alarm on the organization trail's log group |
| **Severity if real** | Medium (my assessment: repeated denied calls can indicate probing or a misconfigured identity) |
| **Severity in this test** | Informational (planned activity) |
| **Impact** | None. Every call was denied |
| **Status** | Detected and alerted. No containment needed because the activity was mine |
| **Alarm fired at** | 08:45:26 UTC |

---

## Timeline (UTC)

| Time | Event | Source |
|---|---|---|
| `[FILL IN]` | Access-denied API calls made | CloudTrail |
| 08:40:00 | Alarm datapoint counts **3** matching events | CloudWatch alarm email |
| 08:45:26 | Alarm changes from INSUFFICIENT_DATA to ALARM | CloudWatch alarm email |
| ~08:45 | Alert email received | SNS |

The alarm moved from `INSUFFICIENT_DATA` rather than `OK` because it was newly created and had no earlier datapoints.

---

## Detection

The organization trail streams API activity to a CloudWatch Logs group in the management account. A metric filter counts events whose error code shows the caller was not authorised, and an alarm notifies me when it sees at least one in 5 minutes. Because the trail covers every account, one alarm covers the whole organization.

```
{ ($.errorCode = "*UnauthorizedOperation") || ($.errorCode = "AccessDenied*") }
```

The email reported a datapoint value of 3.0 against a threshold of 1.0.

---

## Investigation

I checked the alert against the raw audit trail in Athena:

```sql
SELECT eventtime, useridentity.arn AS actor, eventsource, eventname,
       errorcode, errormessage, sourceipaddress
FROM security_logs.cloudtrail_logs
WHERE (errorcode LIKE '%UnauthorizedOperation' OR errorcode LIKE 'AccessDenied%')
  AND eventtime BETWEEN '2026-12-02T08:30:00Z' AND '2026-12-02T08:50:00Z'
  AND "timestamp" >= '2026/12/02'
ORDER BY eventtime;
```

These are the questions I ask when triaging this alert, and what the trail showed:

| Question | Why it matters | Answer |
|---|---|---|
| Who made the calls? | One identity or many | `[FILL IN: actor]` |
| What was denied? | Which services and actions | `[FILL IN: eventsource and eventname values]` |
| Same call repeated, or many different calls? | Repeated points to a misconfiguration. Many different calls suggest probing | `[FILL IN]` |
| From where? | Expected location or unknown source | Operator's own location (IP redacted) |
| Did anything succeed afterwards? | Probing followed by success is the dangerous pattern | `[FILL IN: confirm no successful follow-up]` |

---

## Assessment

The activity was expected, because I caused it, and every call was denied, so nothing changed. If it had been unexpected, I would have:

1. Identified the caller and whether it was a person, a role, or a service.
2. Checked whether the pattern looked like discovery (many services and actions) or a broken permission (one call repeated).
3. Searched for successful calls from the same identity or source in the same period.
4. Contained the identity if it looked compromised, by disabling keys or revoking sessions.
5. Fixed the permission or the process that caused the denials.

---

## MITRE ATT&CK mapping

This is my own assessment, not a mapping published by AWS. The pattern matches discovery behaviour if the denied calls were malicious.

| Tactic | Technique | Reasoning |
|---|---|---|
| Discovery | T1580 Cloud Infrastructure Discovery, T1526 Cloud Service Discovery | Probing for what an identity can see or do often produces bursts of access-denied errors |
| Initial Access, Persistence | T1078 Valid Accounts (Cloud Accounts) | The calls would come from a credential someone is misusing |

---

## Gaps and recommendations

| Priority | Gap | Action |
|---|---|---|
| High | The alert does not say who made the calls or what was denied, so every alert needs a manual lookup | Add context to the notification, such as actor, event name, and source IP, with a small Lambda or by linking a saved Athena query |
| High | The pattern matches every denied call, including harmless ones such as expired sessions | Tune it by excluding known service roles and raising the threshold, so alerts mean something |
| Medium | Alarm treats missing data as a separate state, so it does not return to `OK` on its own | Set missing data to "not breaching" |
| Medium | No correlation with other signals | Cross-check against GuardDuty findings for the same identity or source |
| Low | The alarm name contains a typo, and CloudWatch alarms cannot be renamed | Recreate it with the correct name |

---

## Lessons learned

- An alarm that fires on any error is a good test and a poor production alert. Alert fatigue is the cost of a broad filter.
- Context matters more than the count. A number with no actor or action in the message just sends me to the logs.
- Central logging made the investigation quick. One query in the security account found the denied calls across the organization.
- Pairing detection with prevention, such as SCPs, means attempts are blocked and also visible.

---

## Evidence

- CloudWatch alarm notification email (state change to ALARM)
- The alarm and metric filter configuration
- Athena results listing the denied calls in the window

*Account IDs and IP addresses are redacted in all screenshots.*
