;; title: agri-lend-core
;; version: 1.0.0
;; summary: Agricultural Loan Marketplace with Tokenized Farm Loans
;; description: A decentralized platform for tokenizing agricultural loans with transparent repayment tracking

;; traits
;;

;; token definitions
(define-fungible-token loan-token)

;; constants
(define-constant CONTRACT_OWNER tx-sender)
(define-constant ERR_UNAUTHORIZED (err u100))
(define-constant ERR_LOAN_NOT_FOUND (err u101))
(define-constant ERR_INVALID_AMOUNT (err u102))
(define-constant ERR_LOAN_ALREADY_FUNDED (err u103))
(define-constant ERR_INSUFFICIENT_BALANCE (err u104))
(define-constant ERR_LOAN_NOT_ACTIVE (err u105))
(define-constant ERR_INVALID_INTEREST_RATE (err u106))
(define-constant ERR_LOAN_OVERDUE (err u107))
(define-constant ERR_INVALID_COLLATERAL (err u108))
(define-constant ERR_BORROWER_NOT_REGISTERED (err u109))
(define-constant ERR_LENDER_NOT_REGISTERED (err u110))

(define-constant MAX_INTEREST_RATE u2000) ;; 20% in basis points
(define-constant MIN_LOAN_AMOUNT u1000) ;; Minimum loan amount in microSTX
(define-constant MAX_LOAN_DURATION u365) ;; Maximum loan duration in days
(define-constant COLLATERAL_RATIO u150) ;; 150% collateral requirement

;; data vars
(define-data-var loan-id-nonce uint u0)
(define-data-var contract-paused bool false)
(define-data-var total-loans-created uint u0)
(define-data-var total-loans-funded uint u0)
(define-data-var total-volume uint u0)

;; data maps
(define-map loans
  uint
  {
    borrower: principal,
    amount: uint,
    interest-rate: uint, ;; in basis points (100 = 1%)
    duration: uint, ;; in days
    collateral-amount: uint,
    collateral-type: (string-ascii 50),
    status: (string-ascii 20),
    funded-amount: uint,
    repaid-amount: uint,
    created-at: uint,
    funded-at: (optional uint),
    due-date: (optional uint),
    description: (string-ascii 500)
  }
)

(define-map loan-funders
  { loan-id: uint, lender: principal }
  { amount: uint, tokens-received: uint }
)

(define-map borrower-registry
  principal
  {
    registered-at: uint,
    total-borrowed: uint,
    total-repaid: uint,
    active-loans: uint,
    credit-score: uint,
    verified: bool
  }
)

(define-map lender-registry
  principal
  {
    registered-at: uint,
    total-lent: uint,
    total-earned: uint,
    active-loans: uint,
    loans-funded: (list 100 uint)
  }
)

(define-map loan-repayments
  { loan-id: uint, payment-id: uint }
  {
    amount: uint,
    timestamp: uint,
    interest-portion: uint,
    principal-portion: uint
  }
)

;; public functions

;; Register as a borrower
(define-public (register-borrower)
  (let ((caller tx-sender))
    (asserts! (is-none (map-get? borrower-registry caller)) ERR_UNAUTHORIZED)
    (map-set borrower-registry caller {
      registered-at: stacks-block-height,
      total-borrowed: u0,
      total-repaid: u0,
      active-loans: u0,
      credit-score: u500, ;; Starting credit score
      verified: false
    })
    (ok true)
  )
)

;; Register as a lender
(define-public (register-lender)
  (let ((caller tx-sender))
    (asserts! (is-none (map-get? lender-registry caller)) ERR_UNAUTHORIZED)
    (map-set lender-registry caller {
      registered-at: stacks-block-height,
      total-lent: u0,
      total-earned: u0,
      active-loans: u0,
      loans-funded: (list)
    })
    (ok true)
  )
)

;; Create a new loan request
(define-public (create-loan-request 
  (amount uint) 
  (interest-rate uint) 
  (duration uint)
  (collateral-amount uint)
  (collateral-type (string-ascii 50))
  (description (string-ascii 500))
  )
  (let (
    (caller tx-sender)
    (new-loan-id (+ (var-get loan-id-nonce) u1))
    (borrower-data (unwrap! (map-get? borrower-registry caller) ERR_BORROWER_NOT_REGISTERED))
  )
    (asserts! (not (var-get contract-paused)) ERR_UNAUTHORIZED)
    (asserts! (>= amount MIN_LOAN_AMOUNT) ERR_INVALID_AMOUNT)
    (asserts! (<= interest-rate MAX_INTEREST_RATE) ERR_INVALID_INTEREST_RATE)
    (asserts! (<= duration MAX_LOAN_DURATION) ERR_INVALID_AMOUNT)
    (asserts! (>= collateral-amount (/ (* amount COLLATERAL_RATIO) u100)) ERR_INVALID_COLLATERAL)
    
    ;; Create the loan
    (map-set loans new-loan-id {
      borrower: caller,
      amount: amount,
      interest-rate: interest-rate,
      duration: duration,
      collateral-amount: collateral-amount,
      collateral-type: collateral-type,
      status: "pending",
      funded-amount: u0,
      repaid-amount: u0,
      created-at: stacks-block-height,
      funded-at: none,
      due-date: none,
      description: description
    })
    
    ;; Update borrower data
    (map-set borrower-registry caller 
      (merge borrower-data { active-loans: (+ (get active-loans borrower-data) u1) })
    )
    
    ;; Update counters
    (var-set loan-id-nonce new-loan-id)
    (var-set total-loans-created (+ (var-get total-loans-created) u1))
    
    (ok new-loan-id)
  )
)

;; Fund a loan (partial or full funding)
(define-public (fund-loan (loan-id uint) (amount uint))
  (let (
    (caller tx-sender)
    (loan (unwrap! (map-get? loans loan-id) ERR_LOAN_NOT_FOUND))
    (lender-data (unwrap! (map-get? lender-registry caller) ERR_LENDER_NOT_REGISTERED))
    (remaining-amount (- (get amount loan) (get funded-amount loan)))
    (funding-amount (if (> amount remaining-amount) remaining-amount amount))
    (tokens-to-mint (calculate-loan-tokens loan-id funding-amount))
  )
    (asserts! (not (var-get contract-paused)) ERR_UNAUTHORIZED)
    (asserts! (> funding-amount u0) ERR_INVALID_AMOUNT)
    (asserts! (is-eq (get status loan) "pending") ERR_LOAN_NOT_ACTIVE)
    (asserts! (< (get funded-amount loan) (get amount loan)) ERR_LOAN_ALREADY_FUNDED)
    
    ;; Transfer STX from lender to contract
    (try! (stx-transfer? funding-amount caller (as-contract tx-sender)))
    
    ;; Mint loan tokens to lender
    (try! (ft-mint? loan-token tokens-to-mint caller))
    
    ;; Record the funding
    (map-set loan-funders { loan-id: loan-id, lender: caller }
      { amount: funding-amount, tokens-received: tokens-to-mint }
    )
    
    ;; Update loan data
    (let ((new-funded-amount (+ (get funded-amount loan) funding-amount)))
      (map-set loans loan-id (merge loan {
        funded-amount: new-funded-amount,
        status: (if (>= new-funded-amount (get amount loan)) "funded" "partial"),
        funded-at: (if (>= new-funded-amount (get amount loan)) 
                     (some stacks-block-height)
                     (get funded-at loan)),
        due-date: (if (>= new-funded-amount (get amount loan)) 
                   (some (+ stacks-block-height (get duration loan)))
                   (get due-date loan))
      }))
    )
    
    ;; Update lender registry
    (map-set lender-registry caller
      (merge lender-data {
        total-lent: (+ (get total-lent lender-data) funding-amount),
        active-loans: (+ (get active-loans lender-data) u1)
      })
    )
    
    ;; Update global stats if fully funded
    (if (>= (+ (get funded-amount loan) funding-amount) (get amount loan))
      (begin
        (var-set total-loans-funded (+ (var-get total-loans-funded) u1))
        (var-set total-volume (+ (var-get total-volume) (get amount loan)))
        ;; Transfer funds to borrower
        (try! (as-contract (stx-transfer? (get amount loan) tx-sender (get borrower loan))))
      )
      true
    )
    
    (ok funding-amount)
  )
)

;; Make a loan repayment
(define-public (make-repayment (loan-id uint) (payment-amount uint))
  (let (
    (caller tx-sender)
    (loan (unwrap! (map-get? loans loan-id) ERR_LOAN_NOT_FOUND))
    (interest-owed (calculate-interest-owed loan-id))
    (total-owed (+ (- (get amount loan) (get repaid-amount loan)) interest-owed))
    (payment-to-process (if (> payment-amount total-owed) total-owed payment-amount))
    (interest-portion (if (> payment-to-process interest-owed) interest-owed payment-to-process))
    (principal-portion (- payment-to-process interest-portion))
  )
    (asserts! (not (var-get contract-paused)) ERR_UNAUTHORIZED)
    (asserts! (is-eq caller (get borrower loan)) ERR_UNAUTHORIZED)
    (asserts! (is-eq (get status loan) "funded") ERR_LOAN_NOT_ACTIVE)
    (asserts! (> payment-amount u0) ERR_INVALID_AMOUNT)
    
    ;; Transfer payment from borrower to contract
    (try! (stx-transfer? payment-to-process caller (as-contract tx-sender)))
    
    ;; Update loan repaid amount
    (let ((new-repaid-amount (+ (get repaid-amount loan) principal-portion)))
      (map-set loans loan-id (merge loan {
        repaid-amount: new-repaid-amount,
        status: (if (>= new-repaid-amount (get amount loan)) "completed" "active")
      }))
    )
    
    ;; Record the repayment
    (map-set loan-repayments 
      { loan-id: loan-id, payment-id: (get-repayment-count loan-id) }
      {
        amount: payment-to-process,
        timestamp: stacks-block-height,
        interest-portion: interest-portion,
        principal-portion: principal-portion
      }
    )
    
    ;; Update borrower stats
    (let ((borrower-data (unwrap! (map-get? borrower-registry caller) ERR_BORROWER_NOT_REGISTERED)))
      (map-set borrower-registry caller
        (merge borrower-data {
          total-repaid: (+ (get total-repaid borrower-data) payment-to-process),
          active-loans: (if (is-eq (get status loan) "completed") 
                         (- (get active-loans borrower-data) u1)
                         (get active-loans borrower-data))
        })
      )
    )
    
    (ok payment-to-process)
  )
)

;; Transfer loan tokens between lenders
(define-public (transfer-loan-tokens (amount uint) (recipient principal))
  (begin
    (try! (ft-transfer? loan-token amount tx-sender recipient))
    (ok true)
  )
)

;; Emergency pause (admin only)
(define-public (toggle-contract-pause)
  (begin
    (asserts! (is-eq tx-sender CONTRACT_OWNER) ERR_UNAUTHORIZED)
    (var-set contract-paused (not (var-get contract-paused)))
    (ok (var-get contract-paused))
  )
)

;; read only functions

;; Get loan details
(define-read-only (get-loan-details (loan-id uint))
  (map-get? loans loan-id)
)

;; Get borrower information
(define-read-only (get-borrower-info (borrower principal))
  (map-get? borrower-registry borrower)
)

;; Get lender information
(define-read-only (get-lender-info (lender principal))
  (map-get? lender-registry lender)
)

;; Calculate current interest owed
(define-read-only (calculate-interest-owed (loan-id uint))
  (let (
    (loan (unwrap! (map-get? loans loan-id) u0))
    (principal (- (get amount loan) (get repaid-amount loan)))
    (rate (get interest-rate loan))
    (time-elapsed (if (is-some (get funded-at loan))
                   (- stacks-block-height (unwrap-panic (get funded-at loan)))
                   u0))
  )
    ;; Simple interest calculation: (principal * rate * time) / (10000 * 365)
    (/ (* (* principal rate) time-elapsed) (* u10000 u365))
  )
)

;; Calculate loan tokens for funding amount
(define-read-only (calculate-loan-tokens (loan-id uint) (funding-amount uint))
  (let (
    (loan (unwrap! (map-get? loans loan-id) u0))
  )
    ;; 1:1 ratio for simplicity - could be more complex
    funding-amount
  )
)

;; Get contract stats
(define-read-only (get-contract-stats)
  {
    total-loans-created: (var-get total-loans-created),
    total-loans-funded: (var-get total-loans-funded),
    total-volume: (var-get total-volume),
    contract-paused: (var-get contract-paused)
  }
)

;; Get loan token balance
(define-read-only (get-loan-token-balance (owner principal))
  (ft-get-balance loan-token owner)
)

;; Check if loan is overdue
(define-read-only (is-loan-overdue (loan-id uint))
  (let (
    (loan (unwrap! (map-get? loans loan-id) false))
  )
    (match (get due-date loan)
      due-block (> stacks-block-height due-block)
      false
    )
  )
)

;; private functions

;; Get repayment count for a loan
(define-private (get-repayment-count (loan-id uint))
  ;; Simplified - in production would track this properly
  u1
)
