
import { LightningElement, api } from 'lwc';
import reskuVisuals from '@salesforce/resourceUrl/reskuVisuals';
import reskuLogo from '@salesforce/resourceUrl/reskuLogo';

export default class ReskuHome extends LightningElement {
    @api supportPageUrl = '/get-recovery-support';
    surveyUrl = 'https://orgfarm-7cee962a58-dev-ed.develop.my.site.com/reskuai/survey-response?recordId=a0Zaj00000Jwfe9&logicalId=ae726570-66d5-3379-eb78-f7295040d0a0';
    menuOpen = false;

    get menuLinksClass() { return this.menuOpen ? 'site-links is-open' : 'site-links'; }
    get menuLabel() { return this.menuOpen ? 'Close menu' : 'Menu'; }
    toggleMenu() { this.menuOpen = !this.menuOpen; }
    closeMenu() { this.menuOpen = false; }
    handleMenuKeydown(event) {
        if (event.key === 'Escape' && this.menuOpen) {
            this.closeMenu();
            this.template.querySelector('.menu-toggle').focus();
        }
    }
    handleSectionNavigation(event) {
        event.preventDefault();
        this.closeMenu();
        this.focusSection(this.template.querySelector(`[data-content="${event.currentTarget.dataset.section}"]`));
    }
    handleMainNavigation(event) {
        event.preventDefault();
        this.focusSection(this.template.querySelector('main'));
    }
    focusSection(section) {
        if (!section) return;
        section.scrollIntoView({block:'start',behavior:window.matchMedia('(prefers-reduced-motion: reduce)').matches?'auto':'smooth'});
        section.focus({preventScroll:true});
    }

    get logoUrl() {
        return reskuLogo;
    }

    get floodImage() {
        return `${reskuVisuals}/flood.webp`;
    }

    get fireImage() {
        return `${reskuVisuals}/fire.webp`;
    }

    get impactImage() {
        return `${reskuVisuals}/impact.webp`;
    }

    get recoveryImage() {
        return `${reskuVisuals}/recovery.webp`;
    }
}
