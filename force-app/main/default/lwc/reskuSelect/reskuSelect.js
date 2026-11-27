import { LightningElement, api } from 'lwc';

// Keep the Salesforce desktop menu; use the platform-native picker where
// Salesforce documents mobile combobox scrolling/viewport limitations.
export default class ReskuSelect extends LightningElement {
    @api label;
    @api value = '';
    @api options = [];
    @api placeholder = 'Select an option';
    @api disabled = false;
    @api required = false;
    @api name;

    get nativeOptions() {
        return (this.options || []).map((option, index) => ({
            ...option,
            key: String(index),
            selected: String(option.value) === String(this.value ?? '')
        }));
    }
    get hasPlaceholder() {
        return !(this.options || []).some(option => String(option.value) === '');
    }
    get placeholderSelected() {
        return !(this.options || []).some(option => String(option.value) === String(this.value ?? ''));
    }
    get selectedLabel() {
        return (this.options || []).find(option => String(option.value) === String(this.value ?? ''))?.label || '';
    }
    get longSelection() {
        return this.selectedLabel.length > 48;
    }
    handleChange(event) {
        const value = event.detail?.value ?? event.target.value;
        event.stopPropagation();
        this.dispatchEvent(new CustomEvent('change', {
            detail: { value }, bubbles: true, composed: true
        }));
    }
    activeControl() {
        return this.template.querySelector(
            window.matchMedia('(max-width: 767px)').matches ? 'select' : 'lightning-combobox'
        );
    }
    @api reportValidity() { return this.activeControl()?.reportValidity() ?? true; }
    @api checkValidity() { return this.activeControl()?.checkValidity() ?? true; }
    @api setCustomValidity(message) {
        this.template.querySelectorAll('select,lightning-combobox').forEach(control => control.setCustomValidity(message));
    }
}
