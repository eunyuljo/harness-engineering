output "vpc_id" {
  description = "VPC ID"
  value       = module.vpc.vpc_id
}

output "alb_dns_name" {
  description = "ALB DNS name (Web tier endpoint)"
  value       = module.alb.dns_name
}

output "app_instance_id" {
  description = "App tier EC2 instance ID"
  value       = module.app.id
}

output "rds_endpoint" {
  description = "RDS endpoint (DB tier)"
  value       = module.rds.db_instance_endpoint
}

output "sns_topic_arns" {
  description = "SNS topic ARNs by severity"
  value = {
    for k, v in aws_sns_topic.monitoring : k => v.arn
  }
}

output "cloudwatch_alarm_names" {
  description = "CloudWatch alarm names"
  value = [
    aws_cloudwatch_metric_alarm.ec2_cpu_high.alarm_name,
    aws_cloudwatch_metric_alarm.ec2_status_failed.alarm_name,
    aws_cloudwatch_metric_alarm.rds_cpu_high.alarm_name,
    aws_cloudwatch_metric_alarm.rds_storage_low.alarm_name,
    aws_cloudwatch_metric_alarm.rds_conn_high.alarm_name,
    aws_cloudwatch_metric_alarm.alb_5xx_high.alarm_name,
    aws_cloudwatch_metric_alarm.alb_target_unhealthy.alarm_name,
    aws_cloudwatch_metric_alarm.alb_response_time.alarm_name,
  ]
}
