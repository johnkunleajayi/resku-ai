
import { LightningElement, api } from 'lwc';
import reskuVisuals from '@salesforce/resourceUrl/reskuVisuals';
import reskuLogo from '@salesforce/resourceUrl/reskuLogo';

export default class ReskuHome extends LightningElement {
    @api supportPageUrl = '/get-recovery-support';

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
