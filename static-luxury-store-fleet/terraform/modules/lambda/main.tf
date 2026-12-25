variable "name"{type=string} variable "source_dir"{type=string} variable "environment"{type=map(string)} variable "policy_json"{type=string}
data "archive_file" "zip" { type="zip" source_dir=var.source_dir output_path="${path.module}/${var.name}.zip" }
data "aws_iam_policy_document" "assume" { statement { actions=["sts:AssumeRole"] principals { type="Service" identifiers=["lambda.amazonaws.com"] } } }
resource "aws_iam_role" "this" { name=substr("${var.name}-role",0,64) assume_role_policy=data.aws_iam_policy_document.assume.json }
resource "aws_iam_role_policy_attachment" "logs" { role=aws_iam_role.this.name policy_arn="arn:aws:iam::aws:policy/service-role/AWSLambdaBasicExecutionRole" }
resource "aws_iam_role_policy" "custom" { name="access" role=aws_iam_role.this.id policy=var.policy_json }
resource "aws_lambda_function" "this" { function_name=var.name role=aws_iam_role.this.arn handler="app.handler" runtime="python3.13" filename=data.archive_file.zip.output_path source_code_hash=data.archive_file.zip.output_base64sha256 timeout=15 memory_size=256 reserved_concurrent_executions=50 environment { variables=var.environment } tracing_config { mode="Active" } }
output "function_arn"{value=aws_lambda_function.this.arn} output "function_name"{value=aws_lambda_function.this.function_name}
