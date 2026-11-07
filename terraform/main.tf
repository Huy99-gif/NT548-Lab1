# 1. VPC + Subnets + Internet Gateway + Default SG
module "vpc" {
  source = "./module/vpc"

  name                = "lab01"
  vpc_cidr            = var.vpc_cidr
  public_subnet_cidr  = var.public_subnet_cidr
  private_subnet_cidr = var.private_subnet_cidr
  az                  = "${var.region}a"
}

# 2. NAT Gateway (nằm ở Public Subnet)
module "nat" {
  source = "./module/nat"

  name             = "lab01"
  public_subnet_id = module.vpc.public_subnet_id

  depends_on = [module.vpc] # đảm bảo IGW đã gắn vào VPC
}

# 3. Route Tables (Public -> IGW, Private -> NAT)
module "route_tables" {
  source = "./module/route_tables"

  name              = "lab01"
  vpc_id            = module.vpc.vpc_id
  igw_id            = module.vpc.igw_id
  nat_gateway_id    = module.nat.nat_gateway_id
  public_subnet_id  = module.vpc.public_subnet_id
  private_subnet_id = module.vpc.private_subnet_id
}

# 4. Security Groups
module "security_group" {
  source = "./module/security_group"

  name   = "lab01"
  vpc_id = module.vpc.vpc_id
  my_ip  = var.my_ip
}

# 5. EC2
module "public_ec2" {
  source = "./module/ec2"

  name          = "lab01-public-ec2-v2"
  ami_id        = var.ami_id
  instance_type = var.instance_type
  subnet_id     = module.vpc.public_subnet_id
  sg_id         = module.security_group.public_sg_id
  key_name      = var.key_name
}

module "private_ec2" {
  source = "./module/ec2"

  name          = "lab01-private-ec2"
  ami_id        = var.ami_id
  instance_type = var.instance_type
  subnet_id     = module.vpc.private_subnet_id
  sg_id         = module.security_group.private_sg_id
  key_name      = var.key_name

  # Private route table (-> NAT) phải xong trước khi tạo instance
  depends_on = [module.route_tables]
}
