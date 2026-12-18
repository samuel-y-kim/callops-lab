customer      = "acme"
environment   = "dev"
region        = "us-east-1"
vpc_cidr      = "10.40.0.0/16"
instance_type = "t3.micro"
admin_cidrs   = ["203.0.113.10/32"]
app_ref       = "main" # dev follows main; staging/prod pin a release tag
