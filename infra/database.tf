data "aws_vpc" "default" {
  default = true
}

# Two private subnets: their route table has no path to the internet
resource "aws_subnet" "private" {
  for_each          = { "ap-south-1a" = 96, "ap-south-1b" = 97 }
  vpc_id            = data.aws_vpc.default.id
  availability_zone = each.key
  cidr_block        = cidrsubnet(data.aws_vpc.default.cidr_block, 8, each.value)
  tags              = { Name = "cloudlaunch-private-${each.key}" }
}

resource "aws_route_table" "private" {
  vpc_id = data.aws_vpc.default.id
}

resource "aws_route_table_association" "private" {
  for_each       = aws_subnet.private
  subnet_id      = each.value.id
  route_table_id = aws_route_table.private.id
}

# Only the web servers can reach the database
resource "aws_security_group" "db" {
  name_prefix = "cloudlaunch-db-"

  ingress {
    from_port       = 5432
    to_port         = 5432
    protocol        = "tcp"
    security_groups = [aws_security_group.web.id]
  }
}

resource "aws_db_subnet_group" "db" {
  name       = "cloudlaunch"
  subnet_ids = [for s in aws_subnet.private : s.id]
}

resource "aws_db_instance" "db" {
  identifier                  = "cloudlaunch"
  engine                      = "postgres"
  instance_class              = "db.t4g.micro"
  allocated_storage           = 20
  db_name                     = "cloudlaunch"
  username                    = "appadmin"
  manage_master_user_password = true # AWS creates the password and keeps it in Secrets Manager
  db_subnet_group_name        = aws_db_subnet_group.db.name
  vpc_security_group_ids      = [aws_security_group.db.id]
  publicly_accessible         = false
  storage_encrypted           = true
  backup_retention_period     = 0    # practice only: no backups
  skip_final_snapshot         = true # lets destroy finish cleanly
}

# Permission for the servers to read that one password and nothing else
resource "aws_iam_role" "web" {
  name_prefix = "cloudlaunch-"
  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect    = "Allow"
      Principal = { Service = "ec2.amazonaws.com" }
      Action    = "sts:AssumeRole"
    }]
  })
}

resource "aws_iam_role_policy" "read_secret" {
  name = "read-db-password"
  role = aws_iam_role.web.id
  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect   = "Allow"
      Action   = "secretsmanager:GetSecretValue"
      Resource = aws_db_instance.db.master_user_secret[0].secret_arn
    }]
  })
}

resource "aws_iam_instance_profile" "web" {
  name_prefix = "cloudlaunch-"
  role        = aws_iam_role.web.name
}
