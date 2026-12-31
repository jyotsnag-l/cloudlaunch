# CloudLaunch

A small web app on AWS: created with Terraform, released through GitHub Actions,
and rolled back automatically if a new version does not start.

    You push code -> GitHub tests it -> "release" branch
                                             |
                          AWS server checks every minute and deploys it

Words used here
- Docker: packs your app and what it needs into an "image". A running image is a "container".
- Terraform: creates cloud resources from a text file.
- GitHub Actions: runs commands for you on every push.

Outputs below are examples. Your IDs, times and addresses will differ.

## What each file does
- app/server.py: the website, plus /health which says whether it works
- tests/: automatic checks
- Dockerfile: how to package the app
- .github/workflows/ci.yml: tests each push, then updates the "release" branch
- infra/main.tf: the server and its firewall
- infra/setup.sh.tftpl: what the server installs on first start
- scripts/deploy.sh: deploys and rolls back

---

## Stage 1: run it on your laptop (Windows)

Install Docker Desktop, Git and Python. Unzip, open a terminal inside the `cloudlaunch` folder.

    python -m unittest -v

Expected (end of output):

    Ran 3 tests in 0.001s
    OK

Start Docker Desktop, then:

    docker build -t cloudlaunch .
    docker run --rm -p 8000:8000 cloudlaunch

Expected: `Listening on port 8000`. Open http://localhost:8000 and you see
"CloudLaunch is live" and "Version: local". Press Ctrl+C to stop.

## Stage 2: put it on GitHub

1. Create a **public**, empty repo named `cloudlaunch` (no README).
2. Run, replacing YOUR-USERNAME:

        git init -b main
        git add .
        git commit -m "First version"
        git remote add origin https://github.com/YOUR-USERNAME/cloudlaunch.git
        git push -u origin main

3. Open the **Actions** tab. Expected: a green tick on `test-and-release` in a minute or two.
4. Your branch list now shows `main` and `release`. Do not continue until it does.

If the last step fails with "403" or "permission denied": Settings -> Actions ->
General -> Workflow permissions -> Read and write, then re-run the job.

Never commit passwords or AWS keys. This repo is public.

## Stage 3: create the server with Terraform

If your practice nginx server from earlier still exists, terminate it first.

In the AWS console, select **Mumbai**, then open **CloudShell** (the `>_` icon at the top).
It is a terminal already signed in to your account, so you need no access keys.

Install Terraform:

    sudo yum install -y yum-utils
    sudo yum-config-manager --add-repo https://rpm.releases.hashicorp.com/AmazonLinux/hashicorp.repo
    sudo yum install -y terraform

Get your code and create everything:

    git clone https://github.com/YOUR-USERNAME/cloudlaunch.git
    cd cloudlaunch/infra
    export TF_DATA_DIR=/tmp/tfdata
    terraform init

(`TF_DATA_DIR` keeps large downloads out of CloudShell's small home folder.)

Expected: `Terraform has been successfully initialized!`

    terraform apply -var="repo_url=https://github.com/YOUR-USERNAME/cloudlaunch.git"

Read the plan. Expected: `Plan: 2 to add, 0 to change, 0 to destroy.`
Type `yes`. Expected at the end:

    Apply complete! Resources: 2 added, 0 changed, 0 destroyed.
    Outputs:
    website = "http://13.x.x.x"

Wait about 5 minutes (the server is installing Docker), then open that address.
You should see "CloudLaunch is live" and a version like a1b2c3d.

The server uses your credits while it exists. Do Stage 6 when you finish for the day
if you won't need it soon.

## Stage 4: automatic deployment

On your laptop, in `app/server.py`, change `CloudLaunch is live` to
`CloudLaunch is live on AWS`.

    git commit -am "Update heading"
    git push

Expected: green tick in Actions, then the page changes within about 2 to 3 minutes
(refresh). You did not touch the server.

## Stage 5: break it on purpose

**Test A: a failing test blocks the release.** In `app/server.py`, change
`200, "application/json"` to `500, "application/json"`, commit and push.
Expected: red cross in Actions, and the live site does not change.
Undo with `git revert HEAD --no-edit` and `git push`.

**Test B: automatic rollback.** In `Dockerfile`, change `"app.server"` to `"app.missing"`.
Commit and push. Tests pass and the image builds, but the app cannot start. The server
notices and restores the previous version. Expect the site to be down for under a minute,
then back with the old version number.

To see the log: EC2 -> your instance -> Actions -> Monitor and troubleshoot ->
Get system log. It can lag several minutes. Look for `Health check failed` and `Rolled back to`.

Take screenshots, then `git revert HEAD --no-edit` and `git push`.

## Stage 6: delete it

In CloudShell:

    cd ~/cloudlaunch/infra
    export TF_DATA_DIR=/tmp/tfdata
    terraform init
    terraform destroy -var="repo_url=https://github.com/YOUR-USERNAME/cloudlaunch.git"

Type `yes`. Expected: `Destroy complete! Resources: 2 destroyed.`
If CloudShell has restarted, install Terraform again first.
Do not delete the `terraform.tfstate` file before destroying: it is how Terraform
remembers what it made.

## If something goes wrong

- Page does not load: wait a few more minutes, use `http` not `https`, check Actions is
  green and the `release` branch exists.
- Terraform says the instance type is not free tier eligible: in EC2 -> Launch instance,
  see which type is marked eligible and put it in `infra/main.tf`.
- "No default VPC": VPC -> Your VPCs -> Actions -> Create default VPC.
- Changes to `scripts/deploy.sh` do not reach a running server. Destroy and apply again.

## Interview questions to be able to answer

1. Why is there no remote login port open? (The server pulls updates, so nobody logs in.)
2. Why a `release` branch? (Only commits that passed tests are deployed.)
3. What are the limits? One server, a short gap during each release, no HTTPS, and the
   health check happens after the old version has stopped.

## Resume lines (only after you have done every stage)

- Provisioned an AWS EC2 server and firewall with Terraform.
- Built a GitHub Actions pipeline that releases only tested commits of a Dockerised app.
- Implemented health checks with automatic rollback, verified by simulating a failed release.
