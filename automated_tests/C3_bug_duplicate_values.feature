Feature: C3. A migrate stores each value once
  Duplicate rows are not visible on screen, so this checks the data table.

  Scenario: Setup - import the project and enable the module
    Given I login to REDCap with the user "Test_Admin"
    And I create a new project named "MDOE" by clicking on "New Project" in the menu bar, selecting "Practice / Just for fun" from the dropdown, choosing file "fixtures/mdoe_test_project.xml", and clicking the "Create Project" button
    And I click on the second link labeled "Manage"
    And I click on the button labeled "Enable a module"
    And I click on the button labeled "Enable" in the row labeled "Move Data to Other Event"
    And I click on the button labeled "Configure" in the row labeled "Move Data to Other Event"
    And I check the checkbox labeled "Activate for use"
    And I click on the button labeled "Save"

  @TM12
  Scenario: A migrate stores each value in the target only once
    Given I open Record Home for record "1"
    And I remember the "participant_info_survey" data of record "1" on event "Initial Data" as "info"
    When I click the form truck for "Participant Info Survey" on event "Initial Data"
    And I choose the target event "intial data clone" in the move dialog
    And I complete the move with "Migrate Form Data"
    Then record "1" on event "intial data clone" should hold the "participant_info_survey" data remembered as "info"
    And record "1" on event "intial data clone" should store each value only once
