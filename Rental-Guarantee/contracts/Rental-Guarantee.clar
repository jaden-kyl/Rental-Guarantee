;; RentalGuarantee - Credit delegation for rental agreements
;; Landlords accept tenants backed by guarantors who delegate credit

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-found (err u101))
(define-constant err-unauthorized (err u102))
(define-constant err-insufficient-funds (err u103))
(define-constant err-already-exists (err u104))
(define-constant err-invalid-amount (err u105))
(define-constant err-lease-active (err u106))

;; Data Variables
(define-data-var lease-id-nonce uint u0)

;; Data Maps
(define-map leases
    { lease-id: uint }
    {
        landlord: principal,
        tenant: principal,
        guarantor: principal,
        monthly-rent: uint,
        deposit: uint,
        start-block: uint,
        end-block: uint,
        is-active: bool
    }
)

(define-map guarantor-credits
    { guarantor: principal, tenant: principal }
    {
        credit-limit: uint,
        used-credit: uint
    }
)

(define-map tenant-leases
    { tenant: principal }
    { lease-id: uint }
)

;; Read-only functions
(define-read-only (get-lease (lease-id uint))
    (map-get? leases { lease-id: lease-id })
)

(define-read-only (get-guarantor-credit (guarantor principal) (tenant principal))
    (map-get? guarantor-credits { guarantor: guarantor, tenant: tenant })
)

(define-read-only (get-tenant-lease (tenant principal))
    (map-get? tenant-leases { tenant: tenant })
)

(define-read-only (get-available-credit (guarantor principal) (tenant principal))
    (match (map-get? guarantor-credits { guarantor: guarantor, tenant: tenant })
        credit-info (ok (- (get credit-limit credit-info) (get used-credit credit-info)))
        (ok u0)
    )
)

;; Public functions

;; Guarantor delegates credit to a tenant
(define-public (delegate-credit (tenant principal) (credit-limit uint))
    (begin
        (asserts! (> credit-limit u0) err-invalid-amount)
        (asserts! (is-none (map-get? guarantor-credits { guarantor: tx-sender, tenant: tenant })) err-already-exists)
        (ok (map-set guarantor-credits
            { guarantor: tx-sender, tenant: tenant }
            { credit-limit: credit-limit, used-credit: u0 }
        ))
    )
)

;; Update credit delegation
(define-public (update-credit-limit (tenant principal) (new-limit uint))
    (let ((credit-info (unwrap! (map-get? guarantor-credits { guarantor: tx-sender, tenant: tenant }) err-not-found)))
        (asserts! (>= new-limit (get used-credit credit-info)) err-invalid-amount)
        (ok (map-set guarantor-credits
            { guarantor: tx-sender, tenant: tenant }
            { credit-limit: new-limit, used-credit: (get used-credit credit-info) }
        ))
    )
)

;; Landlord creates a lease with guarantor backing
(define-public (create-lease (tenant principal) (guarantor principal) (monthly-rent uint) (deposit uint) (duration-blocks uint))
    (let
        (
            (new-lease-id (+ (var-get lease-id-nonce) u1))
            (credit-info (unwrap! (map-get? guarantor-credits { guarantor: guarantor, tenant: tenant }) err-not-found))
            (total-required (+ monthly-rent deposit))
        )
        (asserts! (> monthly-rent u0) err-invalid-amount)
        (asserts! (> duration-blocks u0) err-invalid-amount)
        (asserts! (<= total-required (- (get credit-limit credit-info) (get used-credit credit-info))) err-insufficient-funds)
        (asserts! (is-none (map-get? tenant-leases { tenant: tenant })) err-already-exists)
        
        ;; Transfer deposit from guarantor to contract
        (try! (stx-transfer? deposit guarantor (as-contract tx-sender)))
        
        ;; Create lease
        (map-set leases
            { lease-id: new-lease-id }
            {
                landlord: tx-sender,
                tenant: tenant,
                guarantor: guarantor,
                monthly-rent: monthly-rent,
                deposit: deposit,
                start-block: stacks-block-height,
                end-block: (+ stacks-block-height duration-blocks),
                is-active: true
            }
        )
        
        ;; Update used credit
        (map-set guarantor-credits
            { guarantor: guarantor, tenant: tenant }
            { 
                credit-limit: (get credit-limit credit-info), 
                used-credit: (+ (get used-credit credit-info) total-required) 
            }
        )
        
        ;; Track tenant's lease
        (map-set tenant-leases { tenant: tenant } { lease-id: new-lease-id })
        
        ;; Increment lease ID
        (var-set lease-id-nonce new-lease-id)
        (ok new-lease-id)
    )
)

;; Tenant pays monthly rent
(define-public (pay-rent (lease-id uint))
    (let
        (
            (lease-info (unwrap! (map-get? leases { lease-id: lease-id }) err-not-found))
        )
        (asserts! (is-eq tx-sender (get tenant lease-info)) err-unauthorized)
        (asserts! (get is-active lease-info) err-not-found)
        (asserts! (<= stacks-block-height (get end-block lease-info)) err-not-found)
        
        ;; Transfer rent from tenant to landlord
        (try! (stx-transfer? (get monthly-rent lease-info) tx-sender (get landlord lease-info)))
        (ok true)
    )
)

;; End lease and return deposit
(define-public (end-lease (lease-id uint))
    (let
        (
            (lease-info (unwrap! (map-get? leases { lease-id: lease-id }) err-not-found))
        )
        (asserts! (is-eq tx-sender (get landlord lease-info)) err-unauthorized)
        (asserts! (get is-active lease-info) err-lease-active)
        
        ;; Return deposit to guarantor
        (try! (as-contract (stx-transfer? (get deposit lease-info) tx-sender (get guarantor lease-info))))
        
        ;; Release used credit
        (let ((credit-info (unwrap! (map-get? guarantor-credits { guarantor: (get guarantor lease-info), tenant: (get tenant lease-info) }) err-not-found)))
            (map-set guarantor-credits
                { guarantor: (get guarantor lease-info), tenant: (get tenant lease-info) }
                { 
                    credit-limit: (get credit-limit credit-info), 
                    used-credit: (- (get used-credit credit-info) (+ (get monthly-rent lease-info) (get deposit lease-info))) 
                }
            )
        )
        
        ;; Deactivate lease
        (map-set leases
            { lease-id: lease-id }
            (merge lease-info { is-active: false })
        )
        
        ;; Remove tenant lease tracking
        (map-delete tenant-leases { tenant: (get tenant lease-info) })
        (ok true)
    )
)

;; Claim deposit for damages (landlord keeps deposit)
(define-public (claim-deposit (lease-id uint))
    (let
        (
            (lease-info (unwrap! (map-get? leases { lease-id: lease-id }) err-not-found))
        )
        (asserts! (is-eq tx-sender (get landlord lease-info)) err-unauthorized)
        (asserts! (get is-active lease-info) err-lease-active)
        
        ;; Transfer deposit to landlord
        (try! (as-contract (stx-transfer? (get deposit lease-info) tx-sender (get landlord lease-info))))
        
        ;; Release used credit
        (let ((credit-info (unwrap! (map-get? guarantor-credits { guarantor: (get guarantor lease-info), tenant: (get tenant lease-info) }) err-not-found)))
            (map-set guarantor-credits
                { guarantor: (get guarantor lease-info), tenant: (get tenant lease-info) }
                { 
                    credit-limit: (get credit-limit credit-info), 
                    used-credit: (- (get used-credit credit-info) (+ (get monthly-rent lease-info) (get deposit lease-info))) 
                }
            )
        )
        
        ;; Deactivate lease
        (map-set leases
            { lease-id: lease-id }
            (merge lease-info { is-active: false })
        )
        
        ;; Remove tenant lease tracking
        (map-delete tenant-leases { tenant: (get tenant lease-info) })
        (ok true)
    )
)