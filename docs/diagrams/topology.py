#!/usr/bin/env python3
"""Lab topology for deck slide 3 -> docs/diagrams/topology.html (render to PNG with headless Edge/Chrome, 3200x1800).
Status per box: B = built (green), P = in progress (orange), L = planned (dashed grey). Edit STATUS lines, re-run, re-render."""
import html, os

G, O, Y = "#16a34a", "#d97706", "#64748b"
out = []
add = out.append


def esc(s):
    return html.escape(s, quote=False)


def box(x, y, w, h, title, sub="", st="B", sub2=""):
    col = {"B": G, "P": O, "L": Y}[st]
    dash = ' stroke-dasharray="14 9"' if st == "L" else ""
    add(f'<rect x="{x}" y="{y}" width="{w}" height="{h}" rx="14" fill="#fff" stroke="{col}" stroke-width="5"{dash}/>')
    add(f'<circle cx="{x + w - 26}" cy="{y + 24}" r="10" fill="{col}"/>')
    add(f'<text x="{x + 22}" y="{y + 46}" class="bt">{esc(title)}</text>')
    if sub:
        add(f'<text x="{x + 22}" y="{y + 82}" class="bs">{esc(sub)}</text>')
    if sub2:
        add(f'<text x="{x + 22}" y="{y + 110}" class="bs">{esc(sub2)}</text>')


def panel(x, y, w, h, title, stroke, fill, tcol):
    add(f'<rect x="{x}" y="{y}" width="{w}" height="{h}" rx="22" fill="{fill}" stroke="{stroke}" stroke-width="4"/>')
    add(f'<text x="{x + 36}" y="{y + 62}" class="pt" fill="{tcol}">{esc(title)}</text>')


def region(x, y, w, h, label, col):
    add(f'<rect x="{x}" y="{y}" width="{w}" height="{h}" rx="12" fill="none" stroke="{col}" stroke-width="3" stroke-dasharray="8 7"/>')
    add(f'<text x="{x + 18}" y="{y + 36}" class="rl" fill="{col}">{esc(label)}</text>')


def line(x1, y1, x2, y2, col=G, dashed=False, w=4):
    d = ' stroke-dasharray="14 10"' if dashed else ""
    add(f'<line x1="{x1}" y1="{y1}" x2="{x2}" y2="{y2}" stroke="{col}" stroke-width="{w}"{d}/>')


def text(x, y, s, cls, col):
    add(f'<text x="{x}" y="{y}" class="{cls}" fill="{col}">{esc(s)}</text>')


# ---------- header + legend ----------
text(80, 100, "CallOps Lab: Hybrid Data Center & Multi-Cloud Deployment", "h1", "#134e4a")
text(80, 152, "Hands-on lab mapped to the Senior Data Center & Cloud Deployment Engineer skill set · github.com/samuel-y-kim/callops-lab · status Dec 17, 2026", "h2", "#475569")
for i, (st, lab, col) in enumerate((("B", "Built + tested", G), ("P", "Code ready, deploy pending", O), ("L", "Planned", Y))):
    x = 2200 + [0, 330, 780][i]
    dash = ' stroke-dasharray="8 6"' if st == "L" else ""
    add(f'<rect x="{x}" y="70" width="54" height="36" rx="8" fill="#fff" stroke="{col}" stroke-width="5"{dash}/>')
    text(x + 68, 99, lab, "lg", col)

# ---------- private DC ----------
panel(80, 190, 1270, 1250, "Private data center (nested on Azure) · DC subnet 10.30.5.0/24", "#0f766e", "#f0fdfa", "#0f766e")
# fabric links first (under the boxes)
for sx in (280, 660):
    for lx in (280, 660):
        line(sx, 370, lx, 560)
line(820, 615, 900, 470, Y, True)  # border leaf -> FortiGate (planned)
box(120, 260, 320, 110, "Spine-1", "Nexus 9300v · NX-OS 10.4(8)")
box(500, 260, 320, 110, "Spine-2", "Nexus 9300v · NX-OS 10.4(8)")
box(120, 560, 320, 110, "Leaf-1 · compute", "VTEP · hosts h1, h2")
box(500, 560, 320, 110, "Leaf-2 · border", "VTEP · h3 · eBGP to edge1")
box(900, 380, 410, 140, "FortiGate-VM (PAYG)", "DC edge NGFW · IPS · AV", "P", "IPsec + BGP to AWS / Palo Alto")
text(120, 720, "OSPF underlay · iBGP EVPN (spines = RR) · VXLAN VNI 10010 / 10020 · anycast GW", "fl", "#0f766e")
box(120, 750, 370, 120, "Proxmox VE 9", "pve01 · ZFS · VLAN bridge", "B", "hosts the Nexus fabric + ESXi")
box(520, 750, 370, 120, "VMware ESXi 8.0U3", "NFS datastore · port groups", "B", "guest power-on: nesting (R23)")
box(920, 750, 390, 120, "Hyper-V", "WS 2022 · AD callops.lab", "B", "DNS · DHCP · 3 GPOs")
box(120, 900, 580, 100, "VLAN 10 · App", "192.168.10.0/24 · DHCP · SRV01")
box(730, 900, 580, 100, "VLAN 20 · Mgmt", "192.168.20.0/24 · DHCP")
box(120, 1030, 1190, 100, "DC edge: edge1 (FRR + nftables), eBGP AS 65100 to the border leaf", "zones deny-by-default + log · DC host reaches EC2 and Azure VM by private IP")
box(120, 1160, 1190, 110, "Migrations: ESXi → Proxmox, hardware refresh, VMDK/VHD → AWS + Azure", "M1–M4 done with MOPs, rollback and before/after app checks")
box(120, 1300, 1190, 110, "Full rebuild from code (M5): teardown 16 min · rebuild ~94 min", "AWS, Azure, DC host + AD, pve01, Nexus fabric, ESXi · all checks green")

# ---------- AWS ----------
panel(1440, 190, 1680, 610, "AWS · us-east-1 · VPC 10.20.0.0/16", "#c2410c", "#fff7ed", "#c2410c")
box(1480, 300, 360, 140, "VPN Gateway", "ASN 64512", "B", "built per test, then removed")
region(1890, 280, 590, 500, "Public subnet 10.20.1.0/24", "#c2410c")
region(2510, 280, 580, 500, "Private subnet 10.20.2.0/24", "#c2410c")
for i, (t, s) in enumerate((("EC2 · CallOps API", "t3.micro · IMDSv2 · user_data"), ("Application Load Balancer", "2 AZs · crash failover 13 s"),
                            ("IAM role + SSM", "no SSH · SG admin /32 only"), ("AWS Config", "13 rules mapped to NIST 800-53"))):
    box(1915, 335 + i * 110, 540, 98, t, s)
for i, (t, s) in enumerate((("Auto Scaling Group", "multi-AZ · self-healing"), ("AWS Backup", "daily · restore drill 42 s"),
                            ("NAT gateway + private host", "egress via NAT EIP only (C5)"), ("VM Import", "VMDK → AMI, app check OK (M3)"))):
    box(2535, 335 + i * 110, 530, 98, t, s)

# ---------- hybrid link ----------
line(1660, 440, 1660, 960, G, False, 6)
text(1690, 838, "IPsec + eBGP 64512 ⇄ 65515 · active-active, 4 tunnels · tunnel lost: 0 drops · gateway instance lost: ~3 s", "ll", G)

# ---------- Azure ----------
panel(1440, 860, 1680, 580, "Azure · East US · VNet 10.30.0.0/16", "#0369a1", "#f0f9ff", "#0369a1")
box(1480, 960, 360, 140, "VPN Gateway", "VpnGw1AZ · ASN 65515", "B", "active-active · built per test")
box(1480, 1130, 360, 140, "Palo Alto VM-Series", "App-ID · threat · zones", "P", "IPsec + BGP to FortiGate")
region(1890, 945, 590, 470, "App subnet 10.30.1.0/24", "#0369a1")
region(2510, 945, 580, 470, "Platform & AI services", "#0369a1")
for i, (t, s) in enumerate((("Load Balancer + VM Scale Set", "zones 1–2 · crash failover 10 s"), ("callops-vm · CallOps API", "cloud-init · CIS hardened"),
                            ("Azure Policy", "NIST 800-53 · ISO 27001 (audit)"), ("Entra ID · RBAC · MFA", "keyless OpenAI via managed identity"))):
    box(1915, 1000 + i * 103, 540, 92, t, s)
for i, (t, s) in enumerate((("Azure OpenAI", "gpt-5.4-mini · call summaries"), ("Recovery Services", "daily VM backup · restore tested"),
                            ("Azure Monitor", "endpoint-down alert in 4 m 50 s"), ("Traffic Manager", "AWS ⇄ Azure failover drill"))):
    box(2535, 1000 + i * 103, 530, 92, t, s)
line(1310, 450, 1480, 370, Y, True)    # FortiGate -> AWS VGW
line(1310, 490, 1480, 1200, Y, True)   # FortiGate -> Palo Alto
text(1330, 395, "IPsec/BGP", "sl", Y)

# ---------- ops plane ----------
panel(80, 1490, 3040, 270, "Automation · Security · Operations plane", "#334155", "#f8fafc", "#334155")
ops = (("GitHub Actions CI", "test · build · Checkov"), ("Terraform", "15 stacks + module · S3 state"), ("Python · Bash", "smoke tests · drills · SigV4"),
       ("Prometheus · Grafana", "alerts · dashboards"), ("Ansible", "CIS L1 · deploy + rollback"), ("PowerShell", "AD · Hyper-V · GPOs"),
       ("Trivy · Checkov", "CI scans · risk register"), ("Runbooks · MOPs", "MOP-001..003 · handoff"))
for i, (t, s) in enumerate(ops):
    box(120 + i * 370, 1585, 340, 130, t, s)

svg = "\n".join(out)
page = f"""<!DOCTYPE html><html><head><meta charset="utf-8"><style>
html,body{{margin:0;padding:0;background:#fff}}
text{{font-family:'Segoe UI',Arial,sans-serif}}
.h1{{font-size:56px;font-weight:700}} .h2{{font-size:27px}} .lg{{font-size:28px;font-weight:600}}
.pt{{font-size:36px;font-weight:700}} .bt{{font-size:29px;font-weight:700;fill:#0f172a}} .bs{{font-size:21px;fill:#475569}}
.rl{{font-size:25px;font-weight:600}} .fl{{font-size:25px;font-weight:700}} .ll{{font-size:26px;font-weight:700}} .sl{{font-size:22px;font-weight:600}}
</style></head><body><svg xmlns="http://www.w3.org/2000/svg" width="3200" height="1800" viewBox="0 0 3200 1800">
<rect width="3200" height="1800" fill="#fff"/>
{svg}
</svg></body></html>"""
dst = os.path.join(os.path.dirname(os.path.abspath(__file__)), "topology.html")
open(dst, "w", encoding="utf-8").write(page)
print(dst)
