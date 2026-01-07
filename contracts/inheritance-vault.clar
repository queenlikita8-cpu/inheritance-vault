;; Inheritance Vault Smart Contract
;; A decentralized system for managing digital asset inheritance
;; Enables secure vault creation, beneficiary designation, and automatic asset distribution

;; Constants for error handling
(define-constant ERR-NOT-AUTHORIZED (err u100))
(define-constant ERR-VAULT-NOT-FOUND (err u101))
(define-constant ERR-VAULT-ALREADY-EXISTS (err u102))
(define-constant ERR-INSUFFICIENT-BALANCE (err u103))
(define-constant ERR-VAULT-NOT-EXPIRED (err u104))
(define-constant ERR-VAULT-ALREADY-CLAIMED (err u105))
(define-constant ERR-INVALID-BENEFICIARY (err u106))
(define-constant ERR-BENEFICIARY-EXISTS (err u107))
(define-constant ERR-INVALID-PERCENTAGE (err u108))
(define-constant ERR-INVALID-PROOF (err u109))
(define-constant ERR-NOT-VERIFIED (err u110))
(define-constant ERR-VAULT-LOCKED (err u111))
(define-constant ERR-INVALID-AMOUNT (err u112))
(define-constant ERR-TRANSFER-FAILED (err u113))
(define-constant ERR-VAULT-EXPIRED (err u114))
(define-constant ERR-INVALID-EXPIRATION (err u115))
(define-constant ERR-ALREADY-CLAIMED (err u116))

;; Data variables for tracking global state
(define-data-var vault-nonce uint u0)
(define-data-var total-vaults-created uint u0)
(define-data-var total-assets-locked uint u0)
(define-data-var total-claims-processed uint u0)

;; Define vault structure to store inheritance information
(define-map vaults
  { vault-id: uint }
  {
    owner: principal,
    balance: uint,
    expiration-height: uint,
    created-at: uint,
    verification-hash: (buff 32),
    is-claimed: bool,
    is-locked: bool,
    total-beneficiaries: uint,
    claimed-count: uint
  }
)

;; Map to store beneficiary information for each vault
(define-map vault-beneficiaries
  { vault-id: uint, beneficiary: principal }
  {
    allocation-percentage: uint,
    is-verified: bool,
    has-claimed: bool,
    verification-proof: (buff 32),
    added-at: uint
  }
)

;; Track all beneficiaries for a vault by index
(define-map vault-beneficiary-list
  { vault-id: uint, index: uint }
  { beneficiary: principal }
)

;; Track claim history
(define-map claim-records
  { vault-id: uint, beneficiary: principal }
  {
    amount-claimed: uint,
    claimed-at: uint,
    claim-height: uint
  }
)

;; Track owner's vaults
(define-map owner-vault-count
  { owner: principal }
  { count: uint }
)

;; Create a new inheritance vault
(define-public (create-vault (expiration-height uint) (initial-deposit uint))
  (let
    (
      (vault-id (var-get vault-nonce))
      (sender tx-sender)
      (current-height stacks-block-height)
    )
    ;; Validate inputs
    (asserts! (> initial-deposit u0) ERR-INVALID-AMOUNT)
    (asserts! (> expiration-height current-height) ERR-INVALID-EXPIRATION)
    
    ;; Transfer initial deposit to contract
    (try! (stx-transfer? initial-deposit sender (as-contract tx-sender)))
    
    ;; Create vault entry
    (map-set vaults
      { vault-id: vault-id }
      {
        owner: sender,
        balance: initial-deposit,
        expiration-height: expiration-height,
        created-at: current-height,
        verification-hash: 0x0000000000000000000000000000000000000000000000000000000000000000,
        is-claimed: false,
        is-locked: false,
        total-beneficiaries: u0,
        claimed-count: u0
      }
    )
    
    ;; Update owner vault count
    (map-set owner-vault-count
      { owner: sender }
      { count: (+ (get-owner-vault-count sender) u1) }
    )
    
    ;; Update global counters
    (var-set vault-nonce (+ vault-id u1))
    (var-set total-vaults-created (+ (var-get total-vaults-created) u1))
    (var-set total-assets-locked (+ (var-get total-assets-locked) initial-deposit))
    
    (ok vault-id)
  )
)

;; Add additional funds to existing vault
(define-public (deposit-to-vault (vault-id uint) (amount uint))
  (let
    (
      (vault (unwrap! (map-get? vaults { vault-id: vault-id }) ERR-VAULT-NOT-FOUND))
      (sender tx-sender)
    )
    ;; Validate vault and permissions
    (asserts! (is-eq sender (get owner vault)) ERR-NOT-AUTHORIZED)
    (asserts! (not (get is-locked vault)) ERR-VAULT-LOCKED)
    (asserts! (not (get is-claimed vault)) ERR-VAULT-ALREADY-CLAIMED)
    (asserts! (> amount u0) ERR-INVALID-AMOUNT)
    (asserts! (< stacks-block-height (get expiration-height vault)) ERR-VAULT-EXPIRED)
    
    ;; Transfer funds
    (try! (stx-transfer? amount sender (as-contract tx-sender)))
    
    ;; Update vault balance
    (map-set vaults
      { vault-id: vault-id }
      (merge vault { balance: (+ (get balance vault) amount) })
    )
    
    ;; Update global counter
    (var-set total-assets-locked (+ (var-get total-assets-locked) amount))
    
    (ok true)
  )
)

;; Add a beneficiary to the vault
(define-public (add-beneficiary (vault-id uint) (beneficiary principal) (allocation-percentage uint))
  (let
    (
      (vault (unwrap! (map-get? vaults { vault-id: vault-id }) ERR-VAULT-NOT-FOUND))
      (sender tx-sender)
      (beneficiary-exists (map-get? vault-beneficiaries { vault-id: vault-id, beneficiary: beneficiary }))
      (current-beneficiary-count (get total-beneficiaries vault))
    )
    ;; Validate permissions and inputs
    (asserts! (is-eq sender (get owner vault)) ERR-NOT-AUTHORIZED)
    (asserts! (not (get is-locked vault)) ERR-VAULT-LOCKED)
    (asserts! (not (get is-claimed vault)) ERR-VAULT-ALREADY-CLAIMED)
    (asserts! (is-none beneficiary-exists) ERR-BENEFICIARY-EXISTS)
    (asserts! (and (> allocation-percentage u0) (<= allocation-percentage u100)) ERR-INVALID-PERCENTAGE)
    (asserts! (not (is-eq beneficiary sender)) ERR-INVALID-BENEFICIARY)
    
    ;; Add beneficiary
    (map-set vault-beneficiaries
      { vault-id: vault-id, beneficiary: beneficiary }
      {
        allocation-percentage: allocation-percentage,
        is-verified: false,
        has-claimed: false,
        verification-proof: 0x0000000000000000000000000000000000000000000000000000000000000000,
        added-at: stacks-block-height
      }
    )
    
    ;; Add to beneficiary list
    (map-set vault-beneficiary-list
      { vault-id: vault-id, index: current-beneficiary-count }
      { beneficiary: beneficiary }
    )
    
    ;; Update vault beneficiary count
    (map-set vaults
      { vault-id: vault-id }
      (merge vault { total-beneficiaries: (+ current-beneficiary-count u1) })
    )
    
    (ok true)
  )
)

;; Set verification hash for the vault
(define-public (set-verification-hash (vault-id uint) (verification-hash (buff 32)))
  (let
    (
      (vault (unwrap! (map-get? vaults { vault-id: vault-id }) ERR-VAULT-NOT-FOUND))
      (sender tx-sender)
    )
    ;; Validate permissions
    (asserts! (is-eq sender (get owner vault)) ERR-NOT-AUTHORIZED)
    (asserts! (not (get is-locked vault)) ERR-VAULT-LOCKED)
    (asserts! (not (get is-claimed vault)) ERR-VAULT-ALREADY-CLAIMED)
    
    ;; Update verification hash
    (map-set vaults
      { vault-id: vault-id }
      (merge vault { verification-hash: verification-hash })
    )
    
    (ok true)
  )
)

;; Lock the vault to prevent further modifications
(define-public (lock-vault (vault-id uint))
  (let
    (
      (vault (unwrap! (map-get? vaults { vault-id: vault-id }) ERR-VAULT-NOT-FOUND))
      (sender tx-sender)
    )
    ;; Validate permissions
    (asserts! (is-eq sender (get owner vault)) ERR-NOT-AUTHORIZED)
    (asserts! (not (get is-claimed vault)) ERR-VAULT-ALREADY-CLAIMED)
    (asserts! (> (get total-beneficiaries vault) u0) ERR-INVALID-BENEFICIARY)
    
    ;; Lock vault
    (map-set vaults
      { vault-id: vault-id }
      (merge vault { is-locked: true })
    )
    
    (ok true)
  )
)

;; Verify beneficiary with proof
(define-public (verify-beneficiary (vault-id uint) (proof (buff 32)))
  (let
    (
      (vault (unwrap! (map-get? vaults { vault-id: vault-id }) ERR-VAULT-NOT-FOUND))
      (beneficiary-data (unwrap! (map-get? vault-beneficiaries { vault-id: vault-id, beneficiary: tx-sender }) ERR-INVALID-BENEFICIARY))
      (vault-hash (get verification-hash vault))
    )
    ;; Validate vault state and proof
    (asserts! (>= stacks-block-height (get expiration-height vault)) ERR-VAULT-NOT-EXPIRED)
    (asserts! (not (get is-claimed vault)) ERR-VAULT-ALREADY-CLAIMED)
    (asserts! (is-eq proof vault-hash) ERR-INVALID-PROOF)
    (asserts! (not (get is-verified beneficiary-data)) ERR-ALREADY-CLAIMED)
    
    ;; Verify beneficiary
    (map-set vault-beneficiaries
      { vault-id: vault-id, beneficiary: tx-sender }
      (merge beneficiary-data { is-verified: true, verification-proof: proof })
    )
    
    (ok true)
  )
)

;; Claim inheritance by verified beneficiary
(define-public (claim-inheritance (vault-id uint))
  (let
    (
      (vault (unwrap! (map-get? vaults { vault-id: vault-id }) ERR-VAULT-NOT-FOUND))
      (beneficiary-data (unwrap! (map-get? vault-beneficiaries { vault-id: vault-id, beneficiary: tx-sender }) ERR-INVALID-BENEFICIARY))
      (claim-amount (/ (* (get balance vault) (get allocation-percentage beneficiary-data)) u100))
    )
    ;; Validate claim conditions
    (asserts! (>= stacks-block-height (get expiration-height vault)) ERR-VAULT-NOT-EXPIRED)
    (asserts! (get is-verified beneficiary-data) ERR-NOT-VERIFIED)
    (asserts! (not (get has-claimed beneficiary-data)) ERR-ALREADY-CLAIMED)
    (asserts! (> claim-amount u0) ERR-INSUFFICIENT-BALANCE)
    
    ;; Transfer funds to beneficiary
    (try! (as-contract (stx-transfer? claim-amount tx-sender tx-sender)))
    
    ;; Update beneficiary claim status
    (map-set vault-beneficiaries
      { vault-id: vault-id, beneficiary: tx-sender }
      (merge beneficiary-data { has-claimed: true })
    )
    
    ;; Record claim
    (map-set claim-records
      { vault-id: vault-id, beneficiary: tx-sender }
      {
        amount-claimed: claim-amount,
        claimed-at: stacks-block-height,
        claim-height: stacks-block-height
      }
    )
    
    ;; Update vault state
    (let
      (
        (new-claimed-count (+ (get claimed-count vault) u1))
        (all-claimed (is-eq new-claimed-count (get total-beneficiaries vault)))
      )
      (map-set vaults
        { vault-id: vault-id }
        (merge vault {
          claimed-count: new-claimed-count,
          is-claimed: all-claimed
        })
      )
    )
    
    ;; Update global counter
    (var-set total-claims-processed (+ (var-get total-claims-processed) u1))
    
    (ok claim-amount)
  )
)

;; Emergency withdrawal by owner before expiration
(define-public (emergency-withdraw (vault-id uint))
  (let
    (
      (vault (unwrap! (map-get? vaults { vault-id: vault-id }) ERR-VAULT-NOT-FOUND))
      (sender tx-sender)
      (withdraw-amount (get balance vault))
    )
    ;; Validate permissions and state
    (asserts! (is-eq sender (get owner vault)) ERR-NOT-AUTHORIZED)
    (asserts! (< stacks-block-height (get expiration-height vault)) ERR-VAULT-EXPIRED)
    (asserts! (not (get is-claimed vault)) ERR-VAULT-ALREADY-CLAIMED)
    (asserts! (> withdraw-amount u0) ERR-INSUFFICIENT-BALANCE)
    
    ;; Transfer funds back to owner
    (try! (as-contract (stx-transfer? withdraw-amount tx-sender sender)))
    
    ;; Update vault to claimed state
    (map-set vaults
      { vault-id: vault-id }
      (merge vault { balance: u0, is-claimed: true })
    )
    
    ;; Update global counter
    (var-set total-assets-locked (- (var-get total-assets-locked) withdraw-amount))
    
    (ok withdraw-amount)
  )
)

;; Remove beneficiary before vault is locked
(define-public (remove-beneficiary (vault-id uint) (beneficiary principal))
  (let
    (
      (vault (unwrap! (map-get? vaults { vault-id: vault-id }) ERR-VAULT-NOT-FOUND))
      (sender tx-sender)
      (beneficiary-data (unwrap! (map-get? vault-beneficiaries { vault-id: vault-id, beneficiary: beneficiary }) ERR-INVALID-BENEFICIARY))
    )
    ;; Validate permissions
    (asserts! (is-eq sender (get owner vault)) ERR-NOT-AUTHORIZED)
    (asserts! (not (get is-locked vault)) ERR-VAULT-LOCKED)
    (asserts! (not (get is-claimed vault)) ERR-VAULT-ALREADY-CLAIMED)
    
    ;; Remove beneficiary
    (map-delete vault-beneficiaries { vault-id: vault-id, beneficiary: beneficiary })
    
    (ok true)
  )
)

;; Read-only function to get vault details
(define-read-only (get-vault-info (vault-id uint))
  (map-get? vaults { vault-id: vault-id })
)

;; Read-only function to get beneficiary info
(define-read-only (get-beneficiary-info (vault-id uint) (beneficiary principal))
  (map-get? vault-beneficiaries { vault-id: vault-id, beneficiary: beneficiary })
)

;; Read-only function to get claim record
(define-read-only (get-claim-record (vault-id uint) (beneficiary principal))
  (map-get? claim-records { vault-id: vault-id, beneficiary: beneficiary })
)

;; Read-only function to check if vault is expired
(define-read-only (is-vault-expired (vault-id uint))
  (match (map-get? vaults { vault-id: vault-id })
    vault (>= stacks-block-height (get expiration-height vault))
    false
  )
)

;; Read-only function to check if beneficiary can claim
(define-read-only (can-claim (vault-id uint) (beneficiary principal))
  (match (map-get? vaults { vault-id: vault-id })
    vault
      (match (map-get? vault-beneficiaries { vault-id: vault-id, beneficiary: beneficiary })
        beneficiary-data
          (and
            (>= stacks-block-height (get expiration-height vault))
            (get is-verified beneficiary-data)
            (not (get has-claimed beneficiary-data))
            (not (get is-claimed vault))
          )
        false
      )
    false
  )
)

;; Read-only function to get total vaults created
(define-read-only (get-total-vaults)
  (var-get total-vaults-created)
)

;; Read-only function to get total assets locked
(define-read-only (get-total-assets-locked)
  (var-get total-assets-locked)
)

;; Read-only function to get total claims processed
(define-read-only (get-total-claims)
  (var-get total-claims-processed)
)

;; Read-only function to get owner vault count
(define-read-only (get-owner-vault-count (owner principal))
  (default-to u0
    (get count (map-get? owner-vault-count { owner: owner }))
  )
)

;; Read-only function to calculate claim amount for beneficiary
(define-read-only (calculate-claim-amount (vault-id uint) (beneficiary principal))
  (match (map-get? vaults { vault-id: vault-id })
    vault
      (match (map-get? vault-beneficiaries { vault-id: vault-id, beneficiary: beneficiary })
        beneficiary-data
          (ok (/ (* (get balance vault) (get allocation-percentage beneficiary-data)) u100))
        ERR-INVALID-BENEFICIARY
      )
    ERR-VAULT-NOT-FOUND
  )
)

;; Read-only function to get beneficiary by index
(define-read-only (get-beneficiary-by-index (vault-id uint) (index uint))
  (map-get? vault-beneficiary-list { vault-id: vault-id, index: index })
)

;; Read-only function to check vault status
(define-read-only (get-vault-status (vault-id uint))
  (match (map-get? vaults { vault-id: vault-id })
    vault
      (ok {
        is-active: (and (not (get is-claimed vault)) (< stacks-block-height (get expiration-height vault))),
        is-expired: (>= stacks-block-height (get expiration-height vault)),
        is-claimed: (get is-claimed vault),
        is-locked: (get is-locked vault),
        claimed-count: (get claimed-count vault),
        total-beneficiaries: (get total-beneficiaries vault)
      })
    ERR-VAULT-NOT-FOUND
  )
)


