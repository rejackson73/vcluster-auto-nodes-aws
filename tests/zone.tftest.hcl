mock_provider "aws" {
  mock_data "aws_ami" {
    defaults = { id = "ami-12345678" }
  }
}
mock_provider "null" {}

override_data {
  target = data.aws_subnet.private["subnet-a"]
  values = { availability_zone = "eu-central-1a" }
}
override_data {
  target = data.aws_subnet.private["subnet-b"]
  values = { availability_zone = "eu-central-1b" }
}

run "no_zone_request" {
  command = apply
  variables {
    vcluster = {
      instance           = { metadata = { name = "inference-demo", namespace = "p-default" } }
      networkEnvironment = { outputs = { infrastructure = { private_subnet_ids = ["subnet-a", "subnet-b"], security_group_id = "sg-1", instance_profile_name = "profile" } } }
      nodeType           = { spec = { properties = { "instance-type" = "t3.xlarge" } } }
      nodeClaim = { spec = { requirements = [{ key = "node.kubernetes.io/instance-type", operator = "In", values = ["aws-ec2.t3.xlarge"] }] } }
      properties         = { region = "eu-central-1" }
      userData           = ""
    }
  }
  assert {
    condition     = contains(["subnet-a", "subnet-b"], aws_instance.this.subnet_id)
    error_message = "no zone requested: any subnet is fine"
  }
}

run "claim_without_requirements" {
  command = apply
  variables {
    vcluster = {
      instance           = { metadata = { name = "inference-demo", namespace = "p-default" } }
      networkEnvironment = { outputs = { infrastructure = { private_subnet_ids = ["subnet-a", "subnet-b"], security_group_id = "sg-1", instance_profile_name = "profile" } } }
      nodeType           = { spec = { properties = { "instance-type" = "t3.xlarge" } } }
      nodeClaim = { spec = {} }
      properties         = { region = "eu-central-1" }
      userData           = ""
    }
  }
  assert {
    condition     = contains(["subnet-a", "subnet-b"], aws_instance.this.subnet_id)
    error_message = "claim with no requirements list: any subnet"
  }
}

run "zone_b" {
  command = apply
  variables {
    vcluster = {
      instance           = { metadata = { name = "inference-demo", namespace = "p-default" } }
      networkEnvironment = { outputs = { infrastructure = { private_subnet_ids = ["subnet-a", "subnet-b"], security_group_id = "sg-1", instance_profile_name = "profile" } } }
      nodeType           = { spec = { properties = { "instance-type" = "t3.xlarge" } } }
      nodeClaim = { spec = { requirements = [{ key = "node.kubernetes.io/instance-type", operator = "In", values = ["aws-ec2.t3.xlarge"] }, { key = "topology.kubernetes.io/zone", operator = "In", values = ["eu-central-1b"] }] } }
      properties         = { region = "eu-central-1" }
      userData           = ""
    }
  }
  assert {
    condition     = aws_instance.this.subnet_id == "subnet-b"
    error_message = "zone b requested but subnet is not in b"
  }
}

run "zone_a" {
  command = apply
  variables {
    vcluster = {
      instance           = { metadata = { name = "inference-demo", namespace = "p-default" } }
      networkEnvironment = { outputs = { infrastructure = { private_subnet_ids = ["subnet-a", "subnet-b"], security_group_id = "sg-1", instance_profile_name = "profile" } } }
      nodeType           = { spec = { properties = { "instance-type" = "t3.xlarge" } } }
      nodeClaim = { spec = { requirements = [{ key = "node.kubernetes.io/instance-type", operator = "In", values = ["aws-ec2.t3.xlarge"] }, { key = "topology.kubernetes.io/zone", operator = "In", values = ["eu-central-1a"] }] } }
      properties         = { region = "eu-central-1" }
      userData           = ""
    }
  }
  assert {
    condition     = aws_instance.this.subnet_id == "subnet-a"
    error_message = "zone a requested but subnet is not in a"
  }
}

run "zones_a_and_b" {
  command = apply
  variables {
    vcluster = {
      instance           = { metadata = { name = "inference-demo", namespace = "p-default" } }
      networkEnvironment = { outputs = { infrastructure = { private_subnet_ids = ["subnet-a", "subnet-b"], security_group_id = "sg-1", instance_profile_name = "profile" } } }
      nodeType           = { spec = { properties = { "instance-type" = "t3.xlarge" } } }
      nodeClaim = { spec = { requirements = [{ key = "topology.kubernetes.io/zone", operator = "In", values = ["eu-central-1a", "eu-central-1b"] }] } }
      properties         = { region = "eu-central-1" }
      userData           = ""
    }
  }
  assert {
    condition     = contains(["subnet-a", "subnet-b"], aws_instance.this.subnet_id)
    error_message = "either zone is fine"
  }
}

run "other_operator_ignored" {
  command = apply
  variables {
    vcluster = {
      instance           = { metadata = { name = "inference-demo", namespace = "p-default" } }
      networkEnvironment = { outputs = { infrastructure = { private_subnet_ids = ["subnet-a", "subnet-b"], security_group_id = "sg-1", instance_profile_name = "profile" } } }
      nodeType           = { spec = { properties = { "instance-type" = "t3.xlarge" } } }
      nodeClaim = { spec = { requirements = [{ key = "topology.kubernetes.io/zone", operator = "NotIn", values = ["eu-central-1a"] }] } }
      properties         = { region = "eu-central-1" }
      userData           = ""
    }
  }
  assert {
    condition     = contains(["subnet-a", "subnet-b"], aws_instance.this.subnet_id)
    error_message = "NotIn is not handled; must not break placement"
  }
}

run "zone_without_subnet_fails_clearly" {
  command = apply
  variables {
    vcluster = {
      instance           = { metadata = { name = "inference-demo", namespace = "p-default" } }
      networkEnvironment = { outputs = { infrastructure = { private_subnet_ids = ["subnet-a", "subnet-b"], security_group_id = "sg-1", instance_profile_name = "profile" } } }
      nodeType           = { spec = { properties = { "instance-type" = "t3.xlarge" } } }
      nodeClaim = { spec = { requirements = [{ key = "topology.kubernetes.io/zone", operator = "In", values = ["eu-central-1c"] }] } }
      properties         = { region = "eu-central-1" }
      userData           = ""
    }
  }
  expect_failures = [aws_instance.this]
}
