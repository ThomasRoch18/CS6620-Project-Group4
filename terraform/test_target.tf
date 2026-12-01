# ---------------------------------------
# Cloud Map Private DNS Namespace
# ---------------------------------------

resource "aws_service_discovery_private_dns_namespace" "ush" {
  name        = "ush.local"
  description = "Private service discovery for Unified Security Hub"
  vpc         = aws_vpc.main.id
}

resource "aws_service_discovery_service" "test_target" {
  name = "test-target"

  dns_config {
    namespace_id   = aws_service_discovery_private_dns_namespace.ush.id
    routing_policy = "MULTIVALUE"

    dns_records {
      ttl  = 10
      type = "A"
    }
  }

  health_check_custom_config {
    failure_threshold = 1
  }
}

# ---------------------------------------
# Test Target CloudWatch Logs
# ---------------------------------------

resource "aws_cloudwatch_log_group" "test_target" {
  name              = "/aws/ecs/${var.project_name}-test-target"
  retention_in_days = 14
}

# ---------------------------------------
# Test Target ECS Task Definition
# ---------------------------------------

resource "aws_ecs_task_definition" "test_target" {
  family                   = "${var.project_name}-test-target"
  requires_compatibilities = ["FARGATE"]
  network_mode             = "awsvpc"

  cpu    = "256"
  memory = "512"

  execution_role_arn = local.lab_role_arn
  task_role_arn      = local.lab_role_arn

  runtime_platform {
    operating_system_family = "LINUX"
    cpu_architecture        = "X86_64"
  }

  container_definitions = jsonencode([
    {
      name      = "test-target"
      image     = "${aws_ecr_repository.test_target.repository_url}:latest"
      essential = true

      portMappings = [
        {
          containerPort = 4000
          hostPort      = 4000
          protocol      = "tcp"
        }
      ]

      logConfiguration = {
        logDriver = "awslogs"
        options = {
          "awslogs-group"         = aws_cloudwatch_log_group.test_target.name
          "awslogs-region"        = var.aws_region
          "awslogs-stream-prefix" = "test-target"
        }
      }
    }
  ])
}

# ---------------------------------------
# Private ECS Test Target Service
# ---------------------------------------

resource "aws_ecs_service" "test_target" {
  name            = "${var.project_name}-test-target"
  cluster         = aws_ecs_cluster.pentest.id
  task_definition = aws_ecs_task_definition.test_target.arn

  desired_count = 1
  launch_type   = "FARGATE"

  network_configuration {
    subnets          = aws_subnet.private[*].id
    security_groups  = [aws_security_group.test_target.id]
    assign_public_ip = false
  }

  service_registries {
    registry_arn = aws_service_discovery_service.test_target.arn
  }
}
