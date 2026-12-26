# Manual tests

Manual test plan for Move Data to Other Event. Run it before each release. Each test gives the setup, the action and the expected result.

## Automated tests

`automated_tests/` automates these tests as Cypress features for [redcap_cypress_docker](https://github.com/vanderbilt-redcap/redcap_cypress_docker), with this module checked out in `redcap_source/modules/`. The file names follow the sections below, and scenarios are numbered and tagged (`@TM12`) after the tests. With the containers running, from `redcap_cypress/`:

```sh
npx cypress run --config retries=0 \
  --spec '../redcap_source/modules/move_data_to_other_event_v*/automated_tests/*.feature'
```

This **wipes the local test database**. A failed scenario skips the rest of its feature file.

The tests expect the container to be named `redcap_docker-app-1`. They use SQL to check stored values and to set up some situations, so recheck them after a REDCap upgrade.

Differences from the manual steps:

- **10, 32:** settings are changed directly in the database.
- **25:** REDCap strips tags from event names, so the test also rewrites the served page to check the module's escaping.
- **50:** the lock that comes with the e-signature is removed, so that the e-signature check itself is reached.
- **56:** only the version number is checked. **Refusing to enable on a REDCap below `redcap-version-min` is still manual.**
- **57-62:** covered by the tests they point to.

### Known failures (REDCap 17.5.10)

These tests fail because of bugs in the module, not in the tests:

| Failing scenario | Bug |
|---|---|
| E: test 26 (27-30 are then skipped); F: test 33 | Every user except a super user is refused. `getRights()` has no `forms` entry; form rights are in `data_entry`, where 129 means read only. |
| C2 | A migrate leaves values of `0` (No, False, and so on) in the source event. |
| C3 | A migrate stores values twice in the target event. |

C2 and C3 share a cause: `saveData()` ignores the `NULL` values used to clear the source, so the raw SQL moves every remaining non-zero value instead of only files. A fix that blanks the source should also handle the survey invitation email field (`email` in the test project), which REDCap appears to keep the same across events: blanking it in the source blanked it in the target too.

## Setup

- A REDCap dev instance at or above the module's `redcap-version-min` (see `config.json`). If you can, also run section A on REDCap 16.1.3 or later, where issue #22 appeared.
- Import `examples/mdoe_test_project.xml`. It has one arm, 8 events, 2 file fields, a checkbox and surveys. Then add:
  - a **signature** field on one form;
  - a second **arm** with at least one event;
  - one **repeating instrument** in one event, and one **repeating event**;
  - two **Data Access Groups** (DAG A and DAG B), with a record in each.
- Enable the module and tick **Activate for use**.
- Users:

  | User | Rights |
  |---|---|
  | **designer** | Project Design, Delete Records, View & Edit on all forms, no DAG |
  | **editor** | No Design, Delete Records, View & Edit on all forms, no DAG |
  | **nodelete** | No Design, no Delete Records, View & Edit on all forms |
  | **readonly** | No Design, Delete Records, Read Only on one form (call it F) |
  | **dagA** | No Design, Delete Records, View & Edit, assigned to DAG A |
  | **super** | super user |

- To send hand-built requests (section F), run this in the browser console on a Record Home page where the trucks show:

  ```js
  const m = $('#dialog-mdoe').data('jsmo').split('.').reduce((o,k)=>o[k], window);
  m.ajax('move-data', {sourceEventId:'X', targetEventId:'Y', formNames:['form'], recordId:'1', deleteSourceData:true}).then(console.log);
  ```

## A. Issue #22 and where the module loads

1. Open a **public survey** link in a project with the module enabled → the page loads, there's no exception, and the PHP error log stays clean.
2. Open a **survey from the survey queue**, and the "Open survey" button from data entry → no errors.
3. Open Record Home **without `id`** (the add/edit record page) → no trucks, no errors.
4. Open other project pages: the data entry form, Project Setup, and the Logging page → no trucks, no errors.
5. Leave **Activate for use** unticked → no trucks on Record Home.
6. Open a **non-longitudinal** project with the module enabled → no errors.

## B. Who sees the trucks

7. **designer** → trucks appear.
8. **editor** with *Allow non-designers* off → no trucks.
9. **editor** with *Allow non-designers* on → trucks appear.
10. **editor** with *Allow non-designers* on and the global *Restrict use to designers globally* on → no trucks.
11. **super** → trucks appear.

## C. Normal moves (as designer)

12. **Migrate a form** with text, select, radio, yes/no and checkbox data to an empty event → the data is in the target and blank in the source, the circle colors update, and Logging has one "Migrated form(s)…" entry.
13. **Clone a form** → the data is in both events and the source is unchanged. Logging has "Cloned form(s)…".
14. **Migrate an event** (the event-header truck) → every filled form moves to the target event.
15. **Clone an event** → every filled form is copied.
16. **Migrate a form with an uploaded file** → the file opens from the target and is gone from the source. Logging mentions "Forced transfer of additional field(s)".
17. **Clone a form with an uploaded file** → the file opens from both events. **Delete the source copy**, and the target's file still downloads.
18. Run 16 and 17 with the **signature** field.
19. A form with a **checkbox** with several options ticked → the ticked options match after migrate and after clone.
20. **Event names containing `&`, quotes or accents** → they show correctly in the dialog title, dropdown and "Moving data from…" line.

## D. Dialog behavior

21. A form or event with **no valid targets** → the dialog says so and has no buttons.
22. Open a dialog, **close it**, then check the source column or cell → the highlight is cleared.
23. Open and close dialogs **several times**, then do a move → the spinner covers only the open dialog.
24. **Force a failure** (for example, lock the target form after opening the dialog), then click Migrate → an alert shows the error, the spinner goes away, the dialog stays usable, and you can pick another event.
25. Rename an event to **`<img src=x onerror=alert(1)>`** → it shows as literal text and no alert fires.

## E. Rights enforced on the server (through the UI)

26. **readonly**, with *Allow non-designers* on, migrates form F → refused: "You do not have edit rights to form F".
27. **nodelete** migrates a form → refused with the Delete Records message.
28. **nodelete** clones the same form → succeeds.
29. **dagA** moves data in a DAG A record → succeeds.
30. **designer** without Delete Records migrates → refused.
31. **super** with no explicit project rights → can migrate and clone.

## F. Hand-built requests (console snippet)

32. **editor** with *Allow non-designers* off sends a valid payload → `{error: "You do not have permission…"}` and nothing changes.
33. **dagA** sends `recordId` for a **DAG B record** → "Record does not exist".
34. A **target event that already has data** for the form → "The target event already has data…", and the target is unchanged.
35. A form **not designated** in the target event → the "not designated" error.
36. **Source equals target** → "Source and target events must differ".
37. An **event ID from another project** → "Invalid sourceEventId" or "Invalid targetEventId".
38. A **target in the other arm** → "…must be in the same arm".
39. A **form that doesn't exist**, an empty `formNames` list, and a string instead of a list → "Invalid formNames".
40. A **record that doesn't exist** → "Record does not exist".
41. `deleteSourceData: "maybe"` → "Invalid deleteSourceData".
42. An **unknown action**, e.g. `m.ajax('foo', {})` → an error, because the action isn't declared in config.json.
43. A **source event with no data** for the form → "There is no data to move…" and nothing written.
44. Request the removed endpoint, `…/ExternalModules/?prefix=move_data_to_other_event&page=migratedata&pid=X&…` → not found, and nothing changes.

## G. Repeating, locking and e-signatures

45. Migrate **to or from a repeating instrument** → refused with the repeating message.
46. Migrate **to or from a repeating event** → refused.
47. **Lock** the source form, then migrate → refused, and the source keeps its data.
48. Lock the source form, then **clone** → succeeds, because clone doesn't change the source.
49. Lock the **target** form (with no data, if REDCap allows that) and migrate or clone → refused.
50. **E-sign** the source form, then migrate → refused.
51. **Lock the whole record**, then try anything → refused.

## H. Failures partway through

52. Make the target save fail: add a validation rule the source data breaks (e.g. an integer field holding text, or a required range), then migrate → error "Could not save data to the target event; nothing was moved", and the **source still has its data**.
53. Make the server hit an unexpected error, e.g. temporarily rename `redcap_edocs_metadata` on a throwaway instance, then clone a form with a file → the generic "unexpected error" message in the browser, with the full detail in the PHP error log.

## I. Language and configuration

54. In the module's configuration dialog, the setting labels show as expected (they load from `lang/English.ini`).
55. Copy `lang/English.ini` to `lang/Test.ini`, change a few strings, and select it in the module's language setting → the changed strings appear in the dialog, buttons and alerts.
56. Check the module list under Control Center → External Modules: it shows the current version, and the module won't enable on a REDCap version below `redcap-version-min`, if you have one available.

## J. Checks against REDCap internals

The module relies on some REDCap behavior that isn't part of the documented module API. If any of the tests below misbehaves, check this list first.

57. Test 26 refuses and test 29 succeeds → `getRights()['forms']` uses the levels the code expects (0 no access, 1 view & edit, 2 read only, 3 edit survey responses).
58. Test 27 refuses and test 28 succeeds → `getRights()['record_delete']` works.
59. Tests 45 and 46 → `\Project::isRepeatingFormOrEvent()` exists and works.
60. Test 38 → `\Project::eventInfo[...]['arm_num']` works.
61. Tests 47, 50 and 51 → the locking tables (`redcap_locking_records`, `redcap_locking_data`, `redcap_esignatures`) and their columns are as expected.
62. Test 33 → `REDCap::getData()` accepts the `groups` filter by group ID.
