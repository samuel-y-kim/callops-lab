customer      = "acme"
environment   = "staging"
region        = "us-east-1"
vpc_cidr      = "10.41.0.0/16"
instance_type = "t3.small"
admin_cidrs   = ["203.0.113.10/32"]
app_ref       = "v1.0.0" # dev follows main; staging/prod pin a release tag
