terraform { required_providers { aws={source="hashicorp/aws" configuration_aliases=[aws.replica1,aws.replica2]} } }
variable "name"{type=string} variable "kms_key_arn"{type=string}
resource "aws_s3_bucket" "primary" { bucket=var.name }
resource "aws_s3_bucket_versioning" "primary" { bucket=aws_s3_bucket.primary.id versioning_configuration { status="Enabled" } }
resource "aws_s3_bucket_public_access_block" "primary" { bucket=aws_s3_bucket.primary.id block_public_acls=true block_public_policy=true ignore_public_acls=true restrict_public_buckets=true }
resource "aws_s3_bucket_server_side_encryption_configuration" "primary" { bucket=aws_s3_bucket.primary.id rule { apply_server_side_encryption_by_default { sse_algorithm="AES256" } } }
resource "aws_s3_bucket" "replica1" { provider=aws.replica1 bucket="${var.name}-r1" }
resource "aws_s3_bucket" "replica2" { provider=aws.replica2 bucket="${var.name}-r2" }
resource "aws_s3_bucket_versioning" "replica1" { provider=aws.replica1 bucket=aws_s3_bucket.replica1.id versioning_configuration { status="Enabled" } }
resource "aws_s3_bucket_versioning" "replica2" { provider=aws.replica2 bucket=aws_s3_bucket.replica2.id versioning_configuration { status="Enabled" } }
resource "aws_s3_bucket_public_access_block" "replica1" { provider=aws.replica1 bucket=aws_s3_bucket.replica1.id block_public_acls=true block_public_policy=true ignore_public_acls=true restrict_public_buckets=true }
resource "aws_s3_bucket_public_access_block" "replica2" { provider=aws.replica2 bucket=aws_s3_bucket.replica2.id block_public_acls=true block_public_policy=true ignore_public_acls=true restrict_public_buckets=true }
data "aws_iam_policy_document" "assume" { statement { actions=["sts:AssumeRole"] principals { type="Service" identifiers=["s3.amazonaws.com"] } } }
resource "aws_iam_role" "replication" { name=substr("${var.name}-replication",0,64) assume_role_policy=data.aws_iam_policy_document.assume.json }
data "aws_iam_policy_document" "replication" { statement { actions=["s3:GetReplicationConfiguration","s3:ListBucket"] resources=[aws_s3_bucket.primary.arn] } statement { actions=["s3:GetObjectVersionForReplication","s3:GetObjectVersionAcl","s3:GetObjectVersionTagging"] resources=["${aws_s3_bucket.primary.arn}/*"] } statement { actions=["s3:ReplicateObject","s3:ReplicateDelete","s3:ReplicateTags"] resources=["${aws_s3_bucket.replica1.arn}/*","${aws_s3_bucket.replica2.arn}/*"] } }
resource "aws_iam_role_policy" "replication" { role=aws_iam_role.replication.id policy=data.aws_iam_policy_document.replication.json }
resource "aws_s3_bucket_replication_configuration" "primary" { depends_on=[aws_s3_bucket_versioning.primary,aws_s3_bucket_versioning.replica1,aws_s3_bucket_versioning.replica2] role=aws_iam_role.replication.arn bucket=aws_s3_bucket.primary.id rule { id="replica-1" status="Enabled" priority=1 filter {} destination { bucket=aws_s3_bucket.replica1.arn } delete_marker_replication { status="Enabled" } } rule { id="replica-2" status="Enabled" priority=2 filter {} destination { bucket=aws_s3_bucket.replica2.arn } delete_marker_replication { status="Enabled" } } }
output "primary_bucket_name"{value=aws_s3_bucket.primary.id} output "primary_bucket_arn"{value=aws_s3_bucket.primary.arn} output "replica_bucket_names"{value=[aws_s3_bucket.replica1.id,aws_s3_bucket.replica2.id]}
