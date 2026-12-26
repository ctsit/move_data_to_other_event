Feature: C. Normal moves
  Tests 12-20 of TESTING.md. Each test uses its own record.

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
  Scenario: 12 - Migrate a form to an empty event
    Given I mark the project log
    And I open Record Home for record "1"
    And I remember the "participant_info_survey" data of record "1" on event "Initial Data" as "info"
    When I click the form truck for "Participant Info Survey" on event "Initial Data"
    And I choose the target event "intial data clone" in the move dialog
    And I complete the move with "Migrate Form Data"
    Then record "1" on event "intial data clone" should hold the "participant_info_survey" data remembered as "info"
    And record "1" on event "Initial Data" should hold no "participant_info_survey" data
    And the "Participant Info Survey" cell for event "Initial Data" should show the "gray" icon
    And the "Participant Info Survey" cell for event "intial data clone" should show the "green" icon
    And the log should have 1 new "Migrated form(s) participant_info_survey" entry

  @TM13
  Scenario: 13 - Clone a form
    Given I mark the project log
    And I open Record Home for record "2"
    And I remember the "participant_info_survey" data of record "2" on event "Initial Data" as "info"
    When I click the form truck for "Participant Info Survey" on event "Initial Data"
    And I choose the target event "intial data clone" in the move dialog
    And I complete the move with "Clone Form Data"
    Then record "2" on event "intial data clone" should hold the "participant_info_survey" data remembered as "info"
    And record "2" on event "Initial Data" should hold the "participant_info_survey" data remembered as "info"
    And the log should have 1 new "Cloned form(s) participant_info_survey" entry

  @TM14
  Scenario: 14 - Migrate an event
    Given I open Record Home for record "3"
    And I remember the "prescreening_survey" data of record "3" on event "Initial Data" as "screening"
    And I remember the "participant_info_survey" data of record "3" on event "Initial Data" as "info"
    And I remember the "prequestionnaire" data of record "3" on event "Initial Data" as "preq"
    When I click the event truck for event "Initial Data"
    And I choose the target event "intial data clone" in the move dialog
    And I complete the move with "Migrate Event Data"
    Then record "3" on event "intial data clone" should hold the "prescreening_survey" data remembered as "screening"
    And record "3" on event "intial data clone" should hold the "participant_info_survey" data remembered as "info"
    And record "3" on event "intial data clone" should hold the "prequestionnaire" data remembered as "preq"
    And record "3" on event "Initial Data" should hold no "prescreening_survey" data apart from zeros
    And record "3" on event "Initial Data" should hold no "participant_info_survey" data apart from zeros
    And record "3" on event "Initial Data" should hold no "prequestionnaire" data apart from zeros

  @TM15
  Scenario: 15 - Clone an event
    Given I open Record Home for record "4"
    And I remember the "prescreening_survey" data of record "4" on event "Initial Data" as "screening"
    And I remember the "participant_info_survey" data of record "4" on event "Initial Data" as "info"
    And I remember the "prequestionnaire" data of record "4" on event "Initial Data" as "preq"
    When I click the event truck for event "Initial Data"
    And I choose the target event "intial data clone" in the move dialog
    And I complete the move with "Clone Event Data"
    Then record "4" on event "intial data clone" should hold the "prescreening_survey" data remembered as "screening"
    And record "4" on event "intial data clone" should hold the "participant_info_survey" data remembered as "info"
    And record "4" on event "intial data clone" should hold the "prequestionnaire" data remembered as "preq"
    And record "4" on event "Initial Data" should hold the "prescreening_survey" data remembered as "screening"
    And record "4" on event "Initial Data" should hold the "participant_info_survey" data remembered as "info"
    And record "4" on event "Initial Data" should hold the "prequestionnaire" data remembered as "preq"

  @TM16
  Scenario: 16 - Migrate a form with an uploaded file
    Given I mark the project log
    And I open Record Home for record "5"
    And I remember the "participant_morale_questionnaire" data of record "5" on event "Week 2" as "morale"
    When I click the form truck for "Participant Morale Questionnaire" on event "Week 2"
    And I choose the target event "Week 1" in the move dialog
    And I complete the move with "Migrate Form Data"
    Then record "5" on event "Week 1" should hold the "participant_morale_questionnaire" data remembered as "morale"
    And record "5" on event "Week 2" should hold no "participant_morale_questionnaire" data apart from zeros
    And the log should have 1 new "Forced transfer of additional field(s)" entry
    And the "doc_upload" file of record "5" on form "participant_morale_questionnaire" event "Week 1" should download

  @TM17
  Scenario: 17 - Clone a form with an uploaded file, then delete the source copy
    Given I open Record Home for record "6"
    When I click the form truck for "Participant Morale Questionnaire" on event "Week 2"
    And I choose the target event "Week 1" in the move dialog
    And I complete the move with "Clone Form Data"
    Then the "doc_upload" files of record "6" on events "Week 2" and "Week 1" should be separate documents
    And the "doc_upload" file of record "6" on form "participant_morale_questionnaire" event "Week 2" should download
    And the "doc_upload" file of record "6" on form "participant_morale_questionnaire" event "Week 1" should download
    When I delete the "doc_upload" file of record "6" on form "participant_morale_questionnaire" event "Week 2"
    Then the "doc_upload" file of record "6" on form "participant_morale_questionnaire" event "Week 1" should download

  @TM18
  Scenario: 18a - Migrate a form with a signature
    Given I mark the project log
    And I open Record Home for record "7"
    And I remember the "completion_data" data of record "7" on event "Final Data" as "completion"
    When I click the form truck for "Completion Data" on event "Final Data"
    And I choose the target event "Final Copy" in the move dialog
    And I complete the move with "Migrate Form Data"
    Then record "7" on event "Final Copy" should hold the "completion_data" data remembered as "completion"
    And record "7" on event "Final Data" should hold no "completion_data" data
    And the log should have 1 new "Forced transfer of additional field(s)" entry
    And the "sign" file of record "7" on form "completion_data" event "Final Copy" should download

  @TM18
  Scenario: 18b - Clone a form with a signature, then delete the source copy
    Given I open Record Home for record "8"
    When I click the form truck for "Completion Data" on event "Final Data"
    And I choose the target event "Final Copy" in the move dialog
    And I complete the move with "Clone Form Data"
    Then the "sign" files of record "8" on events "Final Data" and "Final Copy" should be separate documents
    When I delete the "sign" file of record "8" on form "completion_data" event "Final Data"
    Then the "sign" file of record "8" on form "completion_data" event "Final Copy" should download

  @TM19
  Scenario: 19 - Ticked checkbox options match after migrate and after clone
    Given I open Record Home for record "9"
    And I remember the "prescreening_survey" data of record "9" on event "Initial Data" as "checkboxes"
    When I click the form truck for "Pre-Screening Survey" on event "Initial Data"
    And I choose the target event "intial data clone" in the move dialog
    And I complete the move with "Migrate Form Data"
    Then record "9" on event "intial data clone" should hold the "prescreening_survey" data remembered as "checkboxes"
    And record "9" on event "Initial Data" should hold no "prescreening_survey" data apart from zeros
    Given I open Record Home for record "10"
    When I click the form truck for "Pre-Screening Survey" on event "Initial Data"
    And I choose the target event "intial data clone" in the move dialog
    And I complete the move with "Clone Form Data"
    Then record "10" on event "intial data clone" should hold the "prescreening_survey" data remembered as "checkboxes"

  @TM20
  Scenario: 20 - Event names with ampersands, quotes and accents
    Given the event "Week 2" is renamed to "Visit 'A' & café"
    And the event "Week 5" is renamed to 'Suivi "été" & après'
    And I open Record Home for record "1"
    When I click the form truck for "Participant Morale Questionnaire" on event "Visit 'A' & café"
    Then the move dialog should contain "Moving data from Visit 'A' & café"
    And the move dialog should offer the target event "Suivi "été" & après"
    And I close the move dialog
