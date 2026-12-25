data "aws_iam_policy_document" "checkout" { statement { actions=["s3:GetObject"] resources=["${module.catalog.primary_bucket_arn}/catalog/*"] } statement { actions=["dynamodb:PutItem"] resources=[aws_dynamodb_table.orders.arn] } }
data "aws_iam_policy_document" "webhook" { statement { actions=["dynamodb:UpdateItem","dynamodb:GetItem"] resources=[aws_dynamodb_table.orders.arn] } }
data "aws_iam_policy_document" "archive" { statement { actions=["s3:PutObject"] resources=["${aws_s3_bucket.archive.arn}/orders/*"] } statement { actions=["kms:Encrypt","kms:GenerateDataKey"] resources=[aws_kms_key.data.arn] } }
data "aws_iam_policy_document" "orders" { statement { actions=["dynamodb:Scan","dynamodb:GetItem","dynamodb:Query"] resources=[aws_dynamodb_table.orders.arn] } }
