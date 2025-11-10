;; Carbon Registry Smart Contract
;; Manages registration and verification of carbon reduction projects

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-found (err u101))
(define-constant err-already-exists (err u102))
(define-constant err-unauthorized (err u103))
(define-constant err-invalid-status (err u104))
(define-constant err-invalid-amount (err u105))

;; Project status types
(define-constant status-pending u0)
(define-constant status-verified u1)
(define-constant status-active u2)
(define-constant status-suspended u3)
(define-constant status-completed u4)

;; Data Variables
(define-data-var project-nonce uint u0)
(define-data-var verifier-nonce uint u0)

;; Data Maps
(define-map projects
    { project-id: uint }
    {
        owner: principal,
        name: (string-ascii 100),
        description: (string-ascii 500),
        methodology: (string-ascii 200),
        location: (string-ascii 100),
        status: uint,
        total-credits-generated: uint,
        verification-count: uint,
        created-at: uint,
        last-verified: uint
    }
)

(define-map project-verifications
    { project-id: uint, verification-id: uint }
    {
        verifier: principal,
        credits-generated: uint,
        data-hash: (buff 32),
        timestamp: uint,
        approved: bool
    }
)

(define-map authorized-verifiers
    { verifier: principal }
    { authorized: bool, verifications-count: uint }
)

(define-map project-ownership
    { owner: principal, project-id: uint }
    { active: bool }
)

;; Read-only functions
(define-read-only (get-project (project-id uint))
    (map-get? projects { project-id: project-id })
)

(define-read-only (get-verification (project-id uint) (verification-id uint))
    (map-get? project-verifications { project-id: project-id, verification-id: verification-id })
)

(define-read-only (is-verifier-authorized (verifier principal))
    (default-to false 
        (get authorized (map-get? authorized-verifiers { verifier: verifier }))
    )
)

(define-read-only (get-project-count)
    (var-get project-nonce)
)

(define-read-only (get-verifier-stats (verifier principal))
    (map-get? authorized-verifiers { verifier: verifier })
)

;; Public functions
(define-public (register-project 
    (name (string-ascii 100))
    (description (string-ascii 500))
    (methodology (string-ascii 200))
    (location (string-ascii 100))
)
    (let
        (
            (project-id (+ (var-get project-nonce) u1))
        )
        (asserts! (> (len name) u0) err-invalid-amount)
        (asserts! (> (len description) u0) err-invalid-amount)
        
        (map-set projects
            { project-id: project-id }
            {
                owner: tx-sender,
                name: name,
                description: description,
                methodology: methodology,
                location: location,
                status: status-pending,
                total-credits-generated: u0,
                verification-count: u0,
                created-at: stacks-block-height,
                last-verified: u0
            }
        )
        
        (map-set project-ownership
            { owner: tx-sender, project-id: project-id }
            { active: true }
        )
        
        (var-set project-nonce project-id)
        (ok project-id)
    )
)

(define-public (authorize-verifier (verifier principal))
    (begin
        (asserts! (is-eq tx-sender contract-owner) err-owner-only)
        (map-set authorized-verifiers
            { verifier: verifier }
            { authorized: true, verifications-count: u0 }
        )
        (ok true)
    )
)

(define-public (revoke-verifier (verifier principal))
    (begin
        (asserts! (is-eq tx-sender contract-owner) err-owner-only)
        (map-set authorized-verifiers
            { verifier: verifier }
            { 
                authorized: false, 
                verifications-count: (default-to u0
                    (get verifications-count (map-get? authorized-verifiers { verifier: verifier }))
                )
            }
        )
        (ok true)
    )
)

(define-public (submit-verification
    (project-id uint)
    (credits-generated uint)
    (data-hash (buff 32))
)
    (let
        (
            (project (unwrap! (map-get? projects { project-id: project-id }) err-not-found))
            (verification-id (+ (get verification-count project) u1))
            (verifier-stats (unwrap! (map-get? authorized-verifiers { verifier: tx-sender }) err-unauthorized))
        )
        (asserts! (get authorized verifier-stats) err-unauthorized)
        (asserts! (> credits-generated u0) err-invalid-amount)
        
        (map-set project-verifications
            { project-id: project-id, verification-id: verification-id }
            {
                verifier: tx-sender,
                credits-generated: credits-generated,
                data-hash: data-hash,
                timestamp: stacks-block-height,
                approved: true
            }
        )
        
        (map-set projects
            { project-id: project-id }
            (merge project {
                total-credits-generated: (+ (get total-credits-generated project) credits-generated),
                verification-count: verification-id,
                last-verified: stacks-block-height,
                status: status-active
            })
        )
        
        (map-set authorized-verifiers
            { verifier: tx-sender }
            (merge verifier-stats {
                verifications-count: (+ (get verifications-count verifier-stats) u1)
            })
        )
        
        (ok verification-id)
    )
)

(define-public (update-project-status (project-id uint) (new-status uint))
    (let
        (
            (project (unwrap! (map-get? projects { project-id: project-id }) err-not-found))
        )
        (asserts! (is-eq tx-sender contract-owner) err-owner-only)
        (asserts! (<= new-status status-completed) err-invalid-status)
        
        (map-set projects
            { project-id: project-id }
            (merge project { status: new-status })
        )
        (ok true)
    )
)

(define-public (transfer-project-ownership (project-id uint) (new-owner principal))
    (let
        (
            (project (unwrap! (map-get? projects { project-id: project-id }) err-not-found))
        )
        (asserts! (is-eq tx-sender (get owner project)) err-unauthorized)
        
        (map-set project-ownership
            { owner: tx-sender, project-id: project-id }
            { active: false }
        )
        
        (map-set project-ownership
            { owner: new-owner, project-id: project-id }
            { active: true }
        )
        
        (map-set projects
            { project-id: project-id }
            (merge project { owner: new-owner })
        )
        (ok true)
    )
)

;; title: carbon-registry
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

