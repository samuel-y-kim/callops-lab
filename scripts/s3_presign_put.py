#!/usr/bin/env python3
"""Print a SigV4 presigned S3 PUT URL using only the standard library (no boto3 needed).
Usage: eval "$(aws configure export-credentials --format env)"; python3 s3_presign_put.py BUCKET KEY [REGION] [SECONDS]
Credentials come from AWS_ACCESS_KEY_ID / AWS_SECRET_ACCESS_KEY / AWS_SESSION_TOKEN."""
import datetime, hashlib, hmac, os, sys, urllib.parse

bucket, key = sys.argv[1], sys.argv[2]
region = sys.argv[3] if len(sys.argv) > 3 else "us-east-1"
expires = sys.argv[4] if len(sys.argv) > 4 else "7200"
ak, sk, tok = os.environ["AWS_ACCESS_KEY_ID"], os.environ["AWS_SECRET_ACCESS_KEY"], os.environ.get("AWS_SESSION_TOKEN")

now = datetime.datetime.now(datetime.timezone.utc)
amzdate, day = now.strftime("%Y%m%dT%H%M%SZ"), now.strftime("%Y%m%d")
host = f"{bucket}.s3.{region}.amazonaws.com"
path = "/" + urllib.parse.quote(key, safe="/~")
scope = f"{day}/{region}/s3/aws4_request"
q = {"X-Amz-Algorithm": "AWS4-HMAC-SHA256", "X-Amz-Credential": f"{ak}/{scope}", "X-Amz-Date": amzdate,
     "X-Amz-Expires": expires, "X-Amz-SignedHeaders": "host"}
if tok:
    q["X-Amz-Security-Token"] = tok
qs = "&".join(f"{urllib.parse.quote(k, safe='~')}={urllib.parse.quote(v, safe='~')}" for k, v in sorted(q.items()))
creq = f"PUT\n{path}\n{qs}\nhost:{host}\n\nhost\nUNSIGNED-PAYLOAD"
sts = f"AWS4-HMAC-SHA256\n{amzdate}\n{scope}\n{hashlib.sha256(creq.encode()).hexdigest()}"
k = ("AWS4" + sk).encode()
for part in (day, region, "s3", "aws4_request"):
    k = hmac.new(k, part.encode(), hashlib.sha256).digest()
sig = hmac.new(k, sts.encode(), hashlib.sha256).hexdigest()
print(f"https://{host}{path}?{qs}&X-Amz-Signature={sig}")
