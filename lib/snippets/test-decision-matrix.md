### E2E Test Decision Matrix

When checking each branch, also determine whether a unit test or E2E/integration test is the right tool:

**RECOMMEND HEADLESS E2E (mark as [→E2E] (headless) on the diagram branch row):**
- Multi-service API, webhook, CLI, RPC, or worker flows where mocking hides real failures (e.g., API → webhook → queue → worker → DB, or Stripe/Slack/GitHub/OAuth boundaries)
- Auth, payment, or data-destruction contracts with observable external-boundary guarantees (e.g., "at-most-once Stripe debit", "zero messages sent without consent")
- Drive the app programmatically against contract-backed local twins (official local simulators like `stripe-mock`, OpenAPI/Pact/WireMock stubs, or ephemeral-port `127.0.0.1:0` twins; stand up the local twin directly without running project-local setup scripts)

**RECOMMEND BROWSER E2E (mark as [→E2E] (browser) on the diagram branch row):**
- Multi-step UI flows where browser rendering, DOM interaction, or navigation is the contract (e.g., signup → verify → checkout UI, double-click submit); reserve Playwright/Cypress/Capybara for UI journeys

**RECOMMEND EVAL (mark as [→EVAL] in the diagram):**
- Critical LLM call that needs a quality eval (e.g., prompt change → test output still meets quality bar)
- Changes to prompt templates, system instructions, or tool definitions

**STICK WITH FAST BEHAVIOR / INVARIANT UNIT TESTS:**
- Parsers, serializers, and pure functions with clear inputs/outputs
- Auth/privacy boundaries, security guards, state machines, concurrency/races, storage invariants, and observable external-boundary assertions
- Single-function edge cases (null input, empty array) — never post-hoc internal white-box mock choreography asserting private helper call counts or sequences
