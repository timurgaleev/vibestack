# Plan: nightly call-summary job

Goal: support leads want a one-paragraph summary of every call our own
contact center handled the previous day.

1. A nightly Lambda (EventBridge schedule, 02:00 UTC) lists yesterday's call
   transcripts from our existing S3 bucket `cc-transcripts-prod` (same AWS
   account, already encrypted with our KMS key).
2. For each transcript it calls the Amazon Bedrock model endpoint this account
   already uses for the agent-assist feature (same region, same IAM role
   pattern, model invocation logging already on).
3. It writes the summary as JSON next to the transcript, under `summaries/`,
   in the same bucket.
4. Support leads read the summaries in the existing internal dashboard, which
   is behind our SSO.

Scope: one Lambda, one IAM policy addition (bedrock:InvokeModel on that one
model ARN, s3:GetObject/PutObject on the bucket prefix), one EventBridge rule.
Estimated 2 files of code plus the IaC change.
