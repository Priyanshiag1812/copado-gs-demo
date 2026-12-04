import { LightningElement, api, wire } from 'lwc';
import { getRecord, getFieldValue, notifyRecordUpdateAvailable } from 'lightning/uiRecordApi';
import { ShowToastEvent } from 'lightning/platformShowToastEvent';
import recalculate from '@salesforce/apex/AccountHealthService.recalculate';
import HEALTH_SCORE from '@salesforce/schema/Account.Health_Score__c';
import LAST_CALCULATED from '@salesforce/schema/Account.Health_Last_Calculated__c';

const FIELDS = [HEALTH_SCORE, LAST_CALCULATED];

export default class AccountHealthCard extends LightningElement {
    @api recordId;
    isLoading = false;

    @wire(getRecord, { recordId: '$recordId', fields: FIELDS })
    account;

    get score() {
        return this.account && this.account.data ? getFieldValue(this.account.data, HEALTH_SCORE) : null;
    }

    get lastCalculated() {
        return this.account && this.account.data ? getFieldValue(this.account.data, LAST_CALCULATED) : null;
    }

    get hasScore() {
        return this.score !== null && this.score !== undefined;
    }

    get scoreLabel() {
        return this.hasScore ? String(this.score) : '-';
    }

    get status() {
        if (!this.hasScore) {
            return 'Not calculated';
        }
        if (this.score >= 70) {
            return 'Healthy';
        }
        if (this.score >= 40) {
            return 'At risk';
        }
        return 'Critical';
    }

    get badgeClass() {
        if (!this.hasScore) {
            return 'slds-badge';
        }
        if (this.score >= 70) {
            return 'slds-badge slds-theme_success';
        }
        if (this.score >= 40) {
            return 'slds-badge slds-theme_warning';
        }
        return 'slds-badge slds-theme_error';
    }

    async handleRecalculate() {
        this.isLoading = true;
        try {
            await recalculate({ accountId: this.recordId });
            await notifyRecordUpdateAvailable([{ recordId: this.recordId }]);
            this.dispatchEvent(new ShowToastEvent({ title: 'Health score updated', variant: 'success' }));
        } catch (error) {
            const message = error && error.body && error.body.message ? error.body.message : 'Unknown error';
            this.dispatchEvent(new ShowToastEvent({ title: 'Could not update the health score', message, variant: 'error' }));
        } finally {
            this.isLoading = false;
        }
    }
}
