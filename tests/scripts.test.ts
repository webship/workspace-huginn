import test from 'node:test';
import assert from 'node:assert';
import fs from 'fs';
import os from 'os';
import path from 'path';
import { spawnSync } from 'child_process';

// Compiled, these tests run from dist/tests, so the package root is one folder further up.
const PKG = fs.existsSync(path.join(__dirname, '..', 'package.json')) ? path.join(__dirname, '..') : path.join(__dirname, '..', '..');
const FUNCTIONS = path.join(PKG, 'scripts', 'functions', 'fun-huginn.sh');
const STAND_INS = path.join(PKG, 'tests', 'fixtures', 'stand-ins.sh');
const read = (f: string) => fs.readFileSync(path.join(PKG, f), 'utf8');
const tmp = (name: string) => fs.mkdtempSync(path.join(os.tmpdir(), `huginn-${name}-`));
const IMAGE = 'ghcr.io/huginn/huginn@sha256:1fe9274ebf5f3d6e20ece08d9ce4dabb8e4e4b4ac39ca2f6ddc3d7bd68614035';

// The cucumber.js webship-js 2.0.19 scaffolds (bin/init-webship.js), as far as the testing hook reads it.
const SCAFFOLD = `module.exports = {
  default: {
    timeout: 30000,
    requireModule: ['tsx/cjs'],
    require: [
      'node_modules/webship-js/tests/step-definitions/**/*.js',          // Webship-js core step definitions.
      'tests/step-definitions/**/*.js',                                  // Your custom step definitions.
    ],
    paths: ['tests/features/**/*.feature'],
    worldParameters: {
      launchUrl: process.env.LAUNCH_URL || 'http://localhost:8080',
      selectors: {
        css: {},
      },
    },
  },
};
`;

/** Run bash with the stand-ins and the plugin's functions sourced; every call of a stand-in is written to LOG. */
function bash(script: string, env: Record<string, string> = {}) {
  const dir = tmp('run');
  const log = path.join(dir, 'calls.log');
  const r = spawnSync('bash', ['-c', `source ${STAND_INS}\nsource ${FUNCTIONS}\n${script}`], { encoding: 'utf8', cwd: env.CWD || dir, env: { ...process.env, LOG: log, ...env } });
  const calls = fs.existsSync(log) ? fs.readFileSync(log, 'utf8') : '';
  return { status: r.status, stdout: r.stdout, stderr: r.stderr, calls, dir };
}

/** A workspace with the tooling folder the installer would have filled, and a project folder. */
function workspace(kind: 'huginn' | 'drupal') {
  const root = tmp('ws');
  const dir = path.join(root, 'dev', 'hg1');
  fs.mkdirSync(path.join(dir, '.ddev'), { recursive: true });
  fs.writeFileSync(path.join(dir, '.ddev', 'config.yaml'), `name: hg1\ntype: ${kind === 'drupal' ? 'drupal11' : 'php'}\n`);
  if (kind !== 'drupal') fs.writeFileSync(path.join(dir, '.ddev', 'config.huginn.yaml'), '# Huginn in this project.\n');
  fs.writeFileSync(path.join(dir, 'cucumber.js'), SCAFFOLD);
  fs.writeFileSync(path.join(dir, 'package.json'), JSON.stringify({ name: 'hg1', devDependencies: { 'webship-js': '^2.0.20' } }, null, 2));
  const scripts = path.join(root, 'core', 'scripts');
  const plug = path.join(scripts, 'plugins', 'huginn');
  fs.mkdirSync(plug, { recursive: true });
  for (const f of ['testing/site.feature', 'scripts/huginn-admin.rb']) {
    fs.copyFileSync(path.join(PKG, f), path.join(plug, path.basename(f)));
  }
  return { root, dir, scripts };
}

function loadConfig(file: string, env: Record<string, string> = {}) {
  const r = spawnSync(process.execPath, ['-e', 'process.stdout.write(JSON.stringify(require(process.argv[1])))', file], { encoding: 'utf8', env: { ...process.env, ...env } });
  assert.strictEqual(r.status, 0, r.stderr);
  return JSON.parse(r.stdout);
}

// Huginn answers at once: no container is asked.
const HEALTHY = `huginn_healthy() { echo "healthy $1" >> "$LOG" ; return 0 ; } ;`;

test('no default users; the user tools make and remove the viewer in a one-off container, its password never on a command line', () => {
  const { root, dir } = workspace('huginn');
  const own = path.join(dir, '.webship-huginn');
  fs.mkdirSync(own);
  fs.copyFileSync(path.join(PKG, 'scripts', 'huginn-admin.rb'), path.join(own, 'huginn-admin.rb'));
  fs.writeFileSync(path.join(own, 'huginn.env'), 'DATABASE_HOST=db\n');
  const r = bash('set_huginn_users ; echo "users=${#users[@]}" ; add_huginn_users ; ls -l .webship-huginn/webship-viewer-password | cut -c1-10 ; cat "$LOG.input" > input.txt ; cp .webship-huginn/webship-viewer-password pw.txt ; cancel_huginn_users', { WORKSPACE_ROOT: root, doc_name: 'dev', PROJECT_NAME: 'hg1', CWD: dir });
  assert.strictEqual(r.status, 0, r.stderr + r.stdout);
  assert.match(r.stdout, /^users=0$/m);
  assert.match(r.stdout, /^-rw-------$/m, 'the password file is 0600');
  assert.match(r.calls, /^docker run --rm -i --network ddev-hg1_default --memory 512m --memory-swap 512m --env-file \S+\/\.webship-huginn\/huginn\.env --entrypoint bash ghcr\.io\/huginn\/huginn@sha256:1fe9274e\S+ -lc cd \/app && bundle config set --local path vendor\/bundle .* && bundle install --quiet > \/dev\/null && exec bundle exec rails runner -$/m, 'a one-off of the same image, its own limit, the project\'s network and settings');
  const input = fs.readFileSync(path.join(dir, 'input.txt'), 'utf8');
  const password = fs.readFileSync(path.join(dir, 'pw.txt'), 'utf8').trim();
  assert.ok(input.includes(password), 'the password goes on the input');
  assert.ok(!r.calls.includes(password), 'and never on a command line');
  assert.match(input, /^NAME = 'webship-viewer'$/m);
  assert.match(r.stdout, /The user webship-viewer is removed\./);
  assert.ok(!fs.existsSync(path.join(own, 'webship-viewer-password')), 'its file removed with it');
});

test('the testing hook adds the step pack, the admin and the file of its password (read at the run), the address and a first feature, once', () => {
  const { dir, scripts } = workspace('huginn');
  const r = bash(`testing_configure_huginn ${dir}`, { WORKSPACE_SCRIPTS: scripts, PROJECT_NAME: 'hg1' });
  assert.strictEqual(r.status, 0, r.stderr + r.stdout);
  assert.strictEqual(JSON.parse(fs.readFileSync(path.join(dir, 'package.json'), 'utf8')).devDependencies['@webship-js/huginn-steps'], '^2.0.0');
  const config = loadConfig(path.join(dir, 'cucumber.js'), { HUGINN_PASSWORD_FILE: '' }).default;
  assert.ok(config.require.includes('node_modules/@webship-js/huginn-steps/tests/step-definitions/*.js'));
  assert.strictEqual(config.worldParameters.automationService.username, 'admin');
  assert.strictEqual(config.worldParameters.automationService.passwordFile, path.join(dir, '.webship-huginn', 'admin-password'), 'the project\'s own file, never the password');
  assert.strictEqual(config.worldParameters.launchUrl, 'https://hg1.ddev.site');
  assert.ok(fs.existsSync(path.join(dir, 'tests', 'features', 'site.feature')));
  const again = bash(`testing_configure_huginn ${dir}`, { WORKSPACE_SCRIPTS: scripts, PROJECT_NAME: 'hg1' });
  assert.doesNotMatch(again.stdout, /cucumber\.js:|package\.json:|site\.feature/, 'a second run adds nothing');
});

test('the testing hook leaves any other project alone', () => {
  const { dir, scripts } = workspace('drupal');
  const r = bash(`testing_configure_huginn ${dir}`, { WORKSPACE_SCRIPTS: scripts });
  assert.strictEqual(r.status, 0);
  assert.strictEqual(r.stdout, '');
});

test('a new project on DDEV: Huginn as a service of the project, DDEV\'s PostgreSQL, nginx sending the address to it, its settings and admin', () => {
  const { root, scripts } = workspace('drupal');
  const r = bash(`${HEALTHY} huginn_build`, { WORKSPACE_SCRIPTS: scripts, WORKSPACE_ROOT: root, doc_name: 'dev', PROJECT_NAME: 'hg2', INSTALL: 'yes' });
  assert.strictEqual(r.status, 0, r.stdout + r.stderr);
  const dir = path.join(root, 'dev', 'hg2');
  const own = path.join(dir, '.webship-huginn');
  assert.strictEqual(fs.statSync(own).mode & 0o777, 0o700);
  for (const f of ['admin-password', 'huginn.env', 'app-secret']) assert.strictEqual(fs.statSync(path.join(own, f)).mode & 0o777, 0o600, f);
  const password = fs.readFileSync(path.join(own, 'admin-password'), 'utf8');
  const secret = fs.readFileSync(path.join(own, 'app-secret'), 'utf8');
  assert.ok(password.length >= 20 && secret.length >= 128);
  assert.ok(!r.calls.includes(password) && !r.stdout.includes(password) && !r.calls.includes(secret), 'no secret on a command line or in the output');
  const env = fs.readFileSync(path.join(own, 'huginn.env'), 'utf8').split('\n');
  for (const line of ['DATABASE_ADAPTER=postgresql', 'DATABASE_HOST=db', 'DATABASE_NAME=db', 'DO_NOT_SEED=true', 'DOMAIN=hg2.ddev.site', 'FORCE_SSL=true', 'WEB_CONCURRENCY=1', 'RAILS_ENV=production', 'PORT=3000']) {
    assert.ok(env.includes(line), line);
  }
  const compose = fs.readFileSync(path.join(dir, '.ddev', 'docker-compose.huginn.yaml'), 'utf8');
  assert.ok(compose.includes(`image: ${IMAGE}`));
  assert.match(compose, /env_file:\n {6}- \.\.\/\.webship-huginn\/huginn\.env/);
  const nginx = fs.readFileSync(path.join(dir, '.ddev', 'nginx_full', 'nginx-site.conf'), 'utf8');
  assert.match(nginx, /proxy_pass http:\/\/huginn:3000;/);
  assert.doesNotMatch(nginx, /ddev-generated/);
  assert.match(r.calls, /ddev config --project-type=php --docroot= --database=postgres:17 --project-name=hg2 --auto[\s\S]*ddev start -y\n[\s\S]*healthy /);
  assert.match(r.calls, /^rt_memory huginn 1g\nrt_memory web 512m\nrt_memory db 384m$/m, 'Huginn, DDEV\'s web container and the database capped through the core');
  assert.match(r.calls, /^docker run --rm -i --network ddev-hg1_default --memory 512m/m, 'the admin made in a one-off container');
  assert.match(fs.readFileSync(`${r.dir}/calls.log.input`, 'utf8'), /^NAME = 'admin'\nROLE = 'admin'$/m);
});

test('an older Workspace, without the core\'s memory limit: said, before anything is made', () => {
  const { root, scripts } = workspace('drupal');
  const r = bash('unset -f rt_memory ; huginn_build', { WORKSPACE_SCRIPTS: scripts, WORKSPACE_ROOT: root, doc_name: 'dev', PROJECT_NAME: 'hg6' });
  assert.strictEqual(r.status, 1);
  assert.match(r.stdout, /needs Webship Workspace 1\.0\.60 or newer/);
  assert.doesNotMatch(r.calls, /ddev config/);
});

test('a bad name or an unproven runtime stop the build before anything is made', () => {
  const { root, scripts } = workspace('drupal');
  const r = bash('huginn_build', { WORKSPACE_SCRIPTS: scripts, WORKSPACE_ROOT: root, doc_name: 'dev', PROJECT_NAME: 'Bad_Name' });
  assert.strictEqual(r.status, 1);
  assert.doesNotMatch(r.calls, /drop_database|ddev config/);
  const l = bash('runtime_of() { echo lando ; } ; huginn_build', { WORKSPACE_SCRIPTS: scripts, WORKSPACE_ROOT: root, doc_name: 'dev', PROJECT_NAME: 'hg4' });
  assert.match(l.stdout, /not proven for it yet/);
});

for (const rt of ['docker', 'podman']) {
  test(`on ${rt}: Huginn's image as the stack, its own start as the server, its database capped, its admin made in a one-off of the stack's image`, () => {
    const { root, scripts } = workspace('drupal');
    const stubs = `runtime_of() { echo ${rt} ; } ; rt_url() { echo http://127.0.0.1:8600 ; } ; rt_claim() { echo "rt_claim $*" >> "$LOG" ; } ; rt_stack() { echo "rt_stack $*" >> "$LOG" ; } ; rt_serve() { echo "rt_serve $*" >> "$LOG" ; } ; rt_web_build() { echo "rt_web_build $1: $(grep -v '^#' | tr '\\n' ' ')" >> "$LOG" ; } ;`;
    const r = bash(`${stubs} ${HEALTHY} huginn_build`, { WORKSPACE_SCRIPTS: scripts, WORKSPACE_ROOT: root, doc_name: 'dev', PROJECT_NAME: 'hg5', INSTALL: 'yes', NET_NAME: 'hg5_default' });
    assert.strictEqual(r.status, 0, r.stdout + r.stderr);
    assert.match(r.calls, /ddev config --project-type=generic --webserver-type=generic --docroot= --database=postgres:17 --project-name=hg5/);
    assert.match(r.calls, /^rt_claim huginn$/m);
    assert.ok(r.calls.includes(`rt_stack image ${IMAGE}\n`));
    assert.match(r.calls, /^rt_web_build huginn: RUN cd \/app && .*CI=true DATABASE_ADAPTER=postgresql bundle install --quiet .* chown -R www-data:www-data \/app\/tmp \/app\/log \/app\/\.bundle \/app\/Gemfile\.lock \/app\/vendor\/bundle\/ruby\/4\.0\.0\/bin .* usermod -aG root www-data/m, 'the adapter at the build, and what the start writes given to the stack\'s user');
    assert.doesNotMatch(r.calls, /touch \/app\/\.env/, 'no empty settings file: the start writes its own only when there is none');
    assert.match(r.calls, /^rt_serve 3000 set -a ; \. \.\/\.webship-huginn\/huginn\.env ; set \+a ; cd \/app && exec \/scripts\/init$/m);
    assert.match(r.calls, /^rt_memory web 1g\nrt_memory db 384m\nrt_memory mail 128m$/m, 'Huginn, its database and the stack\'s mail catcher capped');
    assert.match(r.calls, new RegExp(`^${rt} run --rm -i --network hg5_default --memory 512m --memory-swap 512m --env-file \\S+ --entrypoint bash webship-hg5-web -lc`, 'm'), 'a one-off of the stack\'s own image');
    const env = fs.readFileSync(path.join(root, 'dev', 'hg5', '.webship-huginn', 'huginn.env'), 'utf8');
    assert.match(env, /^DOMAIN=127\.0\.0\.1:8600$/m);
    assert.match(env, /^FORCE_SSL=false$/m, 'plain http: no Secure cookie');
    assert.doesNotMatch(r.calls + r.stdout, /ddev\.site/);
  });
}

test('on kubernetes the one-off is a pod of the project\'s namespace: its settings from a Secret made from the file, its own limit', () => {
  const dir = tmp('k8s');
  fs.mkdirSync(path.join(dir, 'hg7', '.webship-huginn'), { recursive: true });
  const p = path.join(dir, 'hg7');
  fs.copyFileSync(path.join(PKG, 'scripts', 'huginn-admin.rb'), path.join(p, '.webship-huginn', 'huginn-admin.rb'));
  fs.writeFileSync(path.join(p, '.webship-huginn', 'huginn.env'), 'DATABASE_HOST=db\n');
  fs.writeFileSync(path.join(p, 'pw'), 'Ws-a-password-of-the-test');
  const r = bash(`runtime_of() { echo kubernetes ; } ; huginn_user ${p} webship-viewer user ${p}/pw && echo ok`);
  assert.strictEqual(r.status, 0, r.stderr + r.stdout);
  assert.match(r.stdout, /^ok$/m);
  assert.match(r.calls, /kubectl -n ws-hg7 create secret generic huginn-runner-env --from-env-file=\S+\/huginn\.env --dry-run=client -o yaml/);
  assert.match(r.calls, /kubectl -n ws-hg7 run huginn-runner-\d+ -i --rm --quiet --restart=Never --image=webship-hg7-web --image-pull-policy=Never --overrides=[\s\S]*"stdinOnce": true[\s\S]*"memory": "512Mi"/, 'its input attached once, as kubectl run -i would');
  assert.ok(!r.calls.includes('Ws-a-password-of-the-test'), 'the password never on a command line');
});

test('the first feature names no platform in the words of a step', () => {
  const lines = read('testing/site.feature').split('\n').filter((l) => /^\s*(Given|When|Then|And|But) /.test(l));
  assert.ok(lines.length >= 6);
  for (const s of lines) assert.doesNotMatch(s, /huginn|ruby|rails/i, s);
});
