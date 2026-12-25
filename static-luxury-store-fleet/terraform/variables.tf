variable "project" { type=string default="static-luxury-fleet" }
variable "primary_region" { type=string default="us-west-2" }
variable "replica_regions" { type=list(string) default=["us-east-2","eu-west-1"] validation { condition=length(var.replica_regions)==2 error_message="Provide exactly two replica regions." } }
variable "root_domain" { type=string default="shops.example.com" }
variable "certificate_arn" { type=string default="" description="ACM certificate in us-east-1 for CloudFront; leave empty to use CloudFront domain." }
variable "store_host_map" { type=map(string) default={"aurelia-maison.shops.example.com"="aurelia-maison"} }
variable "payment_mode" { type=string default="mock" validation { condition=contains(["mock","stripe"],var.payment_mode) error_message="payment_mode must be mock or stripe" } }
variable "enable_waf" { type=bool default=false }
