data "aws_ami" "ami" {
  most_recent = true
  owners      = ["099720109477"] # Canonical 

  filter {
    name   = "name"
    values = ["ubuntu/images/hvm-ssd-gp3/ubuntu-resolute-26.04-amd64-server-*"]
  }

  filter {
    name   = "virtualization-type"
    values = ["hvm"]
  }

  filter {
    name   = "state"
    values = ["available"]
  }

  filter {
    name   = "architecture"
    values = ["x86_64"]
  }
}

module "validation" {
  source = "./validation"
  region = var.vcluster.properties["region"]
}

# The zone of each private subnet, so a node can be placed in the zone the claim asks for.
data "aws_subnet" "private" {
  for_each = toset(local.private_subnet_ids)
  id       = each.value
}

resource "random_integer" "subnet_index" {
  min = 0
  max = max(length(local.eligible_subnet_ids) - 1, 0)
}

resource "aws_instance" "this" {
  ami                         = data.aws_ami.ami.id
  instance_type               = local.instance_type
  subnet_id                   = local.subnet_id
  vpc_security_group_ids      = [local.security_group_id]
  user_data                   = local.user_data
  user_data_replace_on_change = true

  associate_public_ip_address = false

  root_block_device {
    volume_size           = 100
    volume_type           = "gp3"
    delete_on_termination = true
    encrypted             = true
  }

  private_dns_name_options {
    hostname_type = "resource-name"
  }

  metadata_options {
    http_endpoint               = "enabled"
    http_tokens                 = "required"
    http_put_response_hop_limit = 1 # Restrict IMDS to host network
  }

  iam_instance_profile = local.instance_profile_name

  lifecycle {
    precondition {
      condition     = local.subnet_id != null
      error_message = "No private subnet is in the zone the node claim asks for: ${join(", ", local.requested_zones)}."
    }
  }

  tags = {
    name = format("%s-worker-node", local.vcluster_name)
  }
}
