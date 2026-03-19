Roundstacks

> **Trustless rotating savings circles (Ajo / Esusu / ROSCA) on Bitcoin via Stacks.**

Roundstacks brings the age-old community savings tradition to the blockchain — making it transparent, permissionless, and secured by Bitcoin. No more trusting a coordinator with the group's money. The smart contract holds it, the rules are on-chain, and the payout is automatic.

---

### How It Works

A savings circle is a group of people who each contribute a fixed amount every round. One member receives the entire pot each round. The circle rotates until every member has received the pot exactly once.

**Example:** 5 friends each contribute 10 STX per round. Every round, one person walks away with 50 STX. After 5 rounds, everyone has received the pot once.
```
Round 1: [Alice ✓] [Bob ✓] [Carol ✓] [Dave ✓] [Eve ✓] → Alice gets 50 STX
Round 2: [Alice ✓] [Bob ✓] [Carol ✓] [Dave ✓] [Eve ✓] → Bob gets 50 STX
...and so on until all 5 rounds are complete.

Features

 Trustless — STX is held by the contract, not a person
 Transparent — every contribution and payout is verifiable on-chain
 Permissionless — anyone can create or join a circle
 Bitcoin-secured — built on Stacks, settled on Bitcoin
 Fair ordering — payout order determined by join sequence
 Auto-advance — contract automatically opens the next round after each payout
 Flexible size — circles of 2 to 20 members


Contract Functions
Write Functions
FunctionWho Can CallDescriptioncreate-circleAnyoneCreates a new savings circlejoin-circleAnyoneJoins an existing circle (before it starts)start-circleAdmin onlyStarts the circle once all slots are filledcontributeMembers onlyPays your contribution for the current rounddistribute-potAdmin or RecipientSends the pot to the round's recipient
Read Functions
FunctionDescriptionget-circleReturns full circle dataget-memberReturns a member's position and statusget-round-infoReturns recipient, contributions, and payout status for a roundget-contributionChecks if a member has contributed in a given roundget-pot-sizeReturns the total pot value for a circleis-memberBoolean check if an address is a memberget-total-circlesTotal number of circles created

Getting Started
Prerequisites: Clarinet and Deno
bashgit clone https://github.com/debola06/Round-stacks-.git
cd roundstacks
clarinet check   # verify syntax
clarinet test    # run all tests
Try it in the Clarinet console:
bashclarinet console
clarity;; Create a circle (3 members, 10 STX each)
(contract-call? .roundstacks create-circle "My Ajo" u10000000 u3)
;; => (ok u1)

(contract-call? .roundstacks join-circle u1)
(contract-call? .roundstacks get-pot-size u1)

Error Reference
CodeMeaningu100Not authorizedu101Circle not foundu102Already a memberu103Circle is fullu104Invalid amount or sizeu105Circle already activeu106Circle not activeu107Already contributed this roundu108Not a memberu109Circle not full yetu110Round already paid outu111Not all members contributedu112Circle already complete

Roadmap

 Frontend dApp (Next.js + Stacks.js)
 sBTC support for Bitcoin-native contributions
 Configurable payout order (random draw vs. join order)
 Penalty mechanism for late contributions
 Multi-token support (xBTC, USDA)