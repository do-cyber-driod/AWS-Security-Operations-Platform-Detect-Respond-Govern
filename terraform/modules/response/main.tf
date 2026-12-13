locals {
  function_name = "s3-block-public-access-fix"
  lambda_role   = "s3-block-public-access-fix-role-eqzsiu83"
  invoke_role   = "Amazon_EventBridge_Invoke_Lambda_278937464"
  rule_name     = "guardduty-s3-bpa-disabled"
}

# The deployed handler is lambda_function.lambda_handler, so the repo file is renamed inside the zip.
data "archive_file" "lambda" {
  type        = "zip"
  output_path = "${path.module}/lambda_function.zip"

  source {
    content  = file("${path.root}/../lambda/s3_block_public_access_fix.py")
    filename = "lambda_function.py"
  }
}

# ---------------------------------------------------------------- Notifications
resource "aws_sns_topic" "alerts" {
  name              = "security-alerts"
  kms_master_key_id = "alias/aws/sns"
}

resource "aws_sns_topic_subscription" "email" {
  topic_arn = aws_sns_topic.alerts.arn
  protocol  = "email"
  endpoint  = var.alert_email
}

# ---------------------------------------------------------------- Lambda execution role
resource "aws_iam_role" "lambda" {
  name = local.lambda_role
  path = "/service-role/"

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect    = "Allow"
      Principal = { Service = "lambda.amazonaws.com" }
      Action    = "sts:AssumeRole"
    }]
  })
}

resource "aws_iam_role_policy" "remediation" {
  name = "lambdaPolicy"
  role = aws_iam_role.lambda.id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect   = "Allow"
        Action   = "s3:PutBucketPublicAccessBlock"
        Resource = "arn:aws:s3:::${var.bucket_prefix}*"
      },
      {
        Effect   = "Allow"
        Action   = "sns:Publish"
        Resource = aws_sns_topic.alerts.arn
      },
    ]
  })
}

resource "aws_iam_policy" "lambda_logs" {
  name = "AWSLambdaBasicExecutionRole-3d340038-e7e6-4f95-9bc6-f8bbc80f8831"
  path = "/service-role/"

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect   = "Allow"
        Action   = "logs:CreateLogGroup"
        Resource = "arn:aws:logs:${var.region}:${var.account_id}:*"
      },
      {
        Effect   = "Allow"
        Action   = ["logs:CreateLogStream", "logs:PutLogEvents"]
        Resource = ["arn:aws:logs:${var.region}:${var.account_id}:log-group:/aws/lambda/${local.function_name}:*"]
      },
    ]
  })
}

resource "aws_iam_role_policy_attachment" "lambda_logs" {
  role       = aws_iam_role.lambda.name
  policy_arn = aws_iam_policy.lambda_logs.arn
}

# ---------------------------------------------------------------- Lambda function and logs
resource "aws_cloudwatch_log_group" "lambda" {
  #checkov:skip=CKV_AWS_158:Known gap. Default encryption in use. A customer-managed key adds cost and a key policy to maintain
  name              = "/aws/lambda/${local.function_name}"
  retention_in_days = 365
}

resource "aws_lambda_function" "fix" {
  #checkov:skip=CKV_AWS_116:Known gap. No dead-letter queue. Failures are visible in CloudWatch Logs
  #checkov:skip=CKV_AWS_117:Function only calls AWS APIs. A VPC would need NAT or endpoints and adds cost
  #checkov:skip=CKV_AWS_173:Environment variable holds a non-secret topic ARN
  #checkov:skip=CKV_AWS_272:Code signing needs an AWS Signer profile and is out of scope for a lab
  #checkov:skip=CKV_AWS_50:Single function with one call path. X-Ray adds cost and permissions without clear benefit here
  #checkov:skip=CKV_AWS_115:Single low-volume trigger. Reserved concurrency would consume shared account capacity
  function_name = local.function_name
  role          = aws_iam_role.lambda.arn
  handler       = "lambda_function.lambda_handler"
  runtime       = var.lambda_runtime
  timeout       = 15
  memory_size   = 128
  architectures = ["x86_64"]

  filename         = data.archive_file.lambda.output_path
  source_code_hash = data.archive_file.lambda.output_base64sha256

  environment {
    variables = {
      TOPIC_ARN = aws_sns_topic.alerts.arn
    }
  }

  depends_on = [aws_iam_role_policy_attachment.lambda_logs, aws_cloudwatch_log_group.lambda]
}

# ---------------------------------------------------------------- EventBridge rule and invocation role
resource "aws_cloudwatch_event_rule" "guardduty_s3" {
  name        = local.rule_name
  description = "Remediate exposed s3 buckets"

  event_pattern = jsonencode({
    source        = ["aws.guardduty"]
    "detail-type" = ["GuardDuty Finding"]
    detail        = { type = ["Policy:S3/BucketBlockPublicAccessDisabled"] }
  })
}

resource "aws_iam_role" "eventbridge_invoke" {
  name = local.invoke_role
  path = "/service-role/"

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Sid       = "TrustEventBridgeService"
      Effect    = "Allow"
      Principal = { Service = "events.amazonaws.com" }
      Action    = "sts:AssumeRole"
      Condition = {
        StringEquals = {
          "aws:SourceArn"     = aws_cloudwatch_event_rule.guardduty_s3.arn
          "aws:SourceAccount" = var.account_id
        }
      }
    }]
  })
}

resource "aws_iam_policy" "eventbridge_invoke" {
  name = local.invoke_role
  path = "/service-role/"

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect   = "Allow"
      Action   = ["lambda:InvokeFunction"]
      Resource = [aws_lambda_function.fix.arn]
    }]
  })
}

resource "aws_iam_role_policy_attachment" "eventbridge_invoke" {
  role       = aws_iam_role.eventbridge_invoke.name
  policy_arn = aws_iam_policy.eventbridge_invoke.arn
}

resource "aws_cloudwatch_event_target" "lambda" {
  rule      = aws_cloudwatch_event_rule.guardduty_s3.name
  target_id = "Idb8823a37-28ca-4a71-b7c9-d7637ad83f4e"
  arn       = aws_lambda_function.fix.arn
  role_arn  = aws_iam_role.eventbridge_invoke.arn
}