# Cost notes

**Target:** ~$0.50–1 per 30-minute demo (mainly Dataflow).  
**Mode:** Demo-only — tear down after every session.

## What costs money

| Service | When it costs | Demo guidance |
|---------|----------------|---------------|
| **Dataflow Streaming** | While a job is **Running** | **Main cost.** 1 × `n1-standard-1`, cancel after 15–30 min. Never overnight. |
| **Pub/Sub** | Publish / store / deliver | Negligible at low rate (~2 msg/s) |
| **BigQuery** | Storage + queries | Tiny table storage; Looker refreshes = pennies with filtered views |
| **Cloud Storage** | Dataflow staging/temp | Small; lifecycle deletes after 7 days |
| **Looker Studio** | — | **Free** at lookerstudio.google.com |
| Looker (Cloud core) / Studio Pro | Subscription / instance | **Do not use** for this demo |

## Cost guards (enforced in this repo)

- `max_num_workers=1`, `num_workers=1`, `n1-standard-1`
- Streaming Engine on (default for Python Dataflow streaming)
- `scripts/demo_down.sh` cancels **all** active jobs in `europe-west2`
- Optional Terraform budget alert: set `enable_budget=true` + `billing_account_id` in `infra/terraform.tfvars` ($10 default)
- No Composer, no always-on VMs

## Rough mental model

For a short streaming job with one small worker:

- Dataflow worker time dominates
- Everything else is usually cents or less for a single demo
- Leaving streaming on overnight is how a “cheap demo” becomes an expensive surprise

## After every demo checklist

1. `./scripts/demo_down.sh`
2. Console → Dataflow → no **Running** jobs, **0** workers
3. Optional: Billing → reports for project `gcp-iot-streaming-20260726`

## Idle project

With Dataflow cancelled, remaining cost is near-zero (empty-ish BQ tables, idle topics).  
Safe to keep infra for the next demo; run `terraform destroy` only if you want a full teardown.
