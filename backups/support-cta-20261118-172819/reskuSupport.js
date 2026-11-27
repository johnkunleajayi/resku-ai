
import { LightningElement, api } from 'lwc';
import reskuLogo from '@salesforce/resourceUrl/reskuLogo';
import reskuSupportVisuals from '@salesforce/resourceUrl/reskuSupportVisuals';

export default class ReskuSupport extends LightningElement {
    @api surveyUrl = '';

    get logoUrl() {
        return reskuLogo;
    }

    get hasSurveyUrl() {
        return Boolean(this.surveyUrl && this.surveyUrl.trim());
    }

    get floodImage() {
        return `${reskuSupportVisuals}/support-hero.webp`;
    }

    get impactImage() {
        return `${reskuSupportVisuals}/support-story.webp`;
    }

    get recoveryImage() {
        return `${reskuSupportVisuals}/support-assessment.webp`;
    }
}
