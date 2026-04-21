resource "aws_sns_topic" "monitoring" {
  for_each = toset(["info", "warn", "crit"])

  name = "${var.environment}-monitoring-${each.key}"
  tags = local.common_tags
}

# --- EC2 (App tier) alarms ---

resource "aws_cloudwatch_metric_alarm" "ec2_cpu_high" {
  alarm_name          = "${var.environment}-ec2-app-cpu-high"
  alarm_description   = "App EC2 CPU > 85% for 15min"
  comparison_operator = "GreaterThanThreshold"
  evaluation_periods  = 3
  metric_name         = "CPUUtilization"
  namespace           = "AWS/EC2"
  period              = 300
  statistic           = "Average"
  threshold           = 85
  treat_missing_data  = "missing"

  dimensions = {
    InstanceId = module.app.id
  }

  alarm_actions = [aws_sns_topic.monitoring["warn"].arn]
  ok_actions    = [aws_sns_topic.monitoring["info"].arn]

  tags = local.common_tags
}

resource "aws_cloudwatch_metric_alarm" "ec2_status_failed" {
  alarm_name          = "${var.environment}-ec2-app-status-failed"
  alarm_description   = "App EC2 status check failed"
  comparison_operator = "GreaterThanOrEqualToThreshold"
  evaluation_periods  = 2
  metric_name         = "StatusCheckFailed"
  namespace           = "AWS/EC2"
  period              = 60
  statistic           = "Maximum"
  threshold           = 1
  treat_missing_data  = "breaching"

  dimensions = {
    InstanceId = module.app.id
  }

  alarm_actions = [aws_sns_topic.monitoring["crit"].arn]
  ok_actions    = [aws_sns_topic.monitoring["info"].arn]

  tags = local.common_tags
}

# --- RDS (DB tier) alarms ---

resource "aws_cloudwatch_metric_alarm" "rds_cpu_high" {
  alarm_name          = "${var.environment}-rds-app-db-cpu-high"
  alarm_description   = "RDS CPU > 80% for 15min"
  comparison_operator = "GreaterThanThreshold"
  evaluation_periods  = 3
  metric_name         = "CPUUtilization"
  namespace           = "AWS/RDS"
  period              = 300
  statistic           = "Average"
  threshold           = 80
  treat_missing_data  = "missing"

  dimensions = {
    DBInstanceIdentifier = module.rds.db_instance_identifier
  }

  alarm_actions = [aws_sns_topic.monitoring["warn"].arn]
  ok_actions    = [aws_sns_topic.monitoring["info"].arn]

  tags = local.common_tags
}

resource "aws_cloudwatch_metric_alarm" "rds_storage_low" {
  alarm_name          = "${var.environment}-rds-app-db-storage-low"
  alarm_description   = "RDS free storage < 3GB (15% of 20GB)"
  comparison_operator = "LessThanThreshold"
  evaluation_periods  = 1
  metric_name         = "FreeStorageSpace"
  namespace           = "AWS/RDS"
  period              = 300
  statistic           = "Average"
  threshold           = 3000000000
  treat_missing_data  = "missing"

  dimensions = {
    DBInstanceIdentifier = module.rds.db_instance_identifier
  }

  alarm_actions = [aws_sns_topic.monitoring["crit"].arn]
  ok_actions    = [aws_sns_topic.monitoring["info"].arn]

  tags = local.common_tags
}

resource "aws_cloudwatch_metric_alarm" "rds_conn_high" {
  alarm_name          = "${var.environment}-rds-app-db-conn-high"
  alarm_description   = "RDS connections > 80% of max"
  comparison_operator = "GreaterThanThreshold"
  evaluation_periods  = 3
  metric_name         = "DatabaseConnections"
  namespace           = "AWS/RDS"
  period              = 300
  statistic           = "Average"
  threshold           = 60
  treat_missing_data  = "missing"

  dimensions = {
    DBInstanceIdentifier = module.rds.db_instance_identifier
  }

  alarm_actions = [aws_sns_topic.monitoring["warn"].arn]
  ok_actions    = [aws_sns_topic.monitoring["info"].arn]

  tags = local.common_tags
}

# --- ALB (Web tier) alarms ---

resource "aws_cloudwatch_metric_alarm" "alb_5xx_high" {
  alarm_name          = "${var.environment}-alb-web-5xx-high"
  alarm_description   = "ALB 5xx errors > 10 in 5min"
  comparison_operator = "GreaterThanThreshold"
  evaluation_periods  = 2
  metric_name         = "HTTPCode_ELB_5XX_Count"
  namespace           = "AWS/ApplicationELB"
  period              = 300
  statistic           = "Sum"
  threshold           = 10
  treat_missing_data  = "notBreaching"

  dimensions = {
    LoadBalancer = module.alb.arn_suffix
  }

  alarm_actions = [aws_sns_topic.monitoring["warn"].arn]
  ok_actions    = [aws_sns_topic.monitoring["info"].arn]

  tags = local.common_tags
}

resource "aws_cloudwatch_metric_alarm" "alb_target_unhealthy" {
  alarm_name          = "${var.environment}-alb-web-unhealthy-targets"
  alarm_description   = "ALB unhealthy targets >= 1"
  comparison_operator = "GreaterThanOrEqualToThreshold"
  evaluation_periods  = 2
  metric_name         = "UnHealthyHostCount"
  namespace           = "AWS/ApplicationELB"
  period              = 60
  statistic           = "Maximum"
  threshold           = 1
  treat_missing_data  = "missing"

  dimensions = {
    LoadBalancer  = module.alb.arn_suffix
    TargetGroup   = module.alb.target_groups["app"].arn_suffix
  }

  alarm_actions = [aws_sns_topic.monitoring["crit"].arn]
  ok_actions    = [aws_sns_topic.monitoring["info"].arn]

  tags = local.common_tags
}

resource "aws_cloudwatch_metric_alarm" "alb_response_time" {
  alarm_name          = "${var.environment}-alb-web-response-time-high"
  alarm_description   = "ALB target response time > 3s"
  comparison_operator = "GreaterThanThreshold"
  evaluation_periods  = 3
  metric_name         = "TargetResponseTime"
  namespace           = "AWS/ApplicationELB"
  period              = 300
  statistic           = "Average"
  threshold           = 3
  treat_missing_data  = "missing"

  dimensions = {
    LoadBalancer = module.alb.arn_suffix
  }

  alarm_actions = [aws_sns_topic.monitoring["warn"].arn]
  ok_actions    = [aws_sns_topic.monitoring["info"].arn]

  tags = local.common_tags
}
