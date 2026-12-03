# Plan-only checks with a mocked AWS provider. No account and no credentials needed. Needs Terraform 1.7 or newer.
mock_provider "aws" {
  mock_data "aws_region" {
    defaults = { name = "us-west-2" }
  }
  mock_data "aws_iam_policy_document" {
    defaults = { json = "{\"Version\":\"2012-10-17\",\"Statement\":[{\"Effect\":\"Allow\",\"Action\":\"sts:AssumeRole\",\"Resource\":\"*\"}]}" }
  }
}

variables {
  name               = "web"
  vpc_id             = "vpc-1"
  public_subnet_ids  = ["subnet-a", "subnet-b"]
  private_subnet_ids = ["subnet-c", "subnet-d"]
  certificate_arn    = "arn:aws:acm:us-west-2:111122223333:certificate/x"
  container_image    = "111122223333.dkr.ecr.us-west-2.amazonaws.com/web:1.0.0"
}

run "rollback_on_failed_deploy" {
  command = plan
  assert {
    condition     = aws_ecs_service.this.deployment_circuit_breaker[0].enable && aws_ecs_service.this.deployment_circuit_breaker[0].rollback
    error_message = "Circuit breaker with rollback must be on."
  }
  assert {
    condition     = aws_ecs_service.this.deployment_minimum_healthy_percent == 100
    error_message = "A deploy must never drop below full capacity."
  }
}

run "tasks_are_private" {
  command = plan
  assert {
    condition     = aws_ecs_service.this.network_configuration[0].assign_public_ip == false
    error_message = "Tasks must not get public IPs."
  }
}

run "images_are_immutable_and_scanned" {
  command = plan
  assert {
    condition     = aws_ecr_repository.this.image_tag_mutability == "IMMUTABLE" && aws_ecr_repository.this.image_scanning_configuration[0].scan_on_push
    error_message = "ECR tags must be immutable and scanned on push."
  }
}

run "secrets_are_injected_not_inlined" {
  command = plan
  variables {
    secrets = { DB_PASSWORD = "arn:aws:secretsmanager:us-west-2:111122223333:secret:db-AbCdEf" }
  }
  assert {
    condition     = length(aws_iam_role_policy.read_secrets) == 1
    error_message = "The execution role needs read access to exactly the listed secrets."
  }
}

run "latest_tag_rejected" {
  command = plan
  variables {
    container_image = "111122223333.dkr.ecr.us-west-2.amazonaws.com/web:latest"
  }
  expect_failures = [var.container_image]
}

run "single_task_rejected" {
  command = plan
  variables {
    desired_count = 1
  }
  expect_failures = [var.desired_count]
}
