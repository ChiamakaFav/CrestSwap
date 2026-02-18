;; CrestSwap - Decentralized Exchange Protocol
;; Constant-product AMM on Stacks with Bitcoin finality

;; Constants
(define-constant crest-owner tx-sender)
(define-constant err-unauthorized (err u300))
(define-constant err-paused (err u301))
(define-constant err-insufficient-liquidity (err u302))
(define-constant err-invalid-value (err u303))
(define-constant err-slippage-exceeded (err u304))
(define-constant err-zero-amount (err u305))
(define-constant err-channel-exists (err u306))
(define-constant err-channel-not-found (err u307))
(define-constant err-insufficient-balance (err u308))

(define-constant rate-base u1000)
(define-constant protocol-fee u3) ;; 0.3% fee per swap

;; State Variables
(define-data-var channel-count uint u0)

;; Storage Maps
(define-map crest-channels
  { channel-id: uint }
  {
    gem-a: principal,
    gem-b: principal,
    flow-a: uint,
    flow-b: uint,
    crest-supply: uint
  }
)

(define-map crest-balances
  { channel-id: uint, staker: principal }
  { crest-amount: uint }
)

(define-map channel-map
  { admin: principal, gem-a: principal, gem-b: principal }
  { channel-id: uint }
)

;; Read-only Functions

(define-read-only (get-channel (channel-id uint))
  (map-get? crest-channels { channel-id: channel-id })
)

(define-read-only (get-crest-balance (channel-id uint) (staker principal))
  (default-to
    { crest-amount: u0 }
    (map-get? crest-balances { channel-id: channel-id, staker: staker })
  )
)

(define-read-only (find-channel (gem-a principal) (gem-b principal))
  (map-get? channel-map { admin: crest-owner, gem-a: gem-a, gem-b: gem-b })
)

(define-read-only (calc-output (amount-in uint) (flow-in uint) (flow-out uint))
  (let
    (
      (amount-in-with-fee (- (* amount-in (- rate-base protocol-fee)) u0))
      (numerator (* amount-in-with-fee flow-out))
      (denominator (+ (* flow-in rate-base) amount-in-with-fee))
    )
    (ok (/ numerator denominator))
  )
)

(define-read-only (simulate-swap (channel-id uint) (gem-in principal) (amount-in uint))
  (let
    (
      (channel (unwrap! (get-channel channel-id) err-channel-not-found))
      (gem-a (get gem-a channel))
      (gem-b (get gem-b channel))
      (flow-a (get flow-a channel))
      (flow-b (get flow-b channel))
    )
    (if (is-eq gem-in gem-a)
      (calc-output amount-in flow-a flow-b)
      (if (is-eq gem-in gem-b)
        (calc-output amount-in flow-b flow-a)
        err-channel-not-found
      )
    )
  )
)

;; Helper Functions

(define-private (min-of (x uint) (y uint))
  (if (< x y) x y)
)

;; Public Functions

(define-public (launch-channel (gem-a principal) (gem-b principal) (seed-a uint) (seed-b uint))
  (let
    (
      (channel-id (var-get channel-count))
      (initial-crest (sqrti (* seed-a seed-b)))
    )
    (asserts! (> seed-a u0) err-zero-amount)
    (asserts! (> seed-b u0) err-zero-amount)
    (asserts! (is-none (find-channel gem-a gem-b)) err-channel-exists)

    ;; Store channel state
    (map-set crest-channels
      { channel-id: channel-id }
      {
        gem-a: gem-a,
        gem-b: gem-b,
        flow-a: seed-a,
        flow-b: seed-b,
        crest-supply: initial-crest
      }
    )

    ;; Register channel
    (map-set channel-map
      { admin: crest-owner, gem-a: gem-a, gem-b: gem-b }
      { channel-id: channel-id }
    )

    ;; Credit initial crest tokens
    (map-set crest-balances
      { channel-id: channel-id, staker: tx-sender }
      { crest-amount: initial-crest }
    )

    ;; Advance count
    (var-set channel-count (+ channel-id u1))

    (ok channel-id)
  )
)

(define-public (stake-channel (channel-id uint) (amount-a uint) (amount-b uint) (min-crest uint))
  (let
    (
      (channel (unwrap! (get-channel channel-id) err-channel-not-found))
      (flow-a (get flow-a channel))
      (flow-b (get flow-b channel))
      (crest-supply (get crest-supply channel))
      (crest-minted (min-of
        (/ (* amount-a crest-supply) flow-a)
        (/ (* amount-b crest-supply) flow-b)
      ))
      (current-crest (get crest-amount (get-crest-balance channel-id tx-sender)))
    )
    (asserts! (> amount-a u0) err-zero-amount)
    (asserts! (> amount-b u0) err-zero-amount)
    (asserts! (>= crest-minted min-crest) err-slippage-exceeded)

    ;; Update flows
    (map-set crest-channels
      { channel-id: channel-id }
      (merge channel {
        flow-a: (+ flow-a amount-a),
        flow-b: (+ flow-b amount-b),
        crest-supply: (+ crest-supply crest-minted)
      })
    )

    ;; Update crest balance
    (map-set crest-balances
      { channel-id: channel-id, staker: tx-sender }
      { crest-amount: (+ current-crest crest-minted) }
    )

    (ok crest-minted)
  )
)

(define-public (unstake-channel (channel-id uint) (crest-burned uint) (min-a uint) (min-b uint))
  (let
    (
      (channel (unwrap! (get-channel channel-id) err-channel-not-found))
      (flow-a (get flow-a channel))
      (flow-b (get flow-b channel))
      (crest-supply (get crest-supply channel))
      (current-crest (get crest-amount (get-crest-balance channel-id tx-sender)))
      (out-a (/ (* crest-burned flow-a) crest-supply))
      (out-b (/ (* crest-burned flow-b) crest-supply))
    )
    (asserts! (> crest-burned u0) err-zero-amount)
    (asserts! (>= current-crest crest-burned) err-insufficient-balance)
    (asserts! (>= out-a min-a) err-slippage-exceeded)
    (asserts! (>= out-b min-b) err-slippage-exceeded)

    ;; Update flows
    (map-set crest-channels
      { channel-id: channel-id }
      (merge channel {
        flow-a: (- flow-a out-a),
        flow-b: (- flow-b out-b),
        crest-supply: (- crest-supply crest-burned)
      })
    )

    ;; Update crest balance
    (map-set crest-balances
      { channel-id: channel-id, staker: tx-sender }
      { crest-amount: (- current-crest crest-burned) }
    )

    (ok { out-a: out-a, out-b: out-b })
  )
)

(define-public (swap-gem-a-for-b (channel-id uint) (amount-in uint) (min-out uint))
  (let
    (
      (channel (unwrap! (get-channel channel-id) err-channel-not-found))
      (flow-a (get flow-a channel))
      (flow-b (get flow-b channel))
      (amount-out (unwrap! (calc-output amount-in flow-a flow-b) err-invalid-value))
    )
    (asserts! (> amount-in u0) err-zero-amount)
    (asserts! (>= amount-out min-out) err-slippage-exceeded)

    ;; Update flows
    (map-set crest-channels
      { channel-id: channel-id }
      (merge channel {
        flow-a: (+ flow-a amount-in),
        flow-b: (- flow-b amount-out)
      })
    )

    (ok amount-out)
  )
)

(define-public (swap-gem-b-for-a (channel-id uint) (amount-in uint) (min-out uint))
  (let
    (
      (channel (unwrap! (get-channel channel-id) err-channel-not-found))
      (flow-a (get flow-a channel))
      (flow-b (get flow-b channel))
      (amount-out (unwrap! (calc-output amount-in flow-b flow-a) err-invalid-value))
    )
    (asserts! (> amount-in u0) err-zero-amount)
    (asserts! (>= amount-out min-out) err-slippage-exceeded)

    ;; Update flows
    (map-set crest-channels
      { channel-id: channel-id }
      (merge channel {
        flow-a: (- flow-a amount-out),
        flow-b: (+ flow-b amount-in)
      })
    )

    (ok amount-out)
  )
)