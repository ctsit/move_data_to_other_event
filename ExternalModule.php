<?php

namespace MDOE\ExternalModule;

use ExternalModules\AbstractExternalModule;
use REDCap;
use Files;

/**
 * A failure whose message is meant for the user. Any other exception thrown
 * while moving data is logged and reported with a generic message.
 */
class MoveDataException extends \RuntimeException {}

class ExternalModule extends AbstractExternalModule {

    // Form-level data entry rights are stored either as a legacy level (0 = no
    // access, 1 = view & edit, 2 = read only, 3 = edit survey responses) or,
    // in newer REDCap versions, as a bit mask marked by 128 (1 = read only,
    // 2 = view & edit, 8 = edit survey responses, 16 = delete).
    const LEGACY_EDITABLE_FORM_RIGHTS = [1, 3];
    const FORM_RIGHTS_BITMASK_MARKER = 128;
    const FORM_RIGHTS_VIEW_EDIT_BIT = 2;

    function redcap_every_page_top($project_id) {

        // This module has no role on surveys. Exit before touching settings or
        // getUser(), which throws when there is no real user (issue #22).
        if ($this->isSurveyPage()) return;

        // The module only acts on the Record Home Page of an existing record
        if (!defined('PAGE') || PAGE !== 'DataEntry/record_home.php' || empty($_GET['id'])) return;

        if (!$this->userMayUseModule()) return;

        $this->initializeJavascriptModuleObject();
        $this->tt_transferToJavascriptModuleObject();
        $this->tt_addToJavascriptModuleObject('appPathImages', APP_PATH_IMAGES);

        include('div.php');
        $this->includeJs('js/mdoe.js');
    }

    function redcap_module_ajax($action, $payload, $project_id, $record, $instrument, $event_id, $repeat_instance,
            $survey_hash, $response_id, $survey_queue_hash, $page, $page_full, $user_id, $group_id) {

        if ($action !== 'move-data') {
            return ['error' => $this->tt('error_unknown_action')];
        }

        // project_id comes from the framework's trusted context, never from the payload
        if (empty($project_id)) {
            return ['error' => $this->tt('error_no_project')];
        }

        if (!$this->userMayUseModule()) {
            return ['error' => $this->tt('error_no_permission')];
        }

        try {
            $input = $this->validateMovePayload($payload, $project_id);

            return $this->moveEvent(
                $input['source_event_id'],
                $input['target_event_id'],
                $input['record_id'],
                $project_id,
                $input['form_names'],
                $input['delete_source_data']
            );
        } catch (MoveDataException $e) {
            return ['error' => $e->getMessage()];
        } catch (\Throwable $e) {
            // Don't send internal details (SQL, paths) to the browser
            error_log("Move Data to Other Event, project $project_id: " . $e);
            return ['error' => $this->tt('error_unexpected')];
        }
    }

    /**
     * Validate and normalize the move-data payload against the current
     * project and the current user's rights. Throws MoveDataException on
     * invalid input.
     */
    private function validateMovePayload($payload, $project_id): array {
        if (!is_array($payload)) {
            throw new MoveDataException($this->tt('error_invalid_request'));
        }

        $event_names = REDCap::getEventNames(false, true);
        if (!is_array($event_names)) {
            throw new MoveDataException($this->tt('error_no_events'));
        }

        $event_ids = [];
        foreach (['sourceEventId', 'targetEventId'] as $key) {
            $value = $payload[$key] ?? null;
            if (!is_scalar($value) || !ctype_digit((string) $value) || !array_key_exists((int) $value, $event_names)) {
                throw new MoveDataException($this->tt('error_invalid_param', $key));
            }
            $event_ids[$key] = (int) $value;
        }
        $source_event_id = $event_ids['sourceEventId'];
        $target_event_id = $event_ids['targetEventId'];
        if ($source_event_id === $target_event_id) {
            throw new MoveDataException($this->tt('error_same_event'));
        }

        $delete_source_data = filter_var($payload['deleteSourceData'] ?? null, FILTER_VALIDATE_BOOLEAN, FILTER_NULL_ON_FAILURE);
        if ($delete_source_data === null) {
            throw new MoveDataException($this->tt('error_invalid_param', 'deleteSourceData'));
        }

        $form_names = $payload['formNames'] ?? null;
        $instruments = REDCap::getInstrumentNames();
        if (!is_array($form_names) || $form_names === []) {
            throw new MoveDataException($this->tt('error_invalid_param', 'formNames'));
        }
        foreach ($form_names as $form_name) {
            if (!is_string($form_name) || !array_key_exists($form_name, $instruments)) {
                throw new MoveDataException($this->tt('error_invalid_param', 'formNames'));
            }
        }
        $form_names = array_values(array_unique($form_names));

        $project = new \Project($project_id);

        // A move across arms would create the record in the other arm
        $source_arm = $project->eventInfo[$source_event_id]['arm_num'] ?? null;
        $target_arm = $project->eventInfo[$target_event_id]['arm_num'] ?? null;
        if ($source_arm === null || $source_arm !== $target_arm) {
            throw new MoveDataException($this->tt('error_different_arms'));
        }

        foreach ([$source_event_id, $target_event_id] as $event_id) {
            // Every form must exist in both events, otherwise saveData would
            // write values into an event where the form is not designated
            $designated = $project->eventsForms[$event_id] ?? [];
            if (array_diff($form_names, $designated) !== []) {
                throw new MoveDataException($this->tt('error_form_not_designated', $event_names[$event_id]));
            }
            // Repeating data lives under 'repeat_instances' and is not handled
            // by the move, the empty-target check or the forced file transfer
            foreach ($form_names as $form_name) {
                if ($project->isRepeatingFormOrEvent($event_id, $form_name)) {
                    throw new MoveDataException($this->tt('error_repeating', $form_name));
                }
            }
        }

        $this->assertUserMayEditForms($form_names);
        if ($delete_source_data) {
            $this->assertUserMayDeleteData();
        }

        $record_id = $payload['recordId'] ?? null;
        if (!is_scalar($record_id) || (string) $record_id === '') {
            throw new MoveDataException($this->tt('error_invalid_param', 'recordId'));
        }
        $record_id = (string) $record_id;
        $this->assertUserMayAccessRecord($record_id);

        // Migrate changes both events; clone only writes the target
        $this->assertNotLocked($project_id, $record_id,
            $delete_source_data ? [$source_event_id, $target_event_id] : [$target_event_id],
            $form_names);

        // Moves may only go to forms that hold no data in the target event
        $target_fields = $this->getFieldsForFormsInEvent($project_id, $target_event_id, $form_names);
        $target_data = REDCap::getData([
            'return_format' => 'array',
            'records' => [$record_id],
            'fields' => $target_fields,
            'events' => [$target_event_id],
        ])[$record_id][$target_event_id] ?? [];
        if ($this->hasData($target_data)) {
            throw new MoveDataException($this->tt('error_target_not_empty'));
        }

        return [
            'source_event_id' => $source_event_id,
            'target_event_id' => $target_event_id,
            'form_names' => $form_names,
            'record_id' => $record_id,
            'delete_source_data' => $delete_source_data,
        ];
    }

    /**
     * Whether the current user may see and use this module in the current
     * project. Used both to decide whether to render the UI and to authorize
     * the data move itself.
     */
    private function userMayUseModule(): bool {
        if (!$this->getProjectSetting('active')) return false;

        try {
            $is_designer = $this->getUser()->hasDesignRights();
        } catch (\Throwable $e) {
            // No real user in this context (e.g. NOAUTH); deny
            return false;
        }

        if ($is_designer) return true;

        return !$this->getSystemSetting('restrict_to_designers_global') &&
            (bool) $this->getProjectSetting('allow_non_designers');
    }

    /**
     * Data written by REDCap::saveData() from a module bypasses the user's
     * rights, so apply the user's form-level data entry rights here.
     *
     * getRights() returns core's user-rights row for the project
     * (UserRights::getPrivileges()), whose 'data_entry' entry is a string of
     * [form_name,level] pairs. The framework does not document this shape.
     * If a REDCap upgrade changes it, this check fails closed with
     * error_rights_unavailable (and a server log entry) rather than allowing
     * edits; update the lookup below to match.
     */
    private function assertUserMayEditForms(array $form_names) {
        $user = $this->getUser();
        if ($user->isSuperUser()) return;

        $data_entry = $user->getRights()['data_entry'] ?? null;
        if (!is_string($data_entry)) {
            error_log("Move Data to Other Event: user rights have no 'data_entry' string; cannot check form-level rights");
            throw new MoveDataException($this->tt('error_rights_unavailable'));
        }

        $form_rights = \UserRights::convertFormRightsToArray($data_entry);
        foreach ($form_names as $form_name) {
            if (!$this->formRightAllowsEditing((int) ($form_rights[$form_name] ?? 0))) {
                throw new MoveDataException($this->tt('error_no_form_rights', $form_name));
            }
        }
    }

    private function formRightAllowsEditing(int $level): bool {
        if ($level < self::FORM_RIGHTS_BITMASK_MARKER) {
            return in_array($level, self::LEGACY_EDITABLE_FORM_RIGHTS, true);
        }
        return ($level & self::FORM_RIGHTS_VIEW_EDIT_BIT) !== 0;
    }

    /**
     * Migrate clears the source form, which in REDCap requires the right to
     * delete data ('record_delete' in core's user-rights row).
     */
    private function assertUserMayDeleteData() {
        $user = $this->getUser();
        if ($user->isSuperUser()) return;

        if ((int) ($user->getRights()['record_delete'] ?? 0) !== 1) {
            throw new MoveDataException($this->tt('error_no_delete_rights'));
        }
    }

    /**
     * REDCap::saveData() and the raw SQL in forceMigrateSourceFields() do
     * not honor locking, so refuse the move when the record is locked or any
     * selected form is locked or e-signed in an event the move would change.
     *
     * Read-only queries on core's locking tables: REDCap has no public API
     * for these lookups. Tables and columns as of REDCap 14:
     * redcap_locking_records (project_id, record, arm_id) for whole-record
     * locks, and redcap_locking_data / redcap_esignatures (project_id,
     * record, event_id, form_name, instance) for form-level locks and
     * e-signatures. Recheck them after REDCap upgrades.
     */
    private function assertNotLocked($project_id, string $record_id, array $event_ids, array $form_names) {
        $result = $this->query(
            'SELECT 1 FROM redcap_locking_records WHERE project_id = ? AND record = ? LIMIT 1',
            [$project_id, $record_id]
        );
        if ($result->fetch_assoc()) {
            throw new MoveDataException($this->tt('error_locked'));
        }

        foreach (['redcap_locking_data', 'redcap_esignatures'] as $table) {
            $query = $this->createQuery();
            $query->add("SELECT 1 FROM $table WHERE project_id = ? AND record = ? AND", [$project_id, $record_id]);
            $query->addInClause('event_id', $event_ids);
            $query->add('AND');
            $query->addInClause('form_name', $form_names);
            $query->add('LIMIT 1');
            if ($query->execute()->fetch_assoc()) {
                throw new MoveDataException($this->tt('error_locked'));
            }
        }
    }

    /**
     * The record must exist and, for a user in a Data Access Group, belong to
     * that group.
     */
    private function assertUserMayAccessRecord(string $record_id) {
        $user = $this->getUser();
        $group_id = $user->isSuperUser() ? null : ($user->getRights()['group_id'] ?? null);

        $params = [
            'return_format' => 'array',
            'records' => [$record_id],
            'fields' => [REDCap::getRecordIdField()],
        ];
        if (!empty($group_id)) {
            $params['groups'] = [(int) $group_id];
        }

        if (empty(REDCap::getData($params))) {
            throw new MoveDataException($this->tt('error_no_record'));
        }
    }

    /**
     * Whether one event's getData() values hold any data: a non-blank field
     * value or a checked checkbox. Form status fields count only when not
     * Incomplete (0), which is what REDCap reports for an empty form.
     */
    private function hasData(array $event_data): bool {
        $record_pk = REDCap::getRecordIdField();
        foreach ($event_data as $field => $value) {
            if ($field === $record_pk) continue;
            if (is_array($value)) {
                if (in_array('1', array_map('strval', $value), true)) return true;
                continue;
            }
            if ($value === null || $value === '') continue;
            if (substr($field, -9) === '_complete' && (string) $value === '0') continue;
            return true;
        }
        return false;
    }

    function includeJs($path) {
        echo '<script src="' . $this->getUrl($path) . '"></script>';
    }

    /**
     * Names of the fields on $form_names that are designated for $event_id,
     * including each form's {form}_complete field.
     */
    private function getFieldsForFormsInEvent($project_id, $event_id, array $form_names): array {
        // REDCap has no public API for event-form designations; Project is
        // the core class REDCap itself uses for them
        $project = new \Project($project_id);
        $designated = $project->eventsForms[$event_id] ?? [];

        $fields = [];
        foreach (array_intersect($form_names, $designated) as $form_name) {
            $fields = array_merge($fields, REDCap::getFieldNames($form_name) ?: [], ["{$form_name}_complete"]);
        }

        return array_values(array_unique($fields));
    }

    /**
     * File-upload and signature fields in one event's data that hold a
     * document, with the document's original name.
     *
     * @return array list of ['field_name', 'doc_id', 'doc_name']
     */
    private function getEdocsInData(array $event_data): array {
        $edocs = [];
        foreach ($event_data as $field => $value) {
            if (is_array($value) || !ctype_digit((string) $value)) continue;
            if (REDCap::getFieldType($field) !== 'file') continue;
            $edocs[(int) $value] = $field;
        }
        if ($edocs === []) return [];

        // Read-only lookup of each document's original file name
        $query = $this->createQuery();
        $query->add('SELECT doc_id, doc_name FROM redcap_edocs_metadata WHERE');
        $query->addInClause('doc_id', array_keys($edocs));
        $result = $query->execute();

        $results = [];
        while ($row = $result->fetch_assoc()) {
            $results[] = [
                'field_name' => $edocs[(int) $row['doc_id']],
                'doc_id' => (int) $row['doc_id'],
                'doc_name' => $row['doc_name'],
            ];
        }
        return $results;
    }

    /**
     * Throw if a REDCap::saveData() result reports errors.
     */
    private function assertSaved($response, string $message_key) {
        $errors = is_array($response) ? ($response['errors'] ?? []) : ['saveData returned no result'];
        if (!empty($errors)) {
            $details = is_array($errors) ? implode('; ', array_map('strval', $errors)) : (string) $errors;
            throw new MoveDataException($this->tt($message_key) . ' ' . $details);
        }
    }

    function moveEvent($source_event_id, $target_event_id, $record_id = NULL, $project_id = NULL, $form_names = NULL, $delete_source_data = true) {
        $record_id = $record_id ?: ( ($this->getRecordId()) ?: NULL ); // return in place of NULL causes errors
        $project_id = $project_id ?: ( ($this->getProjectId()) ?: NULL );
        $record_pk = REDCap::getRecordIdField();

        $fields = $this->getFieldsForFormsInEvent($project_id, $source_event_id, $form_names);

        // Needed for logging
        $form_names = implode("', '", $form_names);

        if ($fields === []) {
            // An empty field list would make getData return every field while
            // the file lookup below matches none, so files would not be cloned
            throw new MoveDataException($this->tt('error_no_designated_forms'));
        }

        $get_data = [
            'project_id' => $project_id,
            'return_format' => 'array',
            'records' => $record_id,
            'fields' => $fields,
            'events' => $source_event_id
        ];

        // get record for selected event, swap source_event_id for target_event_id
        $old_data = REDCap::getData($get_data);
        $source_data = $old_data[$record_id][$source_event_id] ?? [];
        if (!$this->hasData($source_data)) {
            throw new MoveDataException($this->tt('error_no_source_data'));
        }
        $new_data = [$record_id => [$target_event_id => $source_data]];

        if ($delete_source_data) {
            // Write to the target first; only clear the source once that worked
            $this->assertSaved(REDCap::saveData($project_id, 'array', $new_data, 'normal'), 'error_save_target');
            $log_message = "Migrated form(s) " . $form_names . " from event " . $source_event_id . " to " . $target_event_id;

            // Clear the source. saveData() only deletes a value when it is
            // overwritten with '' (NULL is ignored). Saving a blank to a field
            // that REDCap keeps the same in every event would blank the target
            // too, so leave those for forceMigrateSourceFields().
            $blanked_data = array_diff_key($source_data, array_flip($this->getSyncedFields($project_id)));
            array_walk_recursive($blanked_data, function(&$value, $key) use ($record_pk) {
                    if ($key !== $record_pk) {
                        $value = '';
                    }
                }
            );
            $blanked = [$record_id => [$source_event_id => $blanked_data]];
            $this->assertSaved(REDCap::saveData($project_id, 'array', $blanked, 'overwrite'), 'error_clear_source');

            // Documents and any other values saveData() left behind
            $log_message = $this->forceMigrateSourceFields($fields, $project_id, $record_id, $source_event_id, $target_event_id, $log_message);
        } else {
            // Create copies of edocs for cloning
            // necessary as if a cloned form containing an edoc is deleted, the file which all clones reference is also purged
            //
            // Files::copyEdocToTemp() and Files::uploadFile() are REDCap core
            // internals (Classes/Files.php), not public API: REDCap offers no
            // public way to duplicate a stored document. Recheck their
            // signatures and return values (temp path; new doc_id) after
            // REDCap upgrades.
            foreach ($this->getEdocsInData($source_data) as $edocs_result) {
                $path = Files::copyEdocToTemp($edocs_result['doc_id']); // clone the existing file to temp dir
                if (!$path) {
                    throw new MoveDataException($this->tt('error_copy_file', $edocs_result['field_name']));
                }
                $file = [
                    'name' => basename($edocs_result['doc_name']),
                    'tmp_name' => $path,
                    'size' => filesize($path),
                ];

                $new_doc_id = Files::uploadFile($file, $project_id);
                if (!$new_doc_id) {
                    throw new MoveDataException($this->tt('error_copy_file', $edocs_result['field_name']));
                }
                $new_data[$record_id][$target_event_id][$edocs_result['field_name']] = $new_doc_id;
            }
            $response = REDCap::saveData($project_id, 'array', $new_data, 'normal',
                    'YMD', 'flat', null, true, true, true, false, true, array(), false,
                    false); // do not skip file upload fields, see the REDCap core code Classes/Records.php
            $this->assertSaved($response, 'error_save_target');
            $log_message = "Cloned form(s) " . $form_names . " from event " . $source_event_id . " to " . $target_event_id;
        }

        REDCap::logEvent("Moved data from an event to a different event", $log_message);

        return ['success' => true, 'message' => $log_message];
    }

    /**
     * Table names cannot be bound as query parameters, so only allow the
     * names REDCap uses for its data tables before interpolating one.
     */
    private function assertDataTableName($table) {
        if (!is_string($table) || !preg_match('/^redcap_data\d*$/', $table)) {
            throw new \RuntimeException("Unexpected data table name: " . var_export($table, true));
        }
    }

    /**
     * Fields that saveData() copies to every event of the arm: survey
     * invitation email fields, the Multi-Language Management language field
     * and the secondary unique field.
     */
    private function getSyncedFields($project_id): array {
        $project = new \Project($project_id);
        $fields = array_values($project->getSurveyEmailInvitationFields(true));
        $fields[] = \MultiLanguageManagement\MultiLanguage::getDesignatedField($project_id);
        $fields[] = $project->project['secondary_pk'] ?? null;

        return array_values(array_unique(array_filter($fields)));
    }

    /**
     * Names of the fields among $fields that have a stored value in an event.
     */
    private function getStoredFieldNames(string $data_table, $project_id, $record_id, $event_id, array $fields): array {
        $query = $this->createQuery();
        $query->add("SELECT DISTINCT field_name FROM $data_table WHERE project_id = ? AND event_id = ? AND record = ? AND",
            [$project_id, $event_id, $record_id]);
        $query->addInClause('field_name', $fields);
        $result = $query->execute();

        $names = [];
        while ($row = $result->fetch_assoc()) {
            $names[] = $row['field_name'];
        }
        return $names;
    }

    /**
     * Finish a migrate for the values that saveData() leaves in the source:
     * move those the target lacks (file uploads and signatures) and delete
     * those the target already holds (e.g. fields synced across events or
     * recalculated in the target).
     *
     * Why raw SQL: REDCap::saveData() skips file-upload fields by default and
     * will not clear them when the source is overwritten with blanks, and
     * REDCap offers no public API to re-point an existing edoc to another
     * event. This changes the project's data table directly
     * (REDCap::getDataTable(), redcap_data or redcap_dataN since REDCap 14).
     *
     * What it bypasses: core logging/Data History for these fields (the move
     * is recorded by this module's REDCap::logEvent() call instead), and any
     * core bookkeeping tied to saving a value. Document storage itself
     * (redcap_edocs_metadata) is keyed by doc_id and is unaffected.
     *
     * Upgrade risk: if REDCap changes how values are stored in the data table,
     * or starts moving/clearing files in saveData(), revisit this.
     */
    private function forceMigrateSourceFields(array $fields, $project_id, $record_id, $source_event_id, $target_event_id, $log_message) {
        $data_table = REDCap::getDataTable($project_id);
        $this->assertDataTableName($data_table);

        // The record's primary key stays where it is
        $fields = array_values(array_diff($fields, [REDCap::getRecordIdField()]));
        if ($fields === []) return $log_message;

        $leftover = $this->getStoredFieldNames($data_table, $project_id, $record_id, $source_event_id, $fields);
        if ($leftover === []) return $log_message;

        $in_target = $this->getStoredFieldNames($data_table, $project_id, $record_id, $target_event_id, $leftover);
        $to_move = array_values(array_diff($leftover, $in_target));
        $to_delete = array_values(array_intersect($leftover, $in_target));

        if ($to_move !== []) {
            $query = $this->createQuery();
            $query->add("UPDATE $data_table SET event_id = ? WHERE project_id = ? AND event_id = ? AND record = ? AND",
                [$target_event_id, $project_id, $source_event_id, $record_id]);
            $query->addInClause('field_name', $to_move);
            $query->execute();

            $log_message .= ". Forced transfer of additional field(s): " . implode("', '", $to_move);
        }

        if ($to_delete !== []) {
            $query = $this->createQuery();
            $query->add("DELETE FROM $data_table WHERE project_id = ? AND event_id = ? AND record = ? AND",
                [$project_id, $source_event_id, $record_id]);
            $query->addInClause('field_name', $to_delete);
            $query->execute();
        }

        return $log_message;
    }
}
