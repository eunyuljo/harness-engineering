# Terraform Registry: terraform-aws-modules/alb/aws v10.5.0
module "alb" {
  source  = "terraform-aws-modules/alb/aws"
  version = "~> 10.5"

  name               = "${var.environment}-web-alb"
  load_balancer_type = "application"
  vpc_id             = module.vpc.vpc_id
  subnets            = module.vpc.public_subnets
  security_groups    = [module.alb_sg.security_group_id]

  enable_deletion_protection = false

  listeners = {
    http = {
      port     = 80
      protocol = "HTTP"
      forward = {
        target_group_key = "app"
      }
    }
  }

  target_groups = {
    app = {
      name_prefix      = "app-"
      protocol         = "HTTP"
      port             = 80
      target_type      = "instance"
      target_id        = module.app.id

      health_check = {
        enabled             = true
        path                = "/"
        healthy_threshold   = 2
        unhealthy_threshold = 3
        interval            = 30
        timeout             = 5
      }
    }
  }

  tags = local.common_tags
}
