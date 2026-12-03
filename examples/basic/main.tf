terraform {
  required_version = ">= 1.5.0"
  required_providers {
    aws = { source = "hashicorp/aws", version = "~> 5.0" }
  }
}

provider "aws" {
  region = "us-west-2"
}

# Replace the ids with your own VPC, subnets and certificate. Nothing here creates a network.
module "web" {
  source = "../../modules/ecs-service"

  name               = "web"
  vpc_id             = "vpc-0123456789abcdef0"
  public_subnet_ids  = ["subnet-0aaa0000000000001", "subnet-0aaa0000000000002"]
  private_subnet_ids = ["subnet-0bbb0000000000001", "subnet-0bbb0000000000002"]
  certificate_arn    = "arn:aws:acm:us-west-2:111122223333:certificate/00000000-0000-0000-0000-000000000000"
  container_image    = "111122223333.dkr.ecr.us-west-2.amazonaws.com/web:1.0.0"
  secrets            = { DB_PASSWORD = "arn:aws:secretsmanager:us-west-2:111122223333:secret:web-db-AbCdEf" }
}

output "url" {
  value = module.web.alb_dns_name
}
