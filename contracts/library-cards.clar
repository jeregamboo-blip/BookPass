;; Library Cards Contract
;; Manages digital library card issuance, membership tiers, and borrowing privileges

;; Constants
(define-constant CONTRACT_OWNER tx-sender)
(define-constant ERR_UNAUTHORIZED (err u100))
(define-constant ERR_NOT_FOUND (err u101))
(define-constant ERR_ALREADY_EXISTS (err u102))
(define-constant ERR_INVALID_AMOUNT (err u103))
(define-constant ERR_CARD_EXPIRED (err u104))
(define-constant ERR_INSUFFICIENT_PRIVILEGES (err u105))
(define-constant ERR_BORROWING_LIMIT_EXCEEDED (err u106))

;; Membership tiers
(define-constant TIER_BASIC "Basic")
(define-constant TIER_STANDARD "Standard") 
(define-constant TIER_PREMIUM "Premium")

;; Borrowing limits per tier
(define-constant BASIC_LIMIT u3)
(define-constant STANDARD_LIMIT u5)
(define-constant PREMIUM_LIMIT u10)

;; Membership duration in blocks (approximately 30 days)
(define-constant DEFAULT_MEMBERSHIP_DURATION u4320)

;; Data Variables
(define-data-var total-cards uint u0)
(define-data-var next-card-id uint u1)
(define-data-var library-fund uint u0)

;; Data Maps
(define-map library-cards uint {
    holder: principal,
    tier: (string-ascii 20),
    issued-at: uint,
    expires-at: uint,
    books-borrowed: uint,
    total-borrowed: uint,
    late-fees: uint,
    is-active: bool
})

(define-map member-cards principal uint) ;; Maps member to their card ID
(define-map card-renewals uint uint) ;; Tracks number of renewals per card
(define-map tier-pricing (string-ascii 20) uint) ;; Membership tier costs

;; Public Functions

;; Issue a new library card
(define-public (issue-card (tier (string-ascii 20)) (duration-blocks uint))
    (let ((card-id (var-get next-card-id))
          (current-card (map-get? member-cards tx-sender))
          (expiry (+ stacks-block-height duration-blocks)))
        (if (is-some current-card)
            ERR_ALREADY_EXISTS
            (if (or (is-eq tier TIER_BASIC)
                    (is-eq tier TIER_STANDARD)
                    (is-eq tier TIER_PREMIUM))
                (begin
                    (map-set library-cards card-id {
                        holder: tx-sender,
                        tier: tier,
                        issued-at: stacks-block-height,
                        expires-at: expiry,
                        books-borrowed: u0,
                        total-borrowed: u0,
                        late-fees: u0,
                        is-active: true
                    })
                    (map-set member-cards tx-sender card-id)
                    (map-set card-renewals card-id u0)
                    (var-set next-card-id (+ card-id u1))
                    (var-set total-cards (+ (var-get total-cards) u1))
                    (ok card-id)
                )
                ERR_INVALID_AMOUNT
            )
        )
    )
)

;; Renew existing card
(define-public (renew-card (duration-blocks uint))
    (let ((card-id-opt (map-get? member-cards tx-sender)))
        (match card-id-opt
            card-id (let ((card-data (unwrap! (map-get? library-cards card-id) ERR_NOT_FOUND))
                          (current-renewals (default-to u0 (map-get? card-renewals card-id))))
                (if (get is-active card-data)
                    (begin
                        (map-set library-cards card-id
                            (merge card-data {
                                expires-at: (+ (get expires-at card-data) duration-blocks)
                            })
                        )
                        (map-set card-renewals card-id (+ current-renewals u1))
                        (ok true)
                    )
                    ERR_CARD_EXPIRED
                )
            )
            ERR_NOT_FOUND
        )
    )
)

;; Update borrowing count when book is borrowed
(define-public (borrow-book)
    (let ((card-id-opt (map-get? member-cards tx-sender)))
        (match card-id-opt
            card-id (let ((card-data (unwrap! (map-get? library-cards card-id) ERR_NOT_FOUND))
                          (tier-limit (get-borrowing-limit (get tier card-data))))
                (if (and (get is-active card-data)
                         (> (get expires-at card-data) stacks-block-height))
                    (if (< (get books-borrowed card-data) tier-limit)
                        (begin
                            (map-set library-cards card-id
                                (merge card-data {
                                    books-borrowed: (+ (get books-borrowed card-data) u1),
                                    total-borrowed: (+ (get total-borrowed card-data) u1)
                                })
                            )
                            (ok true)
                        )
                        ERR_BORROWING_LIMIT_EXCEEDED
                    )
                    ERR_CARD_EXPIRED
                )
            )
            ERR_NOT_FOUND
        )
    )
)

;; Update borrowing count when book is returned
(define-public (return-book)
    (let ((card-id-opt (map-get? member-cards tx-sender)))
        (match card-id-opt
            card-id (let ((card-data (unwrap! (map-get? library-cards card-id) ERR_NOT_FOUND)))
                (if (and (get is-active card-data)
                         (> (get books-borrowed card-data) u0))
                    (begin
                        (map-set library-cards card-id
                            (merge card-data {
                                books-borrowed: (- (get books-borrowed card-data) u1)
                            })
                        )
                        (ok true)
                    )
                    ERR_NOT_FOUND
                )
            )
            ERR_NOT_FOUND
        )
    )
)

;; Add late fees to member account
(define-public (add-late-fee (member principal) (fee-amount uint))
    (let ((card-id-opt (map-get? member-cards member)))
        (match card-id-opt
            card-id (let ((card-data (unwrap! (map-get? library-cards card-id) ERR_NOT_FOUND)))
                (begin
                    (map-set library-cards card-id
                        (merge card-data {
                            late-fees: (+ (get late-fees card-data) fee-amount)
                        })
                    )
                    (ok true)
                )
            )
            ERR_NOT_FOUND
        )
    )
)

;; Pay late fees
(define-public (pay-late-fees (amount uint))
    (let ((card-id-opt (map-get? member-cards tx-sender)))
        (match card-id-opt
            card-id (let ((card-data (unwrap! (map-get? library-cards card-id) ERR_NOT_FOUND)))
                (if (>= amount (get late-fees card-data))
                    (begin
                        (map-set library-cards card-id
                            (merge card-data {
                                late-fees: u0
                            })
                        )
                        (var-set library-fund (+ (var-get library-fund) amount))
                        (ok true)
                    )
                    ERR_INVALID_AMOUNT
                )
            )
            ERR_NOT_FOUND
        )
    )
)

;; Deactivate card (admin only)
(define-public (deactivate-card (card-id uint))
    (if (is-eq tx-sender CONTRACT_OWNER)
        (let ((card-data (unwrap! (map-get? library-cards card-id) ERR_NOT_FOUND)))
            (begin
                (map-set library-cards card-id
                    (merge card-data {
                        is-active: false
                    })
                )
                (ok true)
            )
        )
        ERR_UNAUTHORIZED
    )
)

;; Read Only Functions

(define-read-only (get-card-info (card-id uint))
    (map-get? library-cards card-id)
)

(define-read-only (get-member-card (member principal))
    (map-get? member-cards member)
)

(define-read-only (get-card-by-member (member principal))
    (match (map-get? member-cards member)
        card-id (map-get? library-cards card-id)
        none
    )
)

(define-read-only (get-total-cards)
    (var-get total-cards)
)

(define-read-only (get-library-fund)
    (var-get library-fund)
)

(define-read-only (is-card-valid (member principal))
    (match (get-card-by-member member)
        card-data (and (get is-active card-data)
                      (> (get expires-at card-data) stacks-block-height))
        false
    )
)

(define-read-only (get-borrowing-limit (tier (string-ascii 20)))
    (if (is-eq tier TIER_BASIC)
        BASIC_LIMIT
        (if (is-eq tier TIER_STANDARD)
            STANDARD_LIMIT
            (if (is-eq tier TIER_PREMIUM)
                PREMIUM_LIMIT
                u0
            )
        )
    )
)

(define-read-only (can-borrow-more (member principal))
    (match (get-card-by-member member)
        card-data (let ((tier-limit (get-borrowing-limit (get tier card-data))))
            (and (get is-active card-data)
                 (> (get expires-at card-data) stacks-block-height)
                 (< (get books-borrowed card-data) tier-limit))
        )
        false
    )
)

;; Private Functions

(define-private (is-valid-tier (tier (string-ascii 20)))
    (or (is-eq tier TIER_BASIC)
        (is-eq tier TIER_STANDARD)
        (is-eq tier TIER_PREMIUM)
    )
)

