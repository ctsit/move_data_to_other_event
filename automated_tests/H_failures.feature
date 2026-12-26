Feature: H. Failures partway through
  Tests 52 and 53 of TESTING.md. These damage data or the database on purpose;
  the database is rebuilt for every feature file.

  Scenario: Setup - import the project and enable the module
    Given I login to REDCap with the user "Test_Admin"
    And I create a new project named "MDOE" by clicking on "New Project" in the menu bar, selecting "Practice / Just for fun" from the dropdown, choosing file "fixtures/mdoe_test_project.xml", and clicking the "Create Project" button
    And I click on the second link labeled "Manage"
    And I click on the button labeled "Enable a module"
    And I click on the button labeled "Enable" in the row labeled "Move Data to Other Event"
    And I click on the button labeled "Configure" in the row labeled "Move Data to Other Event"
    And I check the checkbox labeled "Activate for use"
    And I click on the button labeled "Save"

  @TM52
  Scenario: 52 - When the target save fails, nothing is moved
    Given the "weight" value of record "1" on event "Initial Data" is changed to "not a number"
    And I open Record Home for record "1"
    And I remember all project data
    When I click the form truck for "Participant Info Survey" on event "Initial Data"
    And I choose the target event "intial data clone" in the move dialog
    And I attempt the move with "Migrate Form Data" and see the alert "Could not save data to the target event; nothing was moved."
    Then all project data should be unchanged
    And record "1" on event "Initial Data" should hold "participant_info_survey" data

  @TM53
  Scenario: 53 - An unexpected error gives a generic message and logs the detail
    Given I open Record Home for record "2"
    And I remember all project data
    And I click the form truck for "Participant Morale Questionnaire" on event "Week 2"
    And I choose the target event "Week 1" in the move dialog
    And I start watching the PHP error log
    And the document table is temporarily renamed
    When I attempt the move with "Clone Form Data" and see the alert "An unexpected error occurred. Details were written to the server log."
    Then the document table is restored
    And all project data should be unchanged
    And the PHP error log should contain "Move Data to Other Event, project"
    And the PHP error log should contain "redcap_edocs_metadata"
