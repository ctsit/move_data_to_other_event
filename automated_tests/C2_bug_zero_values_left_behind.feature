@module-bug
Feature: C2. Module bug - a migrate leaves zero values in the source event
  TESTING.md tests 12, 14, 16 and 19 expect the source to be blank after a migrate.
  This fails until the module clears values of 0 as well.

  Scenario: Setup - import the project and enable the module
    Given I login to REDCap with the user "Test_Admin"
    And I create a new project named "MDOE" by clicking on "New Project" in the menu bar, selecting "Practice / Just for fun" from the dropdown, choosing file "fixtures/mdoe_test_project.xml", and clicking the "Create Project" button
    And I click on the second link labeled "Manage"
    And I click on the button labeled "Enable a module"
    And I click on the button labeled "Enable" in the row labeled "Move Data to Other Event"
    And I click on the button labeled "Configure" in the row labeled "Move Data to Other Event"
    And I check the checkbox labeled "Activate for use"
    And I click on the button labeled "Save"

  @TM14
  Scenario: A migrated form is blank in the source, including answers coded 0
    Given I open Record Home for record "1"
    And I remember the "prescreening_survey" data of record "1" on event "Initial Data" as "screening"
    When I click the form truck for "Pre-Screening Survey" on event "Initial Data"
    And I choose the target event "intial data clone" in the move dialog
    And I complete the move with "Migrate Form Data"
    Then record "1" on event "intial data clone" should hold the "prescreening_survey" data remembered as "screening"
    And record "1" on event "Initial Data" should hold no "prescreening_survey" data
