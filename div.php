<?php /** @var \MDOE\ExternalModule\ExternalModule $this */ ?>
<div id="dialog-mdoe" title="" data-jsmo="<?= $this->escape($this->getJavascriptModuleObjectName()) ?>">
    <p><?= $this->escape($this->tt('dialog_prompt')) ?></p>
    <div>
        <select id="mdoe-select">
            <option value=""><?= $this->escape($this->tt('dialog_select_placeholder')) ?></option>
        </select>
    </div>
</div>
