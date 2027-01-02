# Phase 3: database

The page now counts visits. The count lives in a PostgreSQL database that the internet
cannot reach. AWS creates the password and stores it in Secrets Manager, so it is never
in your code.

## 1. Add the files
Copy everything into your `cloudlaunch` folder and choose "Replace the files".

    python -m unittest -v
    docker build -t cloudlaunch .
    git add .
    git commit -m "Add database"
    git push

Expected: tests say `OK`, the build finishes, Actions shows a green tick. Wait for the tick.

## 2. Create it (CloudShell)
Install Terraform as in Stage 3, then:

    cd ~/cloudlaunch
    git pull
    cd infra
    export TF_DATA_DIR=/tmp/tfdata
    terraform init
    terraform apply -var="repo_url=https://github.com/YOUR-USERNAME/cloudlaunch.git"

Expected: `Plan: 20 to add`. Type `yes`. The database can take 5 to 10 minutes or more.

## 3. Check it
Wait 5 more minutes and open the website address. `Visits:` should go up as you refresh,
and keep counting when "Served by" changes. Both servers share one database.

## 4. Test it
Stop one server in EC2. The count should continue from the same number on the other one.
Start it again and screenshot the results.

## 5. Delete it

    terraform destroy -var="repo_url=https://github.com/YOUR-USERNAME/cloudlaunch.git"

Expected: `Destroy complete! Resources: 20 destroyed.` The visit data is deleted too.

## If something goes wrong
- "database unavailable": wait a few minutes and refresh. If it stays, check that both
  servers and the database show as available, and send the error from `apply`.
- A free plan error about the database class: change `db.t4g.micro` to `db.t3.micro`.

## Be ready to explain
- Why is the database in private subnets?
- Why does `/health` not check the database?
- What is still weak? One database in one zone, no backups, no HTTPS.
