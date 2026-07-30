variable "aws_region" {
  description = "AWS region for 北辰 staging (Tech Spec §4.5 — ap-southeast-1)."
  type        = string
  default     = "ap-southeast-1"
}

variable "environment" {
  description = "Deployment environment name."
  type        = string
  default     = "staging"
}

variable "project_name" {
  description = "Short project prefix for resource names."
  type        = string
  default     = "beichen"
}

variable "vpc_cidr" {
  description = "VPC CIDR for staging."
  type        = string
  default     = "10.20.0.0/16"
}

variable "db_name" {
  description = "PostgreSQL database name."
  type        = string
  default     = "beichen"
}

variable "db_username" {
  description = "PostgreSQL master username (password lives in Secrets Manager)."
  type        = string
  default     = "beichen"
}

variable "api_image" {
  description = "ECR image URI for the FastAPI service (set at apply time)."
  type        = string
  default     = ""
}

variable "api_cpu" {
  type    = number
  default = 512
}

variable "api_memory" {
  type    = number
  default = 1024
}

variable "api_desired_count" {
  type    = number
  default = 1
}

variable "share_assets_domain" {
  description = "Optional custom domain for CloudFront share assets."
  type        = string
  default     = ""
}

variable "sentry_dsn_secret_arn" {
  description = "Optional Secrets Manager ARN holding SENTRY_DSN (leave empty to skip wiring)."
  type        = string
  default     = ""
}
