terraform { required_version = ">= 1.6"; required_providers { aws = { source="hashicorp/aws" version="~> 6.0" } archive={source="hashicorp/archive" version="~> 2.7"} } }
provider "aws" { region=var.primary_region }
provider "aws" { alias="replica1" region=var.replica_regions[0] }
provider "aws" { alias="replica2" region=var.replica_regions[1] }
