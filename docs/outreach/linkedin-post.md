# LinkedIn post: final draft for Sam (not posted)

Attach `docs/CallOps_Lab.pptx` as a document (Add a document → upload the .pptx).
Document title: CallOps Lab: Hybrid Data Center & Cloud, Built End to End

## Post

I built a hybrid data center + multi-cloud lab from scratch to prepare for a Senior DC & Cloud Deployment Engineer interview at ConnX, and every piece of it is reproducible from code.

What it covers:
🏢 A private data center: Proxmox, VMware ESXi, Hyper-V + Active Directory, and a Cisco Nexus 9300v spine-leaf fabric (OSPF, BGP EVPN, VXLAN)
☁️ AWS + Azure: load-balanced app tiers, backups, failover drills, NIST 800-53 / ISO 27001 compliance checks
🔐 Security: FortiGate and Palo Alto VM-Series with IPsec + BGP between the data center and both clouds. Allow/deny rules with logging, EICAR blocked on both, Palo Alto App-ID stopping non-web traffic on a web port
🔁 Hybrid networking: active-active AWS ⇄ Azure VPN (4 tunnels; losing one dropped 0 packets)
🚚 Migrations: ESXi → Proxmox, VMDK → AWS AMI, VHD → Azure, blue/green cutover with live rollback
⚙️ Automation: Terraform, Ansible, Python, GitHub Actions with Checkov and Trivy security gates

The part I'm proudest of: I tore the whole environment down and rebuilt it from code in about 94 minutes, with every check passing.

Then I turned the lab into a reusable deployment toolkit (v1.0.0): a new customer is one script and one pull request → plan → approval → apply across dev, staging and prod, with GitHub OIDC instead of stored keys, and Ansible building the Nexus, FortiGate and Palo Alto configs from one YAML source of truth.

What broke and got fixed: Azure SKU and vCPU quota limits forced a one-arm Palo Alto design; PAN-OS 12.1 rejected a BGP rule older versions accepted; a FortiGate behind Azure NAT presented its private IP as its IKE ID. Each fix has a post-change report.

69 of 69 requirements met, each with evidence, plus MOPs, rollback plans, design reviews and a risk register. Deck attached, code here: github.com/samuel-y-kim/callops-lab

#DataCenter #CloudEngineering #AWS #Azure #Cisco #Fortinet #PaloAltoNetworks #Terraform #Ansible #DevOps #NetworkEngineering

## Before posting (Sam)
- [x] Repo is public
- [x] Deck identical on GitHub, OneDrive and the files page
- [ ] Optional: tag @ConnX or your interviewer
- [ ] Optional: add the topology image (docs/outreach/CallOps_Lab_topology.png) as a first comment
