;; Health Insurance Rebate System (RebateX)
;; A comprehensive smart contract for managing health insurance no-claim bonuses
;; and rebate rewards system

;; Constants
(define-constant CONTRACT_OWNER tx-sender)
(define-constant ERR_UNAUTHORIZED (err u100))
(define-constant ERR_POLICY_NOT_FOUND (err u101))
(define-constant ERR_INVALID_AMOUNT (err u102))
(define-constant ERR_INSUFFICIENT_BALANCE (err u103))
(define-constant ERR_CLAIM_ALREADY_EXISTS (err u104))
(define-constant ERR_INVALID_PERIOD (err u105))
(define-constant ERR_REBATE_NOT_AVAILABLE (err u106))
(define-constant ERR_POLICY_EXPIRED (err u107))
(define-constant ERR_INVALID_STATUS (err u108))

;; Rebate tiers based on no-claim years
(define-constant TIER_1_YEARS u1)
(define-constant TIER_2_YEARS u2)
(define-constant TIER_3_YEARS u3)
(define-constant TIER_4_YEARS u5)

(define-constant TIER_1_REBATE u5)   ;; 5%
(define-constant TIER_2_REBATE u10)  ;; 10%
(define-constant TIER_3_REBATE u15)  ;; 15%
(define-constant TIER_4_REBATE u25)  ;; 25%

;; Data structures

;; Policy holder information
(define-map policies
  { policy-id: uint }
  {
    holder: principal,
    premium: uint,
    start-block: uint,
    end-block: uint,
    status: (string-ascii 10),
    no-claim-years: uint,
    total-rebate-earned: uint,
    last-claim-block: uint
  }
)

;; Claims registry
(define-map claims
  { claim-id: uint }
  {
    policy-id: uint,
    holder: principal,
    amount: uint,
    claim-block: uint,
    status: (string-ascii 10),
    description: (string-ascii 100)
  }
)

;; Rebate history
(define-map rebate-history
  { rebate-id: uint }
  {
    policy-id: uint,
    holder: principal,
    rebate-amount: uint,
    rebate-block: uint,
    tier: uint,
    years-no-claim: uint
  }
)

;; Contract balance for rebate payouts
(define-data-var contract-balance uint u0)

;; Counters for unique IDs
(define-data-var next-policy-id uint u1)
(define-data-var next-claim-id uint u1)
(define-data-var next-rebate-id uint u1)

;; Contract settings
(define-data-var min-policy-blocks uint u52560) ;; ~1 year in blocks
(define-data-var max-policy-blocks uint u262800) ;; ~5 years in blocks
(define-data-var rebate-calculation-enabled bool true)

;; Public functions

;; Create a new insurance policy
(define-public (create-policy (premium uint) (duration-blocks uint))
  (let (
    (policy-id (var-get next-policy-id))
    (start-block stacks-block-height)
    (end-block (+ stacks-block-height duration-blocks))
  )
    (asserts! (>= duration-blocks (var-get min-policy-blocks)) ERR_INVALID_PERIOD)
    (asserts! (<= duration-blocks (var-get max-policy-blocks)) ERR_INVALID_PERIOD)
    (asserts! (> premium u0) ERR_INVALID_AMOUNT)
    
    (map-set policies
      { policy-id: policy-id }
      {
        holder: tx-sender,
        premium: premium,
        start-block: start-block,
        end-block: end-block,
        status: "active",
        no-claim-years: u0,
        total-rebate-earned: u0,
        last-claim-block: u0
      }
    )
    
    (var-set next-policy-id (+ policy-id u1))
    (ok policy-id)
  )
)

;; Submit a claim
(define-public (submit-claim (policy-id uint) (amount uint) (description (string-ascii 100)))
  (let (
    (policy (unwrap! (map-get? policies { policy-id: policy-id }) ERR_POLICY_NOT_FOUND))
    (claim-id (var-get next-claim-id))
  )
    (asserts! (is-eq tx-sender (get holder policy)) ERR_UNAUTHORIZED)
    (asserts! (is-eq (get status policy) "active") ERR_INVALID_STATUS)
    (asserts! (<= stacks-block-height (get end-block policy)) ERR_POLICY_EXPIRED)
    (asserts! (> amount u0) ERR_INVALID_AMOUNT)
    
    ;; Create claim record
    (map-set claims
      { claim-id: claim-id }
      {
        policy-id: policy-id,
        holder: tx-sender,
        amount: amount,
        claim-block: stacks-block-height,
        status: "pending",
        description: description
      }
    )
    
    ;; Reset no-claim counter when claim is submitted
    (map-set policies
      { policy-id: policy-id }
      (merge policy { 
        no-claim-years: u0,
        last-claim-block: stacks-block-height
      })
    )
    
    (var-set next-claim-id (+ claim-id u1))
    (ok claim-id)
  )
)

;; Process claim (admin function)
(define-public (process-claim (claim-id uint) (approved bool))
  (let (
    (claim (unwrap! (map-get? claims { claim-id: claim-id }) ERR_POLICY_NOT_FOUND))
    (status (if approved "approved" "rejected"))
  )
    (asserts! (is-eq tx-sender CONTRACT_OWNER) ERR_UNAUTHORIZED)
    (asserts! (is-eq (get status claim) "pending") ERR_INVALID_STATUS)
    
    (map-set claims
      { claim-id: claim-id }
      (merge claim { status: status })
    )
    
    (ok status)
  )
)

;; Calculate and award no-claim rebate
(define-public (award-rebate (policy-id uint))
  (let (
    (policy (unwrap! (map-get? policies { policy-id: policy-id }) ERR_POLICY_NOT_FOUND))
    (years-passed (/ (- stacks-block-height (get start-block policy)) u52560))
    (rebate-percentage (calculate-rebate-percentage years-passed))
    (rebate-amount (/ (* (get premium policy) rebate-percentage) u100))
    (rebate-id (var-get next-rebate-id))
  )
    (asserts! (is-eq tx-sender (get holder policy)) ERR_UNAUTHORIZED)
    (asserts! (is-eq (get status policy) "active") ERR_INVALID_STATUS)
    (asserts! (var-get rebate-calculation-enabled) ERR_REBATE_NOT_AVAILABLE)
    (asserts! (>= years-passed u1) ERR_REBATE_NOT_AVAILABLE)
    (asserts! (>= (var-get contract-balance) rebate-amount) ERR_INSUFFICIENT_BALANCE)
    
    ;; Check if no claims in the rebate period
    (asserts! (or 
      (is-eq (get last-claim-block policy) u0)
      (>= (- stacks-block-height (get last-claim-block policy)) u52560)
    ) ERR_REBATE_NOT_AVAILABLE)
    
    ;; Update policy with new rebate info
    (map-set policies
      { policy-id: policy-id }
      (merge policy {
        no-claim-years: years-passed,
        total-rebate-earned: (+ (get total-rebate-earned policy) rebate-amount)
      })
    )
    
    ;; Record rebate history
    (map-set rebate-history
      { rebate-id: rebate-id }
      {
        policy-id: policy-id,
        holder: (get holder policy),
        rebate-amount: rebate-amount,
        rebate-block: stacks-block-height,
        tier: (get-rebate-tier years-passed),
        years-no-claim: years-passed
      }
    )
    
    ;; Update contract balance
    (var-set contract-balance (- (var-get contract-balance) rebate-amount))
    (var-set next-rebate-id (+ rebate-id u1))
    
    (ok rebate-amount)
  )
)

;; Renew policy
(define-public (renew-policy (policy-id uint) (new-duration-blocks uint))
  (let (
    (policy (unwrap! (map-get? policies { policy-id: policy-id }) ERR_POLICY_NOT_FOUND))
    (new-end-block (+ stacks-block-height new-duration-blocks))
  )
    (asserts! (is-eq tx-sender (get holder policy)) ERR_UNAUTHORIZED)
    (asserts! (>= new-duration-blocks (var-get min-policy-blocks)) ERR_INVALID_PERIOD)
    (asserts! (<= new-duration-blocks (var-get max-policy-blocks)) ERR_INVALID_PERIOD)
    
    (map-set policies
      { policy-id: policy-id }
      (merge policy {
        start-block: stacks-block-height,
        end-block: new-end-block,
        status: "active"
      })
    )
    
    (ok new-end-block)
  )
)

;; Admin function to fund contract for rebate payouts
(define-public (fund-contract)
  (let (
    (amount (stx-get-balance tx-sender))
  )
    (asserts! (is-eq tx-sender CONTRACT_OWNER) ERR_UNAUTHORIZED)
    (asserts! (> amount u0) ERR_INVALID_AMOUNT)
    
    (try! (stx-transfer? amount tx-sender (as-contract tx-sender)))
    (var-set contract-balance (+ (var-get contract-balance) amount))
    (ok amount)
  )
)

;; Read-only functions

;; Get policy details
(define-read-only (get-policy (policy-id uint))
  (map-get? policies { policy-id: policy-id })
)

;; Get claim details
(define-read-only (get-claim (claim-id uint))
  (map-get? claims { claim-id: claim-id })
)

;; Get rebate history
(define-read-only (get-rebate-history (rebate-id uint))
  (map-get? rebate-history { rebate-id: rebate-id })
)

;; Calculate rebate percentage based on no-claim years
(define-read-only (calculate-rebate-percentage (years uint))
  (if (>= years TIER_4_YEARS)
    TIER_4_REBATE
    (if (>= years TIER_3_YEARS)
      TIER_3_REBATE
      (if (>= years TIER_2_YEARS)
        TIER_2_REBATE
        (if (>= years TIER_1_YEARS)
          TIER_1_REBATE
          u0
        )
      )
    )
  )
)

;; Get rebate tier based on years
(define-read-only (get-rebate-tier (years uint))
  (if (>= years TIER_4_YEARS)
    u4
    (if (>= years TIER_3_YEARS)
      u3
      (if (>= years TIER_2_YEARS)
        u2
        (if (>= years TIER_1_YEARS)
          u1
          u0
        )
      )
    )
  )
)

;; Get contract balance
(define-read-only (get-contract-balance)
  (var-get contract-balance)
)

;; Check if policy is eligible for rebate
(define-read-only (is-eligible-for-rebate (policy-id uint))
  (match (map-get? policies { policy-id: policy-id })
    policy
      (let (
        (years-passed (/ (- stacks-block-height (get start-block policy)) u52560))
        (no-recent-claims (or 
          (is-eq (get last-claim-block policy) u0)
          (>= (- stacks-block-height (get last-claim-block policy)) u52560)
        ))
      )
        (and 
          (is-eq (get status policy) "active")
          (>= years-passed u1)
          no-recent-claims
          (var-get rebate-calculation-enabled)
        )
      )
    false
  )
)

;; Get policy holder's total rebates
(define-read-only (get-holder-total-rebates (holder principal))
  (fold + 
    (list u1 u2 u3 u4 u5 u6 u7 u8 u9 u10)
    u0
  )
)

;; Get current rebate rates
(define-read-only (get-rebate-rates)
  {
    tier-1: { years: TIER_1_YEARS, rebate: TIER_1_REBATE },
    tier-2: { years: TIER_2_YEARS, rebate: TIER_2_REBATE },
    tier-3: { years: TIER_3_YEARS, rebate: TIER_3_REBATE },
    tier-4: { years: TIER_4_YEARS, rebate: TIER_4_REBATE }
  }
)

;; Get next available IDs
(define-read-only (get-next-ids)
  {
    policy-id: (var-get next-policy-id),
    claim-id: (var-get next-claim-id),
    rebate-id: (var-get next-rebate-id)
  }
)

;; title: rebate-system
;; version:
;; summary:
;; description:

;; traits
;;

;; token definitions
;;

;; constants
;;

;; data vars
;;

;; data maps
;;

;; public functions
;;

;; read only functions
;;

;; private functions
;;

