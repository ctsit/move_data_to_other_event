Feature: G. Repeating, locking and e-signatures
  Tests 45-51 of TESTING.md, plus the internals checks 59 and 61. Runs as the
  super user; these rules apply to every user.

  Scenario: Setup - import the project and enable the module
    Given I login to REDCap with the user "Test_Admin"
    And I create a new project named "MDOE" by clicking on "New Project" in the menu bar, selecting "Practice / Just for fun" from the dropdown, choosing file "fixtures/mdoe_test_project.xml", and clicking the "Create Project" button
    And I click on the second link labeled "Manage"
    And I click on the button labeled "Enable a module"
    And I click on the button labeled "Enable" in the row labeled "Move Data to Other Event"
    And I click on the button labeled "Configure" in the row labeled "Move Data to Other Event"
    And I check the checkbox labeled "Activate for use"
    And I click on the button labeled "Save"

  @TM45 @TM59
  Scenario: 45 - A move to or from a repeating instrument is refused
    Given I remember all project data
    And I open Record Home for record "1"
    And I click the form truck for "Participant Morale Questionnaire" on event "Week 2"
    And I choose the target event "Repeat Form" in the move dialog
    And I attempt the move with "Migrate Form Data" and see the alert "Form participant_morale_questionnaire repeats in the source or target event; repeating forms and events are not supported"
    When I send a move request with:
      | recordId | 1 |
      | sourceEventId | Repeat Form |
      | targetEventId | Week 4 |
      | formNames | participant_morale_questionnaire |
    Then the request should be refused with "Form participant_morale_questionnaire repeats in the source or target event; repeating forms and events are not supported"
    And all project data should be unchanged

  @TM46 @TM59
  Scenario: 46 - A move to or from a repeating event is refused
    Given I remember all project data
    And I open Record Home for record "2"
    And I click the form truck for "Participant Morale Questionnaire" on event "Week 2"
    And I choose the target event "Repeat Event" in the move dialog
    And I attempt the move with "Migrate Form Data" and see the alert "Form participant_morale_questionnaire repeats in the source or target event; repeating forms and events are not supported"
    When I send a move request with:
      | recordId | 2 |
      | sourceEventId | Repeat Event |
      | targetEventId | Week 4 |
      | formNames | participant_morale_questionnaire |
    Then the request should be refused with "Form participant_morale_questionnaire repeats in the source or target event; repeating forms and events are not supported"
    And all project data should be unchanged

  @TM47 @TM61
  Scenario: 47 - A locked source form cannot be migrated
    Given I lock the "participant_info_survey" form for record "3" on event "Initial Data"
    And I remember all project data
    And I open Record Home for record "3"
    And I click the form truck for "Participant Info Survey" on event "Initial Data"
    And I choose the target event "intial data clone" in the move dialog
    And I attempt the move with "Migrate Form Data" and see the alert "The record, or one of the selected forms in an event the move would change, is locked or e-signed"
    Then all project data should be unchanged

  @TM48
  Scenario: 48 - A locked source form can be cloned
    Given I remember the "participant_info_survey" data of record "3" on event "Initial Data" as "info"
    And I open Record Home for record "3"
    And I click the form truck for "Participant Info Survey" on event "Initial Data"
    And I choose the target event "intial data clone" in the move dialog
    When I complete the move with "Clone Form Data"
    Then record "3" on event "intial data clone" should hold the "participant_info_survey" data remembered as "info"

  @TM49
  Scenario: 49 - A locked target form refuses migrate and clone
    Given the "participant_morale_questionnaire" form of record "4" on event "Week 1" gets locked behind the page
    And I remember all project data
    And I open Record Home for record "4"
    And I click the form truck for "Participant Morale Questionnaire" on event "Week 2"
    And I choose the target event "Week 1" in the move dialog
    And I attempt the move with "Migrate Form Data" and see the alert "The record, or one of the selected forms in an event the move would change, is locked or e-signed"
    And I attempt the move with "Clone Form Data" and see the alert "The record, or one of the selected forms in an event the move would change, is locked or e-signed"
    Then all project data should be unchanged

  @TM50 @TM61
  Scenario: 50 - An e-signed source form cannot be migrated
    Given the "participant_info_survey" form offers an e-signature
    And I e-sign the "participant_info_survey" form for record "5" on event "Initial Data" as "Test_Admin"
    And only the e-signature remains on record "5"
    And I remember all project data
    And I open Record Home for record "5"
    And I click the form truck for "Participant Info Survey" on event "Initial Data"
    And I choose the target event "intial data clone" in the move dialog
    And I attempt the move with "Migrate Form Data" and see the alert "The record, or one of the selected forms in an event the move would change, is locked or e-signed"
    Then all project data should be unchanged

  @TM51 @TM61
  Scenario: 51 - A locked record refuses every move
    Given I lock the entire record "6"
    And I remember all project data
    And I open Record Home for record "6"
    And I click the form truck for "Participant Morale Questionnaire" on event "Week 2"
    And I choose the target event "Week 1" in the move dialog
    And I attempt the move with "Migrate Form Data" and see the alert "The record, or one of the selected forms in an event the move would change, is locked or e-signed"
    And I attempt the move with "Clone Form Data" and see the alert "The record, or one of the selected forms in an event the move would change, is locked or e-signed"
    And I close the move dialog
    And I click the event truck for event "Initial Data"
    And I choose the target event "intial data clone" in the move dialog
    And I attempt the move with "Migrate Event Data" and see the alert "The record, or one of the selected forms in an event the move would change, is locked or e-signed"
    And I attempt the move with "Clone Event Data" and see the alert "The record, or one of the selected forms in an event the move would change, is locked or e-signed"
    Then all project data should be unchanged
