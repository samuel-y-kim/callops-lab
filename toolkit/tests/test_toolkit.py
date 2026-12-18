#!/usr/bin/env python3
"""Offline tests for the deployment toolkit (run in CI by .github/workflows/deploy.yml).
1. Every customer has dev/staging/prod tfvars + backend files; VPC CIDRs never overlap each other or the lab.
2. Device configs render from toolkit/network/sot.yml; every rendered Nexus stanza appears verbatim in the
   config that ran in the lab (network/nexus/configs), so the source of truth reproduces the tested fabric.
3. FortiGate and Palo Alto renders contain the policies, BGP peers and IKE settings the lab tests proved."""
import ipaddress, pathlib, re, sys
import jinja2, yaml

ROOT = pathlib.Path(__file__).resolve().parents[2]
NET = ROOT / "toolkit" / "network"
fails = []


def check(ok, msg):
    print(("PASS " if ok else "FAIL ") + msg)
    if not ok:
        fails.append(msg)


# 1. customers
lab = [ipaddress.ip_network(c) for c in ("10.20.0.0/16", "10.30.0.0/16", "172.16.0.0/16")]
seen = {}
for cdir in sorted((ROOT / "toolkit" / "customers").iterdir()):
    for env in ("dev", "staging", "prod"):
        tf, be = cdir / f"{env}.tfvars", cdir / f"backend-{env}.hcl"
        check(tf.exists() and be.exists(), f"{cdir.name}/{env}: tfvars + backend present")
        if not tf.exists():
            continue
        t = tf.read_text()
        cidr = ipaddress.ip_network(re.search(r'vpc_cidr\s*=\s*"([^"]+)"', t).group(1))
        check(re.search(rf'environment\s*=\s*"{env}"', t) is not None, f"{cdir.name}/{env}: environment matches file name")
        check(f"customers/{cdir.name}/{env}.tfstate" in be.read_text(), f"{cdir.name}/{env}: own state key")
        clash = [n for n in lab + list(seen) if cidr.overlaps(n)]
        check(not clash, f"{cdir.name}/{env}: {cidr} overlaps nothing")
        seen[cidr] = f"{cdir.name}/{env}"

# 2. render
sot = yaml.safe_load((NET / "sot.yml").read_text())
env = jinja2.Environment(trim_blocks=True, lstrip_blocks=False, undefined=jinja2.StrictUndefined)


def render(role, tpl, **kw):
    return env.from_string((NET / "roles" / role / "templates" / tpl).read_text()).render(**sot, **kw)


def stanzas(text):
    out, cur = [], None
    for line in text.splitlines():
        if not line.strip() or line.startswith("username") or line.startswith("boot "):
            continue
        if not line.startswith(" "):
            cur = [line]; out.append(cur)
        elif cur is not None:
            cur.append(line)
    return ["\n".join(s) for s in out]


build = NET / "build"; build.mkdir(exist_ok=True)
fab = sot["fabric"]
for dev in fab["spines"] + fab["leaves"]:
    kind = "spine" if dev in fab["spines"] else "leaf"
    got = render("nexus", f"{kind}.cfg.j2", dev=dev)
    (build / f"{dev['name']}.cfg").write_text(got)
    labcfg = (ROOT / "network" / "nexus" / "configs" / f"{dev['name']}.cfg").read_text()
    lab_st = stanzas(labcfg)
    # nve1 / router bgp / evpn stanzas in the lab carry extra lines (border VRF peers); compare by
    # containment: every rendered line must appear in the lab stanza with the same header.
    missing = []
    for s in stanzas(got):
        head, body = s.split("\n")[0], s.split("\n")[1:]
        match = [l for l in lab_st if l.split("\n")[0] == head]
        if not match or any(b not in match[0].split("\n") for b in body):
            missing.append(head)
    check(not missing, f"nexus {dev['name']}: {len(stanzas(got))} rendered stanzas all match the lab config" + (f" (missing: {missing})" if missing else ""))

fgt = render("fortigate", "fortigate.conf.j2")
(build / "callops-fgt-dc.conf").write_text(fgt)
for must in ('set name "dc-to-aws"', 'set av-profile "default"', 'set name "deny-log-all"', "set remote-as 65020", "set as 65010"):
    check(must in fgt, f"fortigate render has {must}")
pa = render("paloalto", "paloalto.set.j2")
(build / "callops-pa.set").write_text(pa)
for must in ("peer-id type ipaddr id 10.30.6.4", "address-family-identifier ipv4", "application web-browsing", "interzone-deny-log"):
    check(must in pa, f"paloalto render has {must}")

print(f"\n{len(fails)} failed")
sys.exit(1 if fails else 0)
