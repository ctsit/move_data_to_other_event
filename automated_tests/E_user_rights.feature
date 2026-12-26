Feature: E. Rights enforced on the server
  Tests 26-31 of TESTING.md, plus the related internals checks 57 and 58.
  Test_User1 has Read Only on one form, Test_User2 has no Delete Records right,
  Test_User3 is in DAG A, and Test_User4 is a designer without Delete Records.

  Known module bug: on REDCap 17.5.10 the user rights have no 'forms' array, so
  every non-super user is refused. Tests 26-30 fail until that is fixed.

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
    And I set the rights dialog to Read Only on the "participant_morale_questionnaire" form
    And I click on the button labeled "Add user"
    Then I should see "successfully added"
    And I click on the link labeled "User Rights"
    And I enter "Test_User2" into the input field labeled "Add with custom rights"
    And I click on the button labeled "Add with custom rights"
    And I click on the button labeled "Add user"
    Then I should see "successfully added"
    And I click on the link labeled "User Rights"
    And I enter "Test_User3" into the input field labeled "Add with custom rights"
    And I click on the button labeled "Add with custom rights"
    And I check the User Right named "Delete Records"
    And I click on the button labeled "Add user"
    Then I should see "successfully added"
    And I click on the link labeled "User Rights"
    And I enter "Test_User4" into the input field labeled "Add with custom rights"
    And I click on the button labeled "Add with custom rights"
    And I check the User Right named "Project Setup & Design"
    And I click on the button labeled "Add user"
    Then I should see "successfully added"
    And the user "Test_User1" should have Read Only rights on the "participant_morale_questionnaire" form
    And the user "Test_User3" is assigned to the data access group "DAG A"
    And the module's "allow_non_designers" project setting is on

  # First: non-super users are blocked by a module bug, and a failure skips the rest
  @TM31
  Scenario: 31 - A super user with no project rights can migrate and clone
    Given I login to REDCap with the user "Test_Admin"
    And I remove all project rights of "Test_Admin"
    And I remember the "participant_info_survey" data of record "4" on event "Initial Data" as "info"
    And I open Record Home for record "4"
    When I click the form truck for "Participant Info Survey" on event "Initial Data"
    And I choose the target event "intial data clone" in the move dialog
    And I complete the move with "Clone Form Data"
    Then record "4" on event "intial data clone" should hold the "participant_info_survey" data remembered as "info"
    And I open Record Home for record "4"
    And I click the form truck for "Participant Morale Questionnaire" on event "Week 2"
    And I choose the target event "Week 1" in the move dialog
    When I complete the move with "Migrate Form Data"
    Then record "4" on event "Week 1" should hold "participant_morale_questionnaire" data
    And record "4" on event "Week 2" should hold no "participant_morale_questionnaire" data apart from zeros

  @TM26 @TM57
  Scenario: 26 - Read-only rights on a form refuse a migrate
    Given I login to REDCap with the user "Test_User1"
    And I open Record Home for record "1"
    And I click the form truck for "Participant Morale Questionnaire" on event "Week 2"
    And I choose the target event "Week 1" in the move dialog
    And I remember all project data
    When I attempt the move with "Migrate Form Data" and see the alert "You do not have edit rights to form participant_morale_questionnaire"
    Then all project data should be unchanged

  @TM27 @TM58
  Scenario: 27 - Without Delete Records a migrate is refused
    Given I login to REDCap with the user "Test_User2"
    And I open Record Home for record "2"
    And I click the form truck for "Participant Morale Questionnaire" on event "Week 2"
    And I choose the target event "Week 1" in the move dialog
    And I remember all project data
    When I attempt the move with "Migrate Form Data" and see the alert "Migrating removes data from the source event, which requires the Delete Records right"
    Then all project data should be unchanged

  @TM28 @TM58
  Scenario: 28 - Without Delete Records a clone succeeds
    Given I remember the "participant_morale_questionnaire" data of record "2" on event "Week 2" as "morale"
    And I open Record Home for record "2"
    And I click the form truck for "Participant Morale Questionnaire" on event "Week 2"
    And I choose the target event "Week 1" in the move dialog
    When I complete the move with "Clone Form Data"
    Then record "2" on event "Week 1" should hold the "participant_morale_questionnaire" data remembered as "morale"

  @TM29 @TM57
  Scenario: 29 - A user in a data access group moves data in their group's record
    Given I login to REDCap with the user "Test_User3"
    And I remember the "participant_info_survey" data of record "11" on event "Initial Data" as "info"
    And I open Record Home for record "11"
    When I click the form truck for "Participant Info Survey" on event "Initial Data"
    And I choose the target event "intial data clone" in the move dialog
    And I complete the move with "Migrate Form Data"
    Then record "11" on event "intial data clone" should hold the "participant_info_survey" data remembered as "info"
    And record "11" on event "Initial Data" should hold no "participant_info_survey" data

  @TM30
  Scenario: 30 - A designer without Delete Records cannot migrate
    Given I login to REDCap with the user "Test_User4"
    And I open Record Home for record "3"
    And I click the form truck for "Participant Morale Questionnaire" on event "Week 2"
    And I choose the target event "Week 1" in the move dialog
    And I remember all project data
    When I attempt the move with "Migrate Form Data" and see the alert "Migrating removes data from the source event, which requires the Delete Records right"
    Then all project data should be unchanged
