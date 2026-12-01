# ---------------------------------------
# ECR - SAST Docker Repository
# ---------------------------------------
resource "aws_ecr_repository" "sast" {
  name                 = local.resource_names.sast_ecr
  image_tag_mutability = "MUTABLE"
  force_delete         = false

  image_scanning_configuration {
    scan_on_push = true
  }

  encryption_configuration {
    encryption_type = "AES256"
  }

  tags = {
    Name = "${var.project_name}-sast"
  }
}

# ---------------------------------------
# ECR - PenTest Docker Repository
# ---------------------------------------
resource "aws_ecr_repository" "pentest" {
  name                 = local.resource_names.pentest_ecr
  image_tag_mutability = "MUTABLE"
  force_delete         = false

  image_scanning_configuration {
    scan_on_push = true
  }

  encryption_configuration {
    encryption_type = "AES256"
  }

  tags = {
    Name = "${var.project_name}-pentest"
  }
}

# ---------------------------------------
# ECS Cluster - PenTest Workers
# ---------------------------------------
resource "aws_ecs_cluster" "pentest" {
  name = local.resource_names.ecs_cluster

  setting {
    name  = "containerInsights"
    value = "disabled"
  }

  tags = {
    Name = "${var.project_name}-pentest-cluster"
  }
}

# ---------------------------------------
# ECS Fargate PenTest Task Definition
# ---------------------------------------

resource "aws_ecs_task_definition" "pentest" {
  family                   = "${var.project_name}-pentest-worker"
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
      name      = "pentest-worker"
      image     = "${aws_ecr_repository.pentest.repository_url}:latest"
      essential = true

      environment = [
        {
          name  = "TABLE_NAME"
          value = aws_dynamodb_table.jobs.name
        },
        {
          name  = "BUCKET_NAME"
          value = local.resource_names.artifacts_bucket
        }
      ]

      logConfiguration = {
        logDriver = "awslogs"

        options = {
          "awslogs-group"         = aws_cloudwatch_log_group.pentest.name
          "awslogs-region"        = var.aws_region
          "awslogs-stream-prefix" = "pentest"
        }
      }
    }
  ])

  tags = {
    Name = "${var.project_name}-pentest-task"
  }
}

resource "aws_ecr_repository" "test_target" {
  name                 = local.resource_names.test_target_ecr
  image_tag_mutability = "MUTABLE"

  image_scanning_configuration {
    scan_on_push = true
  }

  encryption_configuration {
    encryption_type = "AES256"
  }
}

