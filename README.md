# xlxd-container

Run XLXd in Docker with either `dashboard1` or `dashboard2`, plus simple runtime config files.

## Quick Start

1. Pull the image:

```bash
docker pull ghcr.io/eekdood/xlxd-container:latest
```

2. Edit `docker-compose.yml`
3. Start the container:

```bash
docker compose up -d
```

4. After first start, edit the files in:

```text
xlxd/config
```

5. Restart if needed:

```bash
docker compose restart
```

## Image Tags

Stable image:

```text
ghcr.io/eekdood/xlxd-container:latest
```

Pre-release test image:

```text
ghcr.io/eekdood/xlxd-container:dev
```

## Main Settings

These are the settings most people will care about in `docker-compose.yml`:

- `DASHBOARD`
- `XLXNUM`
- `APACHE_PORT`
- `CALLHOME`
- `EMAIL`
- `URL`
- `COUNTRY`
- `DESCRIPTION`
- `MODULEA`
- `MODULEB`
- `MODULEC`
- `MODULED`

## Dashboard Selection

Use one of:

- `DASHBOARD=dashboard1`
- `DASHBOARD=dashboard2`

If `DASHBOARD` is blank or invalid, XLXd still runs but no dashboard is installed.

## Runtime Files

XLXd settings are stored in `xlxd/config/xlxd.ini`. The file is seeded on first
start and preserved across restarts. Restart the container after editing it.
`XLXNUM`, `XLXD_BIND`, and `XLXD_AMBE_IP`, when set, override `CALLSIGN`,
`LISTEN_IP`, and `TRANSCODER_HOST` in the runtime copy without changing your
saved file. Unset those environment variables to manage the values in the INI.

Dashboard settings are stored in:

```text
xlxd/config/dashboard1.ini
xlxd/config/dashboard2.ini
```

Edit those files after the first run if you want to change dashboard behavior.

## Notes

- this repo packages XLXd; upstream source lives at `LX3JL/xlxd`

## Updates

Every six hours, the sync workflow fast-forwards `eekdood/xlxd` from `LX3JL/xlxd`.
A successful sync imports source into `dev`; changed imports explicitly dispatch
the dev build. Both dashboards must pass startup, HTTP, configuration, and restart
tests before `:dev` and `:dev-<commit>` are published. A successful build opens or
updates the `dev` to `main` promotion PR with the tested commit and image tag.

Test that immutable dev image, then review and merge the promotion PR when ready.
Only a source/runtime promotion to `main` builds `:latest`; workflow-only updates
skip the stable build. Nothing deploys automatically.

Manual recovery: run **Sync XLXd Fork** on `main` to sync and import, or run
**Import XLXd Into Container Repo** on `main` to import and build even when the
source has not changed. **Build and Publish Dev Image** can also run directly on
`dev`. Sync requires the `XLXD_FORK_PUSH_TOKEN` secret with write access to the
source fork; same-repository automation uses `GITHUB_TOKEN`.
