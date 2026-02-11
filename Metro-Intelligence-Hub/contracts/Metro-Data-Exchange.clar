;; Smart City Data Marketplace
;; A decentralized marketplace for buying and selling smart city data streams and datasets

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-found (err u101))
(define-constant err-unauthorized (err u102))
(define-constant err-already-exists (err u103))
(define-constant err-insufficient-payment (err u104))
(define-constant err-invalid-price (err u105))
(define-constant err-data-inactive (err u106))
(define-constant err-already-purchased (err u107))
(define-constant err-invalid-rating (err u108))
(define-constant err-self-purchase (err u109))
(define-constant err-invalid-category (err u110))
(define-constant err-expired-listing (err u111))
(define-constant err-dispute-exists (err u112))
(define-constant err-no-dispute (err u113))
(define-constant err-invalid-parameters (err u114))

;; Data Variables
(define-data-var platform-fee-percentage uint u250)
(define-data-var total-revenue uint u0)
(define-data-var data-listing-count uint u0)
(define-data-var total-transactions uint u0)
(define-data-var dispute-count uint u0)

;; Data Maps
(define-map data-listings
    { listing-id: uint }
    {
        provider: principal,
        title: (string-ascii 100),
        description: (string-utf8 500),
        category: (string-ascii 50),
        price: uint,
        data-hash: (buff 32),
        metadata-uri: (string-ascii 256),
        is-active: bool,
        created-at: uint,
        expires-at: uint,
        total-purchases: uint,
        total-revenue: uint,
        average-rating: uint,
        rating-count: uint
    }
)

(define-map data-access
    { buyer: principal, listing-id: uint }
    {
        purchased-at: uint,
        access-key: (buff 32),
        is-active: bool,
        expires-at: uint
    }
)

(define-map provider-profiles
    { provider: principal }
    {
        total-listings: uint,
        total-sales: uint,
        total-revenue: uint,
        reputation-score: uint,
        is-verified: bool,
        joined-at: uint
    }
)

(define-map buyer-profiles
    { buyer: principal }
    {
        total-purchases: uint,
        total-spent: uint,
        joined-at: uint
    }
)

(define-map data-ratings
    { buyer: principal, listing-id: uint }
    {
        rating: uint,
        review: (string-utf8 256),
        created-at: uint
    }
)

(define-map category-stats
    { category: (string-ascii 50) }
    {
        listing-count: uint,
        total-sales: uint
    }
)

(define-map disputes
    { dispute-id: uint }
    {
        listing-id: uint,
        buyer: principal,
        provider: principal,
        reason: (string-utf8 500),
        status: (string-ascii 20),
        created-at: uint,
        resolved-at: (optional uint),
        resolution: (optional (string-utf8 500))
    }
)

(define-map escrow-holdings
    { listing-id: uint, buyer: principal }
    {
        amount: uint,
        locked-at: uint,
        is-released: bool
    }
)

;; Read-only functions
(define-read-only (get-data-listing (listing-id uint))
    (map-get? data-listings { listing-id: listing-id })
)

(define-read-only (get-data-access (buyer principal) (listing-id uint))
    (map-get? data-access { buyer: buyer, listing-id: listing-id })
)

(define-read-only (get-provider-profile (provider principal))
    (map-get? provider-profiles { provider: provider })
)

(define-read-only (get-buyer-profile (buyer principal))
    (map-get? buyer-profiles { buyer: buyer })
)

(define-read-only (get-rating (buyer principal) (listing-id uint))
    (map-get? data-ratings { buyer: buyer, listing-id: listing-id })
)

(define-read-only (get-category-stats (category (string-ascii 50)))
    (map-get? category-stats { category: category })
)

(define-read-only (get-dispute (dispute-id uint))
    (map-get? disputes { dispute-id: dispute-id })
)

(define-read-only (get-platform-fee)
    (var-get platform-fee-percentage)
)

(define-read-only (get-total-revenue)
    (var-get total-revenue)
)

(define-read-only (get-listing-count)
    (var-get data-listing-count)
)

(define-read-only (get-total-transactions)
    (var-get total-transactions)
)

(define-read-only (calculate-platform-fee (amount uint))
    (/ (* amount (var-get platform-fee-percentage)) u10000)
)

(define-read-only (has-access (buyer principal) (listing-id uint))
    (match (get-data-access buyer listing-id)
        access-info (get is-active access-info)
        false
    )
)

(define-read-only (is-listing-active (listing-id uint))
    (match (get-data-listing listing-id)
        listing (get is-active listing)
        false
    )
)

(define-read-only (get-escrow (listing-id uint) (buyer principal))
    (map-get? escrow-holdings { listing-id: listing-id, buyer: buyer })
)

;; Private functions
(define-private (initialize-provider (provider principal))
    (if (is-none (get-provider-profile provider))
        (map-set provider-profiles
            { provider: provider }
            {
                total-listings: u0,
                total-sales: u0,
                total-revenue: u0,
                reputation-score: u5000,
                is-verified: false,
                joined-at: stacks-block-height
            }
        )
        false
    )
)

(define-private (initialize-buyer (buyer principal))
    (if (is-none (get-buyer-profile buyer))
        (map-set buyer-profiles
            { buyer: buyer }
            {
                total-purchases: u0,
                total-spent: u0,
                joined-at: stacks-block-height
            }
        )
        false
    )
)

(define-private (update-category-stats (category (string-ascii 50)) (is-new-sale bool))
    (let
        (
            (current-stats (default-to 
                { listing-count: u0, total-sales: u0 }
                (get-category-stats category)
            ))
        )
        (map-set category-stats
            { category: category }
            {
                listing-count: (if is-new-sale 
                    (get listing-count current-stats)
                    (+ (get listing-count current-stats) u1)
                ),
                total-sales: (if is-new-sale
                    (+ (get total-sales current-stats) u1)
                    (get total-sales current-stats)
                )
            }
        )
    )
)

(define-private (is-valid-data-hash (hash (buff 32)))
    (not (is-eq hash 0x0000000000000000000000000000000000000000000000000000000000000000))
)

;; Public functions
(define-public (create-data-listing 
    (title (string-ascii 100))
    (description (string-utf8 500))
    (category (string-ascii 50))
    (price uint)
    (data-hash (buff 32))
    (metadata-uri (string-ascii 256))
    (duration uint)
)
    (let
        (
            (listing-id (+ (var-get data-listing-count) u1))
            (validated-description description)
            (validated-category category)
            (validated-data-hash data-hash)
            (validated-metadata-uri metadata-uri)
        )
        ;; Input validation
        (asserts! (> price u0) err-invalid-price)
        (asserts! (> duration u0) err-invalid-parameters)
        (asserts! (> (len title) u0) err-invalid-parameters)
        (asserts! (> (len validated-description) u0) err-invalid-parameters)
        (asserts! (> (len validated-category) u0) err-invalid-category)
        (asserts! (is-valid-data-hash validated-data-hash) err-invalid-parameters)
        (asserts! (> (len validated-metadata-uri) u0) err-invalid-parameters)
        
        (initialize-provider tx-sender)
        
        (map-set data-listings
            { listing-id: listing-id }
            {
                provider: tx-sender,
                title: title,
                description: validated-description,
                category: validated-category,
                price: price,
                data-hash: validated-data-hash,
                metadata-uri: validated-metadata-uri,
                is-active: true,
                created-at: stacks-block-height,
                expires-at: (+ stacks-block-height duration),
                total-purchases: u0,
                total-revenue: u0,
                average-rating: u0,
                rating-count: u0
            }
        )
        
        (match (get-provider-profile tx-sender)
            profile (map-set provider-profiles
                { provider: tx-sender }
                (merge profile { total-listings: (+ (get total-listings profile) u1) })
            )
            false
        )
        
        (update-category-stats validated-category false)
        (var-set data-listing-count listing-id)
        (ok listing-id)
    )
)

(define-public (purchase-data-access (listing-id uint) (access-duration uint))
    (let
        (
            (listing (unwrap! (get-data-listing listing-id) err-not-found))
            (price (get price listing))
            (platform-fee (calculate-platform-fee price))
            (provider-payment (- price platform-fee))
            (provider (get provider listing))
        )
        (asserts! (get is-active listing) err-data-inactive)
        (asserts! (> (get expires-at listing) stacks-block-height) err-expired-listing)
        (asserts! (not (is-eq tx-sender provider)) err-self-purchase)
        (asserts! (is-none (get-data-access tx-sender listing-id)) err-already-purchased)
        (asserts! (> access-duration u0) err-invalid-parameters)
        
        (try! (stx-transfer? price tx-sender (as-contract tx-sender)))
        
        (map-set escrow-holdings
            { listing-id: listing-id, buyer: tx-sender }
            {
                amount: price,
                locked-at: stacks-block-height,
                is-released: false
            }
        )
        
        (map-set data-access
            { buyer: tx-sender, listing-id: listing-id }
            {
                purchased-at: stacks-block-height,
                access-key: (get data-hash listing),
                is-active: true,
                expires-at: (+ stacks-block-height access-duration)
            }
        )
        
        (initialize-buyer tx-sender)
        
        (map-set data-listings
            { listing-id: listing-id }
            (merge listing {
                total-purchases: (+ (get total-purchases listing) u1),
                total-revenue: (+ (get total-revenue listing) price)
            })
        )
        
        (match (get-provider-profile provider)
            profile (map-set provider-profiles
                { provider: provider }
                (merge profile {
                    total-sales: (+ (get total-sales profile) u1),
                    total-revenue: (+ (get total-revenue profile) provider-payment)
                })
            )
            false
        )
        
        (match (get-buyer-profile tx-sender)
            buyer-profile (map-set buyer-profiles
                { buyer: tx-sender }
                (merge buyer-profile {
                    total-purchases: (+ (get total-purchases buyer-profile) u1),
                    total-spent: (+ (get total-spent buyer-profile) price)
                })
            )
            false
        )
        
        (update-category-stats (get category listing) true)
        (var-set total-transactions (+ (var-get total-transactions) u1))
        (var-set total-revenue (+ (var-get total-revenue) platform-fee))
        
        (ok true)
    )
)

(define-public (release-escrow (listing-id uint) (buyer principal))
    (let
        (
            (listing (unwrap! (get-data-listing listing-id) err-not-found))
            (validated-buyer buyer)
            (escrow (unwrap! (map-get? escrow-holdings { listing-id: listing-id, buyer: validated-buyer }) err-not-found))
            (price (get amount escrow))
            (platform-fee (calculate-platform-fee price))
            (provider-payment (- price platform-fee))
        )
        ;; Validate that buyer exists and has access
        (asserts! (is-some (get-data-access validated-buyer listing-id)) err-not-found)
        (asserts! (is-eq tx-sender (get provider listing)) err-unauthorized)
        (asserts! (not (get is-released escrow)) err-invalid-parameters)
        (asserts! (>= stacks-block-height (+ (get locked-at escrow) u144)) err-invalid-parameters)
        
        (try! (as-contract (stx-transfer? provider-payment tx-sender (get provider listing))))
        (try! (as-contract (stx-transfer? platform-fee tx-sender contract-owner)))
        
        (map-set escrow-holdings
            { listing-id: listing-id, buyer: validated-buyer }
            (merge escrow { is-released: true })
        )
        
        (ok true)
    )
)

(define-public (rate-data-listing (listing-id uint) (rating uint) (review (string-utf8 256)))
    (let
        (
            (listing (unwrap! (get-data-listing listing-id) err-not-found))
            (access-info (unwrap! (get-data-access tx-sender listing-id) err-unauthorized))
            (validated-review review)
        )
        ;; Input validation
        (asserts! (and (>= rating u1) (<= rating u5)) err-invalid-rating)
        (asserts! (> (len validated-review) u0) err-invalid-parameters)
        (asserts! (get is-active access-info) err-unauthorized)
        (asserts! (is-none (get-rating tx-sender listing-id)) err-already-exists)
        
        (let
            (
                (current-rating-count (get rating-count listing))
                (current-average (get average-rating listing))
                (new-rating-count (+ current-rating-count u1))
                (new-average (/ (+ (* current-average current-rating-count) (* rating u1000)) new-rating-count))
            )
            
            (map-set data-ratings
                { buyer: tx-sender, listing-id: listing-id }
                {
                    rating: rating,
                    review: validated-review,
                    created-at: stacks-block-height
                }
            )
            
            (map-set data-listings
                { listing-id: listing-id }
                (merge listing {
                    average-rating: new-average,
                    rating-count: new-rating-count
                })
            )
            
            (ok true)
        )
    )
)

(define-public (update-listing-status (listing-id uint) (is-active bool))
    (let
        (
            (listing (unwrap! (get-data-listing listing-id) err-not-found))
        )
        (asserts! (is-eq tx-sender (get provider listing)) err-unauthorized)
        
        (map-set data-listings
            { listing-id: listing-id }
            (merge listing { is-active: is-active })
        )
        (ok true)
    )
)

(define-public (update-listing-price (listing-id uint) (new-price uint))
    (let
        (
            (listing (unwrap! (get-data-listing listing-id) err-not-found))
        )
        (asserts! (is-eq tx-sender (get provider listing)) err-unauthorized)
        (asserts! (> new-price u0) err-invalid-price)
        
        (map-set data-listings
            { listing-id: listing-id }
            (merge listing { price: new-price })
        )
        (ok true)
    )
)

(define-public (extend-listing-duration (listing-id uint) (additional-blocks uint))
    (let
        (
            (listing (unwrap! (get-data-listing listing-id) err-not-found))
        )
        (asserts! (is-eq tx-sender (get provider listing)) err-unauthorized)
        (asserts! (> additional-blocks u0) err-invalid-parameters)
        
        (map-set data-listings
            { listing-id: listing-id }
            (merge listing { 
                expires-at: (+ (get expires-at listing) additional-blocks) 
            })
        )
        (ok true)
    )
)

(define-public (revoke-access (listing-id uint) (buyer principal))
    (let
        (
            (listing (unwrap! (get-data-listing listing-id) err-not-found))
            (validated-buyer buyer)
            (access-info (unwrap! (get-data-access validated-buyer listing-id) err-not-found))
        )
        ;; Validate that buyer exists and caller is the provider
        (asserts! (is-eq tx-sender (get provider listing)) err-unauthorized)
        (asserts! (get is-active access-info) err-invalid-parameters)
        
        (map-set data-access
            { buyer: validated-buyer, listing-id: listing-id }
            (merge access-info { is-active: false })
        )
        (ok true)
    )
)

(define-public (create-dispute (listing-id uint) (reason (string-utf8 500)))
    (let
        (
            (listing (unwrap! (get-data-listing listing-id) err-not-found))
            (access-info (unwrap! (get-data-access tx-sender listing-id) err-not-found))
            (dispute-id (+ (var-get dispute-count) u1))
        )
        (asserts! (get is-active access-info) err-unauthorized)
        (asserts! (> (len reason) u0) err-invalid-parameters)
        
        (map-set disputes
            { dispute-id: dispute-id }
            {
                listing-id: listing-id,
                buyer: tx-sender,
                provider: (get provider listing),
                reason: reason,
                status: "pending",
                created-at: stacks-block-height,
                resolved-at: none,
                resolution: none
            }
        )
        
        (var-set dispute-count dispute-id)
        (ok dispute-id)
    )
)

(define-public (resolve-dispute (dispute-id uint) (resolution (string-utf8 500)) (refund-buyer bool))
    (let
        (
            (dispute (unwrap! (get-dispute dispute-id) err-no-dispute))
            (listing-id (get listing-id dispute))
            (buyer (get buyer dispute))
            (escrow (unwrap! (map-get? escrow-holdings { listing-id: listing-id, buyer: buyer }) err-not-found))
        )
        (asserts! (is-eq tx-sender contract-owner) err-owner-only)
        (asserts! (is-eq (get status dispute) "pending") err-invalid-parameters)
        
        (if refund-buyer
            (begin
                (try! (as-contract (stx-transfer? (get amount escrow) tx-sender buyer)))
                (map-set escrow-holdings
                    { listing-id: listing-id, buyer: buyer }
                    (merge escrow { is-released: true })
                )
            )
            true
        )
        
        (map-set disputes
            { dispute-id: dispute-id }
            (merge dispute {
                status: "resolved",
                resolved-at: (some stacks-block-height),
                resolution: (some resolution)
            })
        )
        
        (ok true)
    )
)

(define-public (verify-provider (provider principal))
    (let
        (
            (profile (unwrap! (get-provider-profile provider) err-not-found))
        )
        ;; Only contract owner can verify providers
        (asserts! (is-eq tx-sender contract-owner) err-owner-only)
        ;; Ensure provider has at least one listing before verification
        (asserts! (> (get total-listings profile) u0) err-invalid-parameters)
        
        (ok (map-set provider-profiles
            { provider: provider }
            (merge profile { is-verified: true })
        ))
    )
)

(define-public (update-platform-fee (new-fee uint))
    (begin
        (asserts! (is-eq tx-sender contract-owner) err-owner-only)
        (asserts! (<= new-fee u1000) err-invalid-parameters)
        (var-set platform-fee-percentage new-fee)
        (ok true)
    )
)

(define-public (withdraw-platform-revenue (amount uint))
    (begin
        (asserts! (is-eq tx-sender contract-owner) err-owner-only)
        (asserts! (<= amount (var-get total-revenue)) err-insufficient-payment)
        
        (try! (as-contract (stx-transfer? amount tx-sender contract-owner)))
        (var-set total-revenue (- (var-get total-revenue) amount))
        (ok true)
    )
)