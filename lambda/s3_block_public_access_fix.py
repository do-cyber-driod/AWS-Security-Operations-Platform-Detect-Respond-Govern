"""Re-enable S3 Block Public Access when GuardDuty reports it was disabled.

Triggered by an EventBridge rule matching the GuardDuty finding type
Policy:S3/BucketBlockPublicAccessDisabled. Restores all four Block Public Access
settings on the affected bucket and emails the outcome through SNS.

Runtime: Python 3.12   Timeout: 15 seconds
Environment variable: TOPIC_ARN (the SNS topic to notify)
"""
import os

import boto3
from botocore.exceptions import ClientError

s3 = boto3.client("s3")
sns = boto3.client("sns")


def lambda_handler(event, context):
    detail = event["detail"]
    finding_type = detail["type"]
    account = detail.get("accountId", "unknown")
    buckets = detail.get("resource", {}).get("s3BucketDetails", [])
    bucket = buckets[0]["name"] if buckets else None

    if not bucket:
        message = f"{finding_type} in {account}: no bucket found in finding."
        status = "NO ACTION"
    else:
        try:
            s3.put_public_access_block(
                Bucket=bucket,
                PublicAccessBlockConfiguration={
                    "BlockPublicAcls": True,
                    "IgnorePublicAcls": True,
                    "BlockPublicPolicy": True,
                    "RestrictPublicBuckets": True,
                },
            )
            message = f"Re-enabled Block Public Access on bucket {bucket}."
            status = "REMEDIATED"
        except ClientError as err:
            message = f"Could not remediate {bucket}: {err}"
            status = "FAILED"

    sns.publish(
        TopicArn=os.environ["TOPIC_ARN"],
        Subject=f"[{status}] {finding_type}",
        Message=f"Account: {account}\n{message}\nSeverity: {detail.get('severity')}",
    )
    return {"status": status}
