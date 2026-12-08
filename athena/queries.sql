-- Investigation queries for the organization trail.
-- Always filter on "timestamp" so Athena scans only the days you need.
-- Account IDs in ARNs are masked so results are safe to screenshot.

-- 1. Denied calls across the organization
SELECT eventtime,
       regexp_replace(useridentity.arn, '[0-9]{12}', '************') AS actor,
       eventname, errorcode
FROM security_logs.cloudtrail_logs
WHERE errorcode IS NOT NULL AND "timestamp" >= '2026/12/01'
ORDER BY eventtime DESC LIMIT 50;

-- 2. Actions blocked by a service control policy (the "prevent" evidence)
SELECT eventtime,
       regexp_replace(useridentity.arn, '[0-9]{12}', '************') AS actor,
       eventname, errorcode,
       regexp_extract(errormessage, 'with an explicit deny.*') AS deny_reason
FROM security_logs.cloudtrail_logs
WHERE errormessage LIKE '%service control policy%' AND "timestamp" >= '2026/12/01'
ORDER BY eventtime DESC;

-- 3. Root user activity
SELECT eventtime, eventname, eventsource,
       json_extract_scalar(additionaleventdata, '$.MFAUsed') AS mfa_used
FROM security_logs.cloudtrail_logs
WHERE useridentity.type = 'Root' AND "timestamp" >= '2026/12/01'
ORDER BY eventtime;

-- 4. Console logins by MFA status
SELECT json_extract_scalar(additionaleventdata, '$.MFAUsed') AS mfa_used,
       count(*) AS logins
FROM security_logs.cloudtrail_logs
WHERE eventname = 'ConsoleLogin' AND "timestamp" >= '2026/12/01'
GROUP BY 1 ORDER BY logins DESC;

-- 5. Who changed S3 Block Public Access, and who fixed it (human vs automation)
SELECT eventtime,
       regexp_replace(useridentity.arn, '[0-9]{12}', '************') AS actor,
       eventname,
       json_extract_scalar(requestparameters, '$.bucketName') AS bucket
FROM security_logs.cloudtrail_logs
WHERE eventname = 'PutBucketPublicAccessBlock' AND "timestamp" >= '2026/12/01'
ORDER BY eventtime;

-- 6. IAM changes (writes only)
SELECT eventtime,
       regexp_replace(useridentity.arn, '[0-9]{12}', '************') AS actor,
       eventname, errorcode
FROM security_logs.cloudtrail_logs
WHERE eventsource = 'iam.amazonaws.com' AND readonly = 'false'
  AND "timestamp" >= '2026/12/01'
ORDER BY eventtime DESC;

-- 7. Role assumptions by people and roles (AWS service principals excluded)
SELECT eventtime,
       regexp_replace(useridentity.arn, '[0-9]{12}', '************') AS actor,
       useridentity.type AS identity_type,
       regexp_replace(json_extract_scalar(requestparameters, '$.roleArn'), '[0-9]{12}', '************') AS role_assumed,
       errorcode,
       json_extract_scalar(requestparameters, '$.serialNumber') IS NOT NULL AS mfa_supplied
FROM security_logs.cloudtrail_logs
WHERE eventname = 'AssumeRole' AND useridentity.type <> 'AWSService'
  AND "timestamp" >= '2026/12/01'
ORDER BY eventtime DESC;

-- 8. Denials caused by a permissions boundary
SELECT eventtime,
       regexp_replace(useridentity.arn, '[0-9]{12}', '************') AS actor,
       eventname, errorcode,
       regexp_extract(errormessage, 'because.*') AS deny_reason
FROM security_logs.cloudtrail_logs
WHERE errormessage LIKE '%permissions boundary%' AND "timestamp" >= '2026/12/01'
ORDER BY eventtime DESC;
