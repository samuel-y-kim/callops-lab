customer      = "globex"
environment   = "dev"
region        = "us-east-1"
vpc_cidr      = "10.50.0.0/16"
instance_type = "t3.micro"
admin_cidrs   = ["198.51.100.0/24"]
app_ref       = "main" # dev follows main; staging/prod pin a release tag
