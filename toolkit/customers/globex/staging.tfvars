customer      = "globex"
environment   = "staging"
region        = "us-east-1"
vpc_cidr      = "10.51.0.0/16"
instance_type = "t3.small"
admin_cidrs   = ["198.51.100.0/24"]
app_ref       = "v1.0.0" # dev follows main; staging/prod pin a release tag
