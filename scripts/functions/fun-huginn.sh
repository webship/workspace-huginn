#!/usr/bin/env bash

# Huginn for the Webship Workspace: run Huginn's dated release from its official image on GHCR, by digest, with the
# project's PostgreSQL, make its admin, and wire the step pack for Huginn into the testing setup of such a project.
#
# Placed by `plugins.sh --install huginn` in core/scripts/plugins/huginn/functions/, where bootstrap sources it after the
# core's own functions. Everything runs in containers:
#   on DDEV        Huginn's image as a service of the project's own (.ddev/docker-compose.huginn.yaml: its web server
#                  and its job worker in one container), DDEV's PostgreSQL 17 as its database, and DDEV's nginx sending
#                  the project's address to it (the plugin's own nginx config);
#   elsewhere      Huginn's image as the runtime layer's generic stack (its web container), with the stack's PostgreSQL
#                  17; the image's own start (its migrations, then its web server and job worker) as the server.
#
# Huginn's default seed is not run: its agents fetch other sites on a schedule. The admin ("admin") is made at the first
# start by huginn-admin.rb through the app's own `rails runner`, its password read on the input from
# .webship-huginn/admin-password (0600), never on a command line. The app's secret is made once, into the same folder.
#
# The project's folder: .webship-huginn/ (0700): huginn.env (0600: the app's settings and secret), admin-password
# (0600), huginn-admin.rb, line.
#
# Its database is PostgreSQL, the core's own: the row's Backup and Restore dump and load it as for any project. A project
# of this builder is recognised by its mark (.ddev/config.huginn.yaml on DDEV, `platform: huginn` in compose.yaml
# elsewhere), and these names are the ones the core's tools look for:
#   set_huginn_users          none by default
#   add_huginn_users          the user "webship-viewer", its password in .webship-huginn/ (cmd-tools-add-users.sh <project> huginn)
#   cancel_huginn_users       that user removed
#   testing_configure_huginn  the step pack in the testing stack                      (cmd-tools-testing.sh <project>)
#   huginn_is_project

readonly HUGINN_STEPS_PACKAGE='@webship-js/huginn-steps';
readonly HUGINN_STEPS_VERSION='^2.0.0';

# The dated release the builder is proven with: the official image on GHCR, by digest. A newer one: put its name and
# digest here (and in the step pack's demo), and run its proofs (README).
readonly HUGINN_LINE='2026.11.30';
readonly HUGINN_IMAGE='ghcr.io/huginn/huginn@sha256:1fe9274ebf5f3d6e20ece08d9ce4dabb8e4e4b4ac39ca2f6ddc3d7bd68614035';   # v2026.11.30
readonly HUGINN_DATABASE='postgres:17';

readonly HUGINN_PORT='3000';
readonly HUGINN_OWN='.webship-huginn';
readonly HUGINN_ADMIN='admin';
readonly HUGINN_VIEWER='webship-viewer';
readonly HUGINN_RUNTIMES='ddev docker podman kubernetes';
# The containers' memory limits, through the core's runtime layer (rt_memory, core 1.0.60); a person's `memory:` in
# core/config/plugin.huginn.settings.yml wins. Huginn's web server and job worker peaked at 756 MiB in their proofs.
readonly HUGINN_MEMORY='1g';
readonly HUGINN_DB_MEMORY='384m';
readonly HUGINN_MAIL_MEMORY='128m';
readonly HUGINN_DDEV_WEB_MEMORY='512m';
# A one-off container of the same image runs the plugin's Ruby (its users), never the app's own container.
readonly HUGINN_RUNNER_MEMORY='512m';
readonly HUGINN_IN_CONTAINER='/var/www/html';

# No default users.
function set_huginn_users() {
  users=();
}

function huginn_runtime() {
  if declare -f runtime_of > /dev/null ; then runtime_of ; else echo 'ddev' ; fi
}

function huginn_url() {
  if declare -f rt_url > /dev/null ; then rt_url ; else echo "https://${PROJECT_NAME}.ddev.site" ; fi
}

function huginn_is_project() {
  local project_path="$1";
  [ -f "${project_path}/.ddev/config.huginn.yaml" ] && return 0 ;
  declare -f rt_is_platform > /dev/null && rt_is_platform "${project_path}" huginn ;
}

function huginn_plugin_dir() {
  echo "${WORKSPACE_SCRIPTS}/plugins/huginn" ;
}

# The app's settings (0600), read by its image's own start: the project's database (db/db/db, the core's), its address,
# its secret (made once), no default seed, and Secure cookies when the address is https.
#   huginn_write_env <project folder> <address>
function huginn_write_env() {
  local project_path="$1" address="$2" own host force=false ;
  own="${project_path}/${HUGINN_OWN}" ; host="${address#*://}" ;
  [ "${address%%://*}" = https ] && force=true ;
  ( umask 077
    [ -s "${own}/app-secret" ] || python3 -c 'import secrets; print(secrets.token_hex(64), end="")' > "${own}/app-secret" ;
    {
      echo "# The settings of the project's Huginn, written by the Huginn builder of the workspace; build again rather than"
      echo "# editing by hand."
      echo "DATABASE_ADAPTER=postgresql"
      echo "DATABASE_HOST=db"
      echo "DATABASE_PORT=5432"
      echo "DATABASE_NAME=db"
      echo "DATABASE_USERNAME=db"
      echo "DATABASE_PASSWORD=db"
      echo "DO_NOT_CREATE_DATABASE=true"
      # Huginn's default seed makes agents that fetch other sites on a schedule: the admin is made by huginn-admin.rb.
      echo "DO_NOT_SEED=true"
      echo "APP_SECRET_TOKEN=$(cat "${own}/app-secret")"
      echo "DOMAIN=${host}"
      echo "FORCE_SSL=${force}"
      echo "TIMEZONE=UTC"
      echo "RAILS_ENV=production"
      # Huginn's web server on the port the project's address is sent to (foreman's own default is 5000).
      echo "PORT=${HUGINN_PORT}"
      # One Puma process, not its two-worker cluster: with the job worker, the cluster came to the 1 GB cap at rest.
      echo "WEB_CONCURRENCY=1"
    } > "${own}/huginn.env"
  ) ;
}

# The builder's own files: the admin's password (made once, kept on later builds), the line, the admin's script.
function huginn_write_own() {
  local project_path="$1" own from ;
  own="${project_path}/${HUGINN_OWN}" ; from="$(huginn_plugin_dir)" ;
  mkdir -p -m 700 "${own}" && chmod 700 "${own}" || return 1 ;
  ( umask 077
    [ -s "${own}/admin-password" ] || python3 -c 'import secrets; print("Ws-" + secrets.token_urlsafe(18), end="")' > "${own}/admin-password" ;
    printf '%s\n' "${HUGINN_LINE}" > "${own}/line" ;
  ) || return 1 ;
  cp "${from}/huginn-admin.rb" "${own}/" || return 1 ;
}

function huginn_write_ddev_config() {
  local project_path="$1" ;
  mkdir -p "${project_path}/.ddev/nginx_full" || return 1 ;
  {
    echo "# Huginn in this project: its official image as a service of the project's own, its database DDEV's PostgreSQL, the"
    echo "# project's address sent to it by DDEV's nginx (nginx_full/nginx-site.conf). Written by the Huginn builder of the"
    echo "# workspace; build again rather than editing by hand."
    echo "services:"
    echo "  huginn:"
    echo "    container_name: ddev-\${DDEV_SITENAME}-huginn"
    echo "    image: ${HUGINN_IMAGE}"
    echo "    restart: \"no\""
    echo "    env_file:"
    echo "      - ../${HUGINN_OWN}/huginn.env"
    echo "    depends_on:"
    echo "      - db"
    echo "    labels:"
    echo "      com.ddev.site-name: \${DDEV_SITENAME}"
    echo "      com.ddev.approot: \${DDEV_APPROOT}"
  } > "${project_path}/.ddev/docker-compose.huginn.yaml" ;
  {
    echo "# Huginn in this project (docker-compose.huginn.yaml). Written by the Huginn builder of the workspace."
    echo "webimage_extra_packages: []"
  } > "${project_path}/.ddev/config.huginn.yaml" ;
  cat > "${project_path}/.ddev/nginx_full/nginx-site.conf" <<NGINX
# The project's address sent to Huginn (the service huginn, port ${HUGINN_PORT}). Written by the Huginn builder of the
# workspace (not by DDEV: no generated mark, so DDEV keeps it); build again rather than editing by hand.
server {
    listen 80 default_server;
    listen 443 ssl default_server;

    ssl_certificate /etc/ssl/certs/master.crt;
    ssl_certificate_key /etc/ssl/certs/master.key;

    include /etc/nginx/monitoring.conf;

    client_max_body_size 20m;
    error_log /dev/stdout info;
    access_log /var/log/nginx/access.log;

    # DDEV's router ends TLS and comes here over plain http: the scheme Huginn is told is the router's own
    # (X-Forwarded-Proto), else this server's.
    set \$forwarded_proto \$scheme;
    if (\$http_x_forwarded_proto) {
        set \$forwarded_proto \$http_x_forwarded_proto;
    }

    location / {
        proxy_pass http://huginn:${HUGINN_PORT};
        proxy_http_version 1.1;
        proxy_set_header Host \$host;
        proxy_set_header X-Forwarded-For \$proxy_add_x_forwarded_for;
        proxy_set_header X-Forwarded-Proto \$forwarded_proto;
        proxy_set_header X-Forwarded-Host \$host;
        proxy_read_timeout 300s;
        # Huginn's large assets streamed, not kept in a temporary file of the web container.
        proxy_max_temp_file_size 0;
    }

    include /etc/nginx/common.d/*.conf;
    include /mnt/ddev_config/nginx/*.conf;
}
NGINX
}

function huginn_runtime_config() {
  rt_claim huginn || return 1 ;
  rt_stack image "${HUGINN_IMAGE}" || return 1 ;
  # The stack runs its server as the host's user (www-data), and Huginn's /app is its image's own user's: the database
  # adapter's gem installed at the build (the start's bundle install then writes nothing, and a one-off of this image
  # fetches nothing; CI=true lets Huginn's Gemfile load without its settings, which the start writes), and only what
  # the build itself made given to www-data. The image keeps what its user writes group-writable by root's group (its
  # user runs in group 0), so www-data joins that group too (the stack's setpriv takes its groups: --init-groups); its
  # start writes /app/.env only when there is none, so the build makes none.
  printf '%s\n' "# Huginn's PostgreSQL adapter, and what its start writes, for the stack's user." \
    "RUN cd /app && bundle config set --local path vendor/bundle && bundle config set --local without 'test development' \\" \
    "  && CI=true DATABASE_ADAPTER=postgresql bundle install --quiet \\" \
    "  && mkdir -p /app/tmp /app/log && chown -R www-data:www-data /app/tmp /app/log /app/.bundle /app/Gemfile.lock /app/vendor/bundle/ruby/4.0.0/bin \\" \
    "  && usermod -aG root www-data" \
    | rt_web_build huginn || return 1 ;
  rt_serve "${HUGINN_PORT}" "$(huginn_serve_line)" ;
}

# The command the web container runs off DDEV, from the project's root in it: the image's own start, its settings from
# the project's file.
function huginn_serve_line() {
  echo "set -a ; . ./${HUGINN_OWN}/huginn.env ; set +a ; cd /app && exec /scripts/init" ;
}

# The containers' memory limits (rt_memory, webship/workspace#1044): Huginn's (the service huginn on DDEV, the stack's
# web container elsewhere), the database's and, off DDEV, the stack's mail catcher's.
function huginn_memory() {
  if [ "${1:-ddev}" = ddev ] ; then
    rt_memory huginn "${HUGINN_MEMORY}" || return 1 ;
    # DDEV's web container: its nginx sending the address to Huginn, and DDEV's own services (276 MiB at most).
    rt_memory web "${HUGINN_DDEV_WEB_MEMORY}" || return 1 ;
  else
    rt_memory web "${HUGINN_MEMORY}" || return 1 ;
  fi
  rt_memory db "${HUGINN_DB_MEMORY}" || return 1 ;
  # The generic stack's mail catcher (off DDEV; on DDEV it is in the web container).
  [ "${1:-ddev}" = ddev ] || rt_memory mail "${HUGINN_MAIL_MEMORY}" ;
}

# Ruby run against the project's Huginn in a one-off container of the same image, never in the app's own: its own
# memory limit (HUGINN_RUNNER_MEMORY), the project's settings and database, removed after. The code is read on the
# input (`rails runner -`), with what it needs before it (a password among them), so nothing secret is on a command
# line, and the app's container keeps its limit for its web server and job worker.
#   huginn_oneoff <project folder> < code
function huginn_oneoff() {
  local project_path="$1" runtime name env net engine image ; runtime="$(cd "${project_path}" && huginn_runtime)" ;
  name="$(basename "${project_path}")" ; env="${project_path}/${HUGINN_OWN}/huginn.env" ;
  # The image carries no database adapter's gem: its own start installs the one of DATABASE_ADAPTER (bundle install,
  # docker/scripts/setup_env), and so does the one-off, quietly, before the code.
  local line="cd /app && bundle config set --local path vendor/bundle > /dev/null && bundle config set --local without 'test development' > /dev/null && bundle install --quiet > /dev/null && exec bundle exec rails runner -" ;
  case "${runtime}" in
    ddev|docker|podman)
      engine=docker ; [ "${runtime}" = podman ] && engine=podman ;
      # The project's network: the one its compose project made (ddev-<name> on DDEV, <name> elsewhere).
      local project="${name}" ; [ "${runtime}" = ddev ] && project="ddev-${name}" ;
      net="$("${engine}" network ls --filter "label=com.docker.compose.project=${project}" --format '{{.Name}}' | head -1)" ;
      [ -n "${net}" ] || { echo "The network of ${name} was not found: is it started?" >&2 ; return 1 ; } ;
      # On DDEV the official image; elsewhere the stack's own web image (built from it, on this machine already).
      image="${HUGINN_IMAGE}" ; [ "${runtime}" = ddev ] || image="webship-${name}-web" ;
      "${engine}" run --rm -i --network "${net}" --memory "${HUGINN_RUNNER_MEMORY}" --memory-swap "${HUGINN_RUNNER_MEMORY}" \
        --env-file "${env}" --entrypoint bash "${image}" -lc "${line}" 2>&1 | sed -E $'s/\x1b\\[[0-9;]*[A-Za-z]//g; s/\r$//' ;
      return "${PIPESTATUS[0]}" ;;
    kubernetes)
      local ns="ws-${name}" pod="huginn-runner-$(date +%s)" ;
      # The settings as a Secret of the project's namespace, made from the file (no value on a command line).
      rt_kubectl -n "${ns}" create secret generic huginn-runner-env --from-env-file="${env}" --dry-run=client -o yaml | rt_kubectl apply -f - > /dev/null || return 1 ;
      rt_kubectl -n "${ns}" run "${pod}" -i --rm --quiet --restart=Never --image="webship-${name}-web" --image-pull-policy=Never \
        --overrides="$(python3 -c 'import json,sys; print(json.dumps({"spec": {"containers": [{"name": sys.argv[1], "image": sys.argv[2], "imagePullPolicy": "Never", "stdin": True, "stdinOnce": True, "command": ["bash", "-lc", sys.argv[3]], "envFrom": [{"secretRef": {"name": "huginn-runner-env"}}], "resources": {"limits": {"memory": sys.argv[4]}}}]}}))' "${pod}" "webship-${name}-web" "${line}" "${HUGINN_RUNNER_MEMORY/m/Mi}")" 2>&1 ;
      return $? ;;
  esac
}

# Make (or set again) a user, or remove one, through the plugin's script in a one-off container: its name and role,
# its password read from a file (never on a command line).   huginn_user <project folder> <name> <admin|user|remove> [<password file>]
function huginn_user() {
  local project_path="$1" name="$2" role="$3" file="${4:-}" marker ;
  marker="WSPW$(python3 -c 'import secrets; print(secrets.token_hex(8))')" ;
  {
    printf 'NAME = %s\nROLE = %s\nPASSWORD = <<~%s\n' "'${name}'" "'${role}'" "${marker}" ;
    [ -n "${file}" ] && cat "${file}" ;
    printf '\n%s\n' "${marker}" ;
    cat "${project_path}/${HUGINN_OWN}/huginn-admin.rb" ;
  } | huginn_oneoff "${project_path}" | grep -qE "^(made|removed) ${name}$" ;
}

# The app answers its sign-in page, from this machine.
function huginn_healthy() {
  local project_path="$1" url ;
  url="$(cd "${project_path}" && PROJECT_NAME="$(basename "${project_path}")" huginn_url)" ;
  [ "$(curl -ks -o /dev/null -w '%{http_code}' --max-time 10 "${url}/users/sign_in")" = 200 ] ;
}

# Wait for the app to answer, up to 10 minutes (its first start runs its migrations).
function huginn_wait() {
  local project_path="$1" attempt ;
  for attempt in $(seq 1 120) ; do
    huginn_healthy "${project_path}" && return 0 ;
    sleep 5 ;
  done
  echo "Huginn does not answer its sign-in page." ;
  return 1 ;
}

function huginn_build() {
  trim_project_name ;
  local base_url runtime ;
  runtime="$(huginn_runtime)" ;
  if [ "${RUNTIME:-_none_}" != '_none_' ] && [ "${RUNTIME}" != "${runtime}" ] ; then
    echo "--runtime ${RUNTIME} needs a Webship Workspace with the container runtimes (webship/workspace#694): update the workspace, or build on DDEV." ;
    exit 1 ;
  fi
  case " ${HUGINN_RUNTIMES} " in
    *" ${runtime} "*) ;;
    *) echo "Huginn builds on DDEV, Docker Compose, Podman and Kubernetes for now (--runtime ddev, docker, podman or kubernetes), not on ${runtime}: that runtime is not proven for it yet. Nothing was changed." ; exit 1 ;;
  esac
  if ! declare -F rt_memory > /dev/null ; then
    echo "Huginn's containers are capped through the core's runtime layer (webship/workspace#1044): it needs Webship Workspace 1.0.60 or newer. Update the workspace. Nothing was changed." ;
    exit 1 ;
  fi
  if [ ${#PROJECT_NAME} -gt 40 ] || ! [[ "${PROJECT_NAME}" =~ ^[a-z0-9][a-z0-9-]*$ ]] ; then
    echo "The project name ${PROJECT_NAME} must be small letters, digits and dashes (its address and its containers take it). Nothing was changed." ;
    exit 1 ;
  fi
  local project_path="${WORKSPACE_ROOT}/${doc_name}/${PROJECT_NAME}" ;

  cd ${WORKSPACE_ROOT}/${doc_name} || exit 1 ;
  drop_database ;
  rm -rf "${PROJECT_NAME:?}" ;
  mkdir -p "${PROJECT_NAME}" ;
  cd "${project_path}" || exit 1 ;

  if [ "${runtime}" == 'ddev' ] ; then
    ddev config --project-type=php --docroot="" --database="${HUGINN_DATABASE}" --project-name=${PROJECT_NAME} --auto < /dev/null || exit 1 ;
  else
    ddev config --project-type=generic --webserver-type=generic --docroot="" --database="${HUGINN_DATABASE}" --project-name=${PROJECT_NAME} --auto < /dev/null || exit 1 ;
  fi
  huginn_write_own "${project_path}" || { echo "Huginn's own files could not be written." ; exit 1 ; } ;
  if [ "${runtime}" == 'ddev' ] ; then
    huginn_write_ddev_config "${project_path}" || exit 1 ;
  else
    huginn_runtime_config || { echo "Huginn's stack could not be written through the runtime layer." ; exit 1 ; } ;
  fi
  base_url="$(huginn_url)" ;
  huginn_write_env "${project_path}" "${base_url}" || { echo "Huginn's settings could not be written." ; exit 1 ; } ;
  huginn_memory "${runtime}" || { echo "Huginn's memory limits could not be written through the runtime layer." ; exit 1 ; } ;

  if [ "${INSTALL}" == 'yes' ] ; then
    echo "Starting the project: Huginn ${HUGINN_LINE} with PostgreSQL 17${runtime:+ on ${runtime}}; its first start runs its migrations (some minutes)." ;
    ddev_up start -y < /dev/null || exit 1 ;
    huginn_wait "${project_path}" || exit 1 ;
    huginn_user "${project_path}" "${HUGINN_ADMIN}" admin "${project_path}/${HUGINN_OWN}/admin-password" \
      || { echo "Huginn's admin could not be made." ; exit 1 ; } ;
    echo "${doc_name} ${PROJECT_NAME} is served: Huginn ${HUGINN_LINE}." ;
    echo "Go to ${base_url}   (sign in as ${HUGINN_ADMIN}; its password is in ${HUGINN_OWN}/admin-password)" ;
  else
    echo "${doc_name} ${PROJECT_NAME} is ready: Huginn ${HUGINN_LINE}, at ${base_url} once started; build with --install to make its admin." ;
  fi
  [ "${LAUNCH}" == 'yes' ] && ddev launch ;
  cd ${WORKSPACE_ROOT}/${doc_name};
}

function add_huginn_users() {
  local project_path="${WORKSPACE_ROOT}/${doc_name}/${PROJECT_NAME}" own ;
  own="${project_path}/${HUGINN_OWN}" ;
  ( umask 077 ; python3 -c 'import secrets; print("Ws-" + secrets.token_urlsafe(15), end="")' > "${own}/webship-viewer-password" ) || return 1 ;
  huginn_user "${project_path}" "${HUGINN_VIEWER}" user "${own}/webship-viewer-password" || { echo "  The user ${HUGINN_VIEWER} could not be made." ; return 1 ; } ;
  echo "  The user ${HUGINN_VIEWER} is made; its password is in ${HUGINN_OWN}/webship-viewer-password." ;
}

function cancel_huginn_users() {
  local project_path="${WORKSPACE_ROOT}/${doc_name}/${PROJECT_NAME}" ;
  huginn_user "${project_path}" "${HUGINN_VIEWER}" remove \
    || { echo "  The user ${HUGINN_VIEWER} could not be removed." ; return 1 ; } ;
  rm -f "${project_path}/${HUGINN_OWN}/webship-viewer-password" ;
  echo "  The user ${HUGINN_VIEWER} is removed." ;
}

# ---------------------------------------------------------------------------------------------------------------------
# The step pack in the testing stack
# ---------------------------------------------------------------------------------------------------------------------

# The step pack in the testing stack of a project of this builder: the pack in package.json, its step definitions in
# cucumber.js after webship-js's own, the project's address where the scaffold has its placeholder, and its settings:
# the admin's name and the project's file of its password (read at the run, never written into cucumber.js). Every
# part is skipped when it is already done.
function testing_configure_huginn() {
  local project_path="$1" address ;
  huginn_is_project "${project_path}" || return 0 ;
  if [ ! -f "${project_path}/cucumber.js" ] || [ ! -f "${project_path}/package.json" ] ; then
    echo "  Huginn: cucumber.js is not here yet — run the testing setup again once webship-js is scaffolded." ;
    return 1 ;
  fi
  address="$(cd "${project_path}" && PROJECT_NAME="${PROJECT_NAME:-$(basename "${project_path}")}" huginn_url)" ;
  echo "Adding the step pack for Huginn (${HUGINN_STEPS_PACKAGE} ${HUGINN_STEPS_VERSION}).";
  python3 - "${project_path}" "${HUGINN_STEPS_PACKAGE}" "${HUGINN_STEPS_VERSION}" "${address}" "${HUGINN_OWN}" "${HUGINN_ADMIN}" <<'PYEOF' || return 1
import json, re, sys

project, pack, version, address, own, admin = sys.argv[1:7]

pkg_file = project + '/package.json'
pkg = json.load(open(pkg_file))
if pack not in pkg.get('dependencies', {}) and pack not in pkg.get('devDependencies', {}):
    pkg.setdefault('devDependencies', {})[pack] = version
    open(pkg_file, 'w').write(json.dumps(pkg, indent=2) + '\n')
    print('  package.json: %s %s' % (pack, version))

cucumber_file = project + '/cucumber.js'
src = open(cucumber_file).read()
before = src

if ('node_modules/%s/' % pack) not in src:
    entry = "'node_modules/%s/tests/step-definitions/*.js'," % pack
    core = re.search(r"^([ \t]*)'node_modules/webship-js/tests/step-definitions/[^']*',.*$", src, re.M)
    opening = re.search(r"^([ \t]*)require:[ \t]*\[[ \t]*$", src, re.M)
    if core:
        src = src[:core.end()] + '\n' + core.group(1) + entry + src[core.end():]
    elif opening:
        src = src[:opening.end()] + '\n' + opening.group(1) + '  ' + entry + src[opening.end():]
    else:
        sys.exit("  cucumber.js has no require list this can add to. Add this line to it:\n    " + entry)
    print('  cucumber.js: the step definitions of %s' % pack)

wp = re.search(r"^([ \t]*)worldParameters:[ \t]*\{[ \t]*$", src, re.M)
if wp and not re.search(r"^\s*automationService:\s*\{", src, re.M):
    indent = wp.group(1) + '  '
    lines = ["// Huginn: its admin, and the project's file of the admin's password (read at the run, never written here).",
             "automationService: {",
             "  username: %s," % json.dumps(admin),
             "  passwordFile: process.env.HUGINN_PASSWORD_FILE || require('path').join(__dirname, '%s/admin-password')," % own,
             "},"]
    src = src[:wp.end()] + '\n' + '\n'.join(indent + l for l in lines) + src[wp.end():]
    print("  cucumber.js: the admin and the file of its password")

placeholder = "process.env.LAUNCH_URL || 'http://localhost:8080'"
if address and placeholder in src:
    src = src.replace(placeholder, "process.env.LAUNCH_URL || '%s'" % address)
    print('  cucumber.js: the address of the service (%s)' % address)

if src != before:
    open(cucumber_file, 'w').write(src)
PYEOF
  local feature="$(huginn_plugin_dir)/site.feature" ;
  if [ -f "${feature}" ] && [ ! -f "${project_path}/tests/features/site.feature" ] ; then
    mkdir -p "${project_path}/tests/features" && cp "${feature}" "${project_path}/tests/features/site.feature" && echo "  tests/features/site.feature: a first feature" ;
  fi
}
