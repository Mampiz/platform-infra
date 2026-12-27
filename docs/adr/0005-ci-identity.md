# ADR 0005: CI reads AWS with a short-lived identity and cannot change it

Status: accepted, 2026-12-27

## Context

A pull request that changes infrastructure should show its plan, and a plan needs AWS credentials. The usual shortcut, an access key in the repository secrets, does not expire and works from anywhere if it leaks.

## Decision

1. **GitHub is registered as an identity provider.** A job asks GitHub for a signed token and AWS exchanges it for credentials that last an hour. No key is stored.
2. **The trust policy names this repository by numeric ID and the exact event**: pull requests, and `main`. It uses `StringEquals`, and the module refuses wildcards.
3. **The role only holds Get, List and Describe actions**, and cannot read the value of a secret. A test fails if any other action is added.
4. **There is no apply role.** A person runs every apply, so CI has no use for one.

## Alternatives rejected

- **The AWS managed `ReadOnlyAccess` policy.** One line instead of sixty, but it reads every object in every bucket of the account.
- **Apply from CI after a merge.** The right answer for a team. Here one person pays for the account, and everything lives for a few hours.

## Consequences

- The plan runs with `-lock=false`, because taking the lock means writing. A plan during somebody's apply may be out of date. It cannot damage anything.
- A new kind of resource may need another read action. The plan then fails with `AccessDenied` and names it.
- If the repository is deleted and created again it gets another ID, and the role stops trusting it. That is the point: whoever takes over the name does not inherit the access. `github_repository_id` in `infra/account` has to change.
- Since July 2026, new repositories use this ID-based subject by default. Trust policies copied from older guides, with `repo:owner/name:*`, do not match it.
