# CloudLaunch

A small web app on AWS, created with Terraform and released through GitHub Actions,
with health checks, rollback and a load balancer.

## Architecture

```mermaid
flowchart LR
  Dev[git push] --> CI[GitHub Actions: test and build]
  CI --> Rel[release branch]
  Rel -. checked every minute .-> A
  Rel -. checked every minute .-> B
  User[Visitor] --> LB[Load balancer]
  LB --> A[EC2 server, zone a]
  LB --> B[EC2 server, zone b]
```

**Tools:** AWS (EC2, Application Load Balancer), Terraform, Docker, GitHub Actions, Python

## Phase 1: one server
- Created an EC2 server and firewall with Terraform.
- GitHub Actions marks a commit for release only after tests and the image build pass.
- The server pulls new releases itself, so no remote login port is open.
- **Failing test:** the release was blocked and the live site did not change.
- **Broken version:** the health check failed and the previous version was restored.

## Phase 2: load balancer and two servers
- Added two servers in separate availability zones behind a load balancer.
- Only the load balancer can reach the servers.
- **Server stopped:** the other server kept serving. Recovery took [time], with [number] errors seen.

## Screenshots
[live page] [blocked release] [rollback log] [both targets healthy] [one server stopped]

## Run it
Locally:

    docker build -t cloudlaunch .
    docker run --rm -p 8000:8000 cloudlaunch

On AWS, from the `infra` folder:

    terraform init
    terraform apply -var="repo_url=https://github.com/YOUR-USERNAME/cloudlaunch.git"
    terraform destroy -var="repo_url=https://github.com/YOUR-USERNAME/cloudlaunch.git"

## Problems I hit
- New AWS account verification blocked CloudShell. [How it was resolved]
- [Another problem, its cause and the fix]

## Limitations
- No database or HTTPS.
- A short gap on each server during a release.