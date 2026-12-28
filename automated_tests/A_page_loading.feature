Feature: A. Issue #22 and where the module loads
  Tests 1-6 of TESTING.md.

  Scenario: Setup - import the project and enable the module
    Given I login to REDCap with the user "Test_Admin"
    And I create a new project named "MDOE" by clicking on "New Project" in the menu bar, selecting "Practice / Just for fun" from the dropdown, choosing file "fixtures/mdoe_test_project.xml", and clicking the "Create Project" button
    And I open the module manager on this project
    And I click on the button labeled "Enable a module"
    And I click on the button labeled "Enable" in the row labeled "Move Data to Other Event"
    And I click on the button labeled "Configure" in the row labeled "Move Data to Other Event"
    And I check the checkbox labeled "Activate for use"
    And I click on the button labeled "Save"

  @TM1
  Scenario: 1 - A public survey link loads without errors
    Given I copy the public survey link
    And I logout
    And I start watching the PHP error log
    And I watch for JavaScript errors
    When I open the public survey link
    Then I should NOT see the move trucks
    And there should be no JavaScript errors
    And the PHP error log should show no PHP errors

  # The page shown after a submission is where version 1.3.0 threw (issue #22)
  @TM1
  Scenario: 1b - Submitting a public survey loads without errors
    Given I login to REDCap with the user "Test_Admin"
    And I copy the public survey link
    And I logout
    And I start watching the PHP error log
    When I open the public survey link
    And I submit the survey
    Then I should NOT see the move trucks
    And the PHP error log should show no PHP errors

  @TM2
  Scenario: 2a - A survey opened from the survey queue loads without errors
    Given the survey queue is enabled for the "participant_info_survey" survey on event "intial data clone" for record "1"
    And I start watching the PHP error log
    When I open a survey from the survey queue
    Then I should NOT see the move trucks
    And the PHP error log should show no PHP errors

  @TM2
  Scenario: 2b - The "Open survey" option from data entry loads without errors
    Given I login to REDCap with the user "Test_Admin"
    And I open the "participant_info_survey" form for record "2" on event "Initial Data"
    And I start watching the PHP error log
    When I click on the button labeled "Survey options"
    And I click on the survey option label containing "Open survey" label
    Then I should NOT see "Fatal error"
    And I should see "Please complete the survey below"
    And I return to the REDCap page I opened the survey from
    And the PHP error log should show no PHP errors

  @TM3
  Scenario: 3 - Record Home without a record has no trucks and no errors
    Given I watch for JavaScript errors
    And I start watching the PHP error log
    When I open Record Home without a record
    Then I should NOT see the move trucks
    And there should be no JavaScript errors
    And the PHP error log should show no PHP errors

  @TM4
  Scenario: 4 - Other project pages have no trucks and no errors
    Given I watch for JavaScript errors
    And I start watching the PHP error log
    When I open the "participant_info_survey" form for record "1" on event "Initial Data"
    Then I should NOT see the move trucks
    When I open the "Project Setup" project page
    Then I should NOT see the move trucks
    When I open the "Logging" project page
    Then I should NOT see the move trucks
    And there should be no JavaScript errors
    And the PHP error log should show no PHP errors

  @TM5
  Scenario: 5 - No trucks unless the module is activated for the project
    Given I open Record Home for record "1"
    Then I should see the move trucks
    Given the module's "active" project setting is off
    When I open Record Home for record "1"
    Then I should NOT see the move trucks
    And the module's "active" project setting is on

  @TM6
  Scenario: 6 - A non-longitudinal project has no errors
    Given I click on the link labeled "My Projects"
    And I create a new project named "Classic" by clicking on "New Project" in the menu bar, selecting "Practice / Just for fun" from the dropdown, choosing file "fixtures/non_longitudinal.xml", and clicking the "Create Project" button
    And I open the module manager on this project
    And I click on the button labeled "Enable a module"
    And I click on the button labeled "Enable" in the row labeled "Move Data to Other Event"
    And I click on the button labeled "Configure" in the row labeled "Move Data to Other Event"
    And I check the checkbox labeled "Activate for use"
    And I click on the button labeled "Save"
    And I watch for JavaScript errors
    And I start watching the PHP error log
    When I open Record Home for record "1" of the "Classic" project
    Then there should be no JavaScript errors
    And the PHP error log should show no PHP errors
