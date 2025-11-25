;; VaultQuest - Incremental Savings Protocol
;; A smart contract for systematic wealth building through goal-based deposits

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-vault-not-found (err u101))
(define-constant err-vault-exists (err u102))
(define-constant err-insufficient-balance (err u103))
(define-constant err-invalid-parameter (err u104))
(define-constant err-vault-locked (err u105))
(define-constant err-unauthorized (err u106))

;; Data Variables
(define-data-var total-vaults-created uint u0)
(define-data-var withdrawal-fee-rate uint u100) ;; 1% = 100 basis points

;; Data Maps
(define-map savings-vaults
  { holder: principal }
  {
    vault-name: (string-ascii 50),
    target-amount: uint,
    current-balance: uint,
    deposit-increment: uint,
    deposit-frequency-blocks: uint, ;; blocks between scheduled deposits
    last-deposit-block: uint,
    vault-created-block: uint,
    vault-active: bool,
    auto-compound-enabled: bool
  }
)

(define-map holder-statistics
  { holder: principal }
  { 
    total-deposited: uint,
    total-withdrawn: uint,
    bonus-credits: uint
  }
)

(define-map transaction-history
  { holder: principal, transaction-id: uint }
  {
    transaction-amount: uint,
    block-height: uint,
    transaction-type: (string-ascii 20) ;; "deposit", "milestone", "bonus"
  }
)

(define-map holder-transaction-count
  { holder: principal }
  { count: uint }
)

;; Read-only functions
(define-read-only (get-vault-info (holder principal))
  (map-get? savings-vaults { holder: holder })
)

(define-read-only (get-holder-stats (holder principal))
  (default-to 
    { total-deposited: u0, total-withdrawn: u0, bonus-credits: u0 }
    (map-get? holder-statistics { holder: holder })
  )
)

(define-read-only (get-transaction-record (holder principal) (transaction-id uint))
  (map-get? transaction-history { holder: holder, transaction-id: transaction-id })
)

(define-read-only (get-withdrawal-fee)
  (var-get withdrawal-fee-rate)
)

(define-read-only (calculate-vault-progress (holder principal))
  (let (
    (vault (unwrap! (get-vault-info holder) (err err-vault-not-found)))
  )
    (ok {
      progress-percentage: (/ (* (get current-balance vault) u10000) (get target-amount vault)),
      remaining-amount: (- (get target-amount vault) (get current-balance vault))
    })
  )
)

(define-read-only (get-transaction-count (holder principal))
  (default-to 
    { count: u0 }
    (map-get? holder-transaction-count { holder: holder })
  )
)

(define-read-only (get-block-height)
  stacks-block-height
)

;; Public functions
(define-public (create-vault 
  (vault-name (string-ascii 50))
  (target-amount uint)
  (deposit-increment uint)
  (deposit-frequency-blocks uint)
  (auto-compound-enabled bool)
)
  (let (
    (existing-vault (get-vault-info tx-sender))
    (creation-block stacks-block-height)
  )
    (asserts! (is-none existing-vault) err-vault-exists)
    (asserts! (> target-amount u0) err-invalid-parameter)
    
    (map-set savings-vaults
      { holder: tx-sender }
      {
        vault-name: vault-name,
        target-amount: target-amount,
        current-balance: u0,
        deposit-increment: deposit-increment,
        deposit-frequency-blocks: deposit-frequency-blocks,
        last-deposit-block: creation-block,
        vault-created-block: creation-block,
        vault-active: true,
        auto-compound-enabled: auto-compound-enabled
      }
    )
    
    (var-set total-vaults-created (+ (var-get total-vaults-created) u1))
    (ok true)
  )
)

(define-public (make-deposit (deposit-amount uint))
  (let (
    (vault (unwrap! (get-vault-info tx-sender) err-vault-not-found))
    (stats (get-holder-stats tx-sender))
    (tx-id (get count (get-transaction-count tx-sender)))
    (current-block stacks-block-height)
  )
    (asserts! (> deposit-amount u0) err-invalid-parameter)
    (asserts! (get vault-active vault) err-vault-locked)
    
    ;; Transfer STX to contract
    (try! (stx-transfer? deposit-amount tx-sender (as-contract tx-sender)))
    
    ;; Update vault balance
    (map-set savings-vaults
      { holder: tx-sender }
      (merge vault {
        current-balance: (+ (get current-balance vault) deposit-amount),
        last-deposit-block: current-block
      })
    )
    
    ;; Update holder statistics
    (map-set holder-statistics
      { holder: tx-sender }
      (merge stats {
        total-deposited: (+ (get total-deposited stats) deposit-amount)
      })
    )
    
    ;; Record transaction
    (map-set transaction-history
      { holder: tx-sender, transaction-id: tx-id }
      {
        transaction-amount: deposit-amount,
        block-height: current-block,
        transaction-type: "deposit"
      }
    )
    
    ;; Increment transaction counter
    (map-set holder-transaction-count
      { holder: tx-sender }
      { count: (+ tx-id u1) }
    )
    
    (ok true)
  )
)

(define-public (make-withdrawal (withdrawal-amount uint))
  (let (
    (vault (unwrap! (get-vault-info tx-sender) err-vault-not-found))
    (stats (get-holder-stats tx-sender))
    (fee-amount (/ (* withdrawal-amount (var-get withdrawal-fee-rate)) u10000))
    (net-withdrawal (- withdrawal-amount fee-amount))
  )
    (asserts! (> withdrawal-amount u0) err-invalid-parameter)
    (asserts! (>= (get current-balance vault) withdrawal-amount) err-insufficient-balance)
    
    ;; Transfer STX from contract to holder (minus fee)
    (try! (as-contract (stx-transfer? net-withdrawal tx-sender tx-sender)))
    
    ;; Update vault balance
    (map-set savings-vaults
      { holder: tx-sender }
      (merge vault {
        current-balance: (- (get current-balance vault) withdrawal-amount)
      })
    )
    
    ;; Update holder statistics
    (map-set holder-statistics
      { holder: tx-sender }
      (merge stats {
        total-withdrawn: (+ (get total-withdrawn stats) withdrawal-amount)
      })
    )
    
    (ok net-withdrawal)
  )
)

(define-public (update-target (new-target uint))
  (let (
    (vault (unwrap! (get-vault-info tx-sender) err-vault-not-found))
  )
    (asserts! (> new-target u0) err-invalid-parameter)
    
    (map-set savings-vaults
      { holder: tx-sender }
      (merge vault { target-amount: new-target })
    )
    (ok true)
  )
)

(define-public (toggle-vault-status)
  (let (
    (vault (unwrap! (get-vault-info tx-sender) err-vault-not-found))
  )
    (map-set savings-vaults
      { holder: tx-sender }
      (merge vault { vault-active: (not (get vault-active vault)) })
    )
    (ok (not (get vault-active vault)))
  )
)

(define-public (award-bonus (recipient principal) (bonus-amount uint))
  (let (
    (vault (unwrap! (get-vault-info recipient) err-vault-not-found))
    (stats (get-holder-stats recipient))
    (tx-id (get count (get-transaction-count recipient)))
    (current-block stacks-block-height)
  )
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (> bonus-amount u0) err-invalid-parameter)
    
    ;; Update vault balance
    (map-set savings-vaults
      { holder: recipient }
      (merge vault {
        current-balance: (+ (get current-balance vault) bonus-amount)
      })
    )
    
    ;; Update holder statistics with bonus credits
    (map-set holder-statistics
      { holder: recipient }
      (merge stats {
        bonus-credits: (+ (get bonus-credits stats) bonus-amount)
      })
    )
    
    ;; Record as bonus transaction
    (map-set transaction-history
      { holder: recipient, transaction-id: tx-id }
      {
        transaction-amount: bonus-amount,
        block-height: current-block,
        transaction-type: "bonus"
      }
    )
    
    (map-set holder-transaction-count
      { holder: recipient }
      { count: (+ tx-id u1) }
    )
    
    (ok true)
  )
)

;; Admin functions
(define-public (adjust-withdrawal-fee (new-fee uint))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (<= new-fee u1000) err-invalid-parameter) ;; Max 10%
    (var-set withdrawal-fee-rate new-fee)
    (ok true)
  )
)