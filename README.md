# ecs-ops

**Live site:** https://gerardrecinto.github.io/ecs-ops/

A Terraform module for an ECS Fargate service behind an HTTPS load balancer. A bad deploy rolls itself back, tasks stay private, secrets are injected at start, and the service scales on CPU.

## Use it

```hcl
module "web" {
  source             = "github.com/gerardrecinto/ecs-ops//modules/ecs-service"
  name               = "web"
  vpc_id             = "vpc-..."
  public_subnet_ids  = ["subnet-...", "subnet-..."]
  private_subnet_ids = ["subnet-...", "subnet-..."]
  certificate_arn    = "arn:aws:acm:..."
  container_image    = "111122223333.dkr.ecr.us-west-2.amazonaws.com/web:1.0.0"
  secrets            = { DB_PASSWORD = "arn:aws:secretsmanager:..." }
}
```

`examples/basic` is a full example with placeholder ids. The module does not create a VPC. Push the image to the ECR repository it creates (`ecr_repository_url` output), then set `container_image` to that tag.

## What it sets up

| Concern | Behavior |
|---|---|
| Deploys | Circuit breaker with rollback. Minimum healthy 100%, maximum 200%, so a deploy never drops capacity. |
| Network | Tasks in private subnets with no public IP. Only the load balancer security group can reach them. HTTP redirects to HTTPS. TLS 1.3 policy by default. |
| Images | ECR with immutable tags, scan on push, keeps the last 30. The `latest` tag is rejected. |
| Secrets | `secrets` maps an env var to a Secrets Manager ARN. The execution role can read only those ARNs. |
| Identity | Separate execution and task roles. The task role starts with no permissions. |
| Scaling | Target tracking on CPU (60% default), 2 to 6 tasks, slow scale-in. Autoscaling owns the count after the first apply. |
| Logs and alarms | Log group with retention. Alarms on target 5xx, unhealthy targets and running tasks below desired. |
| Guardrails | At least two tasks and two subnets per tier, enforced by variable validation. |

## Checks

```bash
cd modules/ecs-service
terraform init -backend=false && terraform test    # Terraform 1.7 or newer, no AWS account
```

Six plan-only tests run with a mocked AWS provider: rollback on, full capacity kept, tasks private, ECR immutable and scanned, secrets scoped to the listed ARNs, and two bad inputs rejected (`latest` image, one task). CI also runs `terraform fmt` and `terraform validate` on the example.

## Not covered

- It has not been applied to a real AWS account, so nothing here shows a live rollback or a scale-out event. The tests check the configuration, not runtime behavior.
- Fargate only. No EC2 capacity providers, service discovery, or blue/green with CodeDeploy.
- Tasks need outbound HTTPS to pull images and reach AWS APIs. Replace that rule with VPC endpoints where you have them.
- The module started from the ECS module in [platform-change-kit](https://github.com/gerardrecinto/platform-change-kit). This repo adds ECR, autoscaling, secrets injection and the plan tests.
