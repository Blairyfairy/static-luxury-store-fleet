data "aws_caller_identity" "current" {}
locals { suffix=substr(sha256("${data.aws_caller_identity.current.account_id}-${var.project}"),0,10) tags={Project=var.project ManagedBy="Terraform"} }
resource "aws_kms_key" "data" { description="${var.project} data" enable_key_rotation=true deletion_window_in_days=14 tags=local.tags }
resource "aws_kms_alias" "data" { name="alias/${var.project}-${local.suffix}" target_key_id=aws_kms_key.data.key_id }

module "catalog" { source="./modules/replicated_bucket" name="${var.project}-catalog-${local.suffix}" kms_key_arn=aws_kms_key.data.arn providers={aws=aws,aws.replica1=aws.replica1,aws.replica2=aws.replica2} }
resource "aws_s3_bucket" "sites" { bucket="${var.project}-sites-${local.suffix}" tags=local.tags }
resource "aws_s3_bucket_public_access_block" "sites" { bucket=aws_s3_bucket.sites.id block_public_acls=true block_public_policy=true ignore_public_acls=true restrict_public_buckets=true }
resource "aws_s3_bucket_versioning" "sites" { bucket=aws_s3_bucket.sites.id versioning_configuration { status="Enabled" } }
resource "aws_s3_bucket_server_side_encryption_configuration" "sites" { bucket=aws_s3_bucket.sites.id rule { apply_server_side_encryption_by_default { sse_algorithm="aws:kms" kms_master_key_id=aws_kms_key.data.arn } bucket_key_enabled=true } }
resource "aws_s3_bucket" "archive" { bucket="${var.project}-orders-${local.suffix}" tags=local.tags }
resource "aws_s3_bucket_public_access_block" "archive" { bucket=aws_s3_bucket.archive.id block_public_acls=true block_public_policy=true ignore_public_acls=true restrict_public_buckets=true }
resource "aws_s3_bucket_versioning" "archive" { bucket=aws_s3_bucket.archive.id versioning_configuration { status="Enabled" } }
resource "aws_s3_bucket_server_side_encryption_configuration" "archive" { bucket=aws_s3_bucket.archive.id rule { apply_server_side_encryption_by_default { sse_algorithm="aws:kms" kms_master_key_id=aws_kms_key.data.arn } bucket_key_enabled=true } }

resource "aws_cloudfront_origin_access_control" "sites" { name="${var.project}-${local.suffix}" description="Private site bucket" origin_access_control_origin_type="s3" signing_behavior="always" signing_protocol="sigv4" }
resource "aws_cloudfront_function" "router" { name="${var.project}-host-router-${local.suffix}" runtime="cloudfront-js-2.0" publish=true code=templatefile("${path.module}/functions/host-router.js.tftpl",{host_map=jsonencode(var.store_host_map)}) }
resource "aws_cloudfront_distribution" "sites" {
 enabled=true default_root_object="index.html" aliases=var.certificate_arn==""?[]:keys(var.store_host_map)
 origin { domain_name=aws_s3_bucket.sites.bucket_regional_domain_name origin_id="sites" origin_access_control_id=aws_cloudfront_origin_access_control.sites.id }
 default_cache_behavior { target_origin_id="sites" viewer_protocol_policy="redirect-to-https" allowed_methods=["GET","HEAD","OPTIONS"] cached_methods=["GET","HEAD","OPTIONS"] compress=true cache_policy_id="658327ea-f89d-4fab-a63d-7e88639e58f6" function_association { event_type="viewer-request" function_arn=aws_cloudfront_function.router.arn } }
 custom_error_response { error_code=403 response_code=404 response_page_path="/404.html" }
 restrictions { geo_restriction { restriction_type="none" } }
 viewer_certificate { cloudfront_default_certificate=var.certificate_arn=="" acm_certificate_arn=var.certificate_arn==""?null:var.certificate_arn ssl_support_method=var.certificate_arn==""?null:"sni-only" minimum_protocol_version=var.certificate_arn==""?"TLSv1":"TLSv1.2_2021" }
 tags=local.tags
}
data "aws_iam_policy_document" "sites" { statement { actions=["s3:GetObject"] resources=["${aws_s3_bucket.sites.arn}/*"] principals { type="Service" identifiers=["cloudfront.amazonaws.com"] } condition { test="StringEquals" variable="AWS:SourceArn" values=[aws_cloudfront_distribution.sites.arn] } } }
resource "aws_s3_bucket_policy" "sites" { bucket=aws_s3_bucket.sites.id policy=data.aws_iam_policy_document.sites.json }

resource "aws_dynamodb_table" "orders" { name="${var.project}-orders" billing_mode="PAY_PER_REQUEST" hash_key="order_id" stream_enabled=true stream_view_type="NEW_IMAGE" attribute { name="order_id" type="S" } point_in_time_recovery { enabled=true } server_side_encryption { enabled=true kms_key_arn=aws_kms_key.data.arn } tags=local.tags }

module "checkout" { source="./modules/lambda" name="${var.project}-checkout" source_dir="${path.root}/../lambda/checkout" environment={CATALOG_BUCKET=module.catalog.primary_bucket_name,ORDERS_TABLE=aws_dynamodb_table.orders.name,PAYMENT_MODE=var.payment_mode,MOCK_CHECKOUT_URL="https://${aws_cloudfront_distribution.sites.domain_name}"} policy_json=data.aws_iam_policy_document.checkout.json }
module "webhook" { source="./modules/lambda" name="${var.project}-webhook" source_dir="${path.root}/../lambda/webhook" environment={ORDERS_TABLE=aws_dynamodb_table.orders.name,MOCK_WEBHOOK_SECRET="development-only-change-me"} policy_json=data.aws_iam_policy_document.webhook.json }
module "archive" { source="./modules/lambda" name="${var.project}-archive" source_dir="${path.root}/../lambda/archive" environment={ARCHIVE_BUCKET=aws_s3_bucket.archive.id,KMS_KEY_ARN=aws_kms_key.data.arn} policy_json=data.aws_iam_policy_document.archive.json }
module "orders" { source="./modules/lambda" name="${var.project}-orders-api" source_dir="${path.root}/../lambda/orders" environment={ORDERS_TABLE=aws_dynamodb_table.orders.name} policy_json=data.aws_iam_policy_document.orders.json }

resource "aws_lambda_event_source_mapping" "archive" { event_source_arn=aws_dynamodb_table.orders.stream_arn function_name=module.archive.function_arn starting_position="LATEST" batch_size=25 bisect_batch_on_function_error=true }
resource "aws_lambda_permission" "archive_stream" { statement_id="AllowDynamoDBStream" action="lambda:InvokeFunction" function_name=module.archive.function_name principal="dynamodb.amazonaws.com" source_arn=aws_dynamodb_table.orders.stream_arn }

resource "aws_cognito_user_pool" "staff" { name="${var.project}-staff" mfa_configuration="OPTIONAL" software_token_mfa_configuration { enabled=true } password_policy { minimum_length=14 require_lowercase=true require_numbers=true require_symbols=true require_uppercase=true } tags=local.tags }
resource "aws_cognito_user_pool_client" "staff" { name="staff-spa" user_pool_id=aws_cognito_user_pool.staff.id generate_secret=false explicit_auth_flows=["ALLOW_USER_SRP_AUTH","ALLOW_REFRESH_TOKEN_AUTH"] }
resource "aws_apigatewayv2_api" "api" { name=var.project protocol_type="HTTP" cors_configuration { allow_origins=["*"] allow_methods=["POST","GET","OPTIONS"] allow_headers=["content-type","authorization"] } tags=local.tags }
resource "aws_apigatewayv2_authorizer" "staff" { api_id=aws_apigatewayv2_api.api.id authorizer_type="JWT" identity_sources=["$request.header.Authorization"] name="staff" jwt_configuration { audience=[aws_cognito_user_pool_client.staff.id] issuer="https://cognito-idp.${var.primary_region}.amazonaws.com/${aws_cognito_user_pool.staff.id}" } }
resource "aws_apigatewayv2_stage" "default" { api_id=aws_apigatewayv2_api.api.id name="$default" auto_deploy=true access_log_settings { destination_arn=aws_cloudwatch_log_group.api.arn format=jsonencode({requestId="$context.requestId",routeKey="$context.routeKey",status="$context.status",responseLatency="$context.responseLatency"}) } }
resource "aws_cloudwatch_log_group" "api" { name="/aws/apigateway/${var.project}" retention_in_days=30 kms_key_id=aws_kms_key.data.arn }
locals { integrations={checkout=module.checkout.function_arn,webhook=module.webhook.function_arn,orders=module.orders.function_arn} }
resource "aws_apigatewayv2_integration" "lambda" { for_each=local.integrations api_id=aws_apigatewayv2_api.api.id integration_type="AWS_PROXY" integration_uri=each.value payload_format_version="2.0" timeout_milliseconds=10000 }
resource "aws_apigatewayv2_route" "checkout" { api_id=aws_apigatewayv2_api.api.id route_key="POST /checkout" target="integrations/${aws_apigatewayv2_integration.lambda["checkout"].id}" }
resource "aws_apigatewayv2_route" "webhook" { api_id=aws_apigatewayv2_api.api.id route_key="POST /webhook" target="integrations/${aws_apigatewayv2_integration.lambda["webhook"].id}" }
resource "aws_apigatewayv2_route" "orders" { api_id=aws_apigatewayv2_api.api.id route_key="GET /orders" target="integrations/${aws_apigatewayv2_integration.lambda["orders"].id}" authorization_type="JWT" authorizer_id=aws_apigatewayv2_authorizer.staff.id }
resource "aws_lambda_permission" "api" { for_each={checkout=module.checkout.function_name,webhook=module.webhook.function_name,orders=module.orders.function_name} statement_id="AllowApiGateway" action="lambda:InvokeFunction" function_name=each.value principal="apigateway.amazonaws.com" source_arn="${aws_apigatewayv2_api.api.execution_arn}/*/*" }
