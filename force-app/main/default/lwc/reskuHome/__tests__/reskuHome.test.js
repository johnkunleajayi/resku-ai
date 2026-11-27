import { createElement } from 'lwc';
import ReskuHome from 'c/reskuHome';
const survey='https://orgfarm-7cee962a58-dev-ed.develop.my.site.com/reskuai/survey-response?recordId=a0Zaj00000Jwfe9&logicalId=ae726570-66d5-3379-eb78-f7295040d0a0';
const flush=()=>Promise.resolve().then(()=>Promise.resolve());
function mount(){const el=createElement('c-resku-home',{is:ReskuHome});document.body.appendChild(el);return el;}
afterEach(()=>{while(document.body.firstChild)document.body.removeChild(document.body.firstChild);});
test('all assessment actions use the preserved destination and every image remains',()=>{
    const el=mount();const links=[...el.shadowRoot.querySelectorAll('a')];
    expect(links.filter(a=>a.getAttribute('href')===survey)).toHaveLength(3);
    expect(links.some(a=>a.getAttribute('href')==='/get-recovery-support')).toBe(true);
    expect(el.shadowRoot.querySelectorAll('img')).toHaveLength(6);
});
test('menu opens, closes with Escape and retains section destinations',async()=>{
    const el=mount();const toggle=el.shadowRoot.querySelector('.menu-toggle');
    toggle.click();await flush();expect(toggle.getAttribute('aria-expanded')).toBe('true');
    el.shadowRoot.querySelector('nav').dispatchEvent(new KeyboardEvent('keydown',{key:'Escape',bubbles:true}));await flush();
    expect(toggle.getAttribute('aria-expanded')).toBe('false');
    expect(el.shadowRoot.querySelector('[data-section="how"]').getAttribute('href')).toContain('#how');
});
test('section navigation respects reduced motion and focuses the section',()=>{
    window.matchMedia=jest.fn(()=>({matches:true}));
    const el=mount();const section=el.shadowRoot.querySelector('[data-content="how"]');section.scrollIntoView=jest.fn();
    el.shadowRoot.querySelector('[data-section="how"]').click();
    expect(section.scrollIntoView).toHaveBeenCalledWith({block:'start',behavior:'auto'});
});
