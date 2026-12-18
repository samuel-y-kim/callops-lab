# LinkedIn post: draft for Sam (not posted)

## Option A: short (recommended)

I built a hybrid data center + multi-cloud lab from scratch, and every piece of it is reproducible from code.

What it covers:
🏢 A "private data center": Proxmox, VMware ESXi, Hyper-V + Active Directory, and a Cisco Nexus 9300v spine-leaf fabric (OSPF, BGP EVPN, VXLAN)
☁️ AWS + Azure: load-balanced app tiers, backups, failover drills, NIST 800-53 / ISO 27001 compliance checks
🔐 Security: FortiGate and Palo Alto VM-Series firewalls with IPsec + BGP between the data center and both clouds. Tested allow and deny rules with logging, blocked an EICAR test file on both, and used Palo Alto App-ID to stop non-web traffic on a web port
🔁 Hybrid networking: active-active AWS ⇄ Azure VPN (4 tunnels; losing a tunnel dropped 0 packets)
🚚 Migrations: ESXi → Proxmox, VMDK → AWS AMI, VHD → Azure, blue/green cutover with live rollback
⚙️ Automation: Terraform (15 stacks), Ansible, PowerShell, Python, GitHub Actions with Checkov and Trivy

The part I'm proudest of: I tore the whole environment down and rebuilt it from code in about 94 minutes, with every check passing.

Some of what went wrong and got fixed: Azure SKU and vCPU quota limits forced a one-arm Palo Alto design; PAN-OS 12.1 rejected a BGP rule that older versions accepted; and a FortiGate behind Azure NAT presented its private IP as its IKE ID. Each fix is written up in a post-change report.

Every requirement is tracked in a matrix with evidence per row (69 of 69 met), along with MOPs, rollback plans, design reviews and a risk register.

Repo: github.com/samuel-y-kim/callops-lab

#DataCenter #CloudEngineering #AWS #Azure #Cisco #Fortinet #PaloAltoNetworks #Terraform #DevOps #NetworkEngineering

## Option B: one-liner + carousel

Built a hybrid DC + AWS/Azure lab end-to-end: Nexus EVPN-VXLAN fabric, FortiGate + Palo Alto with IPsec/BGP, active-active cloud VPN, migrations, and a full teardown → rebuild from code in ~94 min. The deck walks through what I built, how I tested it, and what broke. 👇
(attach `docs/CallOps_Lab.pptx` exported to PDF as a LinkedIn document post)

## Before posting (Sam)
- [ ] Repo is public, or remove the link
- [ ] No IPs, keys, or account IDs in the screenshots or the deck (evidence files contain public IPs of destroyed lab resources; fine to leave or scrub)
- [ ] Pick A or B; export the deck to PDF for B
- [ ] Optionally tag ConnX only after the interview
