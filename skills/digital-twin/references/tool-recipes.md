# Digital Twin Tool Recipes

Deferred reference for `/digital-twin`. Read only when wiring a specific provider twin or an RFC 9457 error payload.

## 1. Mandatory Loopback-Only `BASE_URL` Confinement

Every production client that accepts a test `BASE_URL` override MUST fail closed unless the origin is plain `http://` on `127.0.0.1`, `localhost`, or `[::1]` with no embedded credentials:

- **Allow:** `http://127.0.0.1:<port>`, `http://localhost:<port>`, `http://[::1]:<port>`
- **Reject (throw before sending any request):** `https://*`, `http://0.0.0.0:*`, loopback URLs carrying embedded userinfo before `@`, `http://127.0.0.1.example.com`, `http://169.254.169.254`, or any public/private non-loopback IP/hostname.
- **Redirects:** turn off automatic redirect following in the client under test, or check every redirect target against the same rule; a twin or misrouted loopback service that answers `302` to a public host otherwise walks the request past the guard.

The rule covers the override the tests use; a production setting for a regional or self-hosted endpoint is a separate variable with its own validation.

This blocks credential exfiltration if an environment variable is misconfigured in production and prevents accidental calls to live external APIs during tests.

## 2. Ephemeral Port Binding & Response-Time Clock

- **Always bind `127.0.0.1:0`:** Let the OS kernel allocate an unused ephemeral port so parallel test shards and concurrent agents never collide. Print `TWIN_READY service=<name> url=http://127.0.0.1:<port>` once listening.
- **Idle-exit deadline:** Arm a resettable idle timer (e.g., 30s) inside every twin process so a crashed driver never orphans a background server.
- **Response-time clock for `Retry-After` HTTP-date headers:** HTTP-date headers (`Wed, 02 Dec 2026 20:00:02 GMT`) have 1-second resolution. Never pre-compute a `Retry-After` timestamp before the test or sync starts — by the time the request reaches the twin, the second boundary can roll over and flake backoff assertions. Always compute relative HTTP-date headers **inside the twin response handler** at response time, rounded up to the next whole second (for example `new Date(Math.ceil((Date.now() + 1000) / 1000) * 1000).toUTCString()`); plain `toUTCString()` truncates the milliseconds and can advertise a retry that is already due. Integer `Retry-After` seconds avoid the clock entirely.

## 3. Provider Routing Recipes

| Provider | Tier 1 (Official) | Tier 2 (Spec / Proxy) | Tier 3/4 (Cassette / Custom Twin Gap) | Standard `BASE_URL` / Transport Seam |
|---|---|---|---|---|
| **AWS (Lambda, S3, SQS, SNS, DynamoDB, Secrets Manager)** | LocalStack, moto (`mock_aws` in-process or `moto_server`), `sam local invoke` / `sam local start-api` for the handler itself | None needed for the services the simulators cover | Tier 4 only for a service neither simulator covers | `AWS_ENDPOINT_URL` / SDK `endpoint_url` (loopback-confined) |
| **Amazon Connect, Lex, Bedrock** | None | None | Stub only at your own client seam to exercise wiring; never fake contact-flow, intent-matching or model behavior | Your client wrapper (loopback-confined); name the service in `no_claim` |
| **Stripe** | `stripe-mock` (Stripe CLI `trigger` / `listen` need a logged-in test-mode account: live smoke only) | OpenAPI spec via Stoplight Prism / WireMock | Tier 4 for stateful idempotency-key replay, HMAC-signed webhooks (`Stripe-Signature`), and `429` `Retry-After` injection | `STRIPE_API_BASE` / SDK `host` + `protocol: "http"` (loopback-confined) |
| **Slack** | None (use Tier 2/4) | OpenAPI spec via Prism for `chat.postMessage`, `conversations.*` | Tier 4 for Events API signing (`X-Slack-Signature`), Slack Block Kit validation, and `429` `Retry-After` | `SLACK_API_BASE` / WebClient `slackApiUrl` (loopback-confined) |
| **GitHub** | GitHub CLI mock / Octokit custom fetch | GitHub REST OpenAPI subset via Prism / WireMock | Tier 4 for webhook `X-Hub-Signature-256` delivery, pagination `Link` headers, and ETag/conditional requests | `GITHUB_API_BASE` / Octokit `baseUrl` (loopback-confined) |
| **Linear** | None | GraphQL schema validator + WireMock/MSW | Tier 4 for GraphQL query/mutation state + webhook signature verification | `LINEAR_API_BASE` (loopback-confined) |
| **OAuth2 / OIDC** | Local OIDC provider / Dex | OpenAPI/RFC 6749 validator | Tier 4 for strict `application/x-www-form-urlencoded` token refresh (reject JSON bodies!), `401` rotation, and JWKS keys | `OAUTH_TOKEN_BASE` / `OIDC_ISSUER_BASE` (loopback-confined) |
| **SMTP / Email** | Mailpit / MailHog | Provider REST OpenAPI (Resend/Postmark/SendGrid) via Prism | Tier 4 for template schema checks and bounce/delivery webhooks | `SMTP_HOST=127.0.0.1` / `EMAIL_API_BASE` (loopback-confined) |

## 4. RFC 9457 Rejection Payload Format

Reject wire-contract mismatches with HTTP `422` and undeclared routes with HTTP `501`, setting `Content-Type: application/problem+json`:

```json
{
  "type": "https://example.com/problems/contract-violation",
  "title": "Contract Violation",
  "status": 422,
  "detail": "unit_amount must be a positive integer in minor units (got string: \"1999\")",
  "pointer": "/line_items/0/price_data/unit_amount",
  "fix": "pass integer cents for unit_amount (for example 1999, never a string)"
}
```
