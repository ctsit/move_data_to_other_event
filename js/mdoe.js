// Wrap in immediately invoked function expression to retain global scope purity
(() => {

// The framework names the JavaScript Module Object; div.php passes the name
const module = String($('#dialog-mdoe').data('jsmo'))
    .split('.')
    .reduce((obj, key) => obj[key], window);

let dialogButton = $( '<i class="fas fa-truck" type="image" style="padding: 5px; cursor: pointer;"/>' );

// Utility function from RedCapUtil.js that is not available
function openLoader(target) {
    var overlay = $("<div></div>");
    overlay.addClass("redcapLoading");
    // insert the overlay into the target
    target.prepend(overlay);
    
    // make the overlay cover the target
    overlay.height(target.height());
    overlay.width(target.width());
    // create the loading spinner
    var spinner = $('<img src="' + module.tt("appPathImages") + 'loader.gif" />');
    var spinnerWidth = 220; // having trouble getting this dynamically
    spinner.addClass("redcapLoading");
    // insert the spinner into the overlay
    overlay.append(spinner);
    // position the spinner 30% down the overlay and in the center
    spinner.css({
        top: Math.floor(overlay.height() * 0.3),
        left: Math.floor((overlay.width() - spinnerWidth) * 0.5)
    });
    overlay.show();
}

// Will need to be called if `location.reload()` is omitted
function closeLoader(target) {
    target.children(".redcapLoading").remove();
}

$( "#dialog-mdoe" ).dialog({
          autoOpen: false,
          draggable: true,
          resizable: true,
          modal: true
          });
const eDialogButton = dialogButton.clone().addClass('mdoe-event');
const fDialogButton = dialogButton.clone().addClass('mdoe-form');

document.addEventListener('DOMContentLoaded', function() {
    var events;
    var links;

    var eventColumns = $('.evGridHdr');
    const dataRows = $('#event_grid_table tbody tr');
    var formLinks = dataRows.find('a');

    let eventTitles = {}; // event_id : title name
    eventColumns.each(function() {
        $evGridHdr = $(this).find('.evGridHdrInstance');
        eventId = $evGridHdr[0].className.split('evGridHdrInstance-')[1].split(' ', 1)[0];
        eventTitle = $(this).find('.evTitle').text();

        eventTitles[eventId] = eventTitle;
    });

    $.each(eventColumns, function(i, eventColumn) { 
            // $element.appendTo(dialogButton); does not work, only appears on last element
            eDialogButton.clone().appendTo(eventColumn);
            });

    $.each(formLinks, function(i, link) {
            try {
            const im = link.firstChild.src;
            // TODO: endsWith(array)
                if ( im.endsWith('circle_green.png') || im.endsWith('circle_yellow.png') || im.endsWith('circle_red.png') ) {
                    // $element.prependTo(link); does not work, only appears on last element
                    fDialogButton.clone().insertBefore(link);
                }
            } catch (TypeError) {
                // end of rows
            }
        });

    // actions for event movement
    $( ".mdoe-event" ).on( "click", function() {
        const colIndex = $(this).parent().index();
        let otherCols = {...eventColumns};
        delete otherCols[colIndex-1]; // remove instrument name column
        const sourceEventId = $(this).prev()[0]
            .className.split('evGridHdrInstance-')[1].split(' ', 1)[0];

        let selectedColValues = dataRows.find(`td:nth-child(${colIndex+1})`);
        let selectedFilledCells = {};
        let formNames = [];
        $.each(selectedColValues, function(cellNum) {
            try {
                const im = $(this).find('a')[0];
                if (im.firstChild.src.length !== 0) {
                    selectedFilledCells[cellNum] = im.firstChild.src;
                    if (!selectedFilledCells[cellNum].endsWith('circle_gray.png')) {
                        const params = new URLSearchParams(im.href);
                        formNames.push( params.get('page') );
                    }
                }
            } catch(e) {
                // ignore empty cells
            }
            });

        let validEventIds = [];
        $.each(otherCols, function(cellNum, col) {
            let thisColValues = dataRows.find(`td:nth-child(${$(this).index()+1})`);

            // only check forms for which the source event has entries
            for (let [rowNum, imSrc] of Object.entries(selectedFilledCells)) {
                try {
                    const targCell = $(thisColValues[rowNum]).find('a');
                    if ( !targCell[0].firstChild.src.endsWith('circle_gray.png') ) {
                            return;
                        }
                    } catch(e) {
                        return;
                    }
                }
            // TODO: store eventIds in eventColumns
            const thisEventId = $(this).find('.evGridHdrInstance')[0].className.split('evGridHdrInstance-')[1].split(' ', 1)[0];
            validEventIds.push(thisEventId);
            });

        let dialogEvent = $( "#dialog-mdoe" ).clone();
        $(dialogEvent).attr('title', module.tt('dialog_title_event'));
        $(dialogEvent).dialog({
          buttons: {
            [module.tt('button_migrate_event')]: function() {
                const targetEventId = $(this).find('select').find(':selected').val();
                const widget = $(this).closest('.ui-dialog');
                openLoader(widget);
                ajaxMoveEvent(widget, sourceEventId, targetEventId, formNames, true);
            },
            [module.tt('button_clone_event')]: function() {
                const targetEventId = $(this).find('select').find(':selected').val();
                const widget = $(this).closest('.ui-dialog');
                openLoader(widget);
                ajaxMoveEvent(widget, sourceEventId, targetEventId, formNames, false);
            }
          },
        });

        $(dialogEvent).find('#mdoe-select').empty();
        if (validEventIds.length > 0) {
            $(dialogEvent).prepend(document.createTextNode(`${module.tt('moving_data_from')} ${eventTitles[sourceEventId]}`));
            dialogDropdown = $(dialogEvent).find('#mdoe-select');
            for ( const eventId of validEventIds ) {
                $(dialogDropdown).append($('<option>').val(eventId).text(eventTitles[eventId]));
            }
        } else {
            $(dialogEvent).text(`${module.tt('no_targets_for_event')} ${eventTitles[sourceEventId]}`);
            $(dialogEvent).parent().find(".ui-dialog-buttonpane").hide();
        }

        // highlight column of source event
        // append to initial style and mark important to override tr-parity
        // https://stackoverflow.com/a/2655976/7418735
        selectedColValues.attr('style', (i,s) => { return (s || '') + 'background-color: #ff9933 !important;' });

        dialogEvent
            .on('dialogclose', function(event) {
                selectedColValues.css("background-color", "");
                $(this).dialog('destroy').remove();
            })
            .dialog( "open" );
    });

    // actions for form movement
    $( ".mdoe-form" ).on( "click", function() {
        const params = new URLSearchParams($(this).next().attr('href'));
        const thisCell = $(this).parent();

        // TODO: use this to exclude cells containing anything other than grey icons
        const rowSiblings = $(this).parent().siblings();

        // extract ids of cells containing unfilled forms
        let validEventIds = [];
        $.each(rowSiblings, function(cellNum, col) {
            try {
                const thisCell = col.firstChild;
                img = thisCell.firstChild.src;
                if (img.endsWith('circle_gray.png')) {
                    const thisEventId = thisCell.href
                                        .split('event_id=')
                                        .pop()
                                        .split('&')
                                        .shift();
                    validEventIds.push(thisEventId);
                }
            }
            catch(TypeError) {
            // skip invalid cells
            }
        });

        let dialogForm = $( "#dialog-mdoe" ).clone();
        $(dialogForm).attr('title', module.tt('dialog_title_form'));
        dialogForm.dialog({
          buttons: {
            [module.tt('button_migrate_form')]: function() {
                const targetEventId = $(this).find('select').find(':selected').val();
                const widget = $(this).closest('.ui-dialog');
                openLoader(widget);
                ajaxMoveEvent(widget, params.get('event_id'), targetEventId, [params.get('page')], true);
            },
            [module.tt('button_clone_form')]: function() {
                const targetEventId = $(this).find('select').find(':selected').val();
                const widget = $(this).closest('.ui-dialog');
                openLoader(widget);
                ajaxMoveEvent(widget, params.get('event_id'), targetEventId, [params.get('page')], false);
            }
          },
        });

        // refresh selectable options
        $(dialogForm).find('#mdoe-select').empty();
        if (validEventIds.length > 0) {
            $(dialogForm).prepend(document.createTextNode(`${module.tt('moving_data_from')} ${eventTitles[params.get('event_id')]}`));
            dialogDropdown = $(dialogForm).find('#mdoe-select');
            for ( const eventId of validEventIds ) {
                $(dialogDropdown).append($('<option>').val(eventId).text(eventTitles[eventId]));
            }
        } else {
            $(dialogForm).text(module.tt('no_targets_for_form'));
            $(dialogForm).parent().find(".ui-dialog-buttonpane").hide();
        }

        // highlight cell of source form
        thisCell.attr('style', (i,s) => { return (s || '') + 'background-color: #ff9933 !important;' });

        dialogForm
            .on('dialogclose', function(event) {
                thisCell.css("background-color", "");
                $(this).dialog('destroy').remove();
            })
            .dialog( "open" );
    });

});

function ajaxMoveEvent(dialogWidget, sourceEventId, targetEventId, formNames = null, deleteSourceData = false) {
    const searchParams = new URLSearchParams(window.location.search);

    // module.ajax() POSTs with REDCap's CSRF token; the project comes from the
    // page context on the server, not from this payload
    module.ajax('move-data', {
        sourceEventId: sourceEventId,
        targetEventId: targetEventId,
        formNames: formNames,
        recordId: searchParams.get('id'),
        deleteSourceData: deleteSourceData
    }).then(function(response) {
        if (response && response.error) {
            reportFailure(dialogWidget, response.error);
            return;
        }
        location.reload();
    }).catch(function(err) {
        reportFailure(dialogWidget, String(err));
    });
}

function reportFailure(dialogWidget, message) {
    closeLoader(dialogWidget);
    alert(module.tt('failure_prefix') + ' ' + message);
}

})()
