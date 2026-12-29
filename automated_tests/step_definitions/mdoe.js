/* global cy, Cypress, Given, afterEach, expect */

/**
 * Custom steps for the Move Data to Other Event tests.
 *
 * Numbers in the .feature files refer to the tests in TESTING.md.
 */

const CONTAINER = 'redcap_docker-app-1'
const PREFIX = 'move_data_to_other_event'
const PROJECT = 'MDOE'
const HIGHLIGHT = 'rgb(255, 153, 51)'

// ---------------------------------------------------------------------------
// SQL. Everything that depends on REDCap's schema is kept in this section.
// cy.mysql_query() wraps the query in double quotes, so only use single quotes.
// ---------------------------------------------------------------------------

const quote = (value) => `'${String(value).replace(/\\/g, '\\\\').replace(/'/g, "''")}'`
// For values holding characters the shell would interpret
const hex = (text) => `CONVERT(UNHEX('${Array.from(new TextEncoder().encode(text))
    .map((byte) => byte.toString(16).padStart(2, '0')).join('')}') USING utf8mb4) COLLATE utf8mb4_unicode_ci`

const sql = (query) => cy.mysql_query(query).then((out) => out.replace(/\n+$/, ''))
const rows = (query) => sql(query).then((out) => (out === '' ? [] : out.split('\n').map((line) => line.split('\t'))))

const projectId = (title = PROJECT) =>
    sql(`SELECT MAX(project_id) FROM redcap_projects WHERE app_title = ${quote(title)}`).then((id) => {
        expect(id, `project ${title}`).to.match(/^\d+$/)
        return id
    })

const project = () => projectId().then((pid) =>
    rows(`SELECT data_table, log_event_table FROM redcap_projects WHERE project_id = ${pid}`)
        .then(([[dataTable, logTable]]) => ({ pid, dataTable, logTable })))

const eventId = (pid, name) =>
    sql(`SELECT m.event_id FROM redcap_events_metadata m JOIN redcap_events_arms a ON a.arm_id = m.arm_id ` +
        `WHERE a.project_id = ${pid} AND m.descrip = ${hex(name)}`).then((id) => {
        expect(id, `event ${name}`).to.match(/^\d+$/)
        return id
    })

// Stored values of one form for one record and event, ignoring empty form status
const formData = (record, event, form) => project().then(({ pid, dataTable }) => eventId(pid, event).then((eid) =>
    rows(`SELECT DISTINCT d.field_name, d.value, m.element_type FROM ${dataTable} d ` +
        `JOIN redcap_metadata m ON m.project_id = d.project_id AND m.field_name = d.field_name ` +
        `WHERE d.project_id = ${pid} AND d.record = ${quote(record)} AND d.event_id = ${eid} ` +
        `AND m.form_name = ${quote(form)} AND d.field_name != 'participant_id' AND d.value != '' ` +
        `ORDER BY d.field_name, d.value`)
        .then((data) => data.filter(([field, value]) => !(field.endsWith('_complete') && value === '0')))))

const fieldValue = (record, event, field) => project().then(({ pid, dataTable }) => eventId(pid, event).then((eid) =>
    sql(`SELECT value FROM ${dataTable} WHERE project_id = ${pid} AND record = ${quote(record)} ` +
        `AND event_id = ${eid} AND field_name = ${quote(field)}`)))

const allData = () => project().then(({ pid, dataTable }) =>
    sql(`SELECT record, event_id, field_name, instance, value FROM ${dataTable} ` +
        `WHERE project_id = ${pid} ORDER BY record, event_id, field_name, instance, value`))

const lastLogId = () => project().then(({ logTable }) =>
    sql(`SELECT COALESCE(MAX(log_event_id), 0) FROM ${logTable}`).then(Number))

// The module logs without a record ID, so count its entries after a marked point
const moduleLogEntries = (after, text) => project().then(({ pid, logTable }) =>
    sql(`SELECT COUNT(*) FROM ${logTable} WHERE project_id = ${pid} AND log_event_id > ${after} ` +
        `AND description = 'Moved data from an event to a different event' ` +
        `AND INSTR(CONCAT_WS(' ', data_values, sql_log), ${quote(text)}) > 0`).then(Number))

// Values stored more than once for the same record, event, field and instance
const duplicateValues = (record, event) => project().then(({ pid, dataTable }) => eventId(pid, event).then((eid) =>
    rows(`SELECT field_name, value, COUNT(*) FROM ${dataTable} WHERE project_id = ${pid} ` +
        `AND record = ${quote(record)} AND event_id = ${eid} ` +
        `GROUP BY field_name, value, instance HAVING COUNT(*) > 1 ORDER BY field_name`)))

const setGlobalRestriction = (value) => {
    sql(`DELETE FROM redcap_external_module_settings WHERE external_module_id = ${moduleId} ` +
        `AND project_id IS NULL AND \\\`key\\\` = 'restrict_to_designers_global'`)
    sql(`INSERT INTO redcap_external_module_settings VALUES (${moduleId}, NULL, 'restrict_to_designers_global', 'boolean', ${quote(value)})`)
}

// Turn on the survey queue for one survey and give a record a known queue link
const enableSurveyQueue = (record, form, event, hash) => projectId().then((pid) => eventId(pid, event).then((eid) => {
    // REDCap only lists queue items that have a condition
    sql(`INSERT INTO redcap_surveys_queue (survey_id, event_id, active, auto_start, condition_andor, condition_logic) ` +
        `SELECT survey_id, ${eid}, 1, 0, 'AND', '[initial_data_arm_1][participant_id] > 0' FROM redcap_surveys WHERE project_id = ${pid} AND form_name = ${quote(form)}`)
    sql(`INSERT INTO redcap_surveys_queue_hashes (project_id, record, hash) VALUES (${pid}, ${quote(record)}, ${quote(hash)})`)
}))

const showESignature = (form) => projectId().then((pid) => {
    sql(`INSERT INTO redcap_locking_labels (project_id, form_name, display, display_esignature) ` +
        `VALUES (${pid}, ${quote(form)}, 1, 1)`)
})

const lockCount = (table, record) => projectId().then((pid) =>
    sql(`SELECT COUNT(*) FROM ${table} WHERE project_id = ${pid} AND record = ${quote(record)}`).then(Number))

const removeFormLocks = (record) => projectId().then((pid) => {
    sql(`DELETE FROM redcap_locking_data WHERE project_id = ${pid} AND record = ${quote(record)}`)
})

const documentIsDeleted = (docId) =>
    sql(`SELECT delete_date IS NOT NULL FROM redcap_edocs_metadata WHERE doc_id = ${Number(docId)}`)

const moduleId = `(SELECT external_module_id FROM redcap_external_modules WHERE directory_prefix = '${PREFIX}')`

const setProjectSetting = (key, value) => projectId().then((pid) => {
    sql(`DELETE FROM redcap_external_module_settings WHERE external_module_id = ${moduleId} ` +
        `AND project_id = ${pid} AND \\\`key\\\` = ${quote(key)}`)
    sql(`INSERT INTO redcap_external_module_settings VALUES (${moduleId}, ${pid}, ${quote(key)}, 'boolean', ${quote(value)})`)
})

// ---------------------------------------------------------------------------
// Pages
// ---------------------------------------------------------------------------

const visit = (page, params) => cy.visit_version({ page, params })

const openRecordHome = (record) => projectId().then((pid) => {
    visit('DataEntry/record_home.php', `pid=${pid}&id=${record}`)
    cy.get('#event_grid_table').should('be.visible')
})

const openForm = (record, form, event) => projectId().then((pid) => eventId(pid, event).then((eid) => {
    visit('DataEntry/index.php', `pid=${pid}&id=${record}&event_id=${eid}&page=${form}`)
    cy.get('#questiontable').should('be.visible')
}))

Given('I open Record Home for record {string}', openRecordHome)
Given('I open the {string} form for record {string} on event {string}', (form, record, event) => openForm(record, form, event))

// ---------------------------------------------------------------------------
// Trucks and the move dialog
// ---------------------------------------------------------------------------

// REDCap shows the grid header in a table of its own; #event_grid_table keeps a
// zero-height copy whose trucks have no click handlers
const eventHeader = (event) => cy.get('.evGridHdr')
    .filter((i, el) => el.getBoundingClientRect().height > 0 &&
        Cypress.$(el).find('.evTitle').text().trim() === event)
    .should('have.length', 1)

const formCell = (form, event) => eventHeader(event).then(($th) =>
    cy.contains('#event_grid_table tbody tr td:first-child', form).parent().children('td').eq($th.index()))

Given('I should see the move trucks', () => {
    cy.get('.evGridHdr i.fa-truck.mdoe-event').should('have.length.greaterThan', 0)
    cy.get('#event_grid_table i.fa-truck.mdoe-form').should('have.length.greaterThan', 0)
})

Given('I should NOT see the move trucks', () => {
    // The trucks are added when the DOM is ready, so wait for the whole page first
    cy.document().its('readyState').should('eq', 'complete')
    cy.get('i.fa-truck.mdoe-event, i.fa-truck.mdoe-form').should('not.exist')
})

Given('I click the event truck for event {string}', (event) => {
    eventHeader(event).find('i.mdoe-event').click({ scrollBehavior: 'center' })
})

Given('I click the form truck for {string} on event {string}', (form, event) => {
    formCell(form, event).find('i.mdoe-form').click({ scrollBehavior: 'center' })
})

const dialog = () => cy.get('.ui-dialog:visible').should('have.length', 1)

Given('I choose the target event {string} in the move dialog', (event) => {
    dialog().find('select#mdoe-select').select(event)
})

Given('the move dialog should contain {string}', (text) => {
    dialog().should('contain.text', text)
})

Given(/^the move dialog should (NOT )?offer the target event "(.*)"$/, (not, event) => {
    dialog().find('select#mdoe-select option').should(($options) => {
        const names = $options.toArray().map((o) => o.textContent)
        if (not) expect(names).to.not.include(event)
        else expect(names).to.include(event)
    })
})

// Stand in for a REDCap that shows markup-like text in the grid header
Given('the event title {string} is served as the text {string}', (title, text) => {
    const escaped = text.replace(/&/g, '&amp;').replace(/</g, '&lt;').replace(/>/g, '&gt;')
    cy.intercept('GET', '**/DataEntry/record_home.php*', (req) => {
        req.continue((res) => {
            const header = new RegExp(`(class="evTitle"[^>]*>)${title}(<)`)
            expect(res.body).to.match(header)
            res.body = res.body.replace(header, `$1${escaped}$2`)
        })
    })
})

Given('the move dialog should contain no images', () => {
    dialog().find('img').should('not.exist')
})

Given('the move dialog should have no buttons', () => {
    dialog().find('.ui-dialog-buttonpane').should('not.be.visible')
})

Given('I close the move dialog', () => {
    dialog().find('.ui-dialog-titlebar-close').click()
    cy.get('.ui-dialog:visible').should('not.exist')
})

const clickDialogButton = (label) => dialog().find('.ui-dialog-buttonpane button').contains(label).click()

// A successful move reloads the page; wait for that before reading the database
Given('I complete the move with {string}', (label) => {
    cy.window().then((win) => { win.mdoeNotReloaded = true })
    clickDialogButton(label)
    cy.window({ timeout: 30000 }).should((win) => {
        expect(win.mdoeNotReloaded, 'page reloaded').to.equal(undefined)
        expect(win.document.readyState).to.equal('complete')
    })
    cy.get('#event_grid_table i.mdoe-event').should('exist')
})

// RCTF replaces window.alert() and records each message in window.lastAlert
const alertsSeen = () => Object.keys(window.lastAlert).join('\n')
const forgetAlerts = () => cy.then(() => { window.lastAlert = {} })

Given('I attempt the move with {string} and see the alert {string}', (label, message) => {
    forgetAlerts()
    clickDialogButton(label)
    cy.wrap(null, { timeout: 30000 }).should(() => {
        expect(alertsSeen()).to.include(`Move Data to Other Event: ${message}`)
    })
})

Given('I attempt the move with {string} and see an alert containing {string}', (label, message) => {
    forgetAlerts()
    clickDialogButton(label)
    cy.wrap(null, { timeout: 30000 }).should(() => {
        expect(alertsSeen()).to.include(message)
    })
})

Given('the loading spinner should be gone', () => {
    cy.get('.redcapLoading').should('not.exist')
})

Given('I click {string} while the request is held back', (label) => {
    cy.intercept({ method: 'POST', url: '**/ExternalModules/**' }, (req) => {
        req.on('response', (res) => { res.setDelay(4000) })
    })
    clickDialogButton(label)
})

Given('the spinner should cover only the open dialog', () => {
    cy.get('.ui-dialog:visible .redcapLoading').should('have.length.greaterThan', 0).then(($inDialog) => {
        cy.get('.redcapLoading').should('have.length', $inDialog.length)
    })
})

Given('I watch for alerts', forgetAlerts)

Given('no alert should have appeared', () => {
    cy.wait(1000)
    cy.then(() => expect(alertsSeen()).to.equal(''))
})

const highlighted = ($cells) => $cells.toArray().filter((el) => getComputedStyle(el).backgroundColor === HIGHLIGHT)

Given(/^the cell for "([^"]*)" on event "([^"]*)" should (NOT )?be highlighted$/, (form, event, not) => {
    formCell(form, event).should(($td) => expect(highlighted($td)).to.have.length(not ? 0 : 1))
})

Given(/^the column for event "([^"]*)" should (NOT )?be highlighted$/, (event, not) => {
    eventHeader(event).then(($th) => {
        cy.get(`#event_grid_table tbody tr td:nth-child(${$th.index() + 1})`).should(($cells) => {
            expect(highlighted($cells)).to.have.length(not ? 0 : $cells.length)
        })
    })
})

Given('the {string} cell for event {string} should show the {string} icon', (form, event, colour) => {
    formCell(form, event).find('img').should('have.attr', 'src').and('include', `circle_${colour}`)
})

// ---------------------------------------------------------------------------
// Stored data
// ---------------------------------------------------------------------------

const remembered = {}

Given('I remember the {string} data of record {string} on event {string} as {string}', (form, record, event, name) => {
    formData(record, event, form).then((data) => {
        expect(data, `${form} data on ${event}`).to.not.be.empty
        remembered[name] = data
    })
})

// File fields are compared by presence only: a clone gets a new document ID
const comparable = (data) => data.map(([field, value, type]) => [field, type === 'file' ? '(file)' : value])

Given('record {string} on event {string} should hold the {string} data remembered as {string}', (record, event, form, name) => {
    formData(record, event, form).then((data) => {
        expect(comparable(data)).to.deep.equal(comparable(remembered[name]))
    })
})

Given('record {string} on event {string} should hold no {string} data', (record, event, form) => {
    formData(record, event, form).then((data) => expect(data).to.deep.equal([]))
})

Given('record {string} on event {string} should hold {string} data', (record, event, form) => {
    formData(record, event, form).then((data) => expect(data).to.not.be.empty)
})

Given('I remember all project data', () => {
    allData().then((data) => {
        expect(data.length).to.be.greaterThan(0)
        remembered.all = data
    })
})

Given('all project data should be unchanged', () => {
    allData().then((data) => expect(data).to.equal(remembered.all))
})

let logMark = 0

Given('I mark the project log', () => {
    lastLogId().then((id) => { logMark = id })
})

Given(/^the log should have (\d+) new "([^"]*)" (?:entry|entries)$/, (count, text) => {
    moduleLogEntries(logMark, text).should('equal', Number(count))
})

Given('record {string} on event {string} should store each value only once', (record, event) => {
    duplicateValues(record, event).then((duplicates) => expect(duplicates).to.deep.equal([]))
})

// ---------------------------------------------------------------------------
// Files and signatures
// ---------------------------------------------------------------------------

Given('the {string} file of record {string} on form {string} event {string} should download', (field, record, form, event) => {
    openForm(record, form, event)
    cy.get(`a.filedownloadlink[name="${field}"]`).should('be.visible').and('have.attr', 'href').then((href) => {
        cy.url().then((page) => {
            cy.request({ url: new URL(href, page).toString(), encoding: 'binary' }).then((response) => {
                expect(response.status).to.equal(200)
                expect(response.body.length).to.be.greaterThan(0)
                expect(response.headers['content-disposition']).to.match(/test_doc\.pdf|signature\.png/)
            })
        })
    })
})

Given('the {string} files of record {string} on events {string} and {string} should be separate documents', (field, record, first, second) => {
    fieldValue(record, first, field).then((a) => {
        fieldValue(record, second, field).then((b) => {
            expect(a).to.match(/^\d+$/)
            expect(b).to.match(/^\d+$/)
            expect(a).to.not.equal(b)
        })
    })
})

// REDCap only removes the file when the form is saved
Given('I delete the {string} file of record {string} on form {string} event {string}', (field, record, form, event) => {
    fieldValue(record, event, field).then((docId) => {
        expect(docId).to.match(/^\d+$/)
        openForm(record, form, event)
        cy.get(`#${field}-tr a.deletedoc-lnk`).click()
        cy.get('.ui-dialog:visible .ui-dialog-buttonpane button').contains(/yes|delete|remove/i).click()
        cy.get(`#${field}-tr a.filedownloadlink`).should('not.be.visible')
        cy.get('[name="submit-btn-saverecord"]').filter(':visible').first().click()
        cy.get('#event_grid_table').should('exist')
        fieldValue(record, event, field).should('equal', '')
        documentIsDeleted(docId).should('equal', '1')
    })
})

// ---------------------------------------------------------------------------
// Locking and e-signatures, set through REDCap's own screens
// ---------------------------------------------------------------------------

const saveAndExit = () => cy.get('[name="submit-btn-saverecord"]').filter(':visible').first().click()

Given('I lock the {string} form for record {string} on event {string}', (form, record, event) => {
    openForm(record, form, event)
    cy.get('#__LOCKRECORD__').check()
    saveAndExit()
    cy.get('#event_grid_table').should('exist')
    lockCount('redcap_locking_data', record).should('equal', 1)
})

Given('the {string} form offers an e-signature', (form) => {
    showESignature(form)
})

Given('I e-sign the {string} form for record {string} on event {string} as {string}', (form, record, event, user) => {
    openForm(record, form, event)
    // REDCap requires a form to be locked when it is e-signed
    cy.get('#__LOCKRECORD__').check()
    cy.get('#__ESIGNATURE__').check()
    saveAndExit()
    cy.get('#esign_username').type(user)
    cy.get('#esign_password').type('Testing123')
    cy.get('.ui-dialog:visible .ui-dialog-buttonpane button').contains('Save').click()
    cy.get('#event_grid_table').should('exist')
    lockCount('redcap_esignatures', record).should('equal', 1)
})

// The module checks locks first, so remove the lock to reach its e-signature check
Given('only the e-signature remains on record {string}', (record) => {
    removeFormLocks(record)
    lockCount('redcap_esignatures', record).should('equal', 1)
})

Given('I lock the entire record {string}', (record) => {
    openRecordHome(record)
    cy.contains('button', 'Choose action for record').click()
    cy.contains('a:visible', 'Lock entire record').click()
    cy.get('.ui-dialog:visible .ui-dialog-buttonpane button').contains(/lock/i).click()
    lockCount('redcap_locking_records', record).should('equal', 1)
})

// ---------------------------------------------------------------------------
// Module settings and user assignments
// ---------------------------------------------------------------------------

Given(/^the module's global restriction to designers is (on|off)$/, (state) => {
    setGlobalRestriction(state === 'on' ? 'true' : 'false')
})

Given('the user {string} is assigned to the data access group {string}', (user, group) => {
    projectId().then((pid) => {
        sql(`UPDATE redcap_user_rights SET group_id = (SELECT group_id FROM redcap_data_access_groups ` +
            `WHERE project_id = ${pid} AND group_name = ${quote(group)}) ` +
            `WHERE project_id = ${pid} AND username = ${quote(user.toLowerCase())}`)
    })
})

// The built-in radio step does not find the form rights table in this dialog
Given('I set the rights dialog to Read Only on the {string} form', (form) => {
    cy.get(`.ui-dialog:visible input[type="radio"][name="form-${form}"][value="read-only"]`).check()
})

Given('I assign the user {string} to the role {string}', (user, role) => {
    cy.get('#new_username_assign').click().type(user)
    cy.get('#assignUserBtn').click()
    cy.get('#assignUserDropdownDiv').should('be.visible')
    cy.get('#user_role').select(role)
    cy.get('#notify_email_role').uncheck()
    cy.get('#assignDagRoleBtn').click()
    projectId().then((pid) => {
        cy.get('#table-user_rights_roles_table').should('contain.text', user.toLowerCase())
        sql(`SELECT r.role_name FROM redcap_user_rights u JOIN redcap_user_roles r ON r.role_id = u.role_id ` +
            `WHERE u.project_id = ${pid} AND u.username = ${quote(user.toLowerCase())}`).should('eq', role)
    })
})

// ---------------------------------------------------------------------------
// Other pages
// ---------------------------------------------------------------------------

// RCTF swallows uncaught exceptions, so listen inside each page as it loads.
// Call this before visiting the page under test.
let javascriptErrors = []
let pagesWatched = 0

Given('I watch for JavaScript errors', () => {
    javascriptErrors = []
    pagesWatched = 0
    cy.on('window:before:load', (win) => {
        pagesWatched += 1
        win.addEventListener('error', (event) => javascriptErrors.push(event.message))
        win.addEventListener('unhandledrejection', (event) => javascriptErrors.push(String(event.reason)))
    })
})

Given('there should be no JavaScript errors', () => {
    cy.document().its('readyState').should('eq', 'complete')
    cy.then(() => {
        expect(pagesWatched, 'pages watched').to.be.greaterThan(0)
        expect(javascriptErrors).to.deep.equal([])
    })
})

const pageShouldBeHealthy = () => {
    cy.document().its('readyState').should('eq', 'complete')
    cy.get('body').should('not.contain.text', 'Fatal error').and('not.contain.text', 'Uncaught')
}

Given('I open Record Home without a record', () => {
    projectId().then((pid) => visit('DataEntry/record_home.php', `pid=${pid}`))
    pageShouldBeHealthy()
})

Given('I open the module list in the Control Center', () => {
    projectId().then((pid) => visit('ExternalModules/manager/control_center.php', `pid=${pid}`))
    cy.get('#external-modules-enabled').should('be.visible')
})

// The sidebar "Manage" link is not in the same position on every REDCap version
Given('I open the module manager on this project', () => {
    // Use the project of the current page: not every scenario works in the same one
    cy.url().should('match', /[?&]pid=\d+/).then((url) => {
        visit('ExternalModules/manager/project.php', `pid=${new URL(url).searchParams.get('pid')}`)
    })
    cy.get('#external-modules-enabled').should('exist')
})

Given('I open the module configuration on this project', () => {
    projectId().then((pid) => visit('ExternalModules/manager/project.php', `pid=${pid}`))
    cy.contains('#external-modules-enabled tr', 'Move Data to Other Event').contains('button', 'Configure').click()
    cy.get('.modal:visible').should('be.visible')
})

Given('I choose the {string} language file in the module configuration', (language) => {
    cy.get('.modal:visible select[name="reserved-language-project"]')
        // The select is hidden behind a select2 widget
        .select(language, { force: true })
})

Given('I save the module configuration', () => {
    cy.get('.modal:visible').contains('button', 'Save').click()
    cy.get('.modal:visible').should('not.exist')
})

Given('I open the {string} project page', (page) => {
    const pages = { 'Project Setup': 'ProjectSetup/index.php', Logging: 'Logging/index.php' }
    projectId().then((pid) => visit(pages[page], `pid=${pid}`))
    pageShouldBeHealthy()
})

Given('I open Record Home for record {string} of the {string} project', (record, title) => {
    projectId(title).then((pid) => visit('DataEntry/record_home.php', `pid=${pid}&id=${record}`))
    cy.get('#event_grid_table').should('be.visible')
})

let publicSurveyLink = null

Given('I copy the public survey link', () => {
    projectId().then((pid) => visit('Surveys/invite_participants.php', `pid=${pid}`))
    cy.get('#longurl').invoke('val').should('include', '/surveys/').then((url) => { publicSurveyLink = url })
})

Given('I open the public survey link', () => {
    cy.then(() => cy.visit(publicSurveyLink))
    cy.get('#questiontable').should('be.visible')
    pageShouldBeHealthy()
})

Given('I submit the survey', () => {
    cy.get('button[name="submit-btn-saverecord"]').click()
    cy.get('#surveyacknowledgment').should('be.visible')
    pageShouldBeHealthy()
})

Given('the survey queue is enabled for the {string} survey on event {string} for record {string}', (form, event, record) => {
    enableSurveyQueue(record, form, event, 'mdoeQueue1')
})

Given('I open a survey from the survey queue', () => {
    cy.visit('/surveys/?sq=mdoeQueue1')
    pageShouldBeHealthy()
    cy.contains('button, a', /begin survey/i).invoke('removeAttr', 'target').click()
    cy.get('#questiontable').should('be.visible')
    pageShouldBeHealthy()
})


Given(/^the module's "(active|allow_non_designers)" project setting is (on|off)$/, (key, state) => {
    setProjectSetting(key, state === 'on' ? 'true' : 'false')
})

// ---------------------------------------------------------------------------
// Hand-built requests, sent through the module object on Record Home
// ---------------------------------------------------------------------------

let response = null

const moduleObject = (win) => String(win.$('#dialog-mdoe').data('jsmo')).split('.').reduce((o, k) => o[k], win)

const send = (action, payload) => {
    cy.then(() => { response = null })
    cy.window().then({ timeout: 30000 }, (win) => moduleObject(win).ajax(action, payload)
        .then((result) => ({ result }), (error) => ({ rejected: String(error) })))
        .then((outcome) => { response = outcome })
}

/**
 * Data table rows: | key | value |. sourceEventId and targetEventId take event
 * names (or "#123" for a literal ID); formNames takes a comma separated list,
 * "(none)" for an empty list or "(string) x" for a bare string.
 */
Given('I send a move request with:', (dataTable) => {
    const payload = { recordId: '1', deleteSourceData: true }
    projectId().then((pid) => {
        Object.entries(dataTable.rowsHash()).forEach(([key, value]) => {
            if (key.endsWith('EventId')) {
                if (value.startsWith('#')) payload[key] = value.slice(1)
                else eventId(pid, value).then((id) => { payload[key] = id })
            } else if (key === 'formNames') {
                if (value === '(none)') payload[key] = []
                else if (value.startsWith('(string) ')) payload[key] = value.slice(9)
                else payload[key] = value.split(',').map((form) => form.trim())
            } else if (key === 'deleteSourceData' && (value === 'true' || value === 'false')) {
                payload[key] = value === 'true'
            } else {
                payload[key] = value
            }
        })
    })
    cy.then(() => send('move-data', payload))
})

Given('I send a move request with a {string} event from another project', (key) => {
    projectId().then((pid) => {
        sql(`SELECT MIN(m.event_id) FROM redcap_events_metadata m JOIN redcap_events_arms a ON a.arm_id = m.arm_id WHERE a.project_id != ${pid}`)
            .then((foreign) => {
                expect(foreign).to.match(/^\d+$/)
                eventId(pid, 'Week 2').then((source) => eventId(pid, 'Week 1').then((target) => send('move-data', {
                    sourceEventId: source,
                    targetEventId: target,
                    formNames: ['participant_morale_questionnaire'],
                    recordId: '1',
                    deleteSourceData: true,
                    [key]: foreign,
                })))
            })
    })
})

Given('I request the removed migratedata page', () => {
    projectId().then((pid) => eventId(pid, 'Week 2').then((source) => eventId(pid, 'Week 1').then((target) => {
        cy.url().then((url) => {
            const page = new URL(`../ExternalModules/?prefix=${PREFIX}&page=migratedata&pid=${pid}` +
                `&record_id=1&source_event_id=${source}&target_event_id=${target}`, url)
            cy.request({ url: page.toString(), failOnStatusCode: false }).then((result) => {
                // REDCap answers 200 with an error message for a page a module lacks
                expect(String(result.body)).to.include('The specified page does not exist for this module')
            })
        })
    })))
})

Given('I send the unknown module action {string}', (action) => send(action, {}))

Given('the request should be refused with {string}', (message) => {
    cy.then(() => expect(response?.result?.error, JSON.stringify(response)).to.include(message))
})

Given('the request should succeed', () => {
    cy.then(() => expect(response?.result?.success, JSON.stringify(response)).to.equal(true))
})

Given('the request should be rejected by the framework', () => {
    cy.then(() => {
        const failed = response?.rejected || response?.result?.error
        expect(failed, JSON.stringify(response)).to.be.a('string').and.not.equal('')
        expect(response?.result?.success).to.not.equal(true)
    })
})

// ---------------------------------------------------------------------------
// PHP error log
// ---------------------------------------------------------------------------

let watch = null

// Log a marker from a web request, to prove that PHP errors reach the log we read
const writeLogMarker = (marker) => {
    const file = '/var/www/html/mdoe_log_marker.php'
    cy.exec(`docker exec ${CONTAINER} sh -c 'echo "<?php error_log(\\"${marker}\\");" > ${file}'`)
    cy.request('/mdoe_log_marker.php')
    cy.exec(`docker exec ${CONTAINER} rm ${file}`)
}

Given('I start watching the PHP error log', () => {
    cy.exec('date +%s').then(({ stdout }) => {
        watch = { since: Number(stdout) - 1, marker: `MDOE-MARKER-${Date.now()}` }
        writeLogMarker(watch.marker)
    })
})

// Apache sends the PHP error log to the container's stderr
const readLog = () => cy.wait(1000).then(() =>
    cy.exec(`docker logs --since ${watch.since} ${CONTAINER} 2>&1 >/dev/null`, { log: false })
        .then(({ stdout }) => {
            expect(stdout, 'PHP errors reach the container log').to.include(watch.marker)
            return stdout
        }))

Given('the PHP error log should show no PHP errors', () => {
    readLog().then((log) => {
        const errors = log.split('\n').filter((line) =>
            !line.includes(watch.marker) &&
            /PHP (Fatal|Parse|Warning|Notice|Recoverable)|Uncaught|Move Data to Other Event|threw the following exception|no user associated/.test(line))
        expect(errors).to.deep.equal([])
    })
})

Given('the PHP error log should contain {string}', (text) => {
    readLog().should('include', text)
})

// ---------------------------------------------------------------------------
// Changes that need SQL or files, with cleanup
// ---------------------------------------------------------------------------

Given('the {string} value of record {string} on event {string} is changed to {string}', (field, record, event, value) => {
    project().then(({ pid, dataTable }) => eventId(pid, event).then((eid) => {
        sql(`UPDATE ${dataTable} SET value = ${quote(value)} WHERE project_id = ${pid} ` +
            `AND record = ${quote(record)} AND event_id = ${eid} AND field_name = ${quote(field)}`)
    }))
})

Given('the {string} form of record {string} on event {string} gets locked behind the page', (form, record, event) => {
    projectId().then((pid) => eventId(pid, event).then((eid) => {
        sql(`INSERT INTO redcap_locking_data (project_id, record, event_id, form_name, instance, timestamp) ` +
            `VALUES (${pid}, ${quote(record)}, ${eid}, ${quote(form)}, 1, NOW())`)
    }))
})

Given('the event {string} is renamed to {string}', (from, to) => {
    projectId().then((pid) => eventId(pid, from).then((eid) => {
        sql(`UPDATE redcap_events_metadata SET descrip = ${hex(to)} WHERE event_id = ${eid}`)
    }))
})

Given('I remove all project rights of {string}', (user) => {
    projectId().then((pid) => {
        sql(`DELETE FROM redcap_user_rights WHERE project_id = ${pid} AND username = ${quote(user.toLowerCase())}`)
    })
})

let documentTableHidden = false

const restoreDocumentTable = () => {
    if (!documentTableHidden) return
    sql('RENAME TABLE redcap_edocs_metadata_hidden TO redcap_edocs_metadata')
    cy.then(() => { documentTableHidden = false })
}

Given('the document table is temporarily renamed', () => {
    sql('RENAME TABLE redcap_edocs_metadata TO redcap_edocs_metadata_hidden')
    cy.then(() => { documentTableHidden = true })
})

Given('the document table is restored', restoreDocumentTable)

// Paths relative to redcap_cypress, where Cypress runs
const languageFile = (name) =>
    `../redcap_source/modules/${window.getCurrentExternalModuleDirectory()}/lang/${name}.ini`
let testLanguage = null

const removeTestLanguage = () => {
    if (!testLanguage) return
    cy.exec(`rm -f '${testLanguage}'`)
    cy.then(() => { testLanguage = null })
}

Given('a Test language file exists with these strings changed:', (dataTable) => {
    cy.readFile(languageFile('English')).then((english) => {
        let text = english
        Object.entries(dataTable.rowsHash()).forEach(([key, value]) => {
            const line = new RegExp(`^${key} = .*$`, 'm')
            expect(text).to.match(line)
            text = text.replace(line, `${key} = "${value}"`)
        })
        testLanguage = languageFile('Test')
        cy.writeFile(testLanguage, text)
    })
})

Given('the Test language file is removed', removeTestLanguage)

afterEach(() => {
    restoreDocumentTable()
    removeTestLanguage()
})
