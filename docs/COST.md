# What it costs

List prices for eu-west-1 from the AWS price list API, read on 2026-12-27. Taxes not included. **These are calculated, not measured**: the measured figure goes here after the first real session.

| Resource | Price | Per hour |
|---|---|---|
| EKS control plane | 0.10 USD per hour | 0.1000 |
| 2 nodes, t3.large | 0.0912 USD per hour each | 0.1824 |
| NAT gateway | 0.048 USD per hour | 0.0480 |
| Public IPv4 address of the NAT | 0.005 USD per hour | 0.0050 |
| Node disks, 2 x 20 GB gp2 | 0.11 USD per GB month | 0.0060 |
| KMS key | 1 USD per month | 0.0014 |
| 2 secrets | 0.40 USD per month each | 0.0011 |
| **Total** | | **0.34** |

On top of that, traffic through the NAT gateway costs 0.048 USD per GB. Pulling every image on two nodes is a few GB, so each session starts with roughly 0.25 USD.

| Use | Cost |
|---|---|
| One session of 3 hours | about 1.30 USD |
| Ten sessions of 3 hours | about 13 USD |
| Forgetting `make down` for a day | about 8.30 USD |
| Forgetting it for a month | about 250 USD |

## What keeps it low

- **Nothing idles.** `make down` destroys everything `make up` created and then looks for leftovers.
- **A budget alert exists first.** `make up` refuses to run without it. It warns at 80 percent of 50 USD spent, and when AWS forecasts more than 100 percent.
- **One NAT gateway, not one per zone.** A single point of failure that saves 0.053 USD per hour.
- **No load balancer.** The UIs are reached with a port-forward. A load balancer would also survive a careless destroy, because the cluster creates it and Terraform does not know it.
- **Logs expire after 7 days**, and their group is destroyed with the cluster.
- **A supported Kubernetes version.** Past standard support the control plane costs 0.60 USD per hour, not 0.10.

What stays between sessions: the state bucket (under 0.01 USD per month), the budget and the IAM roles (free).

## Why not smaller

Pods per node are limited by network addresses before memory: 17 on a t3.medium, 35 on a t3.large. The platform runs about 35 pods, so two t3.medium leave no room. Three t3.medium would save 0.046 USD per hour, but they need 6 vCPUs and a new AWS account may run 5.
