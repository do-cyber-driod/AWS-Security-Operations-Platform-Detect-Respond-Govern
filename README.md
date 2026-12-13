# AWS Cloud Security Platform

![Terraform checks](https://github.com/do-cyber-driod/AWS-Security-Operations-Platform-Detect-Respond-Govern/actions/workflows/terraform-ci.yml/badge.svg)

**Multi-account logging, detection, automated response, and investigation on AWS**

A hands-on project that builds the security foundation of a real AWS environment: a centralised log archive attackers cannot reach, alarms and threat detection across every account, an automated response that fixes a risky change in seconds, and SQL-based investigation of everything that happened.

| | |
|---|---|
| **Focus** | Cloud security engineering, detection, and incident response |
| **Built with** | AWS Organizations, CloudTrail, KMS, S3, CloudWatch, SNS, GuardDuty, EventBridge, Lambda, AWS Config, Athena, Terraform, GitHub Actions, Checkov |
| **Status** | Logging, detection, automated response, preventive guardrails, identity controls, and infrastructure as code with CI scanning complete. Remote state and further hardening next |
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
| Detection alarms tested live | 3 (root sign-in, unauthorized API calls, IAM changes), evidence in the screenshots below |
| Incident report written (S3 exposure test) | [Read it](docs/incident-report-s3-block-public-access.md) |
| Incident report written (Unauthorized api calls) | [Read it](docs/incident-report-unauthorized-api-calls.md) |
| Incident report written (Root sign in) | [Read it](docs/incident-report-root-sign-in.md) |
| Preventive controls | Three SCPs enforced and tested: Block Public Access (with the remediation role exempted and verified), protected logging, and region restriction |
| Identity controls tested | External access analysis, a permission boundary, and an MFA-protected role, each with before and after evidence |
| Infrastructure as code | Four modules (logging, detection, response, guardrail) managed in Terraform. After importing the live resources, `terraform plan` showed no differences from the deployed environment |
| Static analysis in CI | Checkov: 82 passed and 21 failed on the first scan, then 90 passed and 0 failed, with 8 findings fixed and 13 suppressed with a written reason. The scan now fails the build |

---

## What this project demonstrates

| Capability | How it is shown here |
|---|---|
| **Cloud governance** | Multi-account AWS Organization with separate security and workload accounts, plus a CIS-aligned AWS Config baseline |
| **Secure logging** | Organization-wide CloudTrail delivering to a separate, locked-down log account, encrypted with a customer-managed KMS key |
| **Threat detection** | GuardDuty enabled across the organization, with the security account as delegated administrator |
| **Detection engineering** | CloudWatch metric filters and alarms for root usage, unauthorized API calls, and IAM changes, tested live |
| **Automated response** | EventBridge rule and Lambda function that restore S3 Block Public Access and email the outcome |
| **Preventive guardrails** | Service control policies that protect logging, restrict regions, and stop changes to S3 Block Public Access (with an exemption for the remediation role), each tested |
| **Identity security** | IAM Access Analyzer, a permission boundary, and an MFA-protected cross-account role, each tested with evidence |
| **Investigation** | Athena SQL over the central audit trail, using partition projection |
| **Incident documentation** | Three written incident reports with timelines, root causes, ATT&CK mapping, and recommendations |
| **Infrastructure as code and CI** | The platform is rebuilt as Terraform and scanned on every push with `terraform validate` and Checkov, with no cloud credentials in the pipeline |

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
| **SCP protects Block Public Access and exempts only the remediation role** | Stops the risky change before it happens, while keeping the backstop automation working |
| **Access Analyzer administered from the security account** | One place to review external access across every account |
| **Exposure fixed by scoping to the organization, not by deleting the resource** | Shows the least-privilege fix, and the finding resolves because access stays inside the zone of trust |
| **Permission boundary on a role, alongside SCPs** | A boundary caps one role or user, while an SCP caps a whole account. Effective permissions are the intersection |
| **MFA condition on the role's trust policy, naming one user** | Stolen access keys alone cannot assume the role, and trust is narrower than the whole account |
| **Role-assumption queries exclude AWS service principals** | Service-linked role activity buries the human assumptions an investigation needs |
| **Athena partition projection** | No partition maintenance and low query cost |
| **Existing resources imported into Terraform, not recreated** | Adopting the live trail, key, and bucket avoided a gap in the audit log, and a clean plan afterwards proved the code matched reality |
| **CI runs static checks only, with no AWS credentials** | A pipeline that cannot deploy cannot be hijacked to deploy |
| **Every suppressed Checkov finding carries a written reason** | It separates deliberate design choices from known gaps, and keeps the scan enforceable |
| **Alarms trigger at one event** | The console-built alarms used "greater than" one and would have missed a single event |

---

## What I built

### 1. Governance baseline

- AWS Organization with three accounts across two OUs.
- AWS Config with the managed **CIS Critical Security Controls v8 (IG3)** conformance pack deployed to the workload account.

![Organization structure](docs/images/01-org-structure.png)
![Config conformance pack](docs/images/03-config-conformance-pack.png)

### 2. Centralised, tamper-resistant logging

- A single multi-region **organization trail** captures API activity from every account, with log file validation enabled.
- Logs land in a bucket in the dedicated security account, with Block Public Access, versioning, lifecycle rules, and a policy that allows only CloudTrail to write.
- Objects are encrypted with a **customer-managed KMS key**. The key policy was written by hand for cross-account use.

![Log archive in S3](docs/images/04-log-archive-s3.png)

### 3. Alarms

CloudTrail also streams to CloudWatch Logs. Metric filters drive alarms that email me through SNS. Both alarms below were triggered by real tests and fired as expected.

| Alarm | Test | Result |
|---|---|---|
| Root account sign-in | Signed in as root | Alarm fired, email received |
| Unauthorized API usage | Deliberate access-denied calls | Alarm fired, email received |

![Root alarm](docs/images/05-root-alarm-email.png)
![Unauthorized API alarm](docs/images/06-unauthorized-api-alarm-email.png)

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

Full write-up: **[Incident report](docs/incident-report-s3-block-public-access.md)** (timeline, investigation, root cause, ATT&CK mapping, recommendations).

![GuardDuty finding](docs/images/08-guardduty-finding.png)
![EventBridge rule](docs/images/09-eventbridge-rule.png)
![Remediation email](docs/images/10-remediation-email.png)

### 5. Preventive guardrail

The incident report's top recommendation was to stop the risky change instead of only reacting to it. I added a **service control policy** to the Workloads OU that denies changes to S3 Block Public Access, with an exemption only for the remediation Lambda's role.

| Test | Result |
|---|---|
| Change Block Public Access as an admin role in the workload account | Denied by the SCP (`AccessDenied`) |
| Look for the same call in the audit trail | Recorded in CloudTrail and found with Athena |
| Run the remediation Lambda after the SCP was attached | Still succeeds, so the exemption works |

Prevention and response now cover each other. The SCP stops the change for people, and the automation stays in place as a backstop if the guardrail is ever bypassed.

![SCP denial in the console](docs/images/02-scp-denial.png)
![SCP denial in the audit trail](docs/images/11-athena-scp-denial.png)
![Remediation Lambda still works](docs/images/12-lambda-exemption-test.png)

### 6. Investigation

An Athena table over the organization trail lets me answer questions such as:

- Which calls were denied, by whom, and from where?
- When was the root user active?
- Which console logins came from which IPs, and did they use MFA?
- What changed in IAM, and who or what changed S3 Block Public Access?

The Athena results below separate the human actions from the automation by actor, which let me rebuild the exact timeline of the test.

![Athena timeline](docs/images/07-athena-query.png)

### 7. Identity security

IAM misconfiguration is behind many cloud breaches, so I built and tested a control for each common failure.

**External access analysis.** IAM Access Analyzer runs across the organization from the security account and flags resources shared outside it.

| Step | Result |
|---|---|
| Created a deliberately public test queue in the workload account | Finding raised: queue open to all principals with write access |
| Triaged the finding | Unintended, with no business reason. Risk is message injection and abuse of anything consuming the queue |
| Fixed it by scoping the queue policy to my organization with `aws:PrincipalOrgID` | The same finding moved from Active to Resolved |

A role trusting an AWS-owned account, which I expected to be flagged too, produced no finding. I did not rely on that test and treat it as a limitation.

![Access Analyzer finding, active](docs/images/13-access-analyzer-active.png)
![Access Analyzer finding, resolved](docs/images/14-access-analyzer-resolved.png)

**Permission boundary.** I attached AdministratorAccess to a test role, then capped it with a boundary allowing only S3 listing and reading. Creating a bucket was denied even though the role had admin. CloudTrail recorded 13 denials in the session, including the console's own background calls, which shows that a boundary caps everything a role does, not just the action under test.

![Boundary denial](docs/images/15-boundary-denial.png)
![Boundary denials in the audit trail](docs/images/16-athena-boundary.png)

**MFA-protected role.** A read-only audit role in the workload account trusts one specific user and requires MFA. The same command from the CLI was denied without MFA and succeeded with it, and CloudTrail records the MFA-authenticated assumption.

![Assume role denied without MFA](docs/images/17-mfa-denied.png)
![Assume role allowed with MFA](docs/images/18-mfa-allowed.png)
![Role assumptions in the audit trail](docs/images/19-athena-assume-role.png)

**IAM-change detection and investigation.** A CloudWatch alarm on IAM policy and role changes fired during testing, and I saved Athena queries for IAM changes and role assumptions.

![IAM change alarm](docs/images/20-iam-change-alarm-email.png)
![IAM changes in the audit trail](docs/images/21-athena-iam-changes.png)

**A finding from my own logs.** The role I use to enter the member accounts shows no MFA on its assumptions, while the audit role requires it. The broadest access path is the weakest one. The fix is to add an MFA condition to its trust policy or replace the path with IAM Identity Center. I have not changed it yet, because a mistake there could lock me out of every member account.

> Account IDs, IP addresses, and location details are redacted in all screenshots.

### 8. Infrastructure as code and CI

The platform was first built by hand in the console. I then rebuilt it as Terraform so it can be reviewed, versioned, and reproduced.

| Module | Manages | Account |
|---|---|---|
| Logging | Log bucket and policy, KMS key, organization trail, CloudWatch delivery role and log group | security-logging and management |
| Detection | SNS topic, four metric filters, four alarms | management |
| Response | EventBridge rule, Lambda function and its roles, SNS topic | workload |
| Guardrail | Four service control policies and their attachments. Three are enforced and tested, and one is created but not yet attached | management |

**Imported, not recreated.** Each existing resource was adopted with an `import` block. I then read `terraform plan` line by line until it showed no differences from the live environment, so log delivery never stopped. The hand-written bucket and key policies matched the deployed ones exactly.

**What the review found.** Comparing the console build with the code surfaced problems that the code now fixes:
- All four alarms used "greater than" one, so a single event would not have alerted. A one-event IAM change then fired the corrected alarm.
- The unauthorized-API alarm had its notifications switched off.
- Metric names and namespaces were inconsistent between alarms.

**Guardrails proven by test.** Two more SCPs are attached to the Security and Workload OUs. Stopping CloudTrail logging from the workload account and calling an unapproved region were both denied with an explicit-deny error naming the policy.

![Protect-logging SCP denial](docs/images/24-scp-protect-logging-denial.png)
![Region restriction SCP denial](docs/images/25-scp-region-denial.png)

**CI on every push.** A GitHub Actions workflow runs `terraform fmt`, `terraform validate`, and a Checkov scan. It holds no AWS credentials and cannot deploy.

| Checkov result | Passed | Failed | Skipped |
|---|---|---|---|
| First scan | 82 | 21 | 0 |
| After fixing 8 findings | 90 | 13 | 0 |
| After documenting the rest | 90 | 0 | 13 |

Of the 21 findings, I fixed 8 (key rotation, log retention on both log groups, default bucket encryption, multipart-upload cleanup, and response-topic encryption), suppressed 7 as deliberate design choices, and accepted 6 as known gaps. Every suppression carries a written reason in the code.

![Checkov failing the build before suppressions](docs/images/27-checkov-enforcing.png)
![CI passing](docs/images/28-ci-green-enforced.png)

**Known gaps** (suppressed, with reasons in the code):
- No server access logging on the log bucket
- No cross-region replication of the log bucket
- Both CloudWatch log groups use default encryption instead of a customer-managed key
- The detection topic is not encrypted, because CloudWatch alarms need a customer-managed key with a matching policy to publish to an encrypted topic
- The remediation Lambda has no dead-letter queue

> Account IDs, organization IDs, and IP addresses are redacted in all screenshots.

---

## Lessons learned

| Problem | Root cause | Fix |
|---|---|---|
| KMS key policy rejected by the editor | `DescribeKey` was combined with an encryption-context condition that does not apply to it | Split into two statements, following AWS's pattern |
| Trail creation failed with "insufficient permissions" | The console had silently chosen a KMS key from the wrong account | Entered the cross-account key by full ARN |
| `validate-logs` returned `AccessDenied` | The management account cannot read the log bucket, which is the intended separation of duties | Plan to run validation from a role in the log account |
| CloudShell unavailable in new accounts | New-account verification delay | Used the local AWS CLI with an assume-role profile |
| Console reported "bucket settings were not applied" after creating a bucket | The console makes a separate Block Public Access call after creating a bucket, and the SCP denies it | Expected side effect. AWS enables Block Public Access on new buckets by default, and infrastructure-as-code deployment roles will need an exemption |
| Role creation failed with "invalid principal" | IAM checks that the account in a trust policy exists, and I had used a documentation placeholder ID | Used a real account ID outside the organization |
| Access Analyzer finding stayed Active after I fixed the queue | I had added a second policy statement, so the original public statement still applied | Replaced the policy so only the organization-scoped statement remained, and the finding resolved |
| Access Analyzer seemed not to be scanning | The full scan runs roughly daily, while policy changes are picked up separately | Judged progress by finding status, not the "last scan" time |
| Role-assumption query returned 18,294 rows with blank actors | Most `AssumeRole` events are AWS services using service-linked roles | Excluded service principals, leaving 61 rows of human and role activity |
| Permission boundary test produced 13 denials, not one | The console makes background calls that the boundary also blocked | Expected behaviour. A boundary on a console role must allow console housekeeping |
| CI `validate` failed on the first run | The Lambda source path pointed at a folder on my laptop, which a clean GitHub runner does not have | Replaced it with a path relative to the Terraform root. CI caught what local testing hid |
| Terraform import of the trail failed with "could not parse import ID" | The provider expects the trail's full ARN, not its name | Built the ARN from variables inside the import block |
| Console-built alarms would have missed a single event | They used "greater than" one instead of "greater than or equal to" | Fixed in code, then proved with a one-event IAM change that fired the alarm |
| A fresh clone could not plan | State and variable files are ignored by git, so they were not in the clone | Copied the local-only files across and confirmed the plan showed no changes |
| Encrypting the detection SNS topic would have silenced the alarms | CloudWatch alarms cannot publish to a topic encrypted with the AWS managed key | Suppressed the Checkov finding with a written reason instead of applying the recommendation |

**What the incident test taught me:**
- Most of the response time is GuardDuty's detection delay, not the automation. Triggering directly from the CloudTrail event would be faster.
- A Low severity rating does not mean low importance. Matching on finding type caught what a severity filter would have missed.
- Remediation without an exception mechanism can break legitimate resources, so production use would need a tag-based exemption.

---

## In progress and next

| Item | Status |
|---|---|
| Break-glass role for the Block Public Access SCP | Next |
| Faster response path triggered directly by the CloudTrail event | Next |
| Security Hub with CIS and AWS best-practice standards | Next |
| Log integrity validation with `validate-logs` | Pending digest file delivery |
| VPC Flow Logs | Pending new-account restrictions |
| Require MFA on the member-account admin role, or replace that access path with IAM Identity Center | Next |
| Fire-test the console sign-in without MFA alarm (configured, not yet triggered) | Next |
| Unused access analysis for least-privilege review | Planned |
| Remote Terraform state in S3 with locking (state is local today) | Next |
| Close the known gaps: access logging on the log bucket and customer-managed keys for the log groups and detection topic | Planned |

---

## Repository layout

| Folder | Contents |
|---|---|
| [`terraform/`](terraform/) | Modules for logging, detection, response, and guardrail, plus import blocks and an example variables file |
| [`lambda/`](lambda/) | The remediation function and a test event |
| [`policies/`](policies/) | Sanitised copies of the SCPs, bucket and key policies, and trust policies |
| [`athena/`](athena/) | Table definition and investigation queries |
| [`detections/`](detections/) | CloudWatch metric filter patterns |
| [`docs/`](docs/) | Incident reports and screenshots |
| [`.github/workflows/`](.github/workflows/) | The CI workflow |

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
