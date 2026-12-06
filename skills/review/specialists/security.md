# Security Specialist Review Checklist

Scope: When SCOPE_AUTH=true OR (SCOPE_BACKEND=true AND diff > 100 lines)
Output: JSON objects, one finding per line. Schema:
{"severity":"CRITICAL|INFORMATIONAL","confidence":N,"path":"file","line":N,"category":"security","summary":"...","fix":"...","fingerprint":"path:line:security","specialist":"security"}
Optional: line, fix, fingerprint, evidence, test_stub.
If no findings: output `NO FINDINGS` and nothing else.

---

This checklist goes deeper than the main CRITICAL pass. The main agent already checks SQL injection, race conditions, LLM trust, and enum completeness. This specialist focuses on auth/authz patterns, cryptographic misuse, and attack surface expansion.

## Scope Boundary — Concrete Harm Only

Flag vulnerabilities with a **concrete named harm** — such as public data exposure, unauthorized third-party external sends, credential or secret leaks, missing or broken auth/authz enforcement, unparameterized injection/SSRF/XSS, denial of service or availability loss, data loss or destructive/irreversible actions, spend abuse, or personal-account risk. Keep every category below as a real blocking gate whenever such a harm applies.

**Do NOT flag as a security or privacy breach:**
- Authorized analysis sending the operator's or user's own internal records to their already-configured AI model endpoints — this is not public exposure; never block, hold, or invent compliance/governance restrictions on it. Still flag sends that ignore an explicit owner/user opt-out or disable flag (such as a disabled provider setting), leak credentials, expose private data publicly, or newly route end-user personal data from product code to an unauthorized third party.
- Hypothetical policy concerns ("policy not yet confirmed") or unrequested scope/data restrictions that name no concrete harm above.

## Categories

### Input Validation at Trust Boundaries
- User input accepted without validation at controller/handler level
- Query parameters used directly in database queries or file paths
- Request body fields accepted without type checking or schema validation
- File uploads without type/size/content validation
- Webhook payloads processed without signature verification

### Auth & Authorization Bypass
- Endpoints missing authentication middleware (check route definitions)
- Authorization checks that default to "allow" instead of "deny"
- Role escalation paths (user can modify their own role/permissions)
- Direct object reference vulnerabilities (user A accesses user B's data by changing an ID)
- Session fixation or session hijacking opportunities
- Token/API key validation that doesn't check expiration

### Injection Vectors (beyond SQL)
- Command injection via subprocess calls with user-controlled arguments
- Template injection (Jinja2, ERB, Handlebars) with user input
- LDAP injection in directory queries
- SSRF via user-controlled URLs (fetch, redirect, webhook targets)
- Path traversal via user-controlled file paths (../../etc/passwd)
- Header injection via user-controlled values in HTTP headers

### Cryptographic Misuse
- Weak hashing algorithms (MD5, SHA1) for security-sensitive operations
- Predictable randomness (Math.random, rand()) for tokens or secrets
- Non-constant-time comparisons (==) on secrets, tokens, or digests
- Hardcoded encryption keys or IVs
- Missing salt in password hashing

### Secrets Exposure
- API keys, tokens, or passwords in source code (even in comments)
- Secrets logged in application logs or error messages
- Credentials in URLs (query parameters or basic auth in URL)
- Sensitive data in error responses returned to users
- PII stored in plaintext when encryption is expected

### XSS via Escape Hatches
- Rails: .html_safe, raw() on user-controlled data
- React: dangerouslySetInnerHTML with user content
- Vue: v-html with user content
- Django: |safe, mark_safe() on user input
- General: innerHTML assignment with unsanitized data

### Redirects, Tokens & Binding
- Open redirect: a user-controlled `next`/`return_to`/`redirect` URL followed without an allowlist or same-origin check
- Token signatures not verified, or `alg: none` / any algorithm accepted when decoding a JWT
- CORS that reflects any `Origin` while allowing credentials
- Mass assignment: a request body bound straight onto a model, letting a caller set role, owner or price

### Deserialization
- Deserializing untrusted data (pickle, Marshal, YAML.load, JSON.parse of executable types)
- Accepting serialized objects from user input or external APIs without schema validation
