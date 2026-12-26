Feature: B. Who sees the trucks
  Tests 7-11 of TESTING.md. Test_User1 is a designer, Test_User2 is an editor
  without design rights, and Test_Admin is a super user.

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
    And I check the User Right named "Project Setup & Design"
    And I check the User Right named "Delete Records"
    And I click on the button labeled "Add user"
    Then I should see "successfully added"
    And I click on the link labeled "User Rights"
    And I enter "Test_User2" into the input field labeled "Add with custom rights"
    And I click on the button labeled "Add with custom rights"
    And I check the User Right named "Delete Records"
    And I click on the button labeled "Add user"
    Then I should see "successfully added"

  @TM7
  Scenario: 7 - A designer sees the trucks
    Given I login to REDCap with the user "Test_User1"
    When I open Record Home for record "1"
    Then I should see the move trucks

  @TM8
  Scenario: 8 - An editor does not see the trucks when non-designers are not allowed
    Given I login to REDCap with the user "Test_User2"
    When I open Record Home for record "1"
    Then I should NOT see the move trucks

  @TM9
  Scenario: 9 - An editor sees the trucks when non-designers are allowed
    Given the module's "allow_non_designers" project setting is on
    When I open Record Home for record "1"
    Then I should see the move trucks

  @TM10
  Scenario: 10 - The global restriction to designers overrides the project setting
    Given the module's global restriction to designers is on
    When I open Record Home for record "1"
    Then I should NOT see the move trucks
    And the module's global restriction to designers is off

  @TM11
  Scenario: 11 - A super user sees the trucks
    Given the module's "allow_non_designers" project setting is off
    And I login to REDCap with the user "Test_Admin"
    When I open Record Home for record "1"
    Then I should see the move trucks
