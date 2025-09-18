;; Employee Registry - Paychain Employee Management Contract
;; Manages employee profiles, registration, and employment data

;; Error codes
(define-constant ERR-NOT-AUTHORIZED (err u100))
(define-constant ERR-EMPLOYEE-EXISTS (err u101))
(define-constant ERR-EMPLOYEE-NOT-FOUND (err u102))
(define-constant ERR-INVALID-SALARY (err u103))
(define-constant ERR-COMPANY-NOT-INITIALIZED (err u104))
(define-constant ERR-INVALID-PARAMETERS (err u105))
(define-constant ERR-EMPLOYEE-INACTIVE (err u106))
(define-constant ERR-INSUFFICIENT-PERMISSIONS (err u107))
(define-constant ERR-INVALID-STATUS (err u108))
(define-constant ERR-SALARY-UPDATE-FAILED (err u109))

;; Constants
(define-constant CONTRACT-OWNER tx-sender)
(define-constant MIN-SALARY u100000)  ;; 0.1 STX minimum salary
(define-constant MAX-SALARY u100000000000)  ;; 100,000 STX maximum salary
(define-constant COMPANY-NAME-MAX-LENGTH u100)

;; Employment status constants
(define-constant STATUS-ACTIVE u1)
(define-constant STATUS-INACTIVE u2)
(define-constant STATUS-TERMINATED u3)
(define-constant STATUS-ON-LEAVE u4)

;; Data variables
(define-data-var next-employee-id uint u1)
(define-data-var total-employees uint u0)
(define-data-var total-active-employees uint u0)
(define-data-var company-initialized bool false)
(define-data-var company-name (string-ascii 100) "")

;; Company information
(define-map company-info
  { company-id: uint }
  {
    name: (string-ascii 100),
    owner: principal,
    created-at: uint,
    total-employees: uint,
    payroll-balance: uint
  }
)

;; Employee profiles
(define-map employees
  { employee-id: uint }
  {
    wallet: principal,
    name: (string-ascii 100),
    position: (string-ascii 100),
    salary: uint,
    status: uint,
    hire-date: uint,
    last-payment: uint,
    total-payments: uint,
    payment-count: uint
  }
)

;; Employee wallet to ID mapping
(define-map employee-wallets
  { wallet: principal }
  { employee-id: uint }
)

;; Employee ID to wallet mapping
(define-map employee-ids
  { employee-id: uint }
  { wallet: principal }
)

;; Company administrators
(define-map company-admins
  { admin: principal }
  { authorized: bool, added-at: uint }
)

;; Employment history tracking
(define-map employment-history
  { employee-id: uint, history-index: uint }
  {
    action: (string-ascii 50),
    old-value: uint,
    new-value: uint,
    timestamp: uint,
    updated-by: principal
  }
)

;; Track history count per employee
(define-map employee-history-count
  { employee-id: uint }
  { count: uint }
)

;; Department mapping
(define-map departments
  { department-id: uint }
  {
    name: (string-ascii 50),
    manager: (optional principal),
    employee-count: uint,
    budget: uint
  }
)

;; Employee department assignments
(define-map employee-departments
  { employee-id: uint }
  { department-id: uint }
)

;; Public Functions

;; Initialize company payroll system
(define-public (initialize-company (name (string-ascii 100)))
  (begin
    (asserts! (not (var-get company-initialized)) ERR-COMPANY-NOT-INITIALIZED)
    (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-NOT-AUTHORIZED)
    (asserts! (> (len name) u0) ERR-INVALID-PARAMETERS)
    
    ;; Set company information
    (var-set company-initialized true)
    (var-set company-name name)
    
    ;; Create company record
    (map-set company-info
      { company-id: u1 }
      {
        name: name,
        owner: tx-sender,
        created-at: stacks-block-height,
        total-employees: u0,
        payroll-balance: u0
      }
    )
    
    ;; Add contract owner as admin
    (map-set company-admins
      { admin: tx-sender }
      { authorized: true, added-at: stacks-block-height }
    )
    
    (ok true)
  )
)

;; Add new employee to registry
(define-public (add-employee (wallet principal)
                           (name (string-ascii 100))
                           (position (string-ascii 100))
                           (salary uint))
  (let ((employee-id (var-get next-employee-id)))
    ;; Validation checks
    (asserts! (var-get company-initialized) ERR-COMPANY-NOT-INITIALIZED)
    (asserts! (is-authorized-admin tx-sender) ERR-NOT-AUTHORIZED)
    (asserts! (>= salary MIN-SALARY) ERR-INVALID-SALARY)
    (asserts! (<= salary MAX-SALARY) ERR-INVALID-SALARY)
    (asserts! (> (len name) u0) ERR-INVALID-PARAMETERS)
    (asserts! (> (len position) u0) ERR-INVALID-PARAMETERS)
    (asserts! (is-none (map-get? employee-wallets { wallet: wallet })) ERR-EMPLOYEE-EXISTS)
    
    ;; Create employee record
    (map-set employees
      { employee-id: employee-id }
      {
        wallet: wallet,
        name: name,
        position: position,
        salary: salary,
        status: STATUS-ACTIVE,
        hire-date: stacks-block-height,
        last-payment: u0,
        total-payments: u0,
        payment-count: u0
      }
    )
    
    ;; Create wallet mappings
    (map-set employee-wallets
      { wallet: wallet }
      { employee-id: employee-id }
    )
    
    (map-set employee-ids
      { employee-id: employee-id }
      { wallet: wallet }
    )
    
    ;; Initialize employment history
    (map-set employee-history-count
      { employee-id: employee-id }
      { count: u0 }
    )
    
    ;; Record employment action
    (record-employment-history employee-id "HIRED" u0 salary)
    
    ;; Update counters
    (var-set next-employee-id (+ employee-id u1))
    (var-set total-employees (+ (var-get total-employees) u1))
    (var-set total-active-employees (+ (var-get total-active-employees) u1))
    
    (ok employee-id)
  )
)

;; Update employee salary
(define-public (update-salary (employee-id uint) (new-salary uint))
  (let ((employee (unwrap! (map-get? employees { employee-id: employee-id }) ERR-EMPLOYEE-NOT-FOUND)))
    ;; Validation checks
    (asserts! (var-get company-initialized) ERR-COMPANY-NOT-INITIALIZED)
    (asserts! (is-authorized-admin tx-sender) ERR-NOT-AUTHORIZED)
    (asserts! (>= new-salary MIN-SALARY) ERR-INVALID-SALARY)
    (asserts! (<= new-salary MAX-SALARY) ERR-INVALID-SALARY)
    (asserts! (is-eq (get status employee) STATUS-ACTIVE) ERR-EMPLOYEE-INACTIVE)
    
    ;; Record salary change history
    (record-employment-history employee-id "SALARY_UPDATE" (get salary employee) new-salary)
    
    ;; Update employee record
    (map-set employees
      { employee-id: employee-id }
      (merge employee { salary: new-salary })
    )
    
    (ok new-salary)
  )
)

;; Update employee status
(define-public (update-employee-status (employee-id uint) (new-status uint))
  (let ((employee (unwrap! (map-get? employees { employee-id: employee-id }) ERR-EMPLOYEE-NOT-FOUND)))
    ;; Validation checks
    (asserts! (var-get company-initialized) ERR-COMPANY-NOT-INITIALIZED)
    (asserts! (is-authorized-admin tx-sender) ERR-NOT-AUTHORIZED)
    (asserts! (or (is-eq new-status STATUS-ACTIVE)
                  (is-eq new-status STATUS-INACTIVE)
                  (is-eq new-status STATUS-TERMINATED)
                  (is-eq new-status STATUS-ON-LEAVE)) ERR-INVALID-STATUS)
    
    ;; Update active employee count
    (if (and (is-eq (get status employee) STATUS-ACTIVE)
             (not (is-eq new-status STATUS-ACTIVE)))
      (var-set total-active-employees (- (var-get total-active-employees) u1))
      (if (and (not (is-eq (get status employee) STATUS-ACTIVE))
               (is-eq new-status STATUS-ACTIVE))
        (var-set total-active-employees (+ (var-get total-active-employees) u1))
        false
      )
    )
    
    ;; Record status change history
    (record-employment-history employee-id "STATUS_UPDATE" (get status employee) new-status)
    
    ;; Update employee record
    (map-set employees
      { employee-id: employee-id }
      (merge employee { status: new-status })
    )
    
    (ok new-status)
  )
)

;; Add company administrator
(define-public (add-admin (new-admin principal))
  (begin
    (asserts! (var-get company-initialized) ERR-COMPANY-NOT-INITIALIZED)
    (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-NOT-AUTHORIZED)
    (asserts! (not (is-eq new-admin CONTRACT-OWNER)) ERR-INVALID-PARAMETERS)
    
    (map-set company-admins
      { admin: new-admin }
      { authorized: true, added-at: stacks-block-height }
    )
    
    (ok true)
  )
)

;; Remove company administrator
(define-public (remove-admin (admin principal))
  (begin
    (asserts! (var-get company-initialized) ERR-COMPANY-NOT-INITIALIZED)
    (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-NOT-AUTHORIZED)
    (asserts! (not (is-eq admin CONTRACT-OWNER)) ERR-INVALID-PARAMETERS)
    
    (map-delete company-admins { admin: admin })
    
    (ok true)
  )
)

;; Private helper functions

;; Check if user is authorized admin
(define-private (is-authorized-admin (user principal))
  (or (is-eq user CONTRACT-OWNER)
      (match (map-get? company-admins { admin: user })
        some-admin (get authorized some-admin)
        false
      )
  )
)

;; Record employment history
(define-private (record-employment-history (employee-id uint) (action (string-ascii 50)) (old-value uint) (new-value uint))
  (let ((current-count (match (map-get? employee-history-count { employee-id: employee-id })
                        some-count (get count some-count)
                        u0)))
    (map-set employment-history
      { employee-id: employee-id, history-index: current-count }
      {
        action: action,
        old-value: old-value,
        new-value: new-value,
        timestamp: stacks-block-height,
        updated-by: tx-sender
      }
    )
    
    (map-set employee-history-count
      { employee-id: employee-id }
      { count: (+ current-count u1) }
    )
    
    true
  )
)

;; Read-only functions

;; Get employee information
(define-read-only (get-employee (employee-id uint))
  (map-get? employees { employee-id: employee-id })
)

;; Get employee by wallet address
(define-read-only (get-employee-by-wallet (wallet principal))
  (match (map-get? employee-wallets { wallet: wallet })
    some-mapping (map-get? employees { employee-id: (get employee-id some-mapping) })
    none
  )
)

;; Get employee ID by wallet
(define-read-only (get-employee-id (wallet principal))
  (map-get? employee-wallets { wallet: wallet })
)

;; Get company information
(define-read-only (get-company-info)
  (map-get? company-info { company-id: u1 })
)

;; Get total employee count
(define-read-only (get-total-employees)
  (var-get total-employees)
)

;; Get active employee count
(define-read-only (get-active-employees)
  (var-get total-active-employees)
)

;; Check if company is initialized
(define-read-only (is-company-initialized)
  (var-get company-initialized)
)

;; Check if user is admin
(define-read-only (is-admin (user principal))
  (is-authorized-admin user)
)

;; Get employment history
(define-read-only (get-employment-history (employee-id uint) (history-index uint))
  (map-get? employment-history { employee-id: employee-id, history-index: history-index })
)

;; Get employment history count
(define-read-only (get-history-count (employee-id uint))
  (match (map-get? employee-history-count { employee-id: employee-id })
    some-count (get count some-count)
    u0
  )
)

;; Validate employee status
(define-read-only (is-employee-active (employee-id uint))
  (match (map-get? employees { employee-id: employee-id })
    some-employee (is-eq (get status some-employee) STATUS-ACTIVE)
    false
  )
)

;; Get next employee ID
(define-read-only (get-next-employee-id)
  (var-get next-employee-id)
)

