Feature: D. Dialog behavior
  Tests 21-25 of TESTING.md.

  Scenario: Setup - import the project and enable the module
    Given I login to REDCap with the user "Test_Admin"
    And I create a new project named "MDOE" by clicking on "New Project" in the menu bar, selecting "Practice / Just for fun" from the dropdown, choosing file "fixtures/mdoe_test_project.xml", and clicking the "Create Project" button
    And I click on the second link labeled "Manage"
    And I click on the button labeled "Enable a module"
    And I click on the button labeled "Enable" in the row labeled "Move Data to Other Event"
    And I click on the button labeled "Configure" in the row labeled "Move Data to Other Event"
    And I check the checkbox labeled "Activate for use"
    And I click on the button labeled "Save"

  @TM21
  Scenario: 21 - A form or event with no valid targets says so and has no buttons
    Given I open Record Home for record "1"
    And I click the event truck for event "Initial Data"
    And I choose the target event "intial data clone" in the move dialog
    And I complete the move with "Clone Event Data"
    When I click the form truck for "Participant Info Survey" on event "Initial Data"
    Then the move dialog should contain "Sorry, there are no viable target events for this form"
    And the move dialog should have no buttons
    And I close the move dialog
    When I click the event truck for event "Initial Data"
    Then the move dialog should contain "Sorry, there are no viable target events for Initial Data"
    And the move dialog should have no buttons
    And I close the move dialog

  @TM22
  Scenario: 22 - Closing the dialog clears the highlight
    Given I open Record Home for record "2"
    When I click the form truck for "Participant Info Survey" on event "Initial Data"
    Then the cell for "Participant Info Survey" on event "Initial Data" should be highlighted
    When I close the move dialog
    Then the cell for "Participant Info Survey" on event "Initial Data" should NOT be highlighted
    When I click the event truck for event "Initial Data"
    Then the column for event "Initial Data" should be highlighted
    When I close the move dialog
    Then the column for event "Initial Data" should NOT be highlighted

  @TM23
  Scenario: 23 - After opening several dialogs, the spinner covers only the open one
    Given I open Record Home for record "3"
    And I click the form truck for "Participant Info Survey" on event "Initial Data"
    And I close the move dialog
    And I click the event truck for event "Initial Data"
    And I close the move dialog
    And I click the form truck for "Pre-Screening Survey" on event "Initial Data"
    And I close the move dialog
    And I click the form truck for "Participant Info Survey" on event "Initial Data"
    And I choose the target event "intial data clone" in the move dialog
    When I click "Clone Form Data" while the request is held back
    Then the spinner should cover only the open dialog

  @TM24
  Scenario: 24 - A refused move shows an alert and leaves the dialog usable
    Given I open Record Home for record "4"
    And I click the form truck for "Participant Morale Questionnaire" on event "Week 2"
    And I choose the target event "Week 1" in the move dialog
    And the "participant_morale_questionnaire" form of record "4" on event "Week 1" gets locked behind the page
    When I attempt the move with "Migrate Form Data" and see the alert "The record, or one of the selected forms in an event the move would change, is locked or e-signed"
    Then the loading spinner should be gone
    When I choose the target event "Week 4" in the move dialog
    And I complete the move with "Migrate Form Data"
    Then record "4" on event "Week 4" should hold "participant_morale_questionnaire" data

  # Last, because it renames events.
  # REDCap strips tags from event names before printing the grid, so the module
  # cannot receive markup from a real name. The second half rewrites the served
  # page to check the module's own escaping of whatever the grid shows.
  @TM25
  Scenario: 25 - Markup in an event name is shown as text
    Given the event "Week 1" is renamed to "<img src=x onerror=alert(1)>"
    And I watch for alerts
    And I open Record Home for record "5"
    When I click the form truck for "Participant Morale Questionnaire" on event "Week 2"
    Then the move dialog should contain no images
    And no alert should have appeared
    And I close the move dialog
    Given the event title "Week 3" is served as the text "<img src=x onerror=alert(1)>"
    And I open Record Home for record "5"
    When I click the form truck for "Participant Morale Questionnaire" on event "<img src=x onerror=alert(1)>"
    Then the move dialog should contain "Moving data from <img src=x onerror=alert(1)>"
    And the move dialog should contain no images
    And no alert should have appeared
    And I close the move dialog
