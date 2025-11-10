;; Credit Marketplace Smart Contract
;; Facilitates trading of verified carbon credits

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u200))
(define-constant err-not-found (err u201))
(define-constant err-insufficient-balance (err u202))
(define-constant err-invalid-price (err u203))
(define-constant err-invalid-amount (err u204))
(define-constant err-unauthorized (err u205))
(define-constant err-listing-inactive (err u206))
(define-constant err-self-purchase (err u207))

;; Listing status
(define-constant listing-active u1)
(define-constant listing-sold u2)
(define-constant listing-cancelled u3)

;; Data Variables
(define-data-var listing-nonce uint u0)
(define-data-var total-volume-traded uint u0)
(define-data-var platform-fee-percentage uint u250) ;; 2.5% = 250 basis points

;; Data Maps
(define-map credit-balances
    { owner: principal, project-id: uint }
    { balance: uint }
)

(define-map credit-listings
    { listing-id: uint }
    {
        seller: principal,
        project-id: uint,
        amount: uint,
        price-per-credit: uint,
        remaining-amount: uint,
        status: uint,
        created-at: uint,
        updated-at: uint
    }
)

(define-map user-listings
    { seller: principal, listing-id: uint }
    { active: bool }
)

(define-map retired-credits
    { owner: principal, project-id: uint }
    { amount: uint }
)

(define-map purchase-history
    { buyer: principal, purchase-id: uint }
    {
        listing-id: uint,
        project-id: uint,
        amount: uint,
        price-paid: uint,
        timestamp: uint
    }
)

(define-map user-purchase-count
    { buyer: principal }
    { count: uint }
)

;; Read-only functions
(define-read-only (get-credit-balance (owner principal) (project-id uint))
    (default-to u0
        (get balance (map-get? credit-balances { owner: owner, project-id: project-id }))
    )
)

(define-read-only (get-listing (listing-id uint))
    (map-get? credit-listings { listing-id: listing-id })
)

(define-read-only (get-retired-credits (owner principal) (project-id uint))
    (default-to u0
        (get amount (map-get? retired-credits { owner: owner, project-id: project-id }))
    )
)

(define-read-only (get-total-volume)
    (var-get total-volume-traded)
)

(define-read-only (get-platform-fee)
    (var-get platform-fee-percentage)
)

(define-read-only (calculate-platform-fee (amount uint))
    (/ (* amount (var-get platform-fee-percentage)) u10000)
)

(define-read-only (get-purchase-history (buyer principal) (purchase-id uint))
    (map-get? purchase-history { buyer: buyer, purchase-id: purchase-id })
)

;; Public functions
(define-public (mint-credits (project-id uint) (amount uint))
    (let
        (
            (current-balance (get-credit-balance tx-sender project-id))
        )
        (asserts! (> amount u0) err-invalid-amount)
        
        (map-set credit-balances
            { owner: tx-sender, project-id: project-id }
            { balance: (+ current-balance amount) }
        )
        (ok true)
    )
)

(define-public (create-listing
    (project-id uint)
    (amount uint)
    (price-per-credit uint)
)
    (let
        (
            (listing-id (+ (var-get listing-nonce) u1))
            (current-balance (get-credit-balance tx-sender project-id))
        )
        (asserts! (> amount u0) err-invalid-amount)
        (asserts! (> price-per-credit u0) err-invalid-price)
        (asserts! (>= current-balance amount) err-insufficient-balance)
        
        (map-set credit-balances
            { owner: tx-sender, project-id: project-id }
            { balance: (- current-balance amount) }
        )
        
        (map-set credit-listings
            { listing-id: listing-id }
            {
                seller: tx-sender,
                project-id: project-id,
                amount: amount,
                price-per-credit: price-per-credit,
                remaining-amount: amount,
                status: listing-active,
                created-at: stacks-block-height,
                updated-at: stacks-block-height
            }
        )
        
        (map-set user-listings
            { seller: tx-sender, listing-id: listing-id }
            { active: true }
        )
        
        (var-set listing-nonce listing-id)
        (ok listing-id)
    )
)

(define-public (purchase-credits (listing-id uint) (amount uint))
    (let
        (
            (listing (unwrap! (map-get? credit-listings { listing-id: listing-id }) err-not-found))
            (total-price (* amount (get price-per-credit listing)))
            (platform-fee (calculate-platform-fee total-price))
            (seller-payment (- total-price platform-fee))
            (buyer-balance (get-credit-balance tx-sender (get project-id listing)))
            (purchase-count (default-to u0 (get count (map-get? user-purchase-count { buyer: tx-sender }))))
            (purchase-id (+ purchase-count u1))
        )
        (asserts! (is-eq (get status listing) listing-active) err-listing-inactive)
        (asserts! (not (is-eq tx-sender (get seller listing))) err-self-purchase)
        (asserts! (> amount u0) err-invalid-amount)
        (asserts! (<= amount (get remaining-amount listing)) err-insufficient-balance)
        
        (try! (stx-transfer? total-price tx-sender (get seller listing)))
        
        (map-set credit-balances
            { owner: tx-sender, project-id: (get project-id listing) }
            { balance: (+ buyer-balance amount) }
        )
        
        (let
            (
                (new-remaining (- (get remaining-amount listing) amount))
                (new-status (if (is-eq new-remaining u0) listing-sold listing-active))
            )
            (map-set credit-listings
                { listing-id: listing-id }
                (merge listing {
                    remaining-amount: new-remaining,
                    status: new-status,
                    updated-at: stacks-block-height
                })
            )
        )
        
        (map-set purchase-history
            { buyer: tx-sender, purchase-id: purchase-id }
            {
                listing-id: listing-id,
                project-id: (get project-id listing),
                amount: amount,
                price-paid: total-price,
                timestamp: stacks-block-height
            }
        )
        
        (map-set user-purchase-count
            { buyer: tx-sender }
            { count: purchase-id }
        )
        
        (var-set total-volume-traded (+ (var-get total-volume-traded) total-price))
        (ok purchase-id)
    )
)

(define-public (cancel-listing (listing-id uint))
    (let
        (
            (listing (unwrap! (map-get? credit-listings { listing-id: listing-id }) err-not-found))
            (seller-balance (get-credit-balance (get seller listing) (get project-id listing)))
        )
        (asserts! (is-eq tx-sender (get seller listing)) err-unauthorized)
        (asserts! (is-eq (get status listing) listing-active) err-listing-inactive)
        
        (map-set credit-balances
            { owner: (get seller listing), project-id: (get project-id listing) }
            { balance: (+ seller-balance (get remaining-amount listing)) }
        )
        
        (map-set credit-listings
            { listing-id: listing-id }
            (merge listing {
                status: listing-cancelled,
                updated-at: stacks-block-height
            })
        )
        
        (map-set user-listings
            { seller: tx-sender, listing-id: listing-id }
            { active: false }
        )
        (ok true)
    )
)

(define-public (retire-credits (project-id uint) (amount uint))
    (let
        (
            (current-balance (get-credit-balance tx-sender project-id))
            (current-retired (get-retired-credits tx-sender project-id))
        )
        (asserts! (> amount u0) err-invalid-amount)
        (asserts! (>= current-balance amount) err-insufficient-balance)
        
        (map-set credit-balances
            { owner: tx-sender, project-id: project-id }
            { balance: (- current-balance amount) }
        )
        
        (map-set retired-credits
            { owner: tx-sender, project-id: project-id }
            { amount: (+ current-retired amount) }
        )
        (ok true)
    )
)

(define-public (update-platform-fee (new-fee uint))
    (begin
        (asserts! (is-eq tx-sender contract-owner) err-owner-only)
        (asserts! (<= new-fee u1000) err-invalid-amount) ;; Max 10%
        (var-set platform-fee-percentage new-fee)
        (ok true)
    )
)

(define-public (transfer-credits (recipient principal) (project-id uint) (amount uint))
    (let
        (
            (sender-balance (get-credit-balance tx-sender project-id))
            (recipient-balance (get-credit-balance recipient project-id))
        )
        (asserts! (> amount u0) err-invalid-amount)
        (asserts! (>= sender-balance amount) err-insufficient-balance)
        
        (map-set credit-balances
            { owner: tx-sender, project-id: project-id }
            { balance: (- sender-balance amount) }
        )
        
        (map-set credit-balances
            { owner: recipient, project-id: project-id }
            { balance: (+ recipient-balance amount) }
        )
        (ok true)
    )
)

;; title: credit-marketplace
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

