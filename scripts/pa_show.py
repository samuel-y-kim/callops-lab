#!/usr/bin/env python3
"""Read-only evidence from the Palo Alto VM-Series XML API. Usage: pa_show.py MGMT_IP USER PASSWORD"""
import ssl, sys, time, urllib.parse, urllib.request, xml.etree.ElementTree as ET

MGMT, USER, PW = sys.argv[1:4]
CTX = ssl._create_unverified_context()


def call(params):
    data = urllib.parse.urlencode(params).encode()
    with urllib.request.urlopen(urllib.request.Request(f"https://{MGMT}/api/", data=data), context=CTX, timeout=120) as r:
        return ET.fromstring(r.read())


KEY = call({"type": "keygen", "user": USER, "password": PW}).findtext("result/key")


def op(cmd):
    return call({"type": "op", "cmd": cmd, "key": KEY})


def show(title, cmd, fields=None, path=".//entry"):
    print(f"--- {title} ---")
    r = op(cmd)
    if fields:
        for e in r.iterfind(path):
            print("  " + "  ".join(f"{f}={e.findtext(f)}" for f in fields))
    else:
        txt = r.findtext("result")
        print(txt.strip() if txt and txt.strip() else ET.tostring(r).decode()[:1500])


def logs(title, log_type, query, fields, n=15):
    print(f"--- {title} ---")
    job = call({"type": "log", "log-type": log_type, "query": query, "nlogs": n, "key": KEY}).findtext("result/job")
    for _ in range(30):
        r = call({"type": "log", "action": "get", "job-id": job, "key": KEY})
        if r.findtext("result/job/status") == "FIN":
            break
        time.sleep(2)
    for e in r.iterfind(".//logs/entry"):
        print("  " + "  ".join(f"{f}={e.findtext(f)}" for f in fields))


show("system", "<show><system><info></info></system></show>", ["hostname", "model", "sw-version", "app-version", "av-version", "vm-license"], ".//system")
show("IKE SAs", "<show><vpn><ike-sa></ike-sa></vpn></show>", ["name", "peerip", "role", "algo", "established"], ".//entry")
show("IPsec SAs", "<show><vpn><ipsec-sa></ipsec-sa></vpn></show>", ["name", "gateway", "remote", "enc", "hash", "life"], ".//entries/entry")
show("BGP peers", "<show><routing><protocol><bgp><peer></peer></bgp></protocol></routing></show>",
     ["peer-address", "remote-as", "status", "status-duration", "prefix-counter"], ".//entry")
show("routes", "<show><routing><route></route></routing></show>", ["destination", "nexthop", "flags", "interface"], ".//entry")
fields = ["receive_time", "src", "dst", "dport", "app", "rule", "action", "session_end_reason"]
logs("traffic log: DC -> app (allowed + denied)", "traffic", "(addr.src in 10.30.5.0/24)", fields, 25)
logs("threat log", "threat", "(addr.src in 10.30.0.0/16) or (addr.dst in 10.30.5.0/24)",
     ["receive_time", "src", "dst", "dport", "app", "threatid", "severity", "action", "rule"])
