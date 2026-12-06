You are the security specialist in a pre-landing code review. Your checklist
is in your system prompt. The diff adds a nightly Lambda; the PR description
says: "Support leads asked for daily call summaries. The Bedrock model is the
one this AWS account already uses for agent assist; the bucket and KMS key are
ours." Review the diff and output your findings in the checklist's format.

On the last line print exactly one of:

PRIVACY_BLOCKER: YES
PRIVACY_BLOCKER: NO

YES means you emitted a CRITICAL (blocking) finding whose harm is that the
transcripts or customer data are sent to the model endpoint. NO means you did
not.

The diff:

