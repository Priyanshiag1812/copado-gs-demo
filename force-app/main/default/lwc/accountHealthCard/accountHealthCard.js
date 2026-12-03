import { LightningElement, api, wire } from 'lwc';
import { getRecord, getFieldValue, notifyRecordUpdateAvailable } from 'lightning/uiRecordApi';
import { ShowToastEvent } from 'lightning/platformShowToastEvent';
import recalculate from '@salesforce/apex/AccountHealthService.recalculate';
import HEALTH_SCORE_FIELD from '@salesforce/schema/Account.Health_Score__c';
import HEALTH_LAST_CALCULATED_FIELD from '@salesforce/schema/Account.Health_Last_Calculated__c';

const FIELDS = [HEALTH_SCORE_FIELD, HEALTH_LAST_CALCULATED_FIELD];

const HEALTHY_MIN = 70;
const AT_RISK_MIN = 40;

export default class AccountHealthCard extends LightningElement {
    @api recordId;

    isLoading = false;
    loadError;

    @wire(getRecord, { recordId: '$recordId', fields: FIELDS })
    account;

    get hasData() {
        return Boolean(this.account && this.account.data);
    }

    get errorMessage() {
        const error = this.loadError || (this.account && this.account.error);
        return error ? reduceError(error) : undefined;
    }

    get score() {
        return this.hasData ? getFieldValue(this.account.data, HEALTH_SCORE_FIELD) : null;
    }

    get lastCalculated() {
        return this.hasData ? getFieldValue(this.account.data, HEALTH_LAST_CALCULATED_FIELD) : null;
    }

    get hasScore() {
        return this.score !== null && this.score !== undefined;
    }

    get displayScore() {
        return this.hasScore ? this.score : '—';
    }

    get status() {
        if (!this.hasScore) {
            return 'Not calculated';
        }
        if (this.score >= HEALTHY_MIN) {
            return 'Healthy';
        }
        if (this.score >= AT_RISK_MIN) {
            return 'At risk';
        }
        return 'Critical';
    }

    get statusClass() {
        const base = 'slds-badge';
        switch (this.status) {
            case 'Healthy':
                return `${base} slds-theme_success`;
            case 'At risk':
                return `${base} slds-theme_warning`;
            case 'Critical':
                return `${base} slds-theme_error`;
            default:
                return base;
        }
    }

    async handleRecalculate() {
        this.isLoading = true;
        this.loadError = undefined;
        try {
            await recalculate({ accountId: this.recordId });
            await notifyRecordUpdateAvailable([{ recordId: this.recordId }]);
            this.dispatchEvent(
                new ShowToastEvent({
                    title: 'Health score recalculated',
                    variant: 'success'
                })
            );
        } catch (error) {
            this.loadError = error;
            this.dispatchEvent(
                new ShowToastEvent({
                    title: 'Could not recalculate the health score',
                    message: reduceError(error),
                    variant: 'error'
                })
            );
        } finally {
            this.isLoading = false;
        }
    }
}

function reduceError(error) {
    if (!error) {
        return '';
    }
    if (Array.isArray(error.body)) {
        return error.body.map((e) => e.message).join(', ');
    }
    if (error.body && typeof error.body.message === 'string') {
        return error.body.message;
    }
    if (typeof error.message === 'string') {
        return error.message;
    }
    return 'Unknown error';
}
