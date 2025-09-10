;; HealthChain Pro: Comprehensive Healthcare Claims Management System Contract
;; An advanced blockchain-based platform that streamlines healthcare insurance workflows
;; by automating claim processing, facilitating secure multi-party payments between
;; patients, healthcare providers, and insurance companies, while maintaining transparent
;; audit trails and emergency backup funding mechanisms for critical healthcare services

;; System configuration constants
(define-constant contract-owner tx-sender)
(define-constant daily-block-count u144)
(define-constant max-text-length u100)
(define-constant max-identifier-length u50)
(define-constant max-coverage-type-count u10)
(define-constant max-rejection-message-length u200)

;; Error code definitions for comprehensive error handling
(define-constant ERR-OWNER-ONLY (err u100))
(define-constant ERR-NOT-FOUND (err u101))
(define-constant ERR-ALREADY-EXISTS (err u102))
(define-constant ERR-INSUFFICIENT-FUNDS (err u103))
(define-constant ERR-INVALID-AMOUNT (err u104))
(define-constant ERR-ACCESS-DENIED (err u105))
(define-constant ERR-SYSTEM-DISABLED (err u106))
(define-constant ERR-EXPIRED-CLAIM (err u107))
(define-constant ERR-CLAIM-PROCESSED (err u108))
(define-constant ERR-COVERAGE-EXCEEDED (err u109))
(define-constant ERR-PROVIDER-UNVERIFIED (err u110))
(define-constant ERR-INVALID-INPUT (err u111))
(define-constant ERR-PAYMENT-FAILED (err u112))
(define-constant ERR-EMERGENCY-FUNDS-EMPTY (err u113))

;; Core system state variables
(define-data-var is-system-active bool true)
(define-data-var emergency-fund-total uint u0)
(define-data-var patient-id-counter uint u1)
(define-data-var provider-id-counter uint u1)
(define-data-var claim-id-counter uint u1)
(define-data-var payment-id-counter uint u1)

;; Patient information storage with comprehensive coverage tracking
(define-map patient-records
    { patient-id: uint }
    {
        wallet-address: principal,
        patient-name: (string-ascii 100),
        policy-number: (string-ascii 50),
        coverage-limit: uint,
        coverage-used: uint,
        is-active: bool,
        registered-at-block: uint
    }
)

;; Healthcare provider registry with credential verification
(define-map healthcare-provider-registry
    { provider-id: uint }
    {
        provider-wallet: principal,
        business-name: (string-ascii 100),
        license-number: (string-ascii 50),
        specialty: (string-ascii 50),
        is-verified: bool,
        is-active: bool,
        registered-at-block: uint
    }
)

;; Insurance company database with supported services
(define-map insurance-company-database
    { company-code: (string-ascii 50) }
    {
        company-name: (string-ascii 100),
        company-wallet: principal,
        coverage-types: (list 10 (string-ascii 50)),
        is-active: bool
    }
)

;; Claims processing system with detailed tracking
(define-map medical-claims-registry
    { claim-id: uint }
    {
        patient-id: uint,
        provider-id: uint,
        insurance-company: (string-ascii 50),
        service-description: (string-ascii 100),
        claim-amount: uint,
        status: (string-ascii 20),
        submitted-at-block: uint,
        processed-at-block: (optional uint),
        expires-at-block: uint,
        approved-amount: (optional uint),
        rejection-reason: (optional (string-ascii 200))
    }
)

;; Payment transaction ledger with comprehensive tracking
(define-map payment-transaction-ledger
    { payment-id: uint }
    {
        claim-id: uint,
        payer-wallet: principal,
        recipient-wallet: principal,
        payment-amount: uint,
        transaction-type: (string-ascii 20),
        payment-status: (string-ascii 20),
        created-at-block: uint,
        executed-at-block: (optional uint)
    }
)

;; Efficient wallet-to-ID lookup mappings
(define-map patient-wallet-to-id principal uint)
(define-map provider-wallet-to-id principal uint)

;; Administrative access control mapping
(define-map authorized-administrators principal bool)

;; Input validation helper functions
(define-private (is-valid-text-input (text-input (string-ascii 100)))
    (and 
        (> (len text-input) u0) 
        (<= (len text-input) max-text-length)
    )
)

(define-private (is-valid-identifier-input (identifier-input (string-ascii 50)))
    (and 
        (> (len identifier-input) u0) 
        (<= (len identifier-input) max-identifier-length)
    )
)

(define-private (is-valid-wallet-address (wallet principal))
    (not (is-eq wallet (as-contract tx-sender)))
)

(define-private (is-positive-amount (amount uint))
    (> amount u0)
)

(define-private (has-coverage-types (types (list 10 (string-ascii 50))))
    (> (len types) u0)
)

;; Authorization and access control functions
(define-private (is-contract-owner)
    (is-eq tx-sender contract-owner)
)

(define-private (has-admin-privileges)
    (or 
        (is-contract-owner)
        (default-to false (map-get? authorized-administrators tx-sender))
    )
)

(define-private (is-system-operational)
    (var-get is-system-active)
)

;; Administrative management functions for system control
(define-public (add-system-administrator (new-admin-wallet principal))
    (begin
        (asserts! (is-contract-owner) ERR-OWNER-ONLY)
        (asserts! (is-valid-wallet-address new-admin-wallet) ERR-INVALID-INPUT)
        (ok (map-set authorized-administrators new-admin-wallet true))
    )
)

(define-public (remove-system-administrator (admin-wallet principal))
    (begin
        (asserts! (is-contract-owner) ERR-OWNER-ONLY)
        (asserts! (is-valid-wallet-address admin-wallet) ERR-INVALID-INPUT)
        (ok (map-delete authorized-administrators admin-wallet))
    )
)

(define-public (toggle-system-status)
    (begin
        (asserts! (is-contract-owner) ERR-OWNER-ONLY)
        (ok (var-set is-system-active (not (var-get is-system-active))))
    )
)

(define-public (deposit-emergency-funds)
    (begin
        (asserts! (has-admin-privileges) ERR-ACCESS-DENIED)
        (asserts! (is-system-operational) ERR-SYSTEM-DISABLED)
        (let ((deposit-amount (stx-get-balance tx-sender)))
            (asserts! (is-positive-amount deposit-amount) ERR-INVALID-AMOUNT)
            (try! (stx-transfer? deposit-amount tx-sender (as-contract tx-sender)))
            (ok (var-set emergency-fund-total (+ (var-get emergency-fund-total) deposit-amount)))
        )
    )
)

;; Patient registration and management system
(define-public (register-patient
    (patient-full-name (string-ascii 100))
    (insurance-policy-number (string-ascii 50))
    (total-coverage-amount uint)
)
    (begin
        (asserts! (is-system-operational) ERR-SYSTEM-DISABLED)
        (asserts! (is-none (map-get? patient-wallet-to-id tx-sender)) ERR-ALREADY-EXISTS)
        (asserts! (is-valid-text-input patient-full-name) ERR-INVALID-INPUT)
        (asserts! (is-valid-identifier-input insurance-policy-number) ERR-INVALID-INPUT)
        (asserts! (is-positive-amount total-coverage-amount) ERR-INVALID-AMOUNT)
        
        (let ((new-patient-id (var-get patient-id-counter)))
            (map-set patient-records
                { patient-id: new-patient-id }
                {
                    wallet-address: tx-sender,
                    patient-name: patient-full-name,
                    policy-number: insurance-policy-number,
                    coverage-limit: total-coverage-amount,
                    coverage-used: u0,
                    is-active: true,
                    registered-at-block: stacks-block-height
                }
            )
            (map-set patient-wallet-to-id tx-sender new-patient-id)
            (var-set patient-id-counter (+ new-patient-id u1))
            (ok new-patient-id)
        )
    )
)

(define-public (update-patient-coverage-limit
    (patient-id uint)
    (new-coverage-limit uint)
)
    (begin
        (asserts! (has-admin-privileges) ERR-ACCESS-DENIED)
        (asserts! (is-system-operational) ERR-SYSTEM-DISABLED)
        (asserts! (is-positive-amount patient-id) ERR-INVALID-INPUT)
        (asserts! (is-positive-amount new-coverage-limit) ERR-INVALID-AMOUNT)
        
        (match (map-get? patient-records { patient-id: patient-id })
            existing-patient-record
            (begin
                (map-set patient-records
                    { patient-id: patient-id }
                    (merge existing-patient-record { coverage-limit: new-coverage-limit })
                )
                (ok true)
            )
            ERR-NOT-FOUND
        )
    )
)

;; Healthcare provider registration and verification system
(define-public (register-healthcare-provider
    (provider-name (string-ascii 100))
    (medical-license (string-ascii 50))
    (medical-specialty (string-ascii 50))
)
    (begin
        (asserts! (is-system-operational) ERR-SYSTEM-DISABLED)
        (asserts! (is-none (map-get? provider-wallet-to-id tx-sender)) ERR-ALREADY-EXISTS)
        (asserts! (is-valid-text-input provider-name) ERR-INVALID-INPUT)
        (asserts! (is-valid-identifier-input medical-license) ERR-INVALID-INPUT)
        (asserts! (is-valid-identifier-input medical-specialty) ERR-INVALID-INPUT)
        
        (let ((new-provider-id (var-get provider-id-counter)))
            (map-set healthcare-provider-registry
                { provider-id: new-provider-id }
                {
                    provider-wallet: tx-sender,
                    business-name: provider-name,
                    license-number: medical-license,
                    specialty: medical-specialty,
                    is-verified: false,
                    is-active: true,
                    registered-at-block: stacks-block-height
                }
            )
            (map-set provider-wallet-to-id tx-sender new-provider-id)
            (var-set provider-id-counter (+ new-provider-id u1))
            (ok new-provider-id)
        )
    )
)

(define-public (verify-provider-credentials (provider-id uint))
    (begin
        (asserts! (has-admin-privileges) ERR-ACCESS-DENIED)
        (asserts! (is-system-operational) ERR-SYSTEM-DISABLED)
        (asserts! (is-positive-amount provider-id) ERR-INVALID-INPUT)
        
        (match (map-get? healthcare-provider-registry { provider-id: provider-id })
            existing-provider-record
            (begin
                (map-set healthcare-provider-registry
                    { provider-id: provider-id }
                    (merge existing-provider-record { is-verified: true })
                )
                (ok true)
            )
            ERR-NOT-FOUND
        )
    )
)

;; Insurance company management system
(define-public (register-insurance-company
    (company-identifier (string-ascii 50))
    (company-name (string-ascii 100))
    (supported-coverage-types (list 10 (string-ascii 50)))
)
    (begin
        (asserts! (has-admin-privileges) ERR-ACCESS-DENIED)
        (asserts! (is-system-operational) ERR-SYSTEM-DISABLED)
        (asserts! (is-valid-identifier-input company-identifier) ERR-INVALID-INPUT)
        (asserts! (is-valid-text-input company-name) ERR-INVALID-INPUT)
        (asserts! (has-coverage-types supported-coverage-types) ERR-INVALID-INPUT)
        (asserts! (is-none (map-get? insurance-company-database { company-code: company-identifier })) ERR-ALREADY-EXISTS)
        
        (map-set insurance-company-database
            { company-code: company-identifier }
            {
                company-name: company-name,
                company-wallet: tx-sender,
                coverage-types: supported-coverage-types,
                is-active: true
            }
        )
        (ok true)
    )
)

;; Medical claims submission and processing system
(define-public (submit-medical-claim
    (patient-id uint)
    (provider-id uint)
    (insurance-company-code (string-ascii 50))
    (service-description (string-ascii 100))
    (claim-amount uint)
)
    (begin
        (asserts! (is-system-operational) ERR-SYSTEM-DISABLED)
        (asserts! (is-positive-amount patient-id) ERR-INVALID-INPUT)
        (asserts! (is-positive-amount provider-id) ERR-INVALID-INPUT)
        (asserts! (is-valid-identifier-input insurance-company-code) ERR-INVALID-INPUT)
        (asserts! (is-valid-text-input service-description) ERR-INVALID-INPUT)
        (asserts! (is-positive-amount claim-amount) ERR-INVALID-AMOUNT)
        
        ;; Verify provider authorization
        (let ((provider-wallet (unwrap! (map-get? provider-wallet-to-id tx-sender) ERR-ACCESS-DENIED)))
            (asserts! (is-eq provider-wallet provider-id) ERR-ACCESS-DENIED)
        )
        
        ;; Verify provider credentials
        (let ((provider-info (unwrap! (map-get? healthcare-provider-registry { provider-id: provider-id }) ERR-NOT-FOUND)))
            (asserts! (get is-verified provider-info) ERR-PROVIDER-UNVERIFIED)
        )
        
        ;; Verify patient coverage availability
        (match (map-get? patient-records { patient-id: patient-id })
            patient-info
            (begin
                (asserts! (>= (- (get coverage-limit patient-info) (get coverage-used patient-info)) claim-amount) ERR-COVERAGE-EXCEEDED)
                
                (let ((new-claim-id (var-get claim-id-counter)))
                    (map-set medical-claims-registry
                        { claim-id: new-claim-id }
                        {
                            patient-id: patient-id,
                            provider-id: provider-id,
                            insurance-company: insurance-company-code,
                            service-description: service-description,
                            claim-amount: claim-amount,
                            status: "pending",
                            submitted-at-block: stacks-block-height,
                            processed-at-block: none,
                            expires-at-block: (+ stacks-block-height daily-block-count),
                            approved-amount: none,
                            rejection-reason: none
                        }
                    )
                    (var-set claim-id-counter (+ new-claim-id u1))
                    (ok new-claim-id)
                )
            )
            ERR-NOT-FOUND
        )
    )
)

(define-public (process-medical-claim
    (claim-id uint)
    (is-approved bool)
    (approved-amount (optional uint))
    (rejection-message (optional (string-ascii 200)))
)
    (begin
        (asserts! (has-admin-privileges) ERR-ACCESS-DENIED)
        (asserts! (is-system-operational) ERR-SYSTEM-DISABLED)
        (asserts! (is-positive-amount claim-id) ERR-INVALID-INPUT)
        
        (match (map-get? medical-claims-registry { claim-id: claim-id })
            existing-claim
            (begin
                (asserts! (is-eq (get status existing-claim) "pending") ERR-CLAIM-PROCESSED)
                (asserts! (<= stacks-block-height (get expires-at-block existing-claim)) ERR-EXPIRED-CLAIM)
                
                (let ((final-status (if is-approved "approved" "rejected")))
                    (map-set medical-claims-registry
                        { claim-id: claim-id }
                        (merge existing-claim {
                            status: final-status,
                            processed-at-block: (some stacks-block-height),
                            approved-amount: approved-amount,
                            rejection-reason: rejection-message
                        })
                    )
                    
                    ;; Create payment record if approved
                    (if is-approved
                        (match approved-amount
                            payment-amount
                            (begin
                                (try! (create-payment-record claim-id payment-amount))
                                true
                            )
                            (begin
                                (try! (create-payment-record claim-id (get claim-amount existing-claim)))
                                true
                            )
                        )
                        true
                    )
                    (ok true)
                )
            )
            ERR-NOT-FOUND
        )
    )
)

;; Payment processing and execution system
(define-private (create-payment-record (claim-id uint) (payment-amount uint))
    (begin
        (match (map-get? medical-claims-registry { claim-id: claim-id })
            claim-data
            (begin
                (let ((new-payment-id (var-get payment-id-counter))
                      (patient-info (unwrap! (map-get? patient-records { patient-id: (get patient-id claim-data) }) ERR-NOT-FOUND))
                      (provider-info (unwrap! (map-get? healthcare-provider-registry { provider-id: (get provider-id claim-data) }) ERR-NOT-FOUND))
                      (insurance-info (unwrap! (map-get? insurance-company-database { company-code: (get insurance-company claim-data) }) ERR-NOT-FOUND)))
                    
                    (map-set payment-transaction-ledger
                        { payment-id: new-payment-id }
                        {
                            claim-id: claim-id,
                            payer-wallet: (get company-wallet insurance-info),
                            recipient-wallet: (get provider-wallet provider-info),
                            payment-amount: payment-amount,
                            transaction-type: "insurance-payment",
                            payment-status: "pending",
                            created-at-block: stacks-block-height,
                            executed-at-block: none
                        }
                    )
                    
                    ;; Update patient coverage utilization
                    (map-set patient-records
                        { patient-id: (get patient-id claim-data) }
                        (merge patient-info { coverage-used: (+ (get coverage-used patient-info) payment-amount) })
                    )
                    
                    (var-set payment-id-counter (+ new-payment-id u1))
                    (ok new-payment-id)
                )
            )
            ERR-NOT-FOUND
        )
    )
)

(define-public (execute-payment (payment-id uint))
    (begin
        (asserts! (is-system-operational) ERR-SYSTEM-DISABLED)
        (asserts! (is-positive-amount payment-id) ERR-INVALID-INPUT)
        
        (match (map-get? payment-transaction-ledger { payment-id: payment-id })
            payment-info
            (begin
                (asserts! (is-eq (get payment-status payment-info) "pending") ERR-CLAIM-PROCESSED)
                (asserts! (is-eq tx-sender (get payer-wallet payment-info)) ERR-ACCESS-DENIED)
                
                (try! (stx-transfer? (get payment-amount payment-info) tx-sender (get recipient-wallet payment-info)))
                
                (map-set payment-transaction-ledger
                    { payment-id: payment-id }
                    (merge payment-info {
                        payment-status: "completed",
                        executed-at-block: (some stacks-block-height)
                    })
                )
                
                (ok true)
            )
            ERR-NOT-FOUND
        )
    )
)

(define-public (execute-emergency-payment (payment-id uint))
    (begin
        (asserts! (has-admin-privileges) ERR-ACCESS-DENIED)
        (asserts! (is-system-operational) ERR-SYSTEM-DISABLED)
        (asserts! (is-positive-amount payment-id) ERR-INVALID-INPUT)
        
        (match (map-get? payment-transaction-ledger { payment-id: payment-id })
            payment-info
            (begin
                (asserts! (is-eq (get payment-status payment-info) "pending") ERR-CLAIM-PROCESSED)
                (asserts! (>= (var-get emergency-fund-total) (get payment-amount payment-info)) ERR-EMERGENCY-FUNDS-EMPTY)
                
                (try! (as-contract (stx-transfer? (get payment-amount payment-info) tx-sender (get recipient-wallet payment-info))))
                
                (var-set emergency-fund-total (- (var-get emergency-fund-total) (get payment-amount payment-info)))
                
                (map-set payment-transaction-ledger
                    { payment-id: payment-id }
                    (merge payment-info {
                        payment-status: "emergency-completed",
                        executed-at-block: (some stacks-block-height)
                    })
                )
                
                (ok true)
            )
            ERR-NOT-FOUND
        )
    )
)

;; Data retrieval functions for system information
(define-read-only (get-patient-information (patient-id uint))
    (map-get? patient-records { patient-id: patient-id })
)

(define-read-only (get-provider-information (provider-id uint))
    (map-get? healthcare-provider-registry { provider-id: provider-id })
)

(define-read-only (get-claim-details (claim-id uint))
    (map-get? medical-claims-registry { claim-id: claim-id })
)

(define-read-only (get-payment-details (payment-id uint))
    (map-get? payment-transaction-ledger { payment-id: payment-id })
)

(define-read-only (get-patient-id-by-wallet (wallet principal))
    (map-get? patient-wallet-to-id wallet)
)

(define-read-only (get-provider-id-by-wallet (wallet principal))
    (map-get? provider-wallet-to-id wallet)
)

(define-read-only (get-insurance-company-information (company-code (string-ascii 50)))
    (map-get? insurance-company-database { company-code: company-code })
)

(define-read-only (get-system-metrics)
    {
        system-active: (var-get is-system-active),
        total-patients: (- (var-get patient-id-counter) u1),
        total-providers: (- (var-get provider-id-counter) u1),
        total-claims: (- (var-get claim-id-counter) u1),
        total-payments: (- (var-get payment-id-counter) u1),
        emergency-fund-balance: (var-get emergency-fund-total)
    }
)

;; Utility functions for calculations and status checks
(define-read-only (calculate-remaining-coverage (patient-id uint))
    (match (map-get? patient-records { patient-id: patient-id })
        patient-data
        (some (- (get coverage-limit patient-data) (get coverage-used patient-data)))
        none
    )
)

(define-read-only (is-claim-expired (claim-id uint))
    (match (map-get? medical-claims-registry { claim-id: claim-id })
        claim-data
        (some (> stacks-block-height (get expires-at-block claim-data)))
        none
    )
)

(define-read-only (get-pending-payments-for-wallet (wallet principal))
    (let ((payment-query-placeholder (list)))
        (ok "Enhanced payment querying requires additional blockchain indexing capabilities")
    )
)