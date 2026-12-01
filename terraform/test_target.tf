# Internal ALB for the private test target
resource "aws_lb" "test_target" {
  name               = "${var.project_name}-test-target-alb"
  internal           = true
  load_balancer_type = "application"

  subnets         = aws_subnet.private[*].id
  security_groups = [aws_security_group.test_target_alb.id]
}

resource "aws_lb_target_group" "test_target" {
  name        = "${var.project_name}-test-target-tg"
  port        = 4000
  protocol    = "HTTP"
  target_type = "ip"
  vpc_id      = aws_vpc.main.id

  health_check {
    path    = "/health"
    matcher = "200"
  }
}

resource "aws_lb_listener" "test_target" {
  load_balancer_arn = aws_lb.test_target.arn
  port              = 4000
  protocol          = "HTTP"

  default_action {
    type             = "forward"
    target_group_arn = aws_lb_target_group.test_target.arn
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

  load_balancer {
    target_group_arn = aws_lb_target_group.test_target.arn
    container_name   = "test-target"
    container_port   = 4000
  }

  depends_on = [aws_lb_listener.test_target]
}
