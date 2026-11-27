
import { LightningElement, api } from 'lwc';
import reskuVisuals from '@salesforce/resourceUrl/reskuVisuals';
import reskuLogo from '@salesforce/resourceUrl/reskuLogo';

export default class ReskuHome extends LightningElement {
    @api supportPageUrl = '/get-recovery-support';
    surveyUrl = 'https://orgfarm-7cee962a58-dev-ed.develop.my.site.com/reskuai/survey-response?recordId=a0Zaj00000Jwfe9&logicalId=ae726570-66d5-3379-eb78-f7295040d0a0';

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
