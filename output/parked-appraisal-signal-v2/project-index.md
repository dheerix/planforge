# Leads // Parked appraisal signal clarity - Planning Index

**Plan ID:** `parked-appraisal-signal-clarity`  
**Plan version:** `2`  
**Status:** Frozen  
**Linear project:** [Leads // Parked appraisal signal clarity](https://linear.app/openlane/project/leads-parked-appraisal-signal-clarity-01b0ecc97afa/overview)

| Feature | Status | Frontend | Backend | Repositories | Estimate | Frozen document | Parent issue |
| --- | --- | --- | --- | --- | ---: | --- | --- |
| Parked appraisal signal clarity | frozen | yes | yes | tf-account-vars, tf-pulsar, leads-service, seller-service, seller-ui | 11 pts | Frozen feature - Parked appraisal signal | DOS-436 |

## Objective

Make appraisal vehicles immediately identifiable and filterable in Parked using a durable seller-side signal.

## Canonical contract

- Request: `inventoryFilter=NotInStock` or `inventoryFilter=Appraisal`; omit the parameter for `All`.
- Response: `AppraisalId` and `InStock`.
- Appraisal presentation: `AppraisalId != null`.
- Ordinary out-of-stock presentation: `InStock == false && AppraisalId == null`.

## Repository projections

- [Central execution plan](generated/execution-plan.yaml)
- [tf-account-vars projection](generated/repositories/tf-account-vars/execution-plan.yaml)
- [tf-pulsar projection](generated/repositories/tf-pulsar/execution-plan.yaml)
- [leads-service projection](generated/repositories/leads-service/execution-plan.yaml)
- [seller-service projection](generated/repositories/seller-service/execution-plan.yaml)
- [seller-ui projection](generated/repositories/seller-ui/execution-plan.yaml)

## Release order

tf-account-vars -> tf-pulsar -> leads-service -> seller-service -> seller-ui -> DOS-438 end-to-end verification.

## Tech lead watch items

- Confirm the existing `parkedStatus` UI serialization is corrected to `inventoryFilter`.
- Keep `AppraisalId` as the only canonical response signal.
- Keep historical backfill out of Plan v2; create a follow-up only if legacy appraisal records must be classified.
- Reconcile Linear `DOS-439` status with the active seller-ui branch and its eventual PR.

## Linear traceability

- Parent: [DOS-436](https://linear.app/openlane/issue/DOS-436/parked-appraisal-status-signal)
- Verification: [DOS-438](https://linear.app/openlane/issue/DOS-438/parked-appraisal-signal-end-to-end-verification-and-release-readiness)
- Seller UI: [DOS-439](https://linear.app/openlane/issue/DOS-439/seller-ui-consume-parked-inventory-classification)
- Leads producer: [DOS-454](https://linear.app/openlane/issue/DOS-454/leads-service-publish-self-inspect-inspectionidappraisalid-linkage)
- Seller projection: [DOS-455](https://linear.app/openlane/issue/DOS-455/seller-service-persist-and-expose-appraisal-classification-via)
- Release: [DOS-470](https://linear.app/openlane/issue/DOS-470/release-checklist-appraisal-signal-rollout)
