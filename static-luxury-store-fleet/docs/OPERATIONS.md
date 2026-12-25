# Operations

## Catalog publishing

The simplest workflow is: update `catalog/catalog.json`, upload it to `s3://CATALOG/catalog/catalog.json`, run the deterministic generator, and sync `dist/` to the site bucket. A later enhancement can run the generator in CodeBuild whenever the catalog object changes.

## Order flow

1. Store submits store ID, SKU, quantity, and return URLs.
2. Checkout Lambda independently reads price and availability from the private catalog; browser prices are never trusted.
3. Lambda writes `checkout_created` to DynamoDB and returns a hosted checkout URL.
4. Payment provider redirects the shopper, but only a verified webhook changes the order to `paid`.
5. DynamoDB Streams archives every new state to S3.
6. Cognito-authorized staff read orders from DynamoDB through the private order API.

## Failure behavior

CloudFront continues serving cached stores during regional API failures. Catalog replication preserves catalog copies but does not automatically fail API Gateway to another region. For multi-region ordering, deploy the API stack twice and use Route 53 health checks plus DynamoDB global tables; that is deliberately outside the lowest-resistance baseline.
