# Security model

1. Keep all S3 buckets private and enable account-level Block Public Access. CloudFront uses Origin Access Control.
2. Do not collect or transmit card numbers through the storefront API. Redirect to a hosted payment page so the provider handles card entry.
3. Verify provider webhooks with the provider's official library and a secret held in Secrets Manager.
4. Treat DynamoDB as the operational order ledger. S3 receives encrypted append-style archive objects through DynamoDB Streams.
5. The archive bucket enables versioning and can optionally enable Object Lock at creation time. Use a dedicated KMS key and narrowly scoped roles.
6. Protect the order API with Cognito JWT authorization. The public checkout route must never expose order-listing operations.
7. Add AWS WAF managed rules, rate limits, CloudTrail data events for sensitive buckets, GuardDuty, Security Hub, budgets, alarms, and log retention before production.
8. Never place API keys in Terraform variables, source control, browser JavaScript, Lambda environment variables, or generated sites. Store secret identifiers in Terraform and secret values in Secrets Manager outside state.
9. Store only the minimum customer data needed for fulfillment. Separate customer contact data from analytics and define retention/deletion procedures.
10. Use idempotency keys for checkout session creation and webhook event IDs before accepting real payments.
