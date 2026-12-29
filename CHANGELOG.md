# Change Log
All notable changes to Move Data to Other Event will be documented in this file. This project adheres to [Semantic Versioning](http://semver.org/).


## [1.4.0] - 2026-12-29
**Requires REDCap 14.6.4 or later** (was 14.0.2), because the module now uses EM framework 16.

### Added
- Manual test plan (TESTING.md) and Cypress tests for it (automated_tests/)
- CITATION.cff

### Fixed
- Stop throwing an exception on survey pages after REDCap 16.1.3 (#22)
- Authorize and validate every data move on the server: check the user's access, take the project from REDCap's context, and confirm the events, forms and record belong to the project
- Protect data moves from CSRF by sending them as POST through the framework's AJAX mechanism
- Show event names in the dialog as text, so markup in an event name cannot run
- Copy uploaded files when cloning even if no fields resolved for the forms, instead of sharing one file between events
- Fix the record ID exclusion in the forced transfer of file fields
- Report failures to the user instead of reloading the page as if the move succeeded
- Apply the user's form-level edit rights and Data Access Group to every move
- Reject moves to forms that already hold data or are not designated in the target event; this was only enforced in the browser
- Only clear the source event after the data was saved to the target event
- Refuse moves involving repeating forms or events, locked or e-signed forms, locked records, or events in different arms
- Require the Delete Records right to migrate (clone does not need it)
- Read form-level rights from the format REDCap actually returns, so users other than super users can move data
- Migrate no longer leaves values of 0 in the source event or stores values twice in the target event
- Keep the loading spinner from getting stuck on the dialog after a failed move

### Changed
- Update to EM framework 16
- Replace the migratedata.php page with the redcap_module_ajax hook
- Use REDCap APIs to look up fields and file values instead of raw SQL; document the remaining raw SQL
- Make all user-facing text translatable via lang/English.ini


## [1.3.0] - 2024-02-20
### Added
- Added support for REDCap 14.0.0 data tables (@ChemiKyle)

### Changed
- Update to EM framework 15 (@ChemiKyle)
- Wrap mdoe.js in IIFE (@ChemiKyle)


## [1.2.0] - 2021-02-17
### Changed
- Wrap record_id = * in quotes to allow for non-integer record_id values (Kyle Chesney)

### Added
- Adds progress indicator to moving data (mbentz)


## [1.1.1] - 2020-11-06
### Changed
- Fix bug: unauthorized access attempt caused crash (Kyle Chesney)
- Replace DOI in Zenodo badge with the 'all versions' DOI (Philip Chase)

### Added
- add test project xml file (Kyle Chesney)


## [1.1.0] - 2020-02-14
### Changed
- allow actions involving first form first event correct error in checking for record_pk (Kyle Chesney)
- change mouse cursor on hover (Kyle Chesney)
- Revise authors in config.json (Philip Chase)

### Added
- add ability to clone data, add logic to clone files if cloning data, declutter dialog UI for new option (Kyle Chesney)
- disable migration button if there are no valid targets, display source event, whether user is moving a form or event (Kyle Chesney)
- Add minimum REDCap version of 9.3.0 (Philip Chase)
- Add DOI badge to README (Philip Chase)


## [1.0.1] - 2019-10-29
### Changed
- Fix module that was not working for custom event labels. (Kyle Chesney)

### Added
- Document that repeated events are not supported in this module. (Kyle Chesney)


## [1.0.0] - 2019-10-15
### Summary
 - This is the first release of Move Data to Other Event. Behold!
 - Allows privileged users to easily move data, uploaded files, and signatures between events. 
 - Can move one subject's data at a time, moving either an entire event or a single form.
