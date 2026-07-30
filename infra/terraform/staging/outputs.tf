output "vpc_id" {
  value = aws_vpc.main.id
}

output "rds_endpoint" {
  description = "PostgreSQL 16 endpoint for staging."
  value       = module.rds_postgres.address
}

output "redis_endpoint" {
  description = "Redis 7 primary endpoint for staging."
  value       = module.elasticache_redis.primary_endpoint_address
}

output "ecs_cluster_name" {
  value = module.ecs_api.cluster_name
}

output "ecs_service_name" {
  value = module.ecs_api.service_name
}

output "api_alb_dns_name" {
  value = module.ecs_api.alb_dns_name
}

output "share_assets_bucket" {
  value = module.s3_cdn.bucket_name
}

output "share_assets_cdn_domain" {
  value = module.s3_cdn.cloudfront_domain_name
}

output "secrets_app_env_arn" {
  description = "Secrets Manager ARN for app env (DB password, JWT, etc.)."
  value       = module.secrets.app_env_secret_arn
}

output "cloudwatch_log_group" {
  value = module.monitoring.api_log_group_name
}
