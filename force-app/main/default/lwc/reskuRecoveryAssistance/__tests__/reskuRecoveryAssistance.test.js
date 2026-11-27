import { createElement } from 'lwc';
import ReskuRecoveryAssistance from 'c/reskuRecoveryAssistance';
import getBusinesses from '@salesforce/apex/ReskuRecoveryManagementService.getBusinesses';
import getEntries from '@salesforce/apex/ReskuRecoveryProgressService.getEntries';
import recordProgress from '@salesforce/apex/ReskuRecoveryProgressService.recordProgress';
import { refreshApex } from '@salesforce/apex';
jest.mock('@salesforce/apex/ReskuRecoveryManagementService.getBusinesses',()=>({default:require('@salesforce/wire-service-jest-util').createApexTestWireAdapter(jest.fn())}),{virtual:true});
jest.mock('@salesforce/apex/ReskuRecoveryProgressService.getEntries',()=>({default:require('@salesforce/wire-service-jest-util').createApexTestWireAdapter(jest.fn())}),{virtual:true});
jest.mock('@salesforce/apex/ReskuRecoveryProgressService.recordProgress',()=>({default:jest.fn()}),{virtual:true});
jest.mock('@salesforce/apex',()=>({refreshApex:jest.fn().mockResolvedValue()}),{virtual:true});
const businesses=[{businessId:'A',businessName:'Business A',recoveryStatus:'Not Started'},{businessId:'B',businessName:'Business B',recoveryStatus:'Not Started'}];
const flush=()=>Promise.resolve().then(()=>Promise.resolve());
function field(element,name,value) { element.shadowRoot.querySelector(`[data-field="${name}"]`).dispatchEvent(new CustomEvent('change',{detail:{value}})); }
async function mount() {
    const element=createElement('c-resku-recovery-assistance',{is:ReskuRecoveryAssistance}); document.body.appendChild(element);
    getBusinesses.emit(businesses); getEntries.emit([{id:'saved',businessId:'A',notes:'Previously saved entry',stage:'Not Started'}]); await flush(); return element;
}
afterEach(()=>{while(document.body.firstChild)document.body.removeChild(document.body.firstChild);jest.clearAllMocks();});
test('changing businesses clears all draft fields and preserves saved history',async()=>{
    const element=await mount();
    for(const [name,value] of Object.entries({notes:'Business A recovery activity notes',evidence:'REF-A',assistanceType:'Equipment',assistanceValue:500,outstandingNeeds:'Stock'})) field(element,name,value);
    const selector=element.shadowRoot.querySelector('c-resku-select');
    selector.dispatchEvent(new CustomEvent('change',{detail:{value:'B'}})); await flush();
    for(const name of ['notes','evidence','assistanceType','outstandingNeeds']) expect(element.shadowRoot.querySelector(`[data-field="${name}"]`).value).toBe('');
    expect(element.shadowRoot.querySelector('[data-field="assistanceValue"]').value).toBeNull();
    expect(selector.value).toBe('B'); expect(recordProgress).not.toHaveBeenCalled();
    selector.dispatchEvent(new CustomEvent('change',{detail:{value:'A'}})); await flush();
    expect(element.shadowRoot.textContent).toContain('Previously saved entry');
});
test('same-business selection and label refresh retain its draft',async()=>{
    const element=await mount();field(element,'notes','Draft belonging to business A');
    element.shadowRoot.querySelector('c-resku-select').dispatchEvent(new CustomEvent('change',{detail:{value:'A'}}));
    refreshApex.mockImplementationOnce(async()=>getBusinesses.emit(businesses.map(b=>({...b,recoveryStatus:'Assessment Stage'}))));
    const result=await element.refreshBusinesses();await flush();
    expect(result[0].recoveryStatus).toBe('Assessment Stage');
    expect(element.shadowRoot.querySelector('[data-field="notes"]').value).toBe('Draft belonging to business A');
});
test('selection locks during save and the original business ID remains authoritative',async()=>{
    const element=await mount();field(element,'notes','Documented recovery activities for business A');field(element,'evidence','REF-A');
    let complete;recordProgress.mockImplementationOnce(()=>new Promise(resolve=>{complete=resolve;}));
    element.shadowRoot.querySelector('lightning-button').click();await flush();
    const selector=element.shadowRoot.querySelector('c-resku-select');expect(selector.disabled).toBe(true);
    selector.dispatchEvent(new CustomEvent('change',{detail:{value:'B'}}));await flush();
    expect(selector.value).toBe('A');expect(recordProgress).toHaveBeenCalledWith(expect.objectContaining({businessId:'A',evidence:'REF-A'}));
    complete();await flush();
});
