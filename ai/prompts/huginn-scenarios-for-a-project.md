Write webship-js scenarios for a Huginn project that already exists in the Webship Workspace.

The launch command below is for Claude Code, the default; the text between the triple quotes can be given to another AI CLI as it is.

```
claude --permission-mode bypassPermissions """
Write webship-js scenarios for the Huginn project <name> in this sites folder
# ~/workspace/<dev|test|sandboxes|demos> · https://<name>.ddev.site · container-based (DDEV by default)
# the step pack for Huginn removes every agent, scenario and user a scenario makes
# a feature to write or a run to read: the book Automated Functional Testing Recipes first (its README.md, then the matching chapter), from .claude/automated-functional-testing-recipes/ in the project, ~/.claude/automated-functional-testing-recipes/ or https://github.com/webship/webship-js-ai-agent/tree/2.0.x/automated-functional-testing-recipes

1. When the project has no cucumber.js, run bash cmd-tools-testing.sh <name>
2. Write tests/features/agents.feature (agents made and linked, an event sent by hand and found, a dry run) and tests/features/people.feature (a user made, signed in, deactivated and refused), with the skill huginn-scenarios
3. bash cmd-tools-testing.sh <name> --run, until every scenario passes for a reason you can say

Report the scenarios, what ran, and what passed.
"""
```
