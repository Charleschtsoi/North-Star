# 北辰 staging stack — ECS Fargate API + Postgres 16 + Redis 7 + S3/CloudFront.
# Apply only with a real AWS account and filled tfvars; no secrets are committed.

data "aws_availability_zones" "available" {
  state = "available"
}

locals {
  name_prefix = "${var.project_name}-${var.environment}"
  azs         = slice(data.aws_availability_zones.available.names, 0, 2)
}

resource "aws_vpc" "main" {
  cidr_block           = var.vpc_cidr
  enable_dns_hostnames = true
  enable_dns_support   = true

  tags = {
    Name = "${local.name_prefix}-vpc"
  }
}

resource "aws_internet_gateway" "main" {
  vpc_id = aws_vpc.main.id
  tags   = { Name = "${local.name_prefix}-igw" }
}

resource "aws_subnet" "public" {
  count                   = 2
  vpc_id                  = aws_vpc.main.id
  cidr_block              = cidrsubnet(var.vpc_cidr, 4, count.index)
  availability_zone       = local.azs[count.index]
  map_public_ip_on_launch = true
  tags                    = { Name = "${local.name_prefix}-public-${count.index}" }
}

resource "aws_subnet" "private" {
  count             = 2
  vpc_id            = aws_vpc.main.id
  cidr_block        = cidrsubnet(var.vpc_cidr, 4, count.index + 2)
  availability_zone = local.azs[count.index]
  tags              = { Name = "${local.name_prefix}-private-${count.index}" }
}

resource "aws_eip" "nat" {
  domain = "vpc"
  tags   = { Name = "${local.name_prefix}-nat-eip" }
}

resource "aws_nat_gateway" "main" {
  allocation_id = aws_eip.nat.id
  subnet_id     = aws_subnet.public[0].id
  tags          = { Name = "${local.name_prefix}-nat" }
  depends_on    = [aws_internet_gateway.main]
}

resource "aws_route_table" "public" {
  vpc_id = aws_vpc.main.id
  route {
    cidr_block = "0.0.0.0/0"
    gateway_id = aws_internet_gateway.main.id
  }
  tags = { Name = "${local.name_prefix}-public-rt" }
}

resource "aws_route_table_association" "public" {
  count          = length(aws_subnet.public)
  subnet_id      = aws_subnet.public[count.index].id
  route_table_id = aws_route_table.public.id
}

resource "aws_route_table" "private" {
  vpc_id = aws_vpc.main.id
  route {
    cidr_block     = "0.0.0.0/0"
    nat_gateway_id = aws_nat_gateway.main.id
  }
  tags = { Name = "${local.name_prefix}-private-rt" }
}

resource "aws_route_table_association" "private" {
  count          = length(aws_subnet.private)
  subnet_id      = aws_subnet.private[count.index].id
  route_table_id = aws_route_table.private.id
}

# Created early so RDS/Redis can allow ingress without ECS circular dependency.
resource "aws_security_group" "ecs_tasks" {
  name        = "${local.name_prefix}-ecs-tasks"
  description = "ECS Fargate tasks for NorthStar API"
  vpc_id      = aws_vpc.main.id

  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }

  tags = { Name = "${local.name_prefix}-ecs-tasks" }
}

module "secrets" {
  source      = "../modules/secrets"
  name_prefix = local.name_prefix
  db_username = var.db_username
  db_name     = var.db_name
}

module "rds_postgres" {
  source                     = "../modules/rds_postgres"
  name_prefix                = local.name_prefix
  vpc_id                     = aws_vpc.main.id
  subnet_ids                 = aws_subnet.private[*].id
  db_name                    = var.db_name
  db_username                = var.db_username
  db_password_secret_arn     = module.secrets.db_password_secret_arn
  allowed_security_group_ids = [aws_security_group.ecs_tasks.id]
}

module "elasticache_redis" {
  source                     = "../modules/elasticache_redis"
  name_prefix                = local.name_prefix
  vpc_id                     = aws_vpc.main.id
  subnet_ids                 = aws_subnet.private[*].id
  allowed_security_group_ids = [aws_security_group.ecs_tasks.id]
}

module "s3_cdn" {
  source      = "../modules/s3_cdn"
  name_prefix = local.name_prefix
  domain_name = var.share_assets_domain
}

module "monitoring" {
  source      = "../modules/monitoring"
  name_prefix = local.name_prefix
  aws_region  = var.aws_region
}

module "ecs_api" {
  source                = "../modules/ecs_api"
  name_prefix           = local.name_prefix
  aws_region            = var.aws_region
  vpc_id                = aws_vpc.main.id
  private_subnet_ids    = aws_subnet.private[*].id
  public_subnet_ids     = aws_subnet.public[*].id
  container_image       = var.api_image
  cpu                   = var.api_cpu
  memory                = var.api_memory
  desired_count         = var.api_desired_count
  database_secret_arn   = module.secrets.app_env_secret_arn
  sentry_dsn_secret_arn = var.sentry_dsn_secret_arn != "" ? var.sentry_dsn_secret_arn : module.secrets.sentry_dsn_secret_arn
  cloudwatch_log_group  = module.monitoring.api_log_group_name
  redis_url             = "redis://${module.elasticache_redis.primary_endpoint_address}:6379/0"
  task_security_group_id = aws_security_group.ecs_tasks.id
  rds_address           = module.rds_postgres.address
  db_name               = var.db_name
  db_username           = var.db_username
}
