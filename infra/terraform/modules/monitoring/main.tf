# CloudWatch + hooks for Datadog/Sentry (agents installed via ECS env / sidecar later).

variable "name_prefix" { type = string }
variable "aws_region" { type = string }

resource "aws_cloudwatch_log_group" "api" {
  name              = "/beichen/${var.name_prefix}/api"
  retention_in_days = 30

  tags = {
    Name        = "${var.name_prefix}-api-logs"
    Observability = "cloudwatch"
  }
}

resource "aws_cloudwatch_log_group" "datadog_agent" {
  name              = "/beichen/${var.name_prefix}/datadog-agent"
  retention_in_days = 14

  tags = {
    Name          = "${var.name_prefix}-datadog-logs"
    Observability = "datadog"
  }
}

# Metric filter placeholder for 5xx rate — Datadog can also scrape via Forwarder.
resource "aws_cloudwatch_log_metric_filter" "api_5xx" {
  name           = "${var.name_prefix}-api-5xx"
  log_group_name = aws_cloudwatch_log_group.api.name
  pattern        = "{ $.status_code = 5* }"

  metric_transformation {
    name      = "Api5xxCount"
    namespace = "NorthStar/${var.name_prefix}"
    value     = "1"
  }
}

resource "aws_cloudwatch_metric_alarm" "api_5xx" {
  alarm_name          = "${var.name_prefix}-api-5xx"
  comparison_operator = "GreaterThanThreshold"
  evaluation_periods  = 1
  metric_name         = "Api5xxCount"
  namespace           = "NorthStar/${var.name_prefix}"
  period              = 60
  statistic           = "Sum"
  threshold           = 5
  alarm_description   = "NorthStar API 5xx spike (wire to SNS/PagerDuty later)"
  treat_missing_data  = "notBreaching"
}

output "api_log_group_name" {
  value = aws_cloudwatch_log_group.api.name
}

output "datadog_log_group_name" {
  value = aws_cloudwatch_log_group.datadog_agent.name
}

output "api_5xx_alarm_name" {
  value = aws_cloudwatch_metric_alarm.api_5xx.alarm_name
}
