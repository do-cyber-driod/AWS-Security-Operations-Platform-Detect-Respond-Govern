# AWS-Security-Operations-Platform-Detect-Respond-Governance

**Multi-account governance, tamper-resistant logging, and detection on AWS**

A hands-on project that builds the security foundation of a real AWS environment: guardrails that prevent risky actions, a centralised log archive attackers cannot reach, alarms that detect suspicious activity, and SQL-based investigation of everything that happened.

| | |
|---|---|
| **Focus** | Cloud security engineering, detection, and governance |
| **Built with** | AWS Organizations, SCPs, CloudTrail, KMS, S3, CloudWatch, SNS, AWS Config, Athena |
| **Status** | Foundation complete. Detection and response automation in progress |
| **Author** | David Oluyomi, SOC analyst moving into cloud security engineering |
| **Certifications** | CompTIA Security+, AWS Certified Solutions Architect – Associate |

---

## What this project demonstrates

| Capability | How it is shown here |
|---|---|
| **Cloud governance** | Multi-account AWS Organization with service control policies (SCPs) as guardrails |
| **Secure logging** | Organization-wide CloudTrail delivering to a separate, locked-down log account, encrypted with a customer-managed KMS key |
| **Detection engineering** | CloudWatch metric filters and alarms for root usage and unauthorized API calls, tested live |
| **Investigation** | Athena SQL over the central audit trail, using partition projection |
| **Compliance baseline** | AWS Config conformance pack aligned to CIS Controls |
| **Troubleshooting** | Documented cross-account permission failures, root causes, and fixes |

---

## Architecture

```mermaid
flowchart LR
  subgraph ORG["AWS Organization"]
    M["Management account<br/>Organization trail + alarms"]
    subgraph SEC["Security OU"]
      S["security-logging account<br/>S3 log archive, KMS key, Athena"]
    end
    subgraph WL["Workloads OU"]
      W["workload account<br/>Config conformance pack"]
    end
  end
  W -.->|"API activity captured by org trail"| M
  M -->|"organization trail, SSE-KMS"| S
  M --> CW["CloudWatch Logs<br/>metric filters and alarms"]
  CW --> SNS["SNS email alerts"]
  S --> ATH["Athena queries"]
```

| Account | Role |
|---|---|
| **Management** | Owns the organization and the trail. No workloads run here. |
| **security-logging** | Central log archive. Holds the bucket, the KMS key, and Athena. |
| **workload** | Sandbox for resources and compliance scanning. |

---

## Design decisions

| Decision | Why |
|---|---|
| **Separate log-archive account** | An attacker or admin in a workload account cannot alter the audit trail of their own activity |
| **Workloads kept out of the management account** | SCPs do not apply to the management account, so it should hold as little as possible |
| **SCPs attached to OUs, not the root** | A policy mistake cannot lock out the management account |
| **Customer-managed KMS key instead of default encryption** | Reading logs requires key permission as well as S3 access, giving separation of duties |
| **Bucket policy denying non-TLS access** | Prevents log data from being read or written over insecure transport |
| **Region-restriction SCP** | Shrinks the attack surface and the places activity has to be monitored |
| **Athena partition projection** | No partition maintenance and low query cost |

---

## What I built

### 1. Governance

- AWS Organization with three accounts across two OUs.
- Two service control policies: one protecting CloudTrail, Config, and organization membership from tampering, and one restricting activity to approved regions.
- AWS Config with the managed **CIS Critical Security Controls v8 (IG3)** conformance pack deployed to the workload account.

![Organization structure](docs/images/01-org-structure.png)
![Config conformance pack](docs/images/03-config-conformance-pack.png)

### 2. Centralised, tamper-resistant logging

- A single multi-region **organization trail** captures API activity from every account, with log file validation enabled.
- Logs land in a bucket in the dedicated security account, with Block Public Access, versioning, lifecycle rules, and a policy that allows only CloudTrail to write.
- Objects are encrypted with a **customer-managed KMS key**. The key policy was written by hand for cross-account use.

![Log archive in S3](docs/images/04-log-archive-s3.png)

### 3. Detection

CloudTrail also streams to CloudWatch Logs. Metric filters drive alarms that email me through SNS. Both alarms below were triggered by real tests and fired as expected.

| Alarm | Test | Result |
|---|---|---|
| Root account sign-in | Signed in as root | Alarm fired, email received |
| Unauthorized API usage | Deliberate access-denied calls | Alarm fired, email received |

![Root alarm](docs/images/05-root-alarm-email.png)
![Unauthorized API alarm](docs/images/06-unauthorized-api-alarm-email.png)

### 4. Investigation

An Athena table over the organization trail lets me answer questions such as:

- Which calls were denied, by whom, and from where?
- Which actions were blocked by an SCP?
- When was the root user active?
- Which console logins came from which IPs, and did they use MFA?
- What changed in IAM?

![Athena query results](docs/images/07-athena-query.png)

> Account IDs, organization IDs, and IP addresses are redacted in all screenshots.

---

## Lessons learned

| Problem | Root cause | Fix |
|---|---|---|
| KMS key policy rejected by the editor | `DescribeKey` was combined with an encryption-context condition that does not apply to it | Split into two statements, following AWS's pattern |
| Trail creation failed with "insufficient permissions" | The console had silently chosen a KMS key from the wrong account | Entered the cross-account key by full ARN |
| `validate-logs` returned `AccessDenied` | The management account cannot read the log bucket, which is the intended separation of duties | Ran validation from a role in the log account |
| CloudShell unavailable in new accounts | New-account verification delay | Used the local AWS CLI with an assume-role profile |

---

## In progress and next

| Item | Status |
|---|---|
| Log integrity validation with `validate-logs` | Pending digest file delivery |
| VPC Flow Logs | Pending new-account restrictions |
| GuardDuty and Security Hub with a delegated administrator | Next |
| Automated response (EventBridge and Lambda) to isolate a compromised instance | Next |
| Least-privilege IAM design, permission boundaries, and Access Analyzer | Planned |
| Secrets rotation and S3 hardening | Planned |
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
