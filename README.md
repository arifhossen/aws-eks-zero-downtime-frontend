# EKS Zero-Downtime Frontend

Single-page live dashboard for the AWS Community Day talk. Plain HTML, CSS and vanilla JS with no build step and no CDN, so it works offline at the venue.

The page calls the backend every 250 ms and shows which pod and version answered each request. During a rolling update you see traffic move from v1 to v2 while the **Failed** counter stays at 0.

## API contract

`GET /api/info` must return JSON:

```json
{ "version": "v1", "pod": "zdt-demo-7c9f8b6d4-abcde", "node": "ip-10-0-1-23...", "color": "#3b82f6" }
```

`color` is optional. If you leave it out, the first version seen is blue, the second green, and so on.
Any non-2xx response, network error, or timeout over 2 s counts as a failure.

## Query parameters

| Param | Default | Purpose |
|---|---|---|
| `?api=` | `/api/info` | Endpoint to poll |
| `?interval=` | `250` | Milliseconds between requests |
| `?demo` | off | Simulated cluster for rehearsal, no backend needed |

## Rehearse without a cluster

Open `index.html` straight from disk (`file://`) and demo mode turns on by itself. In demo mode:

- **🚀 Roll out v2**: simulates a rolling update (`maxSurge: 1`, `maxUnavailable: 0`).
- **✓ Readiness + preStop / ✗ No probes**: switches between the safe and unsafe setups, so you can show the red failures and then the fix.
