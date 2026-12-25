# Cost posture

The baseline removes always-on compute. Primary variable costs are CloudFront requests/transfer, S3 storage/requests/replication, API Gateway calls, Lambda invocations, DynamoDB on-demand usage, logs, KMS requests, Route 53, Cognito monthly active users, and optional WAF. One CloudFront distribution and one shared site bucket are substantially simpler than 100 distributions and 100 separately managed buckets. Review current regional pricing with the AWS Pricing Calculator before deployment.
