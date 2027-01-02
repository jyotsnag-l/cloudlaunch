# Phase 4: HTTPS and monitoring

Adds a secure address, a dashboard, email alarms and a load test. A new version is also
tried on a spare port first, so a broken one never replaces the working one.

## 1. Add the files
Copy `infra`, `scripts`, `load` and this file into `cloudlaunch`. Choose "Replace the files".

    git add .
    git commit -m "Add HTTPS and monitoring"
    git push

Wait for the green tick.

## 2. Create it (CloudShell)
Destroy the Phase 3 setup first. Install Terraform as in Stage 3, then:

    cd ~/cloudlaunch && git pull && cd infra
    export TF_DATA_DIR=/tmp/tfdata
    terraform init
     

Expected: `Plan: 26 to add`. Type `yes`. It can take 10 to 20 minutes.
**Open the AWS email and click "Confirm subscription"**, or no alarms arrive.

## 3. Check HTTPS
Open the `secure_website` address. You should see the padlock, the version and the visit count.

## 4. Load test (on your laptop, in the cloudlaunch folder)

    k6 run -e URL=http://YOUR-LOAD-BALANCER-ADDRESS load/load.js

Use the `website` output. The test takes 5 minutes. Note `http_req_duration` (response
time), `http_req_failed` and `http_reqs`. Then open CloudWatch -> Dashboards -> cloudlaunch.

## 5. Cause an incident
Stop one server. Note the time, wait for the alarm email, then start it again.

## 6. Write the report (`INCIDENT.md`)
- What happened, and when (your times)
- How you found out
- What visitors saw
- How it was fixed
- What you would change

## 7. Delete it
Take your screenshots first, then:

    terraform destroy -var="repo_url=https://github.com/jyotsnag-l/cloudlaunch.git" -var="alert_email=YOUR-EMAIL"

Expected: `Destroy complete! Resources: 26 destroyed.`

## Limits to mention
HTTPS ends at CloudFront: traffic from CloudFront to the load balancer is still HTTP, and
the load balancer can still be reached directly. Each release still has a short gap of a
few seconds on each server.
