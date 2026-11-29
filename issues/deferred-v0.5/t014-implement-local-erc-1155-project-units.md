# T014 · Implement local ERC-1155 project units

**Release group** P0  
**Depends on** T002  
**Requirement** FR-06

## Owned paths

- `chain/foundry.toml`
- `chain/src/ProjectUnits.sol`
- `chain/test/ProjectUnits.t.sol`
- `chain/lib/openzeppelin-contracts`

## Implementation

Use Solidity 0.8.30, Cancun, Foundry 1.9.0 and OpenZeppelin 5.4.0. ProjectUnits methods createProject(uint256 id,uint256 cap), mintPosition(bytes32 eventId,uint256 id,address holder,uint256 units), anchorDistribution(bytes32 eventId,uint256 id,bytes32 digest), approveMaturity(uint256 id), redeem(bytes32 eventId,uint256 id,address holder,uint256 units). Operator only; consume each eventId once on success. Cap cumulative issuance, block non-mint/non-burn _update operations, require maturity for redemption; approved Rails signer enforces payment precondition. Standard transfer events still describe mint and burn. No public RPC.

## Commands and acceptance

Run the following in the assigned worktree. Service tests run with the isolated test database. Run the targeted failing case first, then the full Rails suite where a Rails change is made.

```sh
cd chain
forge install OpenZeppelin/openzeppelin-contracts@v5.4.0
forge test
```

- [ ] Verify max issuance 100000; mint 60000 + 40000; replay and unauthorized transfer revert; pre-maturity redeem reverts
- [ ] Repeat the same operation where applicable and verify no duplicated effect. Test malformed input and a failed dependency using a fixture.
- [ ] Hand over the commit, commands/results, contract or migration changes, and remaining limitations to the coordinator.

## Constitution in force

Use UTC, Wh, cents, basis points and explicit rounding. Keep each ledger separate and transactionally consistent. Preserve audit history and deterministic replay. Test with synthetic data, isolated databases and credential-free defaults. Persist simulated behavior and disclose its origin. Use only documented provider operations under the relevant gate. Keep the change within the owned paths. Coordinate shared routes, locks, seeds and lockfiles before modifying them.

# Funding, investment and settlement

## Funding

Project states `open → funded → operating → maturing → closed` or `open → expired`. Commit only before deadline, under project lock, with positive EUR cents and sum of pending and confirmed <= target. Confirmation books debit simulated escrow cash, credit contribution liability. A definitively failed payment frees headroom. Funding requires exact target in confirmed funds. Under lock, approved commissioning releases funds by debit contribution liability and credit escrow cash (disbursement), with units issued by separate durable chain operations. Expiry cancels pending commitments; any late confirmed cash is immediately refunded through a compensating ledger entry, linked to the provider transaction. Refund cannot exceed amounts confirmed. Campaigns are funded separately per project. On-chain unit count is one integer unit per contributed cent so fractional subscriptions represent exact project shares.

## Energy and distribution

For ERT delivery recognize prepaid principal under v0.5 §8. For an irreversible disposal of q Wh from a lot with W issued Wh and V cents, where X = previously used plus confirmed refunded Wh, value it as floor(V × (X+q)/W) − floor(V × X/W). A pending refund freezes that lot before the remaining free Wh can be reserved and is not a completed disposal. Post delivery revenue as prepaid liability debit and energy sales revenue credit in the same tick. Settlement never charges a second energy principal. Acquisition cost is the half-up cent result of total charger intake Wh × input cents/kWh ÷ 1,000 per close window.

Net = revenue − purchased energy − operating costs − fees − reserve funding. If net <= 0, pay zero and retain shortfall. Investor pool = floor(max(0, net) × investor share bp / 10000). Allocate floor(pool × holder units / total units), then award leftover cents in descending remainder order, stable holder ID ascending for ties. Snapshot eligible confirmed ownership before close and persist it with the period. Backdated transfer cannot change a closed statement. Reject a positive investor pool when no active confirmed ownership exists. For charge costs, store acquisition tariff in the immutable scenario and sum tick intake × acquisition tariff over the close window. Report shortfalls in the period trace. Post debit distribution expense and credit payable per holder, then debit payable and credit simulated cash only after matched settlement. Money journal entries sum to zero with debit positive, credit negative; each journal includes >=2 nonzero entries for one project and one currency. Persist eligible cost and reserve entries separately. Reserve allocation is shown distinctly from operating expenses. Refund, reconciliation and payout events carry a unique key and immutable amount.

The v4.1 model gives 20,000,000 cents gross, 6,000,000 cents costs/reserves, 70% investor share, investor pool 9,800,000 cents. A 0.1% holder receives 9,800 cents. This illustrates the formula and is not a promised return. Golden operational demo uses 180,000 Wh delivered from a 200,000 Wh prepaid lot at 3,600 cents principal and 200,000 Wh input at 5 cents/kWh, 400 cents opex and 200 cents reserves. Gross 3,240 cents, acquisition 1,000, distributable 1,640, investor pool 1,148, two holders at 60/40 receive 689/459 cents. Paid lot liability remaining is 360 cents.

## Chain and maturity

Allowlist local RPC host and chain ID 31337. Local operator creates project ID and capped issue supply. Mint only after release; chain consumes opaque bytes32 event IDs per transition, and DB reconciliation requires successful receipt, correct chain and contract, expected event and balance. Record distribution digest of canonical project/period, holder and cents ledger snapshot with no PII; ledger persists EUR. Disable ordinary transfers in core; allow mint and burn. At maturity settle outstanding payouts and final proceeds under the agreed waterfall, then approve burn for each position. Failed/unknown payout prevents burn. Reconcile supply after burn, then close the project under lock. No automatic rollover into replacement assets.

