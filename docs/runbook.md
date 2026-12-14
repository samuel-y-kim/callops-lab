# CallOps Runbook

Who this is for: whoever is on call, including the offshore engineering team.
Goal: get the service healthy again first, find the root cause second.

## Service at a glance
| Item | Value |
|---|---|
| Health check | `GET /health` returns `{"status":"ok"}` |
| Metrics | `GET /metrics` (scraped by Prometheus every 15s) |
| AWS host | EC2 `callops-app`, VPC `callops-vpc`, us-east-1 |
| Container | `callops` (Docker, restart policy `unless-stopped`) |
| Admin access | `aws ssm start-session --target <instance_id>` (no SSH) |

## Alert: AppDown
1. Check from outside: `curl -v http://<public-ip>:8000/health`
   - Timeout → likely networking. Check the security group allows your IP on 8000, and that the instance is running in the EC2 console.
   - Connection refused → the instance is up but the container isn't. Go to step 2.
2. Connect: `aws ssm start-session --target <instance_id>`
3. Check the container: `sudo docker ps -a` and `sudo docker logs --tail 100 callops`
4. Restart: `sudo docker restart callops`, then re-run step 1.
5. If it was a fresh instance, check the boot log: `sudo tail -100 /var/log/cloud-init-output.log`
6. Still down after 15 minutes → escalate (see below) and roll back.

## Alert: HighErrorRate
1. In Grafana or Prometheus, check which `path` is returning 5xx errors.
2. Check whether a deploy happened recently (GitHub Actions history).
3. If yes → roll back to the previous image or commit (see Rollback).

## Alert: AIFallbackActive
The AI provider is failing, but the app keeps serving using rule-based summaries.
Customers still get a response, so this is **not** an outage.
1. Check the Azure OpenAI service status and whether quota has been exceeded.
2. Check that the API key hasn't expired or been rotated.

## Rollback
1. Find the last good commit in GitHub.
2. `git revert <bad-commit>` and push → CI tests and builds it.
3. Redeploy: `terraform apply` (the instance rebuilds from the repo).

## Escalation and handoff
- Log every action with a time (ET and IST) in the incident ticket.
- At the end of your shift, use `docs/handoff-template.md` so the next team doesn't start over.
