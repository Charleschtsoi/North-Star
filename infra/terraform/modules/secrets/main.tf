# Staging secrets — values are placeholders; rotate via AWS Console / CLI.
# Never commit real secret values.

resource "random_password" "db" {
  length           = 32
  special          = true
  override_special = "!#$%&*()-_=+[]{}<>:?"
}

resource "random_password" "jwt" {
  length  = 48
  special = false
}

resource "aws_secretsmanager_secret" "db_password" {
  name                    = "${var.name_prefix}/db-password"
  description             = "PostgreSQL master password for 北辰 ${var.name_prefix}"
  recovery_window_in_days = 7
}

resource "aws_secretsmanager_secret_version" "db_password" {
  secret_id     = aws_secretsmanager_secret.db_password.id
  secret_string = random_password.db.result
}

resource "aws_secretsmanager_secret" "app_env" {
  name                    = "${var.name_prefix}/app-env"
  description             = "NorthStar API environment secrets (staging)"
  recovery_window_in_days = 7
}

resource "aws_secretsmanager_secret_version" "app_env" {
  secret_id = aws_secretsmanager_secret.app_env.id
  secret_string = jsonencode({
    DB_USERNAME  = var.db_username
    DB_NAME      = var.db_name
    DB_PASSWORD  = random_password.db.result
    JWT_SECRET   = random_password.jwt.result
    JWT_ALGORITHM = "HS256"
  })
}

resource "aws_secretsmanager_secret" "sentry_dsn" {
  name                    = "${var.name_prefix}/sentry-dsn"
  description             = "Sentry DSN for NorthStar API (set value after project creation)"
  recovery_window_in_days = 7
}

resource "aws_secretsmanager_secret_version" "sentry_dsn" {
  secret_id     = aws_secretsmanager_secret.sentry_dsn.id
  secret_string = "REPLACE_ME_AFTER_SENTRY_PROJECT_CREATED"
}

variable "name_prefix" {
  type = string
}

variable "db_username" {
  type = string
}

variable "db_name" {
  type = string
}

output "db_password_secret_arn" {
  value = aws_secretsmanager_secret.db_password.arn
}

output "app_env_secret_arn" {
  value = aws_secretsmanager_secret.app_env.arn
}

output "sentry_dsn_secret_arn" {
  value = aws_secretsmanager_secret.sentry_dsn.arn
}

terraform {
  required_providers {
    aws = {
      source = "hashicorp/aws"
    }
    random = {
      source = "hashicorp/random"
    }
  }
}
