# Upgrade 1: two servers behind a load balancer

    Visitor -> Load balancer -> server in zone a
                             -> server in zone b

A load balancer shares visitors between servers and skips any that fail the health check.
It costs money for as long as it exists, so do step 5 after every session.

## 1. Add the files
Copy `app`, `infra`, `scripts` and this file into your `cloudlaunch` folder.
Choose "Replace the files". This replaces your changes to `server.py`, `deploy.sh` and `main.tf`.
Keep your existing `infra/setup.sh.tftpl`.

    python -m unittest -v
    git add .
    git commit -m "Add load balancer and second server"
    git push

Expected: `OK` from the tests, then a green tick in Actions. Wait for the tick.

## 2. Create it (CloudShell)
Make sure you have destroyed the old setup first. Install Terraform as in Stage 3, then:

    cd ~/cloudlaunch
    git pull
    cd infra
    export TF_DATA_DIR=/tmp/tfdata
    terraform init
    terraform apply -var="repo_url=https://github.com/YOUR-USERNAME/cloudlaunch.git"

Expected: `Plan: 9 to add, 0 to change, 0 to destroy.` Type `yes`.
At the end you get `website = "http://cloudlaunch-123456.ap-south-1.elb.amazonaws.com"`.

## 3. Check it
Wait about 5 minutes, then open the address. Refresh several times: "Served by" should
switch between two names. In EC2 -> Target Groups -> cloudlaunch -> Targets,
both should show `healthy`. A "503" page means the servers are still starting.

## 4. Break it
EC2 -> Instances -> select one -> Instance state -> Stop.
Keep refreshing. You may see an error or two for up to about 30 seconds, then only the
other server answers. Screenshot this and note how long it took.
Start the instance again and watch it return to `healthy`.

## 5. Delete it

    terraform destroy -var="repo_url=https://github.com/YOUR-USERNAME/cloudlaunch.git"

Expected: `Destroy complete! Resources: 9 destroyed.`

## Know the limits
Each server updates itself separately, so both can occasionally restart together.
There is still no HTTPS.
