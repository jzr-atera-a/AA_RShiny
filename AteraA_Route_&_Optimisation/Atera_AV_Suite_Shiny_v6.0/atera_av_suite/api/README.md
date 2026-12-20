# Scenario API

A small [plumber](https://www.rplumber.io/) API that serves scenario bundles
published by the Shiny app's "Mobile Export" tab to the CAV Risk Pathfinder
Flutter app, over HTTP. This is the one genuinely new piece of
infrastructure called for in `CAV_RiskPathfinder_Integration_Architecture.md`
section 4.4 -- it closes the "manual export -> copy -> rebuild" gap that
previously existed between the two apps.

## Running it

```bash
Rscript api/run_api.R
```

Run it from anywhere -- `run_api.R` finds the app's root directory itself and
sets it as the working directory before starting the server, so
`CAV_SCENARIO_STORE`'s default (`./scenario_store`) resolves to the same
directory the Shiny app publishes to.

### Configuration (environment variables)

| Variable              | Default               | Purpose                                                        |
|------------------------|------------------------|------------------------------------------------------------------|
| `CAV_SCENARIO_STORE`  | `<app root>/scenario_store` | Where published scenario bundles live. Point this at a shared/network path if the Shiny app and the API run on different machines. |
| `CAV_API_KEY`         | unset (API is open)   | If set, every request must carry a matching `X-Api-Key` header.   |
| `CAV_API_PORT`        | `8000`                 | Port to listen on.                                                 |
| `CAV_API_HOST`        | `0.0.0.0`              | Host to bind. Narrow this to `127.0.0.1` if you only want local access. |

Example, exposing this to other devices on a LAN with a key required:

```bash
CAV_API_KEY=some-long-random-string CAV_API_PORT=8000 Rscript api/run_api.R
```

Then in the Flutter app's Settings tab, set the server address to
`http://<this machine's LAN IP>:8000` and paste the same key.

## Endpoints

- `GET /health` -- liveness check; returns which scenario store directory is
  being read from and whether an API key is required. Useful for the "Test
  connection" button in the Flutter app's Settings tab.
- `GET /scenarios` -- every published scenario's manifest (route_id,
  vehicles, risk_model, file list).
- `GET /scenarios/{route_id}` -- that scenario's full bundle as a zip
  (built fresh from whatever is on disk right now).

All three are behind the same `X-Api-Key` check when `CAV_API_KEY` is set.

## Security notes

This is a minimal starting point, not production-grade multi-user auth:

- **One shared key, no rotation/revocation.** Every device that needs access
  uses the same `CAV_API_KEY`. Fine for a small trial with a handful of
  devices; if this grows, that's the first thing to replace (per-device
  keys at minimum).
- **No TLS.** This is designed to run as plain HTTP on a trusted LAN (e.g. a
  laptop on the same office/depot network as the field devices) -- that's
  also why the Flutter app's Android network security config explicitly
  re-allows cleartext traffic (see
  `CAV_Risk_Pathfinder/android/app/src/main/res/xml/network_security_config.xml`).
  Putting this on the open internet needs TLS termination in front of it
  (e.g. a reverse proxy with a real certificate) -- don't do that with this
  as shipped.
- **No rate limiting.** There's nothing stopping a client from hammering
  `/scenarios/{route_id}` repeatedly; fine for a handful of field devices,
  not load-tested for more than that.
- **`route_id` is validated against path traversal.** It's checked against
  `^[a-z0-9_]+$` before it's used in any filesystem path lookup, so a
  request like `/scenarios/..` (which would otherwise resolve to the
  scenario store's parent directory) is rejected with 400 rather than
  reaching the filesystem.

See the integration architecture doc's open-questions section for what a
production deployment would need instead.
