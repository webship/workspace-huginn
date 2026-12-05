---
name: huginn-scenarios
description: The phrases of the step pack for Huginn (@webship-js/huginn-steps) for webship-js scenarios of a Huginn project built in the container-based Webship Workspace (DDEV by default) with cmd-huginn-project.sh — signing in as the admin or a user the scenario made, users deactivated and refused, agents made and linked, events sent by hand and found, dry runs, scenarios and their export, the session cookie's flags, no outside requests. Use when writing or fixing a feature for such a project, or when a step about the automation service does not match.
---

# Scenarios for a Huginn project

A person signs in, makes agents that pass events to one another, tries an agent with a dry run before letting it run,
and groups agents in a scenario to share. The pack's phrases say "the automation service", never the platform's name.
The workspace is container-based (DDEV by default). The pack's own features are its examples:
`examples/session.feature` (the admin's session, a user made, deactivated and refused), `examples/agents.feature` (an
event sent by hand and passed along, a dry run, an agent disabled, enabled and deleted) and `examples/scenarios.feature`
(a scenario and its export).

## The book

For any automated functional testing in this work (a Gherkin feature, a step definition, choosing a
step, a test run and its failures), read the book *Automated Functional Testing Recipes* first.

- **Where.** Use the first that exists: `.claude/automated-functional-testing-recipes/` in the project,
  `~/.claude/automated-functional-testing-recipes/` (installed by webship/webship-js-ai-agent,
  webship/webship-js-skills or webship/ai-agents), or
  https://github.com/webship/webship-js-ai-agent/tree/2.0.x/automated-functional-testing-recipes
- **How.** Its `README.md` first, then the chapter that matches the task (one file per chapter,
  named by its subject), not the single complete file.
- **Which wins.** The installed webship-js package and the step pack are the source of truth for
  step phrasing. When they differ from the book, follow them and say so.
- **For Huginn.** Start with `ch10-authentication-authorization.md` (signing in, users, deactivation), `ch06-form-testing-recipes.md`
  (the New Agent and scenario forms), `ch08-modal-dialog-testing.md` (the dry run and the confirms) and
  `ch07-waiting-dynamic-content.md` (a form that loads its options, an event that arrives later).

## Keeping a suite green

- The admin is "admin"; its password is read from `.webship-huginn/admin-password` (the testing setup names the file).
  Never write a password into a feature.
- A user a scenario needs is made with `Given the automation service has a user "<name>"` (a random password in memory),
  and removed at the scenario's end; so is every agent and scenario the steps make.
- An agent type is named as the New Agent list shows it: "Manual Event Agent", "Event Formatting Agent", "Trigger Agent".
  Prefer types that use no network in a suite.
- An agent that receives events makes its own when one reaches it: give it the source in its create step, and send the
  event from the source.

## The phrases

22 step definitions; each has five examples in its JSDoc block.


### `huginn-session.steps.js` (8)

- `Given I am signed in to the automation service as its admin`
- `Given the automation service has a user "<name>"`
- `Given I am signed in to the automation service as "<name>"`
- `When I sign out of the automation service`
- `Then I should be signed out of the automation service`
- `When I deactivate the user "<name>" in the automation service`
- `Then the automation service should refuse to sign in "<name>"`
- `Then the automation service's session cookie should be safe for its scheme`

### `huginn-agents.steps.js` (9)

- `When I create a "<type>" agent named "<name>" in the automation service` (optionally `from the source "<A>"` / `from the sources "<A>" and "<B>"`)
- `Then the automation service should list the agent "<name>"` / `should not list`
- `When I disable the agent "<name>" in the automation service` / `enable`
- `Then the agent "<name>" should be disabled in the automation service` / `should not be disabled`
- `When I delete the agent "<name>" from the automation service`
- `When I send this event from the agent "<name>" in the automation service:` (a JSON doc string)
- `Then the automation service should show an event from "<name>" with "<key>" "<value>"`
- `When I dry run the agent "<name>" with its latest received event`
- `Then the dry run should create an event with "<key>" "<value>"`

### `huginn-scenarios.steps.js` (5)

- `When I create a scenario "<name>" with the agents "<A>" and "<B>" in the automation service`
- `Then the scenario "<name>" should hold the agents "<A>" and "<B>"`
- `Then the export of the scenario "<name>" should name the agents "<A>" and "<B>"`
- `Then the automation service should list the user "<name>"`
- `Then the automation service should make no outside requests`
