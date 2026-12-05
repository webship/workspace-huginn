Feature: The project's Huginn
  As the admin of the project's agents
  I want to sign in, make an agent and send it an event
  So that I know the service works for its people

  Scenario: The admin signs in and its session is safe
    Given I am signed in to the automation service as its admin
    Then the automation service's session cookie should be safe for its scheme
    And the automation service should list the user "admin"
    And the automation service should make no outside requests

  Scenario: An event sent by hand
    Given I am signed in to the automation service as its admin
    When I create a "Manual Event Agent" agent named "First Gauge" in the automation service
    And I send this event from the agent "First Gauge" in the automation service:
      """
      {"reading": "first"}
      """
    Then the automation service should show an event from "First Gauge" with "reading" "first"
