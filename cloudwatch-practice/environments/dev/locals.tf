data "aws_availability_zones" "available" {
  state = "available"
  filter {
    name   = "zone-name"
    values = ["${var.aws_region}a", "${var.aws_region}c"]
  }
}

locals {
  common_tags = merge(var.common_tags, {
    Environment = var.environment
    ManagedBy   = "terraform"
    Owner       = var.owner
    Monitoring  = "required"
  })
}
