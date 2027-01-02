variable "alert_email" {
  description = "Where alarm emails go"
  type        = string
}

# ---------- HTTPS: CloudFront gives a secure address without buying a domain ----------
data "aws_cloudfront_cache_policy" "none" {
  name = "Managed-CachingDisabled"
}

resource "aws_cloudfront_distribution" "web" {
  enabled = true

  origin {
    domain_name = aws_lb.web.dns_name
    origin_id   = "lb"
    custom_origin_config {
      http_port              = 80
      https_port             = 443
      origin_protocol_policy = "http-only"
      origin_ssl_protocols   = ["TLSv1.2"]
    }
  }

  default_cache_behavior {
    target_origin_id       = "lb"
    viewer_protocol_policy = "redirect-to-https"
    allowed_methods        = ["GET", "HEAD"]
    cached_methods         = ["GET", "HEAD"]
    cache_policy_id        = data.aws_cloudfront_cache_policy.none.id
  }

  restrictions {
    geo_restriction {
      restriction_type = "none"
    }
  }

  viewer_certificate {
    cloudfront_default_certificate = true
  }
}

output "secure_website" {
  value = "https://${aws_cloudfront_distribution.web.domain_name}"
}

# ---------- Alarms ----------
resource "aws_sns_topic" "alerts" {
  name = "cloudlaunch-alerts"
}

resource "aws_sns_topic_subscription" "email" {
  topic_arn = aws_sns_topic.alerts.arn
  protocol  = "email"
  endpoint  = var.alert_email
}

locals {
  lb_dimensions = {
    LoadBalancer = aws_lb.web.arn_suffix
    TargetGroup  = aws_lb_target_group.web.arn_suffix
  }
}

resource "aws_cloudwatch_metric_alarm" "unhealthy" {
  alarm_name          = "cloudlaunch-server-unhealthy"
  namespace           = "AWS/ApplicationELB"
  metric_name         = "UnHealthyHostCount"
  dimensions          = local.lb_dimensions
  statistic           = "Maximum"
  period              = 60
  evaluation_periods  = 1
  threshold           = 1
  comparison_operator = "GreaterThanOrEqualToThreshold"
  treat_missing_data  = "notBreaching"
  alarm_actions       = [aws_sns_topic.alerts.arn]
  ok_actions          = [aws_sns_topic.alerts.arn]
}

resource "aws_cloudwatch_metric_alarm" "slow" {
  alarm_name          = "cloudlaunch-slow-responses"
  namespace           = "AWS/ApplicationELB"
  metric_name         = "TargetResponseTime"
  dimensions          = local.lb_dimensions
  statistic           = "Average"
  period              = 60
  evaluation_periods  = 2
  threshold           = 1 # seconds
  comparison_operator = "GreaterThanThreshold"
  treat_missing_data  = "notBreaching"
  alarm_actions       = [aws_sns_topic.alerts.arn]
}

# ---------- Dashboard ----------
resource "aws_cloudwatch_dashboard" "main" {
  dashboard_name = "cloudlaunch"
  dashboard_body = jsonencode({
    widgets = [
      for i, w in [
        { title = "Requests", metric = "RequestCount", stat = "Sum" },
        { title = "Response time (seconds)", metric = "TargetResponseTime", stat = "Average" },
        { title = "Healthy servers", metric = "HealthyHostCount", stat = "Minimum" },
        { title = "Unhealthy servers", metric = "UnHealthyHostCount", stat = "Maximum" },
        ] : {
        type   = "metric"
        x      = (i % 2) * 12
        y      = floor(i / 2) * 6
        width  = 12
        height = 6
        properties = {
          title  = w.title
          region = "ap-south-1"
          stat   = w.stat
          period = 60
          metrics = [["AWS/ApplicationELB", w.metric,
            "LoadBalancer", aws_lb.web.arn_suffix,
          "TargetGroup", aws_lb_target_group.web.arn_suffix]]
        }
      }
    ]
  })
}
