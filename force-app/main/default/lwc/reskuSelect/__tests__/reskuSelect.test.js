import { createElement } from 'lwc';
import ReskuSelect from 'c/reskuSelect';

const flush = () => Promise.resolve().then(() => Promise.resolve());
function mount(options, value = '') {
    const element = createElement('c-resku-select', { is: ReskuSelect });
    element.label = 'Recovery stage'; element.options = options; element.value = value;
    document.body.appendChild(element); return element;
}
afterEach(() => { while (document.body.firstChild) document.body.removeChild(document.body.firstChild); });
test.each([2, 3, 6])('all %i options include a selectable last value on native picker', count => {
    const options = Array.from({length:count}, (_, i) => ({label:`Stage ${i}`,value:`stage-${i}`}));
    const element = mount(options);
    const select = element.shadowRoot.querySelector('select');
    expect(select.options.length).toBe(count + 1);
    expect(select.options[count].disabled).toBe(false);
    const change = jest.fn(); element.addEventListener('change', change);
    select.value = options[count - 1].value; select.dispatchEvent(new Event('change', {bubbles:true}));
    expect(change).toHaveBeenCalledTimes(1);
    expect(change.mock.calls[0][0].detail.value).toBe(options[count - 1].value);
    expect(element.shadowRoot.querySelector('lightning-combobox').dropdownAlignment).toBe('auto');
});
test('preserves empty filter values and long selected labels across option refresh', async () => {
    const label = 'Critical recovery evidence reference with a deliberately long descriptive label';
    const element = mount([{label:'All stages',value:''},{label,value:'critical'}], 'critical');
    expect(element.shadowRoot.querySelector('select').value).toBe('critical');
    expect(element.shadowRoot.querySelector('.selected-label').textContent).toContain(label);
    element.options = [{label:'All stages',value:''},{label:label+' updated',value:'critical'}]; await flush();
    expect(element.shadowRoot.querySelector('select').value).toBe('critical');
    element.value = ''; await flush();
    expect(element.shadowRoot.querySelector('select').selectedOptions[0].textContent).toBe('All stages');
});
test('preserves required validation, disabled state and accessible native label', async () => {
    window.matchMedia = jest.fn(() => ({matches:true}));
    const element = mount([{label:'First',value:'first'}]); element.required = true; await flush();
    expect(element.checkValidity()).toBe(false);
    const select = element.shadowRoot.querySelector('select');
    expect(element.shadowRoot.querySelector('label').htmlFor).toBe(select.id);
    element.value = 'first'; await flush(); expect(element.checkValidity()).toBe(true);
    element.disabled = true; await flush(); expect(select.disabled).toBe(true);
});
test('desktop change emits once with the existing detail.value contract', () => {
    const element = mount([{label:'First',value:'first'}]); const change = jest.fn();
    element.addEventListener('change',change);
    element.shadowRoot.querySelector('lightning-combobox').dispatchEvent(new CustomEvent('change',{detail:{value:'first'},bubbles:true,composed:true}));
    expect(change).toHaveBeenCalledTimes(1); expect(change.mock.calls[0][0].detail.value).toBe('first');
});
