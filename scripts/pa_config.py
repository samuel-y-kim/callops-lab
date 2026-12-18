#!/usr/bin/env python3
"""Configure the Palo Alto VM-Series (phase 7) over its XML API. Stdlib only.
Usage: pa_config.py MGMT_IP USER PASSWORD FGT_PUBLIC_IP PSK
Builds: interfaces (one-arm: e1/1 DHCP 10.30.8.4 = IKE + app side, tunnel.1 169.254.30.2/30), zones trust/vpn,
IKEv2 + IPsec to the FortiGate, eBGP 65020 <-> 65010 advertising the app subnet, App-ID rules with threat profiles,
interzone deny-and-log; installs the latest apps/threat content and antivirus, then commits."""
import ssl, sys, time, urllib.parse, urllib.request, xml.etree.ElementTree as ET

MGMT, USER, PW, FGT, PSK = sys.argv[1:6]
CTX = ssl._create_unverified_context()  # appliance self-signed cert, reached only from the admin /32
DEV = "/config/devices/entry[@name='localhost.localdomain']"
VSYS = DEV + "/vsys/entry[@name='vsys1']"
NET = DEV + "/network"


def call(params, timeout=120):
    data = urllib.parse.urlencode(params).encode()
    with urllib.request.urlopen(urllib.request.Request(f"https://{MGMT}/api/", data=data), context=CTX, timeout=timeout) as r:
        root = ET.fromstring(r.read())
    if root.get("status") != "success":
        raise RuntimeError(f"{params.get('type')} {params.get('xpath', params.get('cmd', ''))[:80]}: {ET.tostring(root)[:400]}")
    return root


def wait_key():
    for i in range(60):
        try:
            return call({"type": "keygen", "user": USER, "password": PW}, timeout=20).findtext("result/key")
        except Exception as e:  # API not up yet while the VM-Series boots (10-15 min)
            print(f"  PA API not ready ({i + 1}/60): {str(e)[:70]}", flush=True)
            time.sleep(30)
    sys.exit("PA API never came up")


KEY = wait_key()
print("PA API up, key obtained", flush=True)


def op(cmd, timeout=120):
    return call({"type": "op", "cmd": cmd, "key": KEY}, timeout)


def setx(xpath, element):
    call({"type": "config", "action": "set", "xpath": xpath, "element": element, "key": KEY})


def wait_job(root, what):
    job = root.findtext("result/job")
    if not job:
        return
    for _ in range(120):
        r = op(f"<show><jobs><id>{job}</id></jobs></show>")
        st, res = r.findtext("result/job/status"), r.findtext("result/job/result")
        if st == "FIN":
            print(f"  {what}: {res}", flush=True)
            return res
        time.sleep(10)
    print(f"  {what}: still running", flush=True)


# wait until the dataplane is ready (auto-commit after first boot)
for i in range(60):
    st = op("<show><chassis-ready></chassis-ready></show>").findtext("result")
    if st and st.strip() == "yes":
        break
    print(f"  chassis not ready ({i + 1}/60)", flush=True)
    time.sleep(20)
print("chassis ready:", op("<show><system><info></info></system></show>").findtext("result/system/sw-version"), flush=True)

# content first (App-ID needs it, AV profile needs signatures); licence comes with PAYG
for kind, tag in (("content", "content"), ("anti-virus", "anti-virus")):
    try:
        wait_job(op(f"<request><{tag}><upgrade><download><latest/></download></upgrade></{tag}></request>"), f"{kind} download")
        wait_job(op(f"<request><{tag}><upgrade><install><version>latest</version></install></upgrade></{tag}></request>", 300), f"{kind} install")
    except Exception as e:
        print(f"  {kind} update: {str(e)[:200]}", flush=True)

setx(NET + "/profiles/interface-management-profile/entry[@name='ping']", "<ping>yes</ping>")
# re-runs: an earlier DHCP client on ethernet1/1 blocks the static IP, so remove it first
try:
    call({"type": "config", "action": "delete", "xpath": NET + "/interface/ethernet/entry[@name='ethernet1/1']/layer3/dhcp-client", "key": KEY})
except Exception:
    pass
setx(NET + "/interface/ethernet/entry[@name='ethernet1/1']",
     "<layer3><ip><entry name='10.30.8.4/24'/></ip>"
     "<interface-management-profile>ping</interface-management-profile></layer3>")
setx(NET + "/interface/tunnel/units/entry[@name='tunnel.1']",
     "<ip><entry name='169.254.30.2/30'/></ip><interface-management-profile>ping</interface-management-profile>")
setx(NET + "/ike/crypto-profiles/ike-crypto-profiles/entry[@name='fgt']",
     "<hash><member>sha256</member></hash><dh-group><member>group14</member></dh-group>"
     "<encryption><member>aes-256-cbc</member></encryption><lifetime><hours>8</hours></lifetime>")
setx(NET + "/ike/crypto-profiles/ipsec-crypto-profiles/entry[@name='fgt']",
     "<esp><authentication><member>sha256</member></authentication><encryption><member>aes-256-cbc</member></encryption></esp>"
     "<dh-group>group14</dh-group><lifetime><hours>1</hours></lifetime>")
setx(NET + "/ike/gateway/entry[@name='fgt']",
     f"<authentication><pre-shared-key><key>{PSK}</key></pre-shared-key></authentication>"
     "<protocol><version>ikev2</version><ikev2><ike-crypto-profile>fgt</ike-crypto-profile><dpd><enable>yes</enable></dpd></ikev2></protocol>"
     "<protocol-common><nat-traversal><enable>yes</enable></nat-traversal></protocol-common>"
     "<local-address><interface>ethernet1/1</interface><ip>10.30.8.4/24</ip></local-address>"
     f"<peer-address><ip>{FGT}</ip></peer-address>"
     # the FortiGate sits behind Azure 1:1 NAT and identifies itself by its private IP, not the public one
     "<peer-id><type>ipaddr</type><id>10.30.6.4</id><matching>exact</matching></peer-id>")
setx(NET + "/tunnel/ipsec/entry[@name='fgt']",
     "<auto-key><ike-gateway><entry name='fgt'/></ike-gateway><ipsec-crypto-profile>fgt</ipsec-crypto-profile></auto-key>"
     "<tunnel-interface>tunnel.1</tunnel-interface>")
setx(NET + "/virtual-router/entry[@name='default']",
     "<interface><member>ethernet1/1</member><member>tunnel.1</member></interface>"
     "<routing-table><ip><static-route><entry name='default'><destination>0.0.0.0/0</destination><interface>ethernet1/1</interface><nexthop><ip-address>10.30.8.1</ip-address></nexthop></entry><entry name='app-subnet'><destination>10.30.1.0/24</destination>"
     "<interface>ethernet1/1</interface><nexthop><ip-address>10.30.8.1</ip-address></nexthop></entry></static-route></ip></routing-table>"
     "<protocol><bgp><enable>yes</enable><router-id>10.30.8.4</router-id><local-as>65020</local-as>"
     "<install-route>yes</install-route>"
     "<peer-group><entry name='fgt'><type><ebgp><export-nexthop>use-self</export-nexthop></ebgp></type>"
     "<peer><entry name='fgt-peer'><peer-as>65010</peer-as>"
     "<local-address><interface>tunnel.1</interface><ip>169.254.30.2/30</ip></local-address>"
     "<peer-address><ip>169.254.30.1</ip></peer-address></entry></peer></entry></peer-group>"
     "<redist-rules><entry name='10.30.1.0/24'><address-family-identifier>ipv4</address-family-identifier><enable>yes</enable><set-origin>igp</set-origin></entry></redist-rules>"
     "</bgp></protocol>")
setx(VSYS + "/import/network/interface", "<member>ethernet1/1</member><member>tunnel.1</member>")
# one-arm (2-NIC size): ethernet1/1 terminates IKE and also reaches the app subnet, so it is the trust zone
for zone, ifc in (("trust", "ethernet1/1"), ("vpn", "tunnel.1")):
    setx(VSYS + f"/zone/entry[@name='{zone}']", f"<network><layer3><member>{ifc}</member></layer3></network>")
for name, port in (("tcp-8000", 8000), ("tcp-8081", 8081)):
    setx(VSYS + f"/service/entry[@name='{name}']", f"<protocol><tcp><port>{port}</port></tcp></protocol>")
RULES = VSYS + "/rulebase/security/rules"
PROF = ("<profile-setting><profiles><virus><member>default</member></virus><vulnerability><member>default</member></vulnerability>"
        "<spyware><member>default</member></spyware></profiles></profile-setting>")
setx(RULES + "/entry[@name='dc-to-app-web']",
     "<from><member>vpn</member></from><to><member>trust</member></to>"
     "<source><member>10.30.5.0/24</member></source><destination><member>10.30.1.0/24</member></destination>"
     "<application><member>web-browsing</member></application><service><member>tcp-8000</member><member>tcp-8081</member></service>"
     f"<action>allow</action>{PROF}<log-end>yes</log-end>")
setx(RULES + "/entry[@name='dc-to-app-ping']",
     "<from><member>vpn</member></from><to><member>trust</member></to>"
     "<source><member>10.30.5.0/24</member></source><destination><member>10.30.1.0/24</member></destination>"
     "<application><member>ping</member></application><service><member>application-default</member></service>"
     "<action>allow</action><log-end>yes</log-end>")
setx(RULES + "/entry[@name='interzone-deny-log']",
     "<rule-type>interzone</rule-type><from><member>any</member></from><to><member>any</member></to>"
     "<source><member>any</member></source><destination><member>any</member></destination>"
     "<application><member>any</member></application><service><member>any</member></service>"
     "<action>deny</action><log-start>no</log-start><log-end>yes</log-end>")
print("config set; committing", flush=True)
wait_job(call({"type": "commit", "cmd": "<commit></commit>", "key": KEY}), "commit")
time.sleep(30)
print(op("<show><vpn><ike-sa></ike-sa></vpn></show>").findtext("result") or "", flush=True)
print(ET.tostring(op("<show><routing><protocol><bgp><peer></peer></bgp></protocol></routing></show>")).decode()[:1500])
