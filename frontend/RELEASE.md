# Release checks

Build an image from a clean checkout of the intended commit. Keep its digest and the previous compatible digest with the check results. No publishing is part of these commands.

```sh
cd frontend
npm ci --no-audit --no-fund --ignore-scripts
npm run check
cd ..
docker build --tag nutri-calc:smoke .
docker run --rm --network none nutri-calc:smoke bundle exec ruby spec/release_image.rb
```

The Node 24 stage uses the lockfile, Vite, the entry bundle budget and precompression. The Ruby stage serves `frontend/dist`. A separate Node server is unnecessary. The CI package job boots production Rails in the image with an ephemeral secret and a synthetic host. It checks redirects, allowed hosts, HSTS, framing, compressed JavaScript, the health endpoint and 404 responses. This check uses in-process requests and has no access to a database.

## Environment and routing

- Use one HTTPS host for the site and API. Set `APP_HOST` to the hostname without a scheme. Terminate TLS at the trusted proxy, restrict direct origin access and replace incoming forwarded headers with the original host and `X-Forwarded-Proto: https`. Keep the browser Origin and the custom client header intact. Never enable cross-origin writes to solve a proxy problem.
- Supply `RAILS_MASTER_KEY` and `NUTRI_CALC_DATABASE_PASSWORD` through the runtime secret store. Set `DB_HOST` and `DB_PORT` for the MySQL user `nutri_calc` and its primary, cache, queue and cable databases. The web entrypoint runs `db:prepare`. Review migrations, backup and restore procedures before starting an upgrade.
- Set `SMTP_ADDRESS`, `SMTP_PORT`, `SMTP_USERNAME` and `SMTP_PASSWORD` for recovery mail. Run `bin/jobs` separately or enable `SOLID_QUEUE_IN_PUMA` on a designated web process. Keep test flags, sample credentials, local environment files and secrets out of the client build.
- Pass paths to Rails unchanged. HTML navigations to client routes such as `/foods/1` revalidate the app shell. Fingerprinted assets use immutable one-year caching and negotiate gzip. Preserve `Vary`. Never apply an HTML fallback or shared caching to `/api/v1`. Leave `/up` and errors intact. Keep previous hashed assets available during rolling upgrades.

## Before accepting traffic

1. Run [the browser suite](README.md#browser-verification). The release tests open the compiled site directly through Rails on loopback port 3101. They register a disposable account, sign out, sign in, refresh a deep link, try a missing local barcode, log a food and sign out. No remote barcode query is required. Confirm a missing script fails and a missing API path returns a 404 outside the app shell.
2. On the candidate HTTPS host, verify HTTP redirects, HSTS, blocked unexpected hosts, a signed HttpOnly, Secure, SameSite=Lax session cookie, private API responses with `no-store`, and rejection of cross-origin writes. Inspect header names and flags without copying cookie values. Test account recovery with a test mailbox and verify the worker actually processes the message.
3. Probe `/up` for process health. Separately test a database read and write with a disposable account and verify queue progress. Use release digest, status, route template, latency, request ID and asset fingerprint for diagnostics. Keep URLs with queries, headers, request bodies, account identifiers, food records and tokens out of diagnostics.
4. Repeat on physical phones using a private HTTPS test host with synthetic records. Follow [the accessibility matrix](ACCESSIBILITY.md). Test rear camera scans on real packaging, denied access, rotation, leaving the page and the native iOS export flow. For loopback or a short manual trial see [local preview](README.md#trying-the-website). A plain HTTP phone preview cannot verify production cookie or camera behavior.

## Recovery

If a lazy bundle fails, the site offers a user-initiated reload. Save any accessible draft first. Check the asset status, compression and version at the origin before clearing a proxy cache. Reloading never replays a write. If a form submission was interrupted, recheck the record before trying again.

For a regression, stop the rollout. Confirm that the last image still supports the live schema, queued job arguments and API. Switch web and worker traffic back to that digest, revalidate the HTML, keep both sets of immutable files available and repeat the probes and disposable-account journey. If incompatible, isolate the affected operation and roll forward with a compatible fix. Never reverse a migration or discard user data as part of an asset rollback.

## Verification record

- Passed on desktop Chromium, phone-size Chromium and emulated mobile WebKit through the Rails file handler. The stale asset prompt also preserved the search until a deliberate reload.
- Passed the local Rails suite and clean client build. The asset rollback rehearsal switched from the previous bundle to the candidate and back, checking the app shell, referenced JavaScript bytes and API fallthrough at each step.
- Check the matching commit's CI package result for the Docker image. There was no live deployment. Real TLS termination, device testing, mail delivery and a live infrastructure rollback remain release checks.
