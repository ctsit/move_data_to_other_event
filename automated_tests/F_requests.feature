Feature: F. Hand-built requests
  Tests 32-44 of TESTING.md, plus the internals checks 60 and 62. Requests go
  through the module's own JavaScript object, as in TESTING.md's console snippet.
  Test_User1 is an editor and Test_User3 is in DAG A. Tests 34-44 run as the
  super user so that a module bug affecting other users does not hide them.
  Test 33 is last because that bug makes it fail.

  Scenario: Setup - import the project and enable the module
    Given I login to REDCap with the user "Test_Admin"
    And I create a new project named "MDOE" by clicking on "New Project" in the menu bar, selecting "Practice / Just for fun" from the dropdown, choosing file "fixtures/mdoe_test_project.xml", and clicking the "Create Project" button
    And I click on the second link labeled "Manage"
    And I click on the button labeled "Enable a module"
    And I click on the button labeled "Enable" in the row labeled "Move Data to Other Event"
    And I click on the button labeled "Configure" in the row labeled "Move Data to Other Event"
    And I check the checkbox labeled "Activate for use"
    And I click on the button labeled "Save"
    And I click on the link labeled "User Rights"
    And I enter "Test_User1" into the input field labeled "Add with custom rights"
    And I click on the button labeled "Add with custom rights"
    And I check the User Right named "Delete Records"
    And I click on the button labeled "Add user"
    Then I should see "successfully added"
    And I click on the link labeled "User Rights"
    And I enter "Test_User3" into the input field labeled "Add with custom rights"
    And I click on the button labeled "Add with custom rights"
    And I check the User Right named "Delete Records"
    And I click on the button labeled "Add user"
    Then I should see "successfully added"
    And the user "Test_User3" is assigned to the data access group "DAG A"

  @TM34
  Scenario: 34 - A target that already holds data is refused
    Given I login to REDCap with the user "Test_Admin"
    And I open Record Home for record "1"
    And I remember all project data
    When I send a move request with:
      | sourceEventId | Week 2 |
      | targetEventId | Week 3 |
      | formNames | participant_morale_questionnaire |
    Then the request should be refused with "The target event already has data for the selected forms"
    And all project data should be unchanged

  @TM35
  Scenario: 35 - A form not designated in the target event is refused
    Given I open Record Home for record "1"
    And I remember all project data
    When I send a move request with:
      | sourceEventId | Initial Data |
      | targetEventId | Week 1 |
      | formNames | prescreening_survey |
    Then the request should be refused with "Not all of the selected forms are designated for event Week 1"
    And all project data should be unchanged

  @TM36
  Scenario: 36 - Source and target must differ
    Given I open Record Home for record "1"
    And I remember all project data
    When I send a move request with:
      | sourceEventId | Week 2 |
      | targetEventId | Week 2 |
      | formNames | participant_morale_questionnaire |
    Then the request should be refused with "Source and target events must differ"
    And all project data should be unchanged

  @TM37
  Scenario: 37 - An event from another project is refused
    Given I open Record Home for record "1"
    And I remember all project data
    When I send a move request with a "sourceEventId" event from another project
    Then the request should be refused with "Invalid sourceEventId"
    And all project data should be unchanged
    When I send a move request with a "targetEventId" event from another project
    Then the request should be refused with "Invalid targetEventId"
    And all project data should be unchanged

  @TM38 @TM60
  Scenario: 38 - A target in the other arm is refused
    Given I open Record Home for record "1"
    And I remember all project data
    When I send a move request with:
      | sourceEventId | Week 2 |
      | targetEventId | Other Arm |
      | formNames | participant_morale_questionnaire |
    Then the request should be refused with "The source and target events must be in the same arm"
    And all project data should be unchanged

  @TM39
  Scenario: 39 - Bad form names are refused
    Given I open Record Home for record "1"
    And I remember all project data
    When I send a move request with:
      | sourceEventId | Week 2 |
      | targetEventId | Week 1 |
      | formNames | not_a_form |
    Then the request should be refused with "Invalid formNames"
    And all project data should be unchanged
    When I send a move request with:
      | sourceEventId | Week 2 |
      | targetEventId | Week 1 |
      | formNames | (none) |
    Then the request should be refused with "Invalid formNames"
    And all project data should be unchanged
    When I send a move request with:
      | sourceEventId | Week 2 |
      | targetEventId | Week 1 |
      | formNames | (string) participant_morale_questionnaire |
    Then the request should be refused with "Invalid formNames"
    And all project data should be unchanged

  @TM40
  Scenario: 40 - A record that does not exist is refused
    Given I open Record Home for record "1"
    And I remember all project data
    When I send a move request with:
      | sourceEventId | Week 2 |
      | targetEventId | Week 1 |
      | formNames | participant_morale_questionnaire |
      | recordId | 999 |
    Then the request should be refused with "Record does not exist"
    And all project data should be unchanged

  @TM41
  Scenario: 41 - deleteSourceData must be a boolean
    Given I open Record Home for record "1"
    And I remember all project data
    When I send a move request with:
      | sourceEventId | Week 2 |
      | targetEventId | Week 1 |
      | formNames | participant_morale_questionnaire |
      | deleteSourceData | maybe |
    Then the request should be refused with "Invalid deleteSourceData"
    And all project data should be unchanged

  @TM42
  Scenario: 42 - An undeclared action is an error
    Given I open Record Home for record "1"
    And I remember all project data
    When I send the unknown module action "foo"
    Then the request should be rejected by the framework
    And all project data should be unchanged

  @TM43
  Scenario: 43 - A source with no data is refused
    Given I open Record Home for record "1"
    And I remember all project data
    When I send a move request with:
      | sourceEventId | Week 4 |
      | targetEventId | Week 5 |
      | formNames | participant_morale_questionnaire |
    Then the request should be refused with "There is no data to move in the selected forms"
    And all project data should be unchanged

  @TM44
  Scenario: 44 - The removed migratedata page does nothing
    Given I open Record Home for record "1"
    And I remember all project data
    When I request the removed migratedata page
    Then all project data should be unchanged

  # Proves the refusals above came from their own checks, not from a broken request path
  Scenario: Control - a valid request from the same user succeeds
    Given I open Record Home for record "2"
    When I send a move request with:
      | sourceEventId | Week 2 |
      | targetEventId | Week 1 |
      | formNames | participant_morale_questionnaire |
      | recordId | 2 |
      | deleteSourceData | false |
    Then the request should succeed
    And record "2" on event "Week 1" should hold "participant_morale_questionnaire" data

  @TM32
  Scenario: 32 - A user who may not use the module is refused
    Given the module's "allow_non_designers" project setting is on
    And I login to REDCap with the user "Test_User1"
    And I open Record Home for record "1"
    And I remember all project data
    And the module's "allow_non_designers" project setting is off
    When I send a move request with:
      | sourceEventId | Week 2 |
      | targetEventId | Week 1 |
      | formNames | participant_morale_questionnaire |
    Then the request should be refused with "You do not have permission to move data in this project"
    And all project data should be unchanged
    And the module's "allow_non_designers" project setting is on

  @TM33 @TM62
  Scenario: 33 - A user in a data access group cannot reach another group's record
    Given I login to REDCap with the user "Test_User3"
    And I open Record Home for record "11"
    And I remember all project data
    When I send a move request with:
      | sourceEventId | Week 2 |
      | targetEventId | Week 1 |
      | formNames | participant_morale_questionnaire |
      | recordId | 12 |
    Then the request should be refused with "Record does not exist"
    And all project data should be unchanged
    When I send a move request with:
      | sourceEventId | Week 2 |
      | targetEventId | Week 1 |
      | formNames | participant_morale_questionnaire |
      | recordId | 11 |
      | deleteSourceData | false |
    Then the request should succeed
