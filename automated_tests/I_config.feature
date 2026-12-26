Feature: I. Language and configuration
  Tests 54-56 of TESTING.md. The part of 56 that needs a REDCap older than
  redcap-version-min stays manual.

  Scenario: Setup - import the project and enable the module
    Given I login to REDCap with the user "Test_Admin"
    And I create a new project named "MDOE" by clicking on "New Project" in the menu bar, selecting "Practice / Just for fun" from the dropdown, choosing file "fixtures/mdoe_test_project.xml", and clicking the "Create Project" button
    And I click on the second link labeled "Manage"
    And I click on the button labeled "Enable a module"
    And I click on the button labeled "Enable" in the row labeled "Move Data to Other Event"
    And I click on the button labeled "Configure" in the row labeled "Move Data to Other Event"
    And I check the checkbox labeled "Activate for use"
    And I click on the button labeled "Save"

  @TM54
  Scenario: 54 - The configuration dialog shows the setting labels
    Given I open the module configuration on this project
    Then I should see "Activate for use"
    And I should see "Allow non-designers to see and use this module"

  @TM56
  Scenario: 56 - The module list shows the current version
    Given I open the module list in the Control Center
    Then I should see "v0.0.0" in the row labeled "Move Data to Other Event"

  @TM55
  Scenario: 55 - Strings from a selected language file are used
    Given a Test language file exists with these strings changed:
      | setting_active      | TEST Activate     |
      | dialog_prompt       | TEST prompt       |
      | button_clone_form   | TEST Clone Form   |
      | button_migrate_form | TEST Migrate Form |
      | failure_prefix      | TEST failure:     |
      | error_locked        | TEST locked       |
    And I open the module configuration on this project
    And I choose the "Test" language file in the module configuration
    And I save the module configuration
    When I open the module configuration on this project
    Then I should see "TEST Activate"
    Given I open Record Home for record "1"
    When I click the form truck for "Participant Morale Questionnaire" on event "Week 2"
    Then the move dialog should contain "TEST prompt"
    And the move dialog should contain "TEST Clone Form"
    Given I choose the target event "Week 1" in the move dialog
    And the "participant_morale_questionnaire" form of record "1" on event "Week 1" gets locked behind the page
    When I attempt the move with "TEST Migrate Form" and see an alert containing "TEST failure: TEST locked"
    Then the Test language file is removed
