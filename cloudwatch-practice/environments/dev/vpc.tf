# Terraform Registry: terraform-aws-modules/vpc/aws v6.6.1
module "vpc" {
  source  = "terraform-aws-modules/vpc/aws"
  version = "~> 6.6"

  name = "${var.environment}-monitoring-vpc"
  cidr = "10.0.0.0/16"

  azs              = data.aws_availability_zones.available.names
  public_subnets   = ["10.0.1.0/24", "10.0.2.0/24"]
  private_subnets  = ["10.0.11.0/24", "10.0.12.0/24"]
  database_subnets = ["10.0.21.0/24", "10.0.22.0/24"]

  enable_nat_gateway     = true
  single_nat_gateway     = true
  one_nat_gateway_per_az = false

  enable_dns_hostnames = true
  enable_dns_support   = true

  create_database_subnet_group = true
  database_subnet_group_name   = "${var.environment}-db-subnet-group"

  tags = local.common_tags
}
