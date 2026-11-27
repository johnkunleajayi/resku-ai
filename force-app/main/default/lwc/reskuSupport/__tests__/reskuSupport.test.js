import { createElement } from 'lwc';
import ReskuSupport from 'c/reskuSupport';
const flush=()=>Promise.resolve().then(()=>Promise.resolve());
function mount(){const el=createElement('c-resku-support',{is:ReskuSupport});document.body.appendChild(el);return el;}
afterEach(()=>{while(document.body.firstChild)document.body.removeChild(document.body.firstChild);});
test('assessment links agree and preserve safe new-tab behavior and images',()=>{
    const el=mount();const actions=[...el.shadowRoot.querySelectorAll('a')].filter(a=>a.href.includes('survey-response'));
    expect(actions).toHaveLength(3);expect(new Set(actions.map(a=>a.href)).size).toBe(1);
    for(const action of actions){expect(action.target).toBe('_blank');expect(action.rel).toContain('noopener');}
    expect(el.shadowRoot.querySelectorAll('img')).toHaveLength(5);
    expect(el.shadowRoot.querySelector('.back-link').getAttribute('href')).toBe('/');
});
test('existing configurable assessment destination controls all actions',async()=>{
    const el=mount();el.surveyUrl='https://example.invalid/assessment';await flush();
    expect([...el.shadowRoot.querySelectorAll('a')].filter(a=>a.href==='https://example.invalid/assessment')).toHaveLength(3);
    el.surveyUrl='';await flush();expect(el.shadowRoot.querySelectorAll('a.primary,a.navcta')).toHaveLength(0);
    expect(el.shadowRoot.querySelector('.configuration-notice')).not.toBeNull();
});
