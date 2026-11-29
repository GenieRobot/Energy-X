# T029 · Verify authorized Jinius remittance

**Release group** Documentation and credential gate  
**Depends on** T020, T028  
**Requirement** FR-09

## Owned paths

- `app/services/energy_x/providers/jinius.rb`
- `docs/validation/jinius-sandbox.md`
- `test/services/jinius_contract_test.rb`

## Implementation

After T028, coordinator adds an exact Stage B contract and splits off transport implementation if needed. Use verified auth, paths and payloads and add redacted request/response fixtures before authenticated calls. With test entity and mock payment settings, reconcile one documented batch. Unknown outcome never duplicates submission.

## Commands and acceptance

Run the following in the assigned worktree. Service tests run with the isolated test database. Run the targeted failing case first, then the full Rails suite where a Rails change is made.

```sh
bin/rails test test/services/jinius_contract_test.rb
```

- [ ] Verify two test invoices create one matched batch using documented schema; retain failure/timeout evidence; gate stays pending without access
- [ ] Repeat the same operation where applicable and verify no duplicated effect. Test malformed input and a failed dependency using a fixture.
- [ ] Hand over the commit, commands/results, contract or migration changes, and remaining limitations to the coordinator.

## Constitution in force

Use UTC, Wh, cents, basis points and explicit rounding. Keep each ledger separate and transactionally consistent. Preserve audit history and deterministic replay. Test with synthetic data, isolated databases and credential-free defaults. Persist simulated behavior and disclose its origin. Use only documented provider operations under the relevant gate. Keep the change within the owned paths. Coordinate shared routes, locks, seeds and lockfiles before modifying them.

# Jinius remittance and optional JCC

## Jinius

Organizer listings name integration registration, client credentials, Postman, mock payment settings, remittance functional description and technical guide. Of six, five are unavailable. The dated remittance PDF was previously summarized in the source index and its direct link returned 404 on this review. The support site confirms corporate onboarding and business remittance capabilities. The evidence does not establish HTTP routes, API authentication, wire formats, status mappings or securities eligibility. [Jinius support](https://business.jinius.com.cy/support/) · [Organizer remittance reference](https://bochackathon.com/wp-content/uploads/2024/10/Jinius-Remittance-Management-Feature-Info.pdf)

Energy X simulated batch DTO (internal only):

```json
{"event_key":"demo-invoice-batch","invoice_ids":["demo-a","demo-b"],"expected_count":2,"expected_cents":355,"currency":"EUR"}
```

Claim invoices atomically, validate count and sum, submit, approve/reject in a separate operation and reconcile amount/reference before marking as settled. Rejected or definitively failed batches release claims transactionally and retain items for audit (active claims use invoices.active_remittance_id). Never pretend to have called Jinius. T028 obtains current authorized guide, and T029 runs live validation only after implementation contract review and credentials.

## JCC · P1 hosted checkout

Provider test REST base `https://gateway-test.jcc.com.cy/payment/rest/`. Use form POST `register.do` with merchant credential fields, orderNumber, minor-unit amount, returnUrl and currency `978`, redirect to provider formUrl. POST `getOrderStatusExtended.do` with merchant credentials and orderId. Settled requires captured orderStatus 2 and matching merchant order, amount and currency. Status 1 requires capture and is not settled. Error code 0 or callback alone is insufficient. Optional refund is a separately reviewed flow using documented `refund.do`, outside the simple collection demo. Never accept card fields locally. Verify merchant-specific configuration before enabling. [REST reference](https://gateway.jcc.com.cy/developer/en/integration/api/rest.html) · [Redirect integration](https://gateway.jcc.com.cy/developer/en/integration/structure/redirect-integration.html)

