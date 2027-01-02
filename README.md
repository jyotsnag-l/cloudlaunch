# CloudLaunch

![build](https://github.com/jyotsnag-l/cloudlaunch/actions/workflows/ci.yml/badge.svg)

A load-balanced web app on AWS, built with Terraform and released automatically.
The app is a simple visit counter on purpose: the project is about running it well.

## Highlights

- Two servers in separate availability zones behind a load balancer
- Automatic releases, gated by tests and health checks
- PostgreSQL in private subnets, with its password in Secrets Manager
- HTTPS, CloudWatch dashboard and email alarms
- AWS infrastructure defined in Terraform

**Tools:** AWS (EC2, ALB, RDS, Secrets Manager, IAM, CloudFront, CloudWatch, SNS),
Terraform, Docker, GitHub Actions, Python, k6

## Architecture

```mermaid
flowchart LR
  User[Visitor] -- HTTPS --> CF[CloudFront]
  CF -- HTTP --> LB[Load balancer]
  LB --> A[EC2, zone a]
  LB --> B[EC2, zone b]
  A --> DB[(PostgreSQL, private)]
  B --> DB
  Dev[git push] --> CI[GitHub Actions] --> Rel[release branch]
  Rel -. checked every minute .-> A
  Rel -. checked every minute .-> B
  LB -. metrics .-> CW[CloudWatch alarms] --> Mail[Email]
```

## Load test

k6, ramping up to 20 virtual users over a 5-minute run, against the load balancer.

| Requests | Rate | Failed requests | Average response | 95th percentile |
|---|---|---|---|---|
| 3,892 | 12.9 per second | 0% | 242 ms | 397 ms |

This shows behaviour at light load, not the maximum the app can handle.

![k6 load test](docs/k6%20test.jpeg)

## Results by phase

### Phase 1: one server and automatic releases

A failing run stopped the release from reaching the server.

![GitHub Actions runs with a blocked release](docs/phase%201%20.jpeg)

The live site on a working version:

![Live page](docs/phase%201%20-%20blocked%20release.jpeg)

A broken version failed its health check and the previous one was restored.

![Server log showing the rollback](docs/1.jpeg)

### Phase 2: load balancer and two servers

Both servers healthy, in different availability zones.

![Healthy targets](docs/phase2.jpeg)

### Phase 3: shared database

Two different servers, one continuing visit count.

| First server | Second server |
|---|---|
| ![First server](docs/phase3-1st%20server.jpeg) | ![Second server](docs/phase3-2nd%20server.jpeg) |

### Phase 4: HTTPS and monitoring

![CloudWatch dashboard](docs/phase4-dashboard.jpeg)

![CloudWatch alarm states](docs/cloudwatch.jpeg)

## Incident: the alarm missed a stopped server

- **What happened:** one server was stopped and no email arrived.
- **Cause:** the alarm counted unhealthy servers, but a stopped server is reported as
  "unused", so the count did not rise.
- **Fix:** alarm when healthy servers drop below two, and treat missing data as a problem.
- **Lesson:** test an alarm by causing the failure it is meant to catch.

Email from the first version of the alarm, which fired only for unhealthy servers:

![Alarm email](docs/phase4-alarm%20mail.jpeg)

## Design decisions

| Decision | Why | Trade-off |
|---|---|---|
| Servers pull releases | No login port or AWS keys in GitHub | Up to a minute's delay |
| `/health` skips the database | A database fault should not remove every server | Health can be OK while data is unavailable |
| CloudFront for HTTPS | No domain to buy | The last hop is still HTTP |
| One database, no backups | Lower cost for a practice project | Not suitable for real users |

## Run it

Locally (no database):

    docker build -t cloudlaunch .
    docker run --rm -p 8000:8000 cloudlaunch

On AWS, from the `infra` folder (this costs money while it runs):

    terraform init
    terraform apply -var="repo_url=https://github.com/jyotsnag-l/cloudlaunch.git" -var="alert_email=you@example.com"
    terraform destroy -var="repo_url=https://github.com/jyotsnag-l/cloudlaunch.git" -var="alert_email=you@example.com"

## Limitations

- The load balancer can be reached directly over HTTP.
- One database in one zone, with no backups.
- A short gap on each server during a release.
- The app opens a new database connection and reads the password on every visit.