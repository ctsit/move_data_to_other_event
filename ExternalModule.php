<?php

namespace MDOE\ExternalModule;

use ExternalModules\AbstractExternalModule;
use REDCap;
use Files;

class ExternalModule extends AbstractExternalModule {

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

        $input = $this->validateMovePayload($payload);
        if (isset($input['error'])) {
            return $input;
        }

        try {
            return $this->moveEvent(
                $input['source_event_id'],
                $input['target_event_id'],
                $input['record_id'],
                $project_id,
                $input['form_names'],
                $input['delete_source_data']
            );
        } catch (\Throwable $e) {
            return ['error' => $e->getMessage()];
        }
    }

    /**
     * Validate and normalize the move-data payload against the current
     * project. Returns the normalized values, or ['error' => ...].
     */
    private function validateMovePayload($payload): array {
        if (!is_array($payload)) {
            return ['error' => $this->tt('error_invalid_request')];
        }

        $event_names = REDCap::getEventNames(false, true);
        if (!is_array($event_names)) {
            return ['error' => $this->tt('error_no_events')];
        }

        $event_ids = [];
        foreach (['sourceEventId', 'targetEventId'] as $key) {
            $value = $payload[$key] ?? null;
            if (!is_scalar($value) || !ctype_digit((string) $value) || !array_key_exists((int) $value, $event_names)) {
                return ['error' => $this->tt('error_invalid_param', $key)];
            }
            $event_ids[$key] = (int) $value;
        }
        if ($event_ids['sourceEventId'] === $event_ids['targetEventId']) {
            return ['error' => $this->tt('error_same_event')];
        }

        $form_names = $payload['formNames'] ?? null;
        $instruments = REDCap::getInstrumentNames();
        if (!is_array($form_names) || $form_names === []) {
            return ['error' => $this->tt('error_invalid_param', 'formNames')];
        }
        foreach ($form_names as $form_name) {
            if (!is_string($form_name) || !array_key_exists($form_name, $instruments)) {
                return ['error' => $this->tt('error_invalid_param', 'formNames')];
            }
        }

        $record_id = $payload['recordId'] ?? null;
        if (!is_scalar($record_id) || (string) $record_id === '') {
            return ['error' => $this->tt('error_invalid_param', 'recordId')];
        }
        $record_id = (string) $record_id;
        $record_pk = REDCap::getRecordIdField();
        $existing = REDCap::getData(['return_format' => 'array', 'records' => [$record_id], 'fields' => [$record_pk]]);
        if (empty($existing)) {
            return ['error' => $this->tt('error_no_record')];
        }

        $delete_source_data = filter_var($payload['deleteSourceData'] ?? null, FILTER_VALIDATE_BOOLEAN, FILTER_NULL_ON_FAILURE);
        if ($delete_source_data === null) {
            return ['error' => $this->tt('error_invalid_param', 'deleteSourceData')];
        }

        return [
            'source_event_id' => $event_ids['sourceEventId'],
            'target_event_id' => $event_ids['targetEventId'],
            'form_names' => array_values(array_unique($form_names)),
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

    function includeJs($path) {
        echo '<script src="' . $this->getUrl($path) . '">;</script>';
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

    function moveEvent($source_event_id, $target_event_id, $record_id = NULL, $project_id = NULL, $form_names = NULL, $delete_source_data = true) {
        $record_id = $record_id ?: ( ($this->framework->getRecordId()) ?: NULL ); // return in place of NULL causes errors
        $project_id = $project_id ?: ( ($this->framework->getProjectId()) ?: NULL );
        $record_pk = REDCap::getRecordIdField();

        $fields = $this->getFieldsForFormsInEvent($project_id, $source_event_id, $form_names);

        // Needed for logging
        $form_names = implode("', '", $form_names);

        if ($fields === []) {
            // An empty field list would make getData return every field while
            // the file lookup below matches none, so files would not be cloned
            throw new \RuntimeException($this->tt('error_no_designated_forms'));
        }

        $get_data = [
            'project_id' => $project_id,
            'return_format' => 'array',
            'records' => $record_id,
            'fields' => $fields,
            'events' => $source_event_id
        ];

        $new_data = [];

        // get record for selected event, swap source_event_id for target_event_id
        $old_data = REDCap::getData($get_data);
        $new_data[$record_id][$target_event_id] = $old_data[$record_id][$source_event_id];

        $edocs_results = $this->getEdocsInData($new_data[$record_id][$target_event_id]);
        $edocs_present = ($edocs_results !== []);


        if ($delete_source_data) {
            $response = REDCap::saveData($project_id, 'array', $new_data, 'normal'); // initial write to target
            $log_message = "Migrated form(s) " . $form_names . " from event " . $source_event_id . " to " . $target_event_id;

            // soft delete all data for each field
            array_walk_recursive($old_data[$record_id][$source_event_id], function(&$value, $key) use ($record_pk) {
                    if ($key !== $record_pk) {
                        $value = NULL;
                    }
                }
            );
            $delete_response = REDCap::saveData($project_id, 'array', $old_data, 'overwrite');

            // previous step did not delete documents, force their migration
            $log_message = $this->forceMigrateSourceFields($get_data, $project_id, $record_id, $source_event_id, $target_event_id, $log_message);
        } else {
            // Create copies of edocs for cloning
            // necessary as if a cloned form containing an edoc is deleted, the file which all clones reference is also purged
            if ($edocs_present) {
                // Clone files and assign them to their respective fields in the cloned forms
                foreach($edocs_results as $edocs_result) {
                    if (isset($new_data[$record_id][$target_event_id][$edocs_result['field_name']])) {
                        $path = Files::copyEdocToTemp($edocs_result['doc_id']); // clone the existing file to temp dir
                        if (!$path) {
                            throw new \RuntimeException($this->tt('error_copy_file', $edocs_result['field_name']));
                        }
                        $file = [];
                        $file['name'] = basename($edocs_result['doc_name']);
                        $file['tmp_name'] = $path;
                        $file['size'] = filesize($path);

                        $new_data[$record_id][$target_event_id][$edocs_result['field_name']] =
                            Files::uploadFile($file, $project_id);
                    }
                }
            }
            $response = REDCap::saveData($project_id, 'array', $new_data, 'normal',
                    'YMD', 'flat', null, true, true, true, false, true, array(), false,
                    false); // do not skip file upload fields, see the REDCap core code Classes/Records.php
            $log_message = "Cloned form(s) " . $form_names . " from event " . $source_event_id . " to " . $target_event_id;
        }

        REDCap::logEvent("Moved data from an event to a different event", $log_message);

        return ['success' => true, 'message' => $log_message];

        // if moving an entire event, event data is deleted via call to core JS function, deleteEventInstance which wraps \Controller\DataEntryController
        // requires POST and GET data from the record_home page
    }

    /**
     * Table names cannot be bound as query parameters, so only allow the
     * names REDCap uses for its data tables before interpolating one.
     */
    private function assertDataTableName($table) {
        if (!is_string($table) || !preg_match('/^redcap_data\d*$/', $table)) {
            throw new \RuntimeException($this->tt('error_table_name'));
        }
    }

    /**
     * Move file-upload and signature values that saveData() leaves behind.
     *
     * Why raw SQL: REDCap::saveData() skips file-upload fields by default and
     * will not clear them when the source is overwritten with blanks, so after
     * the two saveData() calls in moveEvent() the source event still holds the
     * document ids and the target event has none. REDCap offers no public API
     * to re-point an existing edoc to another event, so this re-assigns the
     * remaining rows' event_id in the project's data table directly
     * (REDCap::getDataTable(), redcap_data or redcap_dataN since REDCap 14).
     *
     * What it bypasses: core logging/Data History for these fields (the move
     * is recorded by this module's REDCap::logEvent() call instead), and any
     * core bookkeeping tied to saving a value. Document storage itself
     * (redcap_edocs_metadata) is keyed by doc_id and is unaffected.
     *
     * Upgrade risk: if REDCap changes how file values are stored in the data
     * table, or starts moving/clearing them in saveData(), revisit this.
     */
    function forceMigrateSourceFields($get_data, $project_id, $record_id, $source_event_id, $target_event_id, $log_message) {
        $check_old = REDCap::getData($get_data)[$record_id][$source_event_id] ?? [];

        $redcap_data_table = REDCap::getDataTable($project_id);
        // HACK: whitelist potential table names since they cannot be parameterized
        $this->assertDataTableName($redcap_data_table);

        // check for fields which did not transfer
        $revisit_fields = [];
        foreach ($check_old as $field => $value) {
            if ($value !== '' && $value !== '0' && $value !== NULL &&
                $field != REDCap::getRecordIdField()) {
                    array_push($revisit_fields, $field);
            }
        }

         if ($revisit_fields !== [])  {
             // Raw SQL to transfer docs which do not transfer or delete with saveData
             // explicitly excluding the record's primary key

             $docs_xfer_sql = "UPDATE $redcap_data_table SET event_id = ?
                 WHERE project_id = ?
                 AND event_id = ?
                 AND record = ?
                 AND field_name NOT IN (?)";

             $docs_xfer_parameters = [$target_event_id, $project_id, $source_event_id, $record_id, REDCap::getRecordIdField()];

             $query = $this->framework->createQuery();
             $query->add($docs_xfer_sql, $docs_xfer_parameters);
             $query->add('and')->addInClause('field_name', $revisit_fields);

             $query->execute();

             $revisit_fields = implode("', '", $revisit_fields);
             $log_message .= ". Forced transfer of additional field(s): " . $revisit_fields;
        }
        return $log_message;
    }
}
