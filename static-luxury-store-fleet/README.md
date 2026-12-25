# Static Luxury Store Fleet on AWS

A low-operations serverless reference deployment for up to 100 independently branded static storefronts that share one centrally maintained product catalog.

## Architecture

```text
Catalog editor -> private S3 catalog bucket -> S3 replication (2 regions)
                     | EventBridge/S3 event
                     v
               Catalog publisher Lambda
                     |
                     v
Private S3 web bucket /sites/{store-id}/... <- generated HTML/CSS/JSON for 100 stores
                     |
            CloudFront + OAC + Function
          host -> /sites/{store-id}/path
                     |
Browser -> API Gateway -> Checkout Lambda -> mock checkout or hosted payment provider
                                    |
Provider webhook -> Webhook Lambda -> DynamoDB orders
                                            |
                                   DynamoDB Streams
                                            v
                                  Archive Lambda -> encrypted S3 order archive

Staff -> Cognito login -> private admin SPA -> JWT API -> Orders Lambda -> DynamoDB
```

## Why this is less intense

* No Magento, EC2, ECS, RDS, Redis, EFS, Nginx fleet, or per-store application runtime.
* One private S3 bucket stores all generated storefronts under prefixes.
* One CloudFront distribution serves the fleet and rewrites hostnames to prefixes.
* The browser never receives payment secrets. Checkout redirects to a hosted payment page.
* DynamoDB is the operational order database; S3 is an encrypted archive, not a transaction database.
* Mock checkout works without keys. Stripe-style hosted checkout can be enabled later through Secrets Manager.

## Important design constraint

The sample uses one CloudFront distribution and a hostname map. Serving 100 custom domains may require an AWS quota increase for alternate domain names and certificate SANs. A wildcard such as `*.shops.example.com` avoids listing 100 certificate names. Completely unrelated domains should be split across several distributions.

## Deploy

```bash
cd terraform
terraform init
terraform plan -var='root_domain=shops.example.com'
terraform apply -var='root_domain=shops.example.com'
```

Generate or refresh the storefront files:

```bash
python3 scripts/generate_fleet.py --count 100 --seed luxury-fleet-2026 --domain shops.example.com
aws s3 sync dist/ s3://$(terraform -chdir=terraform output -raw site_bucket_name)/ --delete
aws s3 cp catalog/catalog.json s3://$(terraform -chdir=terraform output -raw catalog_bucket_name)/catalog/catalog.json
```

The generated configuration is deterministic: the same seed produces the same names, themes, slugs, and hostname map.

## Payment modes

`PAYMENT_MODE=mock` returns a local success URL and needs no provider keys. `PAYMENT_MODE=stripe` is intentionally adapter-based: place the provider secret and webhook secret in Secrets Manager, then replace the minimal placeholder request with the provider SDK or signed HTTPS request. Do not store payment card data in AWS, logs, DynamoDB, or S3.

## Production checklist

See `docs/SECURITY.md`, `docs/OPERATIONS.md`, and `docs/COSTS.md`. This is a deployable reference, but domains, certificates, provider onboarding, tax, shipping, inventory reservation, email, refunds, chargebacks, fraud controls, and legal terms remain business-specific.
