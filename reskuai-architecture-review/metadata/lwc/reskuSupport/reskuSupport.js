
import { LightningElement, api } from 'lwc';
import reskuLogo from '@salesforce/resourceUrl/reskuLogo';
import reskuSupportVisuals from '@salesforce/resourceUrl/reskuSupportVisuals';

export default class ReskuSupport extends LightningElement {
    @api surveyUrl = 'https://orgfarm-7cee962a58-dev-ed.develop.my.site.com/reskuai/survey-response?recordId=a0Zaj00000Jwfe9&logicalId=ae726570-66d5-3379-eb78-f7295040d0a0';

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
