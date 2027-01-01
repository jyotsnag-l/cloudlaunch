terraform {
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 6.0"
    }
  }
}

provider "aws" {
  region = "ap-south-1" # Mumbai
}

variable "repo_url" {
  description = "HTTPS address of your PUBLIC GitHub repo"
  type        = string
}

locals {
  zones = toset(["ap-south-1a", "ap-south-1b"])
}

data "aws_ssm_parameter" "ubuntu" {
  name = "/aws/service/canonical/ubuntu/server/24.04/stable/current/amd64/hvm/ebs-gp3/ami-id"
}

# The ready-made network in your account: one subnet in each zone
data "aws_subnet" "zone" {
  for_each          = local.zones
  availability_zone = each.key
  default_for_az    = true
}

# Firewall 1: anyone can reach the load balancer
resource "aws_security_group" "lb" {
  name_prefix = "cloudlaunch-lb-"

  ingress {
    from_port   = 80
    to_port     = 80
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }

  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }
}

# Firewall 2: only the load balancer can reach the servers
resource "aws_security_group" "web" {
  name_prefix = "cloudlaunch-web-"

  ingress {
    from_port       = 80
    to_port         = 80
    protocol        = "tcp"
    security_groups = [aws_security_group.lb.id]
  }

  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }
}

# One server in each zone
resource "aws_instance" "web" {
  for_each                    = local.zones
  ami                         = data.aws_ssm_parameter.ubuntu.value
  instance_type               = "t3.micro"
  subnet_id                   = data.aws_subnet.zone[each.key].id
  vpc_security_group_ids      = [aws_security_group.web.id]
  associate_public_ip_address = true # needed to download Docker and your code
  iam_instance_profile        = aws_iam_instance_profile.web.name
  user_data = templatefile("${path.module}/setup.sh.tftpl", {
    repo_url   = var.repo_url
    db_host    = aws_db_instance.db.address
    secret_arn = aws_db_instance.db.master_user_secret[0].secret_arn
  })
  user_data_replace_on_change = true

  metadata_options {
    http_tokens = "required"
    http_put_response_hop_limit = 2 # lets the container use the server's permission
  }

  depends_on = [aws_iam_role_policy.read_secret]

  tags = {
    Name = "cloudlaunch-${each.key}"
  }

  lifecycle {
    ignore_changes = [ami]
  }
}

resource "aws_lb" "web" {
  name               = "cloudlaunch"
  load_balancer_type = "application"
  security_groups    = [aws_security_group.lb.id]
  subnets            = [for s in data.aws_subnet.zone : s.id]
}

# The group of servers, and how to tell whether each one works
resource "aws_lb_target_group" "web" {
  name     = "cloudlaunch"
  port     = 80
  protocol = "HTTP"
  vpc_id   = data.aws_subnet.zone["ap-south-1a"].vpc_id

  deregistration_delay = 30

  health_check {
    path                = "/health"
    interval            = 10
    timeout             = 5
    healthy_threshold   = 2
    unhealthy_threshold = 2
  }
}

resource "aws_lb_target_group_attachment" "web" {
  for_each         = aws_instance.web
  target_group_arn = aws_lb_target_group.web.arn
  target_id        = each.value.id
  port             = 80
}

resource "aws_lb_listener" "http" {
  load_balancer_arn = aws_lb.web.arn
  port              = 80
  protocol          = "HTTP"

  default_action {
    type             = "forward"
    target_group_arn = aws_lb_target_group.web.arn
  }
}

output "website" {
  value = "http://${aws_lb.web.dns_name}"
}
