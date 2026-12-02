# AWS Cloud Security Platform

**Multi-account logging, detection, automated response, and investigation on AWS**

A hands-on project that builds the security foundation of a real AWS environment: a centralised log archive attackers cannot reach, alarms and threat detection across every account, an automated response that fixes a risky change in seconds, and SQL-based investigation of everything that happened.

| | |
|---|---|
| **Focus** | Cloud security engineering, detection, and incident response |
| **Built with** | AWS Organizations, CloudTrail, KMS, S3, CloudWatch, SNS, GuardDuty, EventBridge, Lambda, AWS Config, Athena |
| **Status** | Logging, detection, and automated response complete. Preventive guardrails and Terraform next |
| **Author** | David Oluyomi, SOC analyst moving into cloud security engineering |
| **Certifications** | CompTIA Security+, AWS Certified Solutions Architect – Associate |

---

## Results at a glance

| Measure | Result |
|---|---|
| Accounts monitored from one place | 3 (management, security-logging, workload) |
| Time from risky change to detection (GuardDuty) | 6 min 35 sec |
| Time from finding to automated fix | **10 sec** |
| Human actions needed to remediate | 0 |
| Detection alarms tested live | 2 (root sign-in, unauthorized API calls), evidence in the alarm screenshots below |
| Incident report written (Root Sign in) | [Read it](Files/incident-report-root-sign-in.md) |
| Incident report written (Unauthorized API call) | [Read it](Files/incident-report-unauthorized-api-calls.md) |


---

## What this project demonstrates

| Capability | How it is shown here |
|---|---|
| **Cloud governance** | Multi-account AWS Organization with separate security and workload accounts, plus a CIS-aligned AWS Config baseline |
| **Secure logging** | Organization-wide CloudTrail delivering to a separate, locked-down log account, encrypted with a customer-managed KMS key |
| **Threat detection** | GuardDuty enabled across the organization, with the security account as delegated administrator |
| **Detection engineering** | CloudWatch metric filters and alarms for root usage and unauthorized API calls, tested live |
| **Automated response** | EventBridge rule and Lambda function that restore S3 Block Public Access and email the outcome |
| **Investigation** | Athena SQL over the central audit trail, using partition projection |
| **Incident documentation** | A written incident report with timeline, root cause, ATT&CK mapping, and recommendations |

---

## Architecture

```mermaid
flowchart LR
  subgraph ORG["AWS Organization"]
    M["Management account<br/>Organization trail + alarms"]
    subgraph SEC["Security OU"]
      S["security-logging account<br/>S3 log archive, KMS key, Athena"]
      GD["GuardDuty<br/>delegated administrator"]
    end
    subgraph WL["Workloads OU"]
      W["workload account<br/>Config conformance pack"]
      EB["EventBridge rule"]
      L["Lambda remediation"]
    end
  end
  W -.->|"API activity captured by org trail"| M
  M -->|"organization trail, SSE-KMS"| S
  M --> CW["CloudWatch Logs<br/>metric filters and alarms"]
  CW --> SNS["SNS email alerts"]
  S --> ATH["Athena queries"]
  W -.->|"member findings"| GD
  W -->|"finding event"| EB
  EB --> L
  L --> SNS2["SNS remediation email"]
```

| Account | Role |
|---|---|
| **Management** | Owns the organization and the trail. No workloads run here. |
| **security-logging** | Central log archive and GuardDuty administrator. Holds the bucket, the KMS key, and Athena. |
| **workload** | Sandbox for resources, compliance scanning, and the automated response. |

---

## Design decisions

| Decision | Why |
|---|---|
| **Separate log-archive account** | An attacker or admin in a workload account cannot alter the audit trail of their own activity |
| **Workloads kept out of the management account** | Keeps the most privileged account minimal |
| **Customer-managed KMS key instead of default encryption** | Reading logs requires key permission as well as S3 access, giving separation of duties |
| **Bucket policy denying non-TLS access** | Prevents log data from being read or written over insecure transport |
| **GuardDuty administered from the security account** | One place to see findings from every account, without logging in to each |
| **Remediation rule matches the finding type, not severity** | This finding is rated Low, so a severity filter would have missed it |
| **Lambda role limited to specific bucket names and one SNS topic** | Least privilege applies to automation too |
| **Automation acts under its own role** | The audit trail separates human actions from automated ones |
| **Athena partition projection** | No partition maintenance and low query cost |

---

## What I built

### 1. Governance baseline

- AWS Organization with three accounts across two OUs.
- AWS Config with the managed **CIS Critical Security Controls v8 (IG3)** conformance pack deployed to the workload account.

![Organization structure](Files/images/01-org-structure.png)
![Config conformance pack](Files/images/03-config-conformance-pack.png)

### 2. Centralised, tamper-resistant logging

- A single multi-region **organization trail** captures API activity from every account, with log file validation enabled.
- Logs land in a bucket in the dedicated security account, with Block Public Access, versioning, lifecycle rules, and a policy that allows only CloudTrail to write.
- Objects are encrypted with a **customer-managed KMS key**. The key policy was written by hand for cross-account use.

![Log archive in S3](Files/images/04-log-archive-s3.png)

### 3. Alarms

CloudTrail also streams to CloudWatch Logs. Metric filters drive alarms that email me through SNS. Both alarms below were triggered by real tests and fired as expected.

| Alarm | Test | Result |
|---|---|---|
| Root account sign-in | Signed in as root | Alarm fired, email received |
| Unauthorized API usage | Deliberate access-denied calls | Alarm fired, email received |

![Root alarm](Files/images/05-root-alarm-email.png)
![Unauthorized API alarm](Files/images/06-unauthorized-api-alarm-email.png)

### 4. Threat detection and automated response

GuardDuty runs across the organization, with the security account as delegated administrator, so findings from member accounts appear in one console.

I tested the full chain with a controlled change: disabling S3 Block Public Access on an empty test bucket.

| Step | What happened |
|---|---|
| **Detect** | GuardDuty raised `Policy:S3/BucketBlockPublicAccessDisabled` and showed it in the security account |
| **Route** | An EventBridge rule matched the finding type and invoked a Lambda function |
| **Respond** | The Lambda restored all four Block Public Access settings and emailed the result |
| **Verify** | CloudTrail recorded the fix under the Lambda's own role, separate from my actions |

The function was first tested with a synthetic event, then with a real finding, so I could separate "the code works" from "the whole pipeline works".

Full write-up: **[Incident report](Files/incident-report-s3-block-public-access.md)** (timeline, investigation, root cause, ATT&CK mapping, recommendations).

![GuardDuty finding](Files/images/08-guardduty-finding.png)
![EventBridge rule](Files/images/09-eventbridge-rule .png)
![Remediation email](Files/images/10-remediation-email .png)

### 5. Investigation

An Athena table over the organization trail lets me answer questions such as:

- Which calls were denied, by whom, and from where?
- When was the root user active?
- Which console logins came from which IPs, and did they use MFA?
- What changed in IAM, and who or what changed S3 Block Public Access?

The Athena results below separate the human actions from the automation by actor, which let me rebuild the exact timeline of the test.

![Athena timeline](Files/images/07-athena-query.png)

> Account IDs, IP addresses, and location details are redacted in all screenshots.

---

## Lessons learned

| Problem | Root cause | Fix |
|---|---|---|
| KMS key policy rejected by the editor | `DescribeKey` was combined with an encryption-context condition that does not apply to it | Split into two statements, following AWS's pattern |
| Trail creation failed with "insufficient permissions" | The console had silently chosen a KMS key from the wrong account | Entered the cross-account key by full ARN |
| `validate-logs` returned `AccessDenied` | The management account cannot read the log bucket, which is the intended separation of duties | Plan to run validation from a role in the log account |
| CloudShell unavailable in new accounts | New-account verification delay | Used the local AWS CLI with an assume-role profile |

**What the incident test taught me:**
- Most of the response time is GuardDuty's detection delay, not the automation. Triggering directly from the CloudTrail event would be faster.
- A Low severity rating does not mean low importance. Matching on finding type caught what a severity filter would have missed.
- Remediation without an exception mechanism can break legitimate resources, so production use would need a tag-based exemption.

---

## In progress and next

| Item | Status |
|---|---|
| Preventive SCP blocking changes to S3 Block Public Access (top recommendation from the incident report) | Next |
| Faster response path triggered directly by the CloudTrail event | Next |
| Security Hub with CIS and AWS best-practice standards | Next |
| Log integrity validation with `validate-logs` | Pending digest file delivery |
| VPC Flow Logs | Pending new-account restrictions |
| Least-privilege IAM design, permission boundaries, and Access Analyzer | Planned |
| Full deployment as Terraform with Checkov scanning in CI | Planned |

---

## Related projects

| Project | Focus |
|---|---|
| [SOC Home Lab](https://github.com/do-cyber-driod/soc-home-lab) | Splunk brute-force detection and dashboards |
| [Suricata IDS Lab](https://github.com/do-cyber-driod/suricata-ids-lab) | Custom network intrusion detection rules |
| [Vulnerability Assessment](https://github.com/do-cyber-driod/metasploitable2-vulnerability-assessment) | Nessus scan and NIST-mapped remediation report |
| [Cybersecurity Portfolio](https://github.com/do-cyber-driod/cybersecurity-portfolio) | All projects in one place |

---

## Contact

**David Oluyomi** · [LinkedIn](https://linkedin.com/in/david-oluyomi-178562135) · [GitHub](https://github.com/do-cyber-driod)

Open to remote SOC Analyst and cloud security roles, with a path toward cloud security engineering.
