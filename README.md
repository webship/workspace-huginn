<p align="center"><img src="https://raw.githubusercontent.com/webship/workspace-huginn/1.0.x/assets/logo.svg" alt="Huginn logo: this plugin supports Huginn" width="96"></p>

# @webship.co/workspace-huginn

<!-- links:start -->
**Links:** [npm](https://www.npmjs.com/package/@webship.co/workspace-huginn) · [GitHub](https://github.com/webship/workspace-huginn) · [Issues](https://github.com/webship/workspace-huginn/issues) · [Releases](https://github.com/webship/workspace-huginn/releases) · [Docs](https://webship.co/docs/webship-workspace/1.0.x/plugins/huginn) · [Webship Workspace](https://webship.co/docs/webship-workspace/1.0.x)
<!-- links:end -->

Huginn for the [Webship Workspace](https://github.com/webship/workspace) dashboard: a builder that runs Huginn — agents
that watch, gather and act for a person — from its official image, with the project's PostgreSQL; the
[step pack for Huginn](https://github.com/webship/huginn-steps) wired into the testing setup of such a project; and its
AI items — two agents, a skill, a command and two prompts for building and testing Huginn projects — each listed in the
workspace folder of its kind.

- **Huginn's dated release, from GHCR by digest:**

  | Release | Image |
  | --- | --- |
  | v2026.11.30 | `ghcr.io/huginn/huginn@sha256:1fe9274ebf5f3d6e20ece08d9ce4dabb8e4e4b4ac39ca2f6ddc3d7bd68614035` |

  Huginn's images moved from Docker Hub to GHCR: Docker Hub's `huginn/huginn` shows a warning on every page that they
  have moved. The plugin takes GHCR's.
- **The project's PostgreSQL 17** (the core's own, db/db/db) is Huginn's database: the row's Backup and Restore dump
  and load it as for any project.
- **No default seed.** Huginn's seed makes agents that fetch other sites on a schedule; the plugin makes only the
  admin ("admin") at the first start, its password in `.webship-huginn/admin-password` (0600).
- **One Puma process** (`WEB_CONCURRENCY=1`) with Huginn's job worker: Huginn's default of two Puma workers, with the
  job worker, came to the 1 GB limit at rest. A person with memory to spare raises both: `WEB_CONCURRENCY` in
  `.webship-huginn/huginn.env` and Huginn's limit in `core/config/plugin.huginn.settings.yml` (`memory: huginn=2g` on
  DDEV, `web=2g` elsewhere).
- **Every container capped** through the core's runtime layer: Huginn 1 GB, PostgreSQL 384 MB, and DDEV's web
  container 512 MB on DDEV or the stack's mail catcher 128 MB elsewhere.
- **The admin's and users' Ruby in a one-off container.** Making or removing a user runs the plugin's script through
  Huginn's own `rails runner -` in a container of its own (the same image, settings and database, capped at 512 MB,
  removed after), its password given on the input, never on a command line: Huginn's own container keeps its limit for
  its web server and job worker.
- **On DDEV,** Huginn runs as a service of the project (`.ddev/docker-compose.huginn.yaml`), and DDEV's nginx sends
  the project's address to it (the plugin's own `.ddev/nginx_full/nginx-site.conf`, with the scheme in
  `X-Forwarded-Proto`). On https Huginn flags its session cookie Secure (`FORCE_SSL`).
- **On Docker Compose, Podman and Kubernetes,** Huginn's image is the runtime layer's generic stack (its web
  container), and its own start (`/scripts/init`: its migrations, then its web server and job worker) is the server.

### Huginn's releases, and a newer one

Huginn has published dated releases since August 2026 (v2026.08.27 … v2026.11.30); the one before them was
v2022.08.18. The builder pins one, in one place: `HUGINN_IMAGE` in `scripts/functions/fun-huginn.sh`. To take a newer
dated release: read its digest (`docker buildx imagetools inspect ghcr.io/huginn/huginn:v<date>`), put it and its name
there (and in the step pack's demo), and run the proofs of the Runtimes table again.

## Licence of the platform

Huginn is MIT. The plugin carries no code of it: the image comes from GHCR.

## Install

```bash
cd ~/workspace
bash core/scripts/plugins.sh --require huginn --with-needs     # npm install into the dashboard
bash core/scripts/plugins.sh --activate huginn --with-needs    # plugins.huginn in settings.yml
bash core/scripts/plugins.sh --install huginn                  # the builder, functions, args, AI items
bash core/scripts/plugins.sh --configure huginn                # nothing to configure: it has no settings file
```

Or the same steps with the core's command line, from the workspace: `webship-workspace plugin require huginn --with-needs`, then `plugin activate`, `plugin install` (and `plugin configure`) with the same name.

The same four steps are buttons on the dashboard's **Settings → Plugins** page.

| What | Lands in |
| --- | --- |
| `cmd-huginn-project.sh` | every active sites folder: `dev/`, `test/`, `sandboxes/`, `demos/` |
| The agents `huginn-builder`, `huginn-tester` | `ai-agents/` |
| The skill `huginn-scenarios` | `ai-skills/` |
| The command `/huginn-test` | `ai-commands/` |
| The prompts `huginn-build-and-test`, `huginn-scenarios-for-a-project` | `ai-prompts/` |

## What it needs

A workspace starts empty, so the manifest says what else this plugin needs (`needs`):

- one sites folder, for the builder: `dev`, `test`, `sandboxes`, `demos` (`dev` is the one added when none is there).
- `ai-agents`, `ai-skills`, `ai-commands` and `ai-prompts`: the AI folders its items are placed in.
- Webship Workspace 1.0.60 or newer: Huginn's and its database's containers are capped through the core's runtime
  layer (`rt_memory`). An older workspace is told so before anything is made.

Everything Huginn does runs in its containers, through the container tool the workspace already needs.

## What the package holds

| Path | What it is |
| --- | --- |
| `commands/cmd-huginn-project.sh` | The builder, in the Build list as **Huginn (agents that watch and act)** |
| `scripts/functions/fun-huginn.sh` | The bash functions behind it; the names the core's tools look for (`set_huginn_users`, `add_huginn_users`, `cancel_huginn_users`, `testing_configure_huginn`, `huginn_is_project`) |
| `scripts/args/arg-huginn.sh` | Its argparse; the Build form draws the builder's flags from it |
| `scripts/huginn-admin.rb` | Makes, sets again or removes a user, through `rails runner -` in a one-off container |
| `testing/site.feature` | The first feature a project gets when testing is set up |
| `ai/` | The agents, the skill, the command and the prompts |
| `src/index.ts` | `register(api)`: what the assistant is told about Huginn here |
| `features/huginn.feature`, `features/huginn-runtimes.feature` | Scenarios for the dashboard's own browser suite |

## Users and roles

None yet: the plugin makes no test account today.

More roles: planned (`admin`, `user`).

Roles as Huginn documents them: https://github.com/huginn/huginn/blob/master/db/migrate/20120728215449_add_admin_to_users.rb

## The commands

### Build and serve

```bash
cd ~/workspace/dev
bash cmd-huginn-project.sh agents --install                   # Huginn v2026.11.30, at https://agents.ddev.site
bash cmd-huginn-project.sh agents --install --runtime docker  # on Docker Compose (or podman, kubernetes)
```

The builder deletes a project of the same name first. The project's folder holds `.webship-huginn/` (0700):
`huginn.env` (the app's settings and secret, 0600), `admin-password` (0600), `app-secret` (0600), `huginn-admin.rb`.

### Backup and restore

The database is the project's PostgreSQL: the row's Backup archives the folder and dumps the database with the core's
own PostgreSQL dump; Restore loads it back.

### Test a project

```bash
bash cmd-tools-testing.sh agents          # webship-js, the step pack, the admin and the file of its password, a first feature
bash cmd-tools-testing.sh agents --run
```

The testing hook (`testing_configure_huginn`) adds `@webship-js/huginn-steps` to the project's `package.json`, its step
definitions to `cucumber.js` after webship-js's own, the project's address as the launch URL, the admin's name and the
path of the project's password file (read at the run, never written into `cucumber.js`), and
`tests/features/site.feature`.

### Runtimes

| Runtime | The address | Proven with this builder |
| --- | --- | --- |
| DDEV (the default) | `https://<name>.ddev.site` | Yes: built from nothing with `--install` in 60 s (the admin made in the one-off container), the step pack 5/5 (`--tags "not @demo"`), the testing hook, the first feature 2/2 twice, a user made and removed in the one-off, the core's PostgreSQL backup, a stop (10.7 s) and start (21 s); memory.peak with the suite running: Huginn 808 MiB of 1 GiB (its first start and the suite), PostgreSQL 146 MiB of 384 MiB, DDEV's web 276 MiB, then capped at 512 MiB (155 MiB) |
| Docker Compose (`--runtime docker`) | `http://127.0.0.1:<port>` | Yes: the pack 5/5, the admin and a user in the one-off, a backup restored (the admin signs in after it, 2/2), a stop (5.5 s) and start; memory.peak: Huginn 599 MiB of 1 GiB, PostgreSQL 110 MiB of 384 MiB, the mail catcher 19 MiB (capped at 128 MiB) |
| Podman (`--runtime podman`) | `http://127.0.0.1:<port>` | Yes: the same; a stop in 4.8 s; memory.peak: Huginn 715 MiB of 1 GiB, PostgreSQL 152 MiB of 384 MiB, the mail catcher 37 MiB of 128 MiB |
| Kubernetes (`--runtime kubernetes`) | `http://<node address>:<NodePort>` | Yes (kind): the admin and a user made in a one-off pod of the project's namespace, the pack 5/5, a backup restored (the admin signs in after it, 2/2), a stop (0.1 s) and start; memory.peak: Huginn 775 MiB of 1 GiB, PostgreSQL 154 MiB of 384 MiB, the mail catcher 38 MiB of 128 MiB |

Each proof ran Huginn v2026.11.30 on core 1.0.62; the step pack's suite ran from this machine against the project's
address, with no OOM kill (`journalctl -k`) in any. Off DDEV, Huginn's image is the stack's web container (`rt_stack
image` and `rt_serve` of its own `/scripts/init`): its build installs the PostgreSQL adapter's gem, gives what it makes
to the stack's user and puts that user in group 0, the group the image keeps writable.

Lando and Docksal are runtimes of the workspace too, not proven with this builder yet: it says so and stops, before
anything is made.

### Users

`cmd-tools-add-users.sh <name> huginn` makes the user `webship-viewer` (its password in
`.webship-huginn/webship-viewer-password`, 0600, never shown); `cmd-tools-cancel-users.sh <name> huginn` removes it and
its file. The step pack makes the users a scenario needs through the admin's pages, and removes them.

## The AI items

| Item | Kind | What it is for |
| --- | --- | --- |
| `huginn-builder` | agent | Builds and keeps Huginn projects: its settings, users, backups |
| `huginn-tester` | agent | Writes and runs scenarios with the step pack |
| `huginn-scenarios` | skill | The step pack's phrases, the rules that keep a suite green, three example features |
| `/huginn-test <project>` | command | Sets the pack up when missing, matches every step, runs, reports |
| `huginn-build-and-test` | prompt | Builds a Huginn project and proves it |
| `huginn-scenarios-for-a-project` | prompt | Writes and runs scenarios for its agents and people |

Every item says the workspace is container-based (DDEV by default), and the agents and the skill send the reader to
the book *Automated Functional Testing Recipes* first.

```gherkin
Feature: Agents that pass a reading along

  Scenario: An event sent by hand
    Given I am signed in to the automation service as its admin
    When I create a "Manual Event Agent" agent named "First Gauge" in the automation service
    And I send this event from the agent "First Gauge" in the automation service:
      """
      {"reading": "first"}
      """
    Then the automation service should show an event from "First Gauge" with "reading" "first"
```

## Develop it

```bash
npm install
npm test        # builds, then the unit tests: the manifest, the scripts, the AI items, the needs
npm run lint    # the TypeScript compiler, no output
```

CI runs the same on Node.js 24 and 26, checks that every shell script parses, and runs the plugin's webship-js
features against a dashboard with the plugin installed (`featuresSite`:
`cmd-huginn-project.sh ci-huginn --install --runtime docker`).

## Sponsor

Webship-js, its step packs, Webship Workspace and its plugins are free and open source. If they help your team, please [sponsor Webship](https://webship.co/sponsor). Sponsorship keeps them working with every new release of the platforms they test.

## License

ISC (see `LICENSE`). The package carries no code of Huginn.

## Logo

The logo is Huginn's own icon (`media/huginn-icon.svg` of github.com/huginn/huginn, at the release v2026.11.30),
unmodified. It is part of Huginn's repository, under its MIT licence ("Copyright (c) 2013, Andrew Cantino (Iteration
Labs, LLC)"); that licence's notice applies to it, and it is not covered by this package's licence.

---

Huginn and its logo belong to the Huginn project. This project is not endorsed by or affiliated with Huginn or its
maintainers.

## Languages

The strings this plugin draws are in `i18n/en.json`, written from the sources by the core's extractor, and translated in `i18n/ar.json`, which the manifest's `translations` ships. On a dashboard drawn in Arabic the plugin's menus, pages and settings labels are in Arabic; an older dashboard shows the English text.

After changing a text a person reads, run `WORKSPACE_APP=<core>/core/workspace-app npm run i18n` and add its translation to each catalog: `npm test` fails on a string that is not in the catalogs.
