;; Payroll Manager - Paychain Payroll Processing Contract
;; Handles payroll execution, fund management, and payment distribution

;; Error codes
(define-constant ERR-NOT-AUTHORIZED (err u200))
(define-constant ERR-INSUFFICIENT-FUNDS (err u201))
(define-constant ERR-PAYROLL-NOT-FOUND (err u202))
(define-constant ERR-EMPLOYEE-NOT-FOUND (err u203))
(define-constant ERR-PAYMENT-FAILED (err u204))
(define-constant ERR-INVALID-AMOUNT (err u205))
(define-constant ERR-PAYROLL-ALREADY-PROCESSED (err u206))
(define-constant ERR-COMPANY-NOT-INITIALIZED (err u207))
(define-constant ERR-EMPLOYEE-INACTIVE (err u208))
(define-constant ERR-PAYROLL-LOCKED (err u209))
(define-constant ERR-INVALID-PARAMETERS (err u210))

;; Constants
(define-constant CONTRACT-OWNER tx-sender)
(define-constant MIN-PAYROLL-AMOUNT u50000)  ;; 0.05 STX minimum
(define-constant MAX-EMPLOYEES-PER-PAYROLL u100)
(define-constant PAYROLL-FEE u10000)  ;; 0.01 STX processing fee

;; Payroll status constants
(define-constant STATUS-PENDING u1)
(define-constant STATUS-PROCESSING u2)
(define-constant STATUS-COMPLETED u3)
(define-constant STATUS-FAILED u4)
(define-constant STATUS-CANCELLED u5)

;; Data variables
(define-data-var next-payroll-id uint u1)
(define-data-var total-payrolls uint u0)
(define-data-var total-payments uint u0)
(define-data-var contract-balance uint u0)
(define-data-var total-fees-collected uint u0)
(define-data-var payroll-locked bool false)

;; Payroll runs
(define-map payroll-runs
  { payroll-id: uint }
  {
    initiated-by: principal,
    status: uint,
    total-amount: uint,
    employee-count: uint,
    successful-payments: uint,
    failed-payments: uint,
    created-at: uint,
    processed-at: uint,
    description: (string-ascii 100)
  }
)

;; Individual payment records
(define-map payment-records
  { payroll-id: uint, employee-id: uint }
  {
    employee-wallet: principal,
    amount: uint,
    status: uint,
    processed-at: uint,
    transaction-memo: (string-ascii 50)
  }
)

;; Employee payment history
(define-map employee-payment-history
  { employee-wallet: principal, payment-index: uint }
  {
    payroll-id: uint,
    amount: uint,
    payment-date: uint,
    status: uint
  }
)

;; Track payment count per employee
(define-map employee-payment-counts
  { employee-wallet: principal }
  { count: uint }
)

;; Fund deposit records
(define-map fund-deposits
  { deposit-id: uint }
  {
    depositor: principal,
    amount: uint,
    deposit-date: uint,
    purpose: (string-ascii 50)
  }
)

;; Track fund deposit count
(define-data-var next-deposit-id uint u1)

;; Emergency pause functionality
(define-map emergency-contacts
  { contact: principal }
  { authorized: bool }
)

;; Payroll scheduling (future enhancement)
(define-map scheduled-payrolls
  { schedule-id: uint }
  {
    frequency: uint,
    next-run: uint,
    active: bool,
    created-by: principal
  }
)

;; Public Functions

;; Deposit funds into payroll contract
(define-public (deposit-funds (amount uint) (purpose (string-ascii 50)))
  (let ((deposit-id (var-get next-deposit-id)))
    ;; Validation
    (asserts! (> amount u0) ERR-INVALID-AMOUNT)
    (asserts! (> (len purpose) u0) ERR-INVALID-PARAMETERS)
    
    ;; Transfer STX to contract
    (try! (stx-transfer? amount tx-sender (as-contract tx-sender)))
    
    ;; Record deposit
    (map-set fund-deposits
      { deposit-id: deposit-id }
      {
        depositor: tx-sender,
        amount: amount,
        deposit-date: stacks-block-height,
        purpose: purpose
      }
    )
    
    ;; Update contract balance
    (var-set contract-balance (+ (var-get contract-balance) amount))
    (var-set next-deposit-id (+ deposit-id u1))
    
    (ok deposit-id)
  )
)

;; Initialize a new payroll run
(define-public (initiate-payroll (description (string-ascii 100)) (employee-list (list 100 uint)))
  (let ((payroll-id (var-get next-payroll-id))
        (employee-count (len employee-list)))
    ;; Validation checks
    (asserts! (not (var-get payroll-locked)) ERR-PAYROLL-LOCKED)
    (asserts! (is-authorized-admin tx-sender) ERR-NOT-AUTHORIZED)
    (asserts! (> employee-count u0) ERR-INVALID-PARAMETERS)
    (asserts! (<= employee-count MAX-EMPLOYEES-PER-PAYROLL) ERR-INVALID-PARAMETERS)
    
    ;; Calculate total payroll amount
    (let ((total-amount (calculate-payroll-total employee-list)))
      (asserts! (>= (var-get contract-balance) (+ total-amount PAYROLL-FEE)) ERR-INSUFFICIENT-FUNDS)
      
      ;; Create payroll run record
      (map-set payroll-runs
        { payroll-id: payroll-id }
        {
          initiated-by: tx-sender,
          status: STATUS-PENDING,
          total-amount: total-amount,
          employee-count: employee-count,
          successful-payments: u0,
          failed-payments: u0,
          created-at: stacks-block-height,
          processed-at: u0,
          description: description
        }
      )
      
      ;; Update counters
      (var-set next-payroll-id (+ payroll-id u1))
      (var-set total-payrolls (+ (var-get total-payrolls) u1))
      
      (ok payroll-id)
    )
  )
)

;; Process payroll payments
(define-public (process-payroll (payroll-id uint) (employee-list (list 100 uint)))
  (let ((payroll (unwrap! (map-get? payroll-runs { payroll-id: payroll-id }) ERR-PAYROLL-NOT-FOUND)))
    ;; Validation checks
    (asserts! (not (var-get payroll-locked)) ERR-PAYROLL-LOCKED)
    (asserts! (is-authorized-admin tx-sender) ERR-NOT-AUTHORIZED)
    (asserts! (is-eq (get status payroll) STATUS-PENDING) ERR-PAYROLL-ALREADY-PROCESSED)
    
    ;; Update payroll status to processing
    (map-set payroll-runs
      { payroll-id: payroll-id }
      (merge payroll { status: STATUS-PROCESSING })
    )
    
    ;; Process payments for each employee
    (let ((payment-results (process-employee-payments payroll-id employee-list)))
      ;; Update payroll run with final status
      (update-payroll-status payroll-id payment-results)
      
      (ok payment-results)
    )
  )
)

;; Process individual employee payment
(define-public (pay-employee (payroll-id uint) (employee-id uint) (amount uint))
  (let ((payroll (unwrap! (map-get? payroll-runs { payroll-id: payroll-id }) ERR-PAYROLL-NOT-FOUND))
        (employee-wallet (get-employee-wallet employee-id)))
    ;; Validation checks
    (asserts! (not (var-get payroll-locked)) ERR-PAYROLL-LOCKED)
    (asserts! (is-authorized-admin tx-sender) ERR-NOT-AUTHORIZED)
    (asserts! (> amount u0) ERR-INVALID-AMOUNT)
    (asserts! (>= (var-get contract-balance) amount) ERR-INSUFFICIENT-FUNDS)
    (asserts! (is-some employee-wallet) ERR-EMPLOYEE-NOT-FOUND)
    
    ;; Execute payment
    (let ((recipient (unwrap! employee-wallet ERR-EMPLOYEE-NOT-FOUND)))
      (try! (as-contract (stx-transfer? amount tx-sender recipient)))
      
      ;; Record successful payment
      (record-payment payroll-id employee-id recipient amount STATUS-COMPLETED)
      
      ;; Update balances and counters
      (var-set contract-balance (- (var-get contract-balance) amount))
      (var-set total-payments (+ (var-get total-payments) u1))
      
      (ok amount)
    )
  )
)

;; Emergency pause payroll operations
(define-public (emergency-pause)
  (begin
    (asserts! (or (is-eq tx-sender CONTRACT-OWNER)
                  (is-emergency-contact tx-sender)) ERR-NOT-AUTHORIZED)
    (var-set payroll-locked true)
    (ok true)
  )
)

;; Resume payroll operations
(define-public (resume-operations)
  (begin
    (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-NOT-AUTHORIZED)
    (var-set payroll-locked false)
    (ok true)
  )
)

;; Withdraw contract funds (owner only)
(define-public (withdraw-funds (amount uint) (recipient principal))
  (begin
    (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-NOT-AUTHORIZED)
    (asserts! (> amount u0) ERR-INVALID-AMOUNT)
    (asserts! (>= (var-get contract-balance) amount) ERR-INSUFFICIENT-FUNDS)
    
    ;; Transfer funds
    (try! (as-contract (stx-transfer? amount tx-sender recipient)))
    
    ;; Update balance
    (var-set contract-balance (- (var-get contract-balance) amount))
    
    (ok amount)
  )
)

;; Private helper functions

;; Check if user is authorized admin (would integrate with employee-registry)
(define-private (is-authorized-admin (user principal))
  ;; Simplified authorization - would integrate with employee-registry contract
  (or (is-eq user CONTRACT-OWNER)
      ;; Additional admin checks would go here
      false)
)

;; Get employee wallet address (mock function - would integrate with employee-registry)
(define-private (get-employee-wallet (employee-id uint))
  ;; This would call employee-registry contract in real implementation
  ;; For now, returning contract owner for demo purposes
  (if (> employee-id u0)
    (some CONTRACT-OWNER)
    none
  )
)

;; Calculate total payroll amount
(define-private (calculate-payroll-total (employee-list (list 100 uint)))
  ;; Simplified calculation - would integrate with employee-registry for actual salaries
  (* (len employee-list) u1000000)  ;; 1 STX per employee for demo
)

;; Process payments for all employees
(define-private (process-employee-payments (payroll-id uint) (employee-list (list 100 uint)))
  ;; Simplified payment processing
  { successful: (len employee-list), failed: u0 }
)

;; Record payment transaction
(define-private (record-payment (payroll-id uint) (employee-id uint) (wallet principal) (amount uint) (status uint))
  (begin
    ;; Record payment
    (map-set payment-records
      { payroll-id: payroll-id, employee-id: employee-id }
      {
        employee-wallet: wallet,
        amount: amount,
        status: status,
        processed-at: stacks-block-height,
        transaction-memo: "Salary payment"
      }
    )
    
    ;; Add to employee payment history
    (let ((current-count (match (map-get? employee-payment-counts { employee-wallet: wallet })
                          some-count (get count some-count)
                          u0)))
      (map-set employee-payment-history
        { employee-wallet: wallet, payment-index: current-count }
        {
          payroll-id: payroll-id,
          amount: amount,
          payment-date: stacks-block-height,
          status: status
        }
      )
      
      (map-set employee-payment-counts
        { employee-wallet: wallet }
        { count: (+ current-count u1) }
      )
    )
    
    true
  )
)

;; Update payroll run status
(define-private (update-payroll-status (payroll-id uint) (results (tuple (successful uint) (failed uint))))
  (let ((payroll (unwrap! (map-get? payroll-runs { payroll-id: payroll-id }) false)))
    (map-set payroll-runs
      { payroll-id: payroll-id }
      (merge payroll {
        status: (if (is-eq (get failed results) u0) STATUS-COMPLETED STATUS-FAILED),
        successful-payments: (get successful results),
        failed-payments: (get failed results),
        processed-at: stacks-block-height
      })
    )
    true
  )
)

;; Check if user is emergency contact
(define-private (is-emergency-contact (user principal))
  (match (map-get? emergency-contacts { contact: user })
    some-contact (get authorized some-contact)
    false
  )
)

;; Read-only functions

;; Get payroll run information
(define-read-only (get-payroll-run (payroll-id uint))
  (map-get? payroll-runs { payroll-id: payroll-id })
)

;; Get payment record
(define-read-only (get-payment-record (payroll-id uint) (employee-id uint))
  (map-get? payment-records { payroll-id: payroll-id, employee-id: employee-id })
)

;; Get employee payment history
(define-read-only (get-employee-payment-history (wallet principal) (payment-index uint))
  (map-get? employee-payment-history { employee-wallet: wallet, payment-index: payment-index })
)

;; Get employee payment count
(define-read-only (get-employee-payment-count (wallet principal))
  (match (map-get? employee-payment-counts { employee-wallet: wallet })
    some-count (get count some-count)
    u0
  )
)

;; Get contract balance
(define-read-only (get-contract-balance)
  (var-get contract-balance)
)

;; Get total payrolls processed
(define-read-only (get-total-payrolls)
  (var-get total-payrolls)
)

;; Get total payments made
(define-read-only (get-total-payments)
  (var-get total-payments)
)

;; Check if payroll is locked
(define-read-only (is-payroll-locked)
  (var-get payroll-locked)
)

;; Get fund deposit information
(define-read-only (get-fund-deposit (deposit-id uint))
  (map-get? fund-deposits { deposit-id: deposit-id })
)

;; Get total fees collected
(define-read-only (get-total-fees-collected)
  (var-get total-fees-collected)
)

