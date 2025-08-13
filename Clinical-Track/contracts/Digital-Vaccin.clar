;; VaxChain: Comprehensive Vaccine Supply Chain & Immunization Tracking System
;; 
;; Description:
;; A comprehensive blockchain-based solution for pharmaceutical vaccine supply chain management,
;; cold-chain monitoring, patient immunization tracking, and regulatory compliance. This system
;; enables healthcare organizations to maintain complete transparency and traceability from
;; vaccine manufacturing through patient administration, ensuring safety, authenticity, and
;; compliance with healthcare regulations.
;;
;; Key Features:
;; - End-to-end pharmaceutical supply chain visibility and batch tracking
;; - Automated cold-chain temperature monitoring and breach alerts
;; - Patient immunization records with multi-dose scheduling validation
;; - Healthcare provider credential verification and role-based access
;; - Distributed inventory management across healthcare facilities
;; - Regulatory audit trails and compliance reporting
;; - Vaccine authenticity verification and anti-counterfeiting measures
;; - Adverse event tracking and pharmacovigilance integration

;; SYSTEM ADMINISTRATION & GOVERNANCE

(define-data-var contract-administrator principal tx-sender)

;; ERROR CODE DEFINITIONS

(define-constant ERR-UNAUTHORIZED-ACCESS (err u100))
(define-constant ERR-INVALID-BATCH-DATA (err u101))
(define-constant ERR-BATCH-ALREADY-EXISTS (err u102))
(define-constant ERR-BATCH-NOT-FOUND (err u103))
(define-constant ERR-INSUFFICIENT-INVENTORY (err u104))
(define-constant ERR-INVALID-PATIENT-DATA (err u105))
(define-constant ERR-DUPLICATE-VACCINATION-RECORD (err u106))
(define-constant ERR-TEMPERATURE-BREACH-VIOLATION (err u107))
(define-constant ERR-VACCINE-BATCH-EXPIRED (err u108))
(define-constant ERR-FACILITY-NOT-REGISTERED (err u109))
(define-constant ERR-DOSE-LIMIT-EXCEEDED (err u110))
(define-constant ERR-DOSE-INTERVAL-TOO-SHORT (err u111))
(define-constant ERR-ADMIN-PRIVILEGES-REQUIRED (err u112))
(define-constant ERR-INVALID-INPUT-FORMAT (err u113))
(define-constant ERR-INVALID-EXPIRATION-TIMESTAMP (err u114))
(define-constant ERR-INVALID-STORAGE-CONFIGURATION (err u115))
(define-constant ERR-INVALID-WALLET-ADDRESS (err u116))
(define-constant ERR-SELF-ASSIGNMENT-NOT-ALLOWED (err u117))

;; SYSTEM CONFIGURATION PARAMETERS

(define-constant min-cold-chain-temperature (- 70))
(define-constant max-cold-chain-temperature 8)
(define-constant min-dose-interval-blocks u21)
(define-constant max-patient-doses u4)
(define-constant min-string-length u1)
(define-constant max-cold-chain-violations u2)
(define-constant current-block-height block-height)

;; CORE DATA STRUCTURES

;; Vaccine Batch Information Registry
(define-map vaccine-batch-database
    { batch-id: (string-ascii 32) }
    {
        manufacturer-name: (string-ascii 50),
        product-name: (string-ascii 50),
        production-date: uint,
        expiry-date: uint,
        remaining-doses: uint,
        storage-temperature: int,
        batch-status: (string-ascii 20),
        cold-chain-violations: uint,
        storage-location: (string-ascii 100),
        quality-notes: (string-ascii 500)
    }
)

;; Patient Immunization Records
(define-map patient-immunization-database
    { patient-id: (string-ascii 32) }
    {
        vaccination-history: (list 10 {
            batch-reference: (string-ascii 32),
            administration-timestamp: uint,
            vaccine-type: (string-ascii 50),
            dose-number: uint,
            administering-provider: principal,
            facility-location: (string-ascii 100),
            next-dose-due: (optional uint)
        }),
        total-doses-received: uint,
        adverse-events: (list 5 (string-ascii 200)),
        medical-exemptions: (optional (string-ascii 200))
    }
)

;; Healthcare Provider Credentials
(define-map healthcare-provider-database
    principal
    {
        provider-role: (string-ascii 20),
        affiliated-facility: (string-ascii 100),
        license-expiry: uint
    }
)

;; Healthcare Facility Registry
(define-map healthcare-facility-database
    (string-ascii 100)
    {
        facility-address: (string-ascii 200),
        storage-capacity: uint,
        current-stock-level: uint,
        temperature-logs: (list 100 {
            timestamp: uint,
            temperature-reading: int
        })
    }
)

;; VALIDATION HELPER FUNCTIONS

(define-private (is-contract-administrator)
    (is-eq tx-sender (var-get contract-administrator))
)

(define-private (validate-short-string (input-string (string-ascii 32)))
    (> (len input-string) min-string-length)
)

(define-private (validate-medium-string (input-string (string-ascii 50)))
    (> (len input-string) min-string-length)
)

(define-private (validate-long-string (input-string (string-ascii 100)))
    (> (len input-string) min-string-length)
)

(define-private (validate-extended-string (input-string (string-ascii 200)))
    (> (len input-string) min-string-length)
)

(define-private (validate-role-string (input-string (string-ascii 20)))
    (> (len input-string) min-string-length)
)

(define-private (is-future-timestamp (timestamp uint))
    (> timestamp current-block-height)
)

(define-private (is-positive-number (number uint))
    (> number u0)
)

(define-private (is-valid-principal (wallet-address principal))
    (not (is-eq wallet-address 'SP000000000000000000002Q6VF78))
)

(define-private (is-temperature-in-range (temperature int))
    (and (>= temperature min-cold-chain-temperature)
         (<= temperature max-cold-chain-temperature))
)

;; PUBLIC READ-ONLY FUNCTIONS

(define-read-only (get-contract-administrator)
    (ok (var-get contract-administrator))
)

(define-read-only (is-provider-certified (provider-wallet principal))
    (match (map-get? healthcare-provider-database provider-wallet)
        provider-info (>= (get license-expiry provider-info) current-block-height)
        false
    )
)

(define-read-only (get-vaccine-batch-info (batch-identifier (string-ascii 32)))
    (map-get? vaccine-batch-database {batch-id: batch-identifier})
)

(define-read-only (get-patient-immunization-record (patient-identifier (string-ascii 32)))
    (map-get? patient-immunization-database {patient-id: patient-identifier})
)

(define-read-only (get-facility-details (facility-name (string-ascii 100)))
    (map-get? healthcare-facility-database facility-name)
)

(define-read-only (is-batch-available-for-administration (batch-identifier (string-ascii 32)))
    (match (map-get? vaccine-batch-database {batch-id: batch-identifier})
        batch-info (and
            (is-eq (get batch-status batch-info) "active")
            (> (get remaining-doses batch-info) u0)
            (<= current-block-height (get expiry-date batch-info))
            (<= (get cold-chain-violations batch-info) max-cold-chain-violations))
        false
    )
)

;; ADMINISTRATIVE FUNCTIONS

(define-public (update-contract-administrator (new-admin-wallet principal))
    (begin
        (asserts! (is-contract-administrator) ERR-ADMIN-PRIVILEGES-REQUIRED)
        (asserts! (is-valid-principal new-admin-wallet) ERR-INVALID-WALLET-ADDRESS)
        (asserts! (not (is-eq tx-sender new-admin-wallet)) ERR-SELF-ASSIGNMENT-NOT-ALLOWED)
        (ok (var-set contract-administrator new-admin-wallet))
    )
)

(define-public (register-healthcare-provider
    (provider-wallet principal)
    (role-designation (string-ascii 20))
    (facility-name (string-ascii 100))
    (license-expiration uint))
    (begin
        (asserts! (is-contract-administrator) ERR-UNAUTHORIZED-ACCESS)
        (asserts! (is-valid-principal provider-wallet) ERR-INVALID-WALLET-ADDRESS)
        (asserts! (validate-role-string role-designation) ERR-INVALID-INPUT-FORMAT)
        (asserts! (validate-long-string facility-name) ERR-INVALID-INPUT-FORMAT)
        (asserts! (is-future-timestamp license-expiration) ERR-INVALID-EXPIRATION-TIMESTAMP)
        (ok (map-set healthcare-provider-database
            provider-wallet
            {
                provider-role: role-designation,
                affiliated-facility: facility-name,
                license-expiry: license-expiration
            }))
    )
)

(define-public (register-healthcare-facility
    (facility-name (string-ascii 100))
    (physical-address (string-ascii 200))
    (max-storage-capacity uint))
    (begin
        (asserts! (is-contract-administrator) ERR-UNAUTHORIZED-ACCESS)
        (asserts! (validate-long-string facility-name) ERR-INVALID-INPUT-FORMAT)
        (asserts! (validate-extended-string physical-address) ERR-INVALID-INPUT-FORMAT)
        (asserts! (is-positive-number max-storage-capacity) ERR-INVALID-STORAGE-CONFIGURATION)
        (ok (map-set healthcare-facility-database
            facility-name
            {
                facility-address: physical-address,
                storage-capacity: max-storage-capacity,
                current-stock-level: u0,
                temperature-logs: (list)
            }))
    )
)

;; VACCINE BATCH MANAGEMENT

(define-public (create-vaccine-batch
    (batch-identifier (string-ascii 32))
    (manufacturer (string-ascii 50))
    (product-type (string-ascii 50))
    (manufacturing-date uint)
    (expiration-date uint)
    (initial-dose-quantity uint)
    (current-temperature int)
    (storage-facility (string-ascii 100)))
    (begin
        (asserts! (is-provider-certified tx-sender) ERR-UNAUTHORIZED-ACCESS)
        (asserts! (validate-short-string batch-identifier) ERR-INVALID-INPUT-FORMAT)
        (asserts! (validate-medium-string manufacturer) ERR-INVALID-INPUT-FORMAT)
        (asserts! (validate-medium-string product-type) ERR-INVALID-INPUT-FORMAT)
        (asserts! (validate-long-string storage-facility) ERR-INVALID-INPUT-FORMAT)
        (asserts! (is-none (map-get? vaccine-batch-database {batch-id: batch-identifier})) 
                 ERR-BATCH-ALREADY-EXISTS)
        (asserts! (is-positive-number initial-dose-quantity) ERR-INVALID-BATCH-DATA)
        (asserts! (is-future-timestamp expiration-date) ERR-INVALID-EXPIRATION-TIMESTAMP)
        (asserts! (> expiration-date manufacturing-date) ERR-INVALID-BATCH-DATA)
        (asserts! (is-temperature-in-range current-temperature) ERR-TEMPERATURE-BREACH-VIOLATION)
        
        (ok (map-set vaccine-batch-database
            {batch-id: batch-identifier}
            {
                manufacturer-name: manufacturer,
                product-name: product-type,
                production-date: manufacturing-date,
                expiry-date: expiration-date,
                remaining-doses: initial-dose-quantity,
                storage-temperature: current-temperature,
                batch-status: "active",
                cold-chain-violations: u0,
                storage-location: storage-facility,
                quality-notes: ""
            }))
    )
)

(define-public (update-batch-status
    (batch-identifier (string-ascii 32))
    (new-status (string-ascii 20)))
    (begin
        (asserts! (is-provider-certified tx-sender) ERR-UNAUTHORIZED-ACCESS)
        (asserts! (validate-short-string batch-identifier) ERR-INVALID-INPUT-FORMAT)
        (asserts! (validate-role-string new-status) ERR-INVALID-INPUT-FORMAT)
        (match (map-get? vaccine-batch-database {batch-id: batch-identifier})
            existing-batch (ok (map-set vaccine-batch-database
                {batch-id: batch-identifier}
                (merge existing-batch {batch-status: new-status})))
            ERR-BATCH-NOT-FOUND
        )
    )
)

(define-public (report-temperature-violation
    (batch-identifier (string-ascii 32))
    (violation-temperature int))
    (begin
        (asserts! (is-provider-certified tx-sender) ERR-UNAUTHORIZED-ACCESS)
        (asserts! (validate-short-string batch-identifier) ERR-INVALID-INPUT-FORMAT)
        (match (map-get? vaccine-batch-database {batch-id: batch-identifier})
            existing-batch 
            (let ((updated-violations (+ (get cold-chain-violations existing-batch) u1)))
                (ok (map-set vaccine-batch-database
                    {batch-id: batch-identifier}
                    (merge existing-batch {
                        cold-chain-violations: updated-violations,
                        batch-status: (if (> updated-violations max-cold-chain-violations)
                                        "compromised"
                                        (get batch-status existing-batch))
                    }))))
            ERR-BATCH-NOT-FOUND
        )
    )
)

;; PATIENT VACCINATION MANAGEMENT

(define-public (record-patient-vaccination
    (patient-identifier (string-ascii 32))
    (vaccine-batch-id (string-ascii 32))
    (administration-location (string-ascii 100)))
    (begin
        (asserts! (is-provider-certified tx-sender) ERR-UNAUTHORIZED-ACCESS)
        (asserts! (validate-short-string patient-identifier) ERR-INVALID-PATIENT-DATA)
        (asserts! (validate-short-string vaccine-batch-id) ERR-INVALID-INPUT-FORMAT)
        (asserts! (validate-long-string administration-location) ERR-FACILITY-NOT-REGISTERED)
        
        (match (map-get? vaccine-batch-database {batch-id: vaccine-batch-id})
            batch-data (begin
                (asserts! (> (get remaining-doses batch-data) u0) ERR-INSUFFICIENT-INVENTORY)
                (asserts! (is-eq (get batch-status batch-data) "active") ERR-INVALID-BATCH-DATA)
                (asserts! (<= current-block-height (get expiry-date batch-data)) ERR-VACCINE-BATCH-EXPIRED)
                
                ;; Update batch inventory
                (map-set vaccine-batch-database
                    {batch-id: vaccine-batch-id}
                    (merge batch-data {remaining-doses: (- (get remaining-doses batch-data) u1)}))
                
                ;; Handle patient vaccination record
                (match (map-get? patient-immunization-database {patient-id: patient-identifier})
                    existing-record (begin
                        (asserts! (< (get total-doses-received existing-record) max-patient-doses)
                                ERR-DOSE-LIMIT-EXCEEDED)
                        
                        (let ((next-dose-number (+ (get total-doses-received existing-record) u1)))
                            ;; Check minimum interval for subsequent doses
                            (if (> next-dose-number u1)
                                (asserts! (>= (- current-block-height
                                    (get administration-timestamp (unwrap-panic (element-at
                                        (get vaccination-history existing-record)
                                        (- next-dose-number u2)))))
                                    min-dose-interval-blocks)
                                    ERR-DOSE-INTERVAL-TOO-SHORT)
                                true
                            )
                            
                            ;; Add vaccination record
                            (ok (map-set patient-immunization-database
                                {patient-id: patient-identifier}
                                {
                                    vaccination-history: (unwrap-panic (as-max-len?
                                        (append (get vaccination-history existing-record)
                                            {
                                                batch-reference: vaccine-batch-id,
                                                administration-timestamp: current-block-height,
                                                vaccine-type: (get product-name batch-data),
                                                dose-number: next-dose-number,
                                                administering-provider: tx-sender,
                                                facility-location: administration-location,
                                                next-dose-due: (some (+ current-block-height min-dose-interval-blocks))
                                            }
                                        ) u10)),
                                    total-doses-received: next-dose-number,
                                    adverse-events: (get adverse-events existing-record),
                                    medical-exemptions: (get medical-exemptions existing-record)
                                }))))
                    ;; Create new patient record for first vaccination
                    (ok (map-set patient-immunization-database
                        {patient-id: patient-identifier}
                        {
                            vaccination-history: (list
                                {
                                    batch-reference: vaccine-batch-id,
                                    administration-timestamp: current-block-height,
                                    vaccine-type: (get product-name batch-data),
                                    dose-number: u1,
                                    administering-provider: tx-sender,
                                    facility-location: administration-location,
                                    next-dose-due: (some (+ current-block-height min-dose-interval-blocks))
                                }),
                            total-doses-received: u1,
                            adverse-events: (list),
                            medical-exemptions: none
                        })))
            )
            ERR-BATCH-NOT-FOUND
        )
    )
)

;; ADVERSE EVENT REPORTING

(define-public (report-adverse-event
    (patient-identifier (string-ascii 32))
    (event-description (string-ascii 200)))
    (begin
        (asserts! (is-provider-certified tx-sender) ERR-UNAUTHORIZED-ACCESS)
        (asserts! (validate-short-string patient-identifier) ERR-INVALID-PATIENT-DATA)
        (asserts! (validate-extended-string event-description) ERR-INVALID-INPUT-FORMAT)
        
        (match (map-get? patient-immunization-database {patient-id: patient-identifier})
            existing-record 
            (ok (map-set patient-immunization-database
                {patient-id: patient-identifier}
                (merge existing-record {
                    adverse-events: (unwrap-panic (as-max-len?
                        (append (get adverse-events existing-record) event-description) u5))
                })))
            ERR-INVALID-PATIENT-DATA
        )
    )
)