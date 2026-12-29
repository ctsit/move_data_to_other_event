# Move Data to Other Event

[![DOI](https://zenodo.org/badge/DOI/10.5281/zenodo.3668299.svg)](https://doi.org/10.5281/zenodo.3668299)

A REDCap module that allows privileged users to easily move data, uploaded files, and signatures between events. The end user can move one subject's data at a time, moving either an entire event or a single form.

## Prerequisites
 - REDCap >= 14.6.4

## Easy installation
- Install the _Move Data to Other Event_ module from the Consortium [REDCap Repo](https://redcap.vanderbilt.edu/consortium/modules/index.php) from the Control Center.

## Manual Installation
- Clone this repo into to `<redcap-root>/modules/move_data_to_other_event_v0.0.0`.

## Introduction

When enabled, this module adds a set of controls to the Record Home Page to allow entire forms or entire events of data to be moved to another event. The controls appear on the Record Home Page as truck icons next to a form and beneath each event name. Clicking on a truck will present a menu of valid target events for the form or event selected.

The module only acts on the Record Home Page. It does nothing on surveys or any other page.

## Limitations

This module does not support repeating events or repeating instruments. Truck icons may still appear on them, but the module refuses any move to or from a form that repeats in the source or target event.

## Global Configuration

- **Restrict use to designers globally**: Access may be limited globally to users with project design rights. By default, this module is **not** visible to all users. A related option in the project-level configuration can grant access to non-designers to a specific project.

## Project Configuration

- **Activate for use**: The module may be rendered active or inactive using this project-level configuration checkbox. This allows a project designer to toggle the feature on when needed and off when not.
- **Allow non-designers to see and use this module**: You may allow non-designers to see the truck icons and use the module on a per-project basis. The global configuration setting, **Restrict use to designers globally**, _will override this option if it is selected_.

## Use

Moving truck icons will appear at the top of each event and beside any form which contains data (i.e. a non-gray circle icon).

![sample_icons](img/sample_project_icons.png)

Upon clicking an icon, a menu will appear showing the valid target events. The form cell or event column you are attempting to migrate data from will be highlighted. Migrations are only allowed to forms or events where no data is contained in the target forms.

![sample_event_migration](img/sample_event_migration.png)

Clicking a moving truck in the event title row will allow migration of data to other events, provided all forms in the source event are present in the target event **and** those target forms are unfilled.

![sample_form_migration](img/sample_form_migration.png)

The dialog offers two actions:

- **Migrate** moves the data to the target event and removes it from the source event.
- **Clone** copies the data to the target event and leaves the source event unchanged. Uploaded files and signatures are copied too, so each event has its own file and deleting one copy does not affect the other.

Each move or clone is recorded in the project's Logging.

A user can only move data in forms they have edit rights to, and, if they are in a Data Access Group, only for records in that group.

Migrating also requires the Delete Records right, because it removes data from the source event. Moves are refused when the record is locked, or when a selected form is locked or e-signed in an event the move would change. Data can only be moved between events in the same arm.

In some cases, moving truck icons will be presented on forms or events which have no valid targets. In this case, they will still be clickable, but the dropdown menu will be empty.

## Developers and Contributors

Before a release, run either the automated tests or the manual tests. Both follow the same numbered test plan in [TESTING.md](TESTING.md):

- **Automated:** the Cypress features in `automated_tests/`, run with [redcap_cypress_docker](https://github.com/vanderbilt-redcap/redcap_cypress_docker). This wipes the local test database. See [Automated tests](TESTING.md#automated-tests), which also lists where they differ from the manual steps.
- **Manual:** on a REDCap dev instance. See [Setup](TESTING.md#setup) for the test project, the test users, and a browser-console snippet for sending hand-built requests to the server.
