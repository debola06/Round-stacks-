;; ============================================================
;; Roundstacks - On-chain Savings Circle (Ajo / ROSCA)
;; A trustless rotating savings and credit association
;; built on Stacks, secured by Bitcoin.
;; ============================================================

;; ----------------------
;; Constants
;; ----------------------
(define-constant CONTRACT-OWNER tx-sender)
(define-constant MAX-CIRCLE-SIZE u20)
(define-constant MIN-CIRCLE-SIZE u2)

;; Error codes
(define-constant ERR-NOT-AUTHORIZED        (err u100))
(define-constant ERR-CIRCLE-NOT-FOUND      (err u101))
(define-constant ERR-ALREADY-MEMBER        (err u102))
(define-constant ERR-CIRCLE-FULL           (err u103))
(define-constant ERR-INVALID-AMOUNT        (err u104))
(define-constant ERR-CIRCLE-ACTIVE         (err u105))
(define-constant ERR-CIRCLE-NOT-ACTIVE     (err u106))
(define-constant ERR-ALREADY-CONTRIBUTED   (err u107))
(define-constant ERR-NOT-MEMBER            (err u108))
(define-constant ERR-CIRCLE-NOT-READY      (err u109))
(define-constant ERR-PAYOUT-ALREADY-DONE   (err u110))
(define-constant ERR-NOT-ALL-CONTRIBUTED   (err u111))
(define-constant ERR-CIRCLE-COMPLETE       (err u112))

;; ----------------------
;; Data Variables
;; ----------------------
(define-data-var circle-nonce uint u0)

;; ----------------------
;; Data Maps
;; ----------------------

;; Core circle data
(define-map circles
  { circle-id: uint }
  {
    admin: principal,
    name: (string-ascii 64),
    contribution-amount: uint,  ;; in microSTX
    max-members: uint,
    current-members: uint,
    current-round: uint,
    total-rounds: uint,         ;; equals max-members
    is-active: bool,
    is-complete: bool,
    created-at: uint,           ;; block height
  }
)

;; Member registry per circle
(define-map circle-members
  { circle-id: uint, member: principal }
  {
    position: uint,         ;; determines payout order (0-indexed)
    has-received: bool,
    joined-at: uint,
  }
)

;; Lookup member by their position in a circle
(define-map circle-member-at-position
  { circle-id: uint, position: uint }
  { member: principal }
)

;; Per-round state
(define-map round-info
  { circle-id: uint, round: uint }
  {
    recipient: principal,
    total-contributed: uint,
    contribution-count: uint,
    payout-done: bool,
  }
)

;; Individual contribution records
(define-map round-contributions
  { circle-id: uint, round: uint, member: principal }
  {
    contributed: bool,
    amount: uint,
    block-height: uint,
  }
)

;; ============================================================
;; Read-only Functions
;; ============================================================

(define-read-only (get-circle (circle-id uint))
  (map-get? circles { circle-id: circle-id })
)

(define-read-only (get-member (circle-id uint) (member principal))
  (map-get? circle-members { circle-id: circle-id, member: member })
)

(define-read-only (get-round-info (circle-id uint) (round uint))
  (map-get? round-info { circle-id: circle-id, round: round })
)

(define-read-only (get-contribution (circle-id uint) (round uint) (member principal))
  (map-get? round-contributions { circle-id: circle-id, round: round, member: member })
)

(define-read-only (get-member-at-position (circle-id uint) (position uint))
  (map-get? circle-member-at-position { circle-id: circle-id, position: position })
)

(define-read-only (is-member (circle-id uint) (member principal))
  (is-some (map-get? circle-members { circle-id: circle-id, member: member }))
)

(define-read-only (get-total-circles)
  (var-get circle-nonce)
)

;; Returns the expected pot size for a given circle
(define-read-only (get-pot-size (circle-id uint))
  (match (get-circle circle-id)
    circle (ok (* (get contribution-amount circle) (get max-members circle)))
    ERR-CIRCLE-NOT-FOUND
  )
)

;; ============================================================
;; Public Functions
;; ============================================================

;; ------------------------------------------------------------
;; 1. Create a new savings circle
;; ------------------------------------------------------------
(define-public (create-circle
    (name (string-ascii 64))
    (contribution-amount uint)
    (max-members uint)
  )
  (let
    (
      (circle-id (+ (var-get circle-nonce) u1))
    )
    (asserts! (> contribution-amount u0) ERR-INVALID-AMOUNT)
    (asserts! (>= max-members MIN-CIRCLE-SIZE) ERR-INVALID-AMOUNT)
    (asserts! (<= max-members MAX-CIRCLE-SIZE) ERR-INVALID-AMOUNT)

    (var-set circle-nonce circle-id)

    (map-set circles
      { circle-id: circle-id }
      {
        admin: tx-sender,
        name: name,
        contribution-amount: contribution-amount,
        max-members: max-members,
        current-members: u0,
        current-round: u0,
        total-rounds: max-members,
        is-active: false,
        is-complete: false,
        created-at: block-height,
      }
    )
    (ok circle-id)
  )
)

;; ------------------------------------------------------------
;; 2. Join a savings circle
;; ------------------------------------------------------------
(define-public (join-circle (circle-id uint))
  (let
    (
      (circle (unwrap! (get-circle circle-id) ERR-CIRCLE-NOT-FOUND))
      (new-position (get current-members circle))
    )
    (asserts! (not (get is-active circle)) ERR-CIRCLE-ACTIVE)
    (asserts! (not (get is-complete circle)) ERR-CIRCLE-COMPLETE)
    (asserts! (not (is-member circle-id tx-sender)) ERR-ALREADY-MEMBER)
    (asserts! (< (get current-members circle) (get max-members circle)) ERR-CIRCLE-FULL)

    (map-set circle-members
      { circle-id: circle-id, member: tx-sender }
      {
        position: new-position,
        has-received: false,
        joined-at: block-height,
      }
    )

    (map-set circle-member-at-position
      { circle-id: circle-id, position: new-position }
      { member: tx-sender }
    )

    (map-set circles
      { circle-id: circle-id }
      (merge circle { current-members: (+ new-position u1) })
    )

    (ok new-position)
  )
)

;; ------------------------------------------------------------
;; 3. Start the circle (admin only)
;; ------------------------------------------------------------
(define-public (start-circle (circle-id uint))
  (let
    (
      (circle (unwrap! (get-circle circle-id) ERR-CIRCLE-NOT-FOUND))
      (first-recipient-data (unwrap! (get-member-at-position circle-id u0) ERR-CIRCLE-NOT-READY))
    )
    (asserts! (is-eq tx-sender (get admin circle)) ERR-NOT-AUTHORIZED)
    (asserts! (not (get is-active circle)) ERR-CIRCLE-ACTIVE)
    (asserts! (not (get is-complete circle)) ERR-CIRCLE-COMPLETE)
    (asserts!
      (is-eq (get current-members circle) (get max-members circle))
      ERR-CIRCLE-NOT-READY
    )

    (map-set round-info
      { circle-id: circle-id, round: u1 }
      {
        recipient: (get member first-recipient-data),
        total-contributed: u0,
        contribution-count: u0,
        payout-done: false,
      }
    )

    (map-set circles
      { circle-id: circle-id }
      (merge circle { is-active: true, current-round: u1 })
    )

    (ok true)
  )
)

;; ------------------------------------------------------------
;; 4. Contribute to the current round
;; ------------------------------------------------------------
(define-public (contribute (circle-id uint))
  (let
    (
      (circle (unwrap! (get-circle circle-id) ERR-CIRCLE-NOT-FOUND))
      (current-round (get current-round circle))
      (amount (get contribution-amount circle))
      (round (unwrap! (get-round-info circle-id current-round) ERR-CIRCLE-NOT-ACTIVE))
    )
    (asserts! (get is-active circle) ERR-CIRCLE-NOT-ACTIVE)
    (asserts! (is-member circle-id tx-sender) ERR-NOT-MEMBER)
    (asserts!
      (is-none (get-contribution circle-id current-round tx-sender))
      ERR-ALREADY-CONTRIBUTED
    )
    (asserts! (not (get payout-done round)) ERR-PAYOUT-ALREADY-DONE)

    (try! (stx-transfer? amount tx-sender (as-contract tx-sender)))

    (map-set round-contributions
      { circle-id: circle-id, round: current-round, member: tx-sender }
      {
        contributed: true,
        amount: amount,
        block-height: block-height,
      }
    )

    (map-set round-info
      { circle-id: circle-id, round: current-round }
      (merge round
        {
          total-contributed: (+ (get total-contributed round) amount),
          contribution-count: (+ (get contribution-count round) u1),
        }
      )
    )

    (ok true)
  )
)

;; ------------------------------------------------------------
;; 5. Distribute the pot to the round's recipient
;; ------------------------------------------------------------
(define-public (distribute-pot (circle-id uint))
  (let
    (
      (circle (unwrap! (get-circle circle-id) ERR-CIRCLE-NOT-FOUND))
      (current-round (get current-round circle))
      (round (unwrap! (get-round-info circle-id current-round) ERR-CIRCLE-NOT-ACTIVE))
      (recipient (get recipient round))
    )
    (asserts! (get is-active circle) ERR-CIRCLE-NOT-ACTIVE)
    (asserts!
      (or (is-eq tx-sender (get admin circle)) (is-eq tx-sender recipient))
      ERR-NOT-AUTHORIZED
    )
    (asserts!
      (is-eq (get contribution-count round) (get current-members circle))
      ERR-NOT-ALL-CONTRIBUTED
    )
    (asserts! (not (get payout-done round)) ERR-PAYOUT-ALREADY-DONE)

    (try! (as-contract (stx-transfer? (get total-contributed round) tx-sender recipient)))

    (map-set round-info
      { circle-id: circle-id, round: current-round }
      (merge round { payout-done: true })
    )

    (match (get-member circle-id recipient)
      member-data
      (map-set circle-members
        { circle-id: circle-id, member: recipient }
        (merge member-data { has-received: true })
      )
      false
    )

    (if (< current-round (get total-rounds circle))
      (let
        (
          (next-round (+ current-round u1))
          (next-recipient-data
            (unwrap! (get-member-at-position circle-id (- next-round u1)) ERR-CIRCLE-NOT-READY)
          )
        )
        (map-set round-info
          { circle-id: circle-id, round: next-round }
          {
            recipient: (get member next-recipient-data),
            total-contributed: u0,
            contribution-count: u0,
            payout-done: false,
          }
        )
        (map-set circles
          { circle-id: circle-id }
          (merge circle { current-round: next-round })
        )
        (ok true)
      )
      (begin
        (map-set circles
          { circle-id: circle-id }
          (merge circle { is-active: false, is-complete: true })
        )
        (ok true)
      )
    )
  )
)