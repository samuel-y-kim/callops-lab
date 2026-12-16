# Source this, then:  tfout <stack> <output_name>
# Reads a Terraform output straight from terraform/<stack>/terraform.tfstate (instant),
# instead of `terraform output`, which starts the provider plugins (~20 s on a small laptop CPU).
tfout() {
  python3 -c 'import json,sys
s=json.load(open(sys.argv[1]))["outputs"].get(sys.argv[2])
if s is None: sys.exit("tfout: no output %r in %s" % (sys.argv[2], sys.argv[1]))
print(s["value"])' "$(git -C "$(dirname "${BASH_SOURCE[0]}")" rev-parse --show-toplevel)/terraform/$1/terraform.tfstate" "$2"
}
