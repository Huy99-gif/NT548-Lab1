# Public EC2: chỉ cho SSH từ IP của bạn
resource "aws_security_group" "public_ec2" {
  name        = "${var.name}-public-ec2-sg"
  description = "SSH from my IP only"
  vpc_id      = var.vpc_id

  ingress {
    description = "SSH from my IP"
    from_port   = 22
    to_port     = 22
    protocol    = "tcp"
    cidr_blocks = [var.my_ip]
  }

  egress {
    description = "Allow all outbound"
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }

  tags = { Name = "${var.name}-public-ec2-sg" }
}

# Private EC2: chỉ cho SSH từ Public EC2 (tham chiếu SG, không dùng IP)
resource "aws_security_group" "private_ec2" {
  name        = "${var.name}-private-ec2-sg"
  description = "SSH from Public EC2 SG only"
  vpc_id      = var.vpc_id

  ingress {
    description     = "SSH from Public EC2"
    from_port       = 22
    to_port         = 22
    protocol        = "tcp"
    security_groups = [aws_security_group.public_ec2.id]
  }

  egress {
    description = "Allow all outbound (ra Internet qua NAT)"
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }

  tags = { Name = "${var.name}-private-ec2-sg" }
}
