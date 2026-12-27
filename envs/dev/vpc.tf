data "aws_availability_zones" "available" {
  filter {
    name   = "opt-in-status"
    values = ["opt-in-not-required"]
  }
}

locals {
  azs = slice(data.aws_availability_zones.available.names, 0, 3)

  tags = {
    Project     = "eks-platform"
    Environment = var.environment
    ManagedBy   = "terraform"
  }
}

module "vpc" {
  source  = "terraform-aws-modules/vpc/aws"
  version = "~> 6.9"

  name = "${var.cluster_name}-vpc"
  cidr = var.vpc_cidr
  azs  = local.azs

  # Large private subnets so pods do not run out of IP addresses
  private_subnets  = [for i in range(3) : cidrsubnet(var.vpc_cidr, 3, i)]       # /19
  public_subnets   = [for i in range(3) : cidrsubnet(var.vpc_cidr, 8, i + 96)]  # /24
  database_subnets = [for i in range(3) : cidrsubnet(var.vpc_cidr, 8, i + 100)] # /24
  intra_subnets    = [for i in range(3) : cidrsubnet(var.vpc_cidr, 8, i + 104)] # /24, control plane ENIs

  enable_nat_gateway     = true
  single_nat_gateway     = var.single_nat_gateway
  one_nat_gateway_per_az = !var.single_nat_gateway

  public_subnet_tags = {
    "kubernetes.io/role/elb" = 1
  }

  private_subnet_tags = {
    "kubernetes.io/role/internal-elb" = 1
    "karpenter.sh/discovery"          = var.cluster_name
  }
}

# Free gateway endpoint: S3 traffic (including ECR image layers) skips the NAT gateway
resource "aws_vpc_endpoint" "s3" {
  vpc_id            = module.vpc.vpc_id
  service_name      = "com.amazonaws.${var.region}.s3"
  vpc_endpoint_type = "Gateway"
  route_table_ids   = module.vpc.private_route_table_ids
}
