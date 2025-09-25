;; Book Registry Contract
;; Manages book catalog, borrowing, returns, and late fee calculations

;; Constants
(define-constant CONTRACT_OWNER tx-sender)
(define-constant ERR_UNAUTHORIZED (err u200))
(define-constant ERR_NOT_FOUND (err u201))
(define-constant ERR_ALREADY_EXISTS (err u202))
(define-constant ERR_INVALID_AMOUNT (err u203))
(define-constant ERR_BOOK_UNAVAILABLE (err u204))
(define-constant ERR_NOT_BORROWED (err u205))
(define-constant ERR_INVALID_MEMBER (err u206))
(define-constant ERR_OVERDUE (err u207))

;; Book status constants
(define-constant STATUS_AVAILABLE "Available")
(define-constant STATUS_BORROWED "Borrowed")
(define-constant STATUS_RESERVED "Reserved")
(define-constant STATUS_MAINTENANCE "Maintenance")

;; Default borrowing period (14 days in blocks)
(define-constant DEFAULT_BORROW_PERIOD u2016)

;; Late fee per day (in microSTX)
(define-constant LATE_FEE_PER_DAY u1000000) ;; 1 STX per day

;; Data Variables
(define-data-var total-books uint u0)
(define-data-var next-book-id uint u1)
(define-data-var total-borrows uint u0)
(define-data-var late-fees-collected uint u0)

;; Data Maps
(define-map books uint {
    title: (string-ascii 100),
    author: (string-ascii 50),
    isbn: (string-ascii 20),
    publication-year: uint,
    category: (string-ascii 30),
    total-copies: uint,
    available-copies: uint,
    times-borrowed: uint,
    added-at: uint,
    status: (string-ascii 20)
})

(define-map borrowed-books {book-id: uint, borrower: principal} {
    borrowed-at: uint,
    due-date: uint,
    returned: bool,
    returned-at: uint,
    late-fee: uint
})

(define-map member-borrowing principal (list 10 uint)) ;; Track borrowed book IDs per member
(define-map book-reservations uint (list 5 principal)) ;; Reservation queue per book
(define-map book-ratings uint {total-rating: uint, rating-count: uint}) ;; Book ratings

;; Public Functions

;; Add a new book to the registry (admin only)
(define-public (add-book (title (string-ascii 100)) (author (string-ascii 50)) 
                        (isbn (string-ascii 20)) (publication-year uint) 
                        (category (string-ascii 30)) (copies uint))
    (if (is-eq tx-sender CONTRACT_OWNER)
        (let ((book-id (var-get next-book-id)))
            (begin
                (map-set books book-id {
                    title: title,
                    author: author,
                    isbn: isbn,
                    publication-year: publication-year,
                    category: category,
                    total-copies: copies,
                    available-copies: copies,
                    times-borrowed: u0,
                    added-at: stacks-block-height,
                    status: STATUS_AVAILABLE
                })
                (var-set next-book-id (+ book-id u1))
                (var-set total-books (+ (var-get total-books) u1))
                (ok book-id)
            )
        )
        ERR_UNAUTHORIZED
    )
)

;; Update book information (admin only)
(define-public (update-book (book-id uint) (title (string-ascii 100)) (author (string-ascii 50)) 
                           (category (string-ascii 30)))
    (if (is-eq tx-sender CONTRACT_OWNER)
        (let ((book-data (unwrap! (map-get? books book-id) ERR_NOT_FOUND)))
            (begin
                (map-set books book-id
                    (merge book-data {
                        title: title,
                        author: author,
                        category: category
                    })
                )
                (ok true)
            )
        )
        ERR_UNAUTHORIZED
    )
)

;; Borrow a book
(define-public (borrow-book (book-id uint) (borrow-period-blocks uint))
    (let ((book-data (unwrap! (map-get? books book-id) ERR_NOT_FOUND))
          (due-date (+ stacks-block-height borrow-period-blocks))
          (current-borrowed (default-to (list) (map-get? member-borrowing tx-sender))))
        (if (and (> (get available-copies book-data) u0)
                 (is-eq (get status book-data) STATUS_AVAILABLE)
                 (< (len current-borrowed) u10)) ;; Max 10 books per member
            (begin
                ;; Update book availability
                (map-set books book-id
                    (merge book-data {
                        available-copies: (- (get available-copies book-data) u1),
                        times-borrowed: (+ (get times-borrowed book-data) u1),
                        status: (if (is-eq (- (get available-copies book-data) u1) u0)
                                   STATUS_BORROWED
                                   STATUS_AVAILABLE)
                    })
                )
                ;; Record borrowing transaction
                (map-set borrowed-books {book-id: book-id, borrower: tx-sender} {
                    borrowed-at: stacks-block-height,
                    due-date: due-date,
                    returned: false,
                    returned-at: u0,
                    late-fee: u0
                })
                ;; Update member's borrowed books list
                (map-set member-borrowing tx-sender
                    (unwrap! (as-max-len? (append current-borrowed book-id) u10) ERR_INVALID_AMOUNT)
                )
                (var-set total-borrows (+ (var-get total-borrows) u1))
                (ok true)
            )
            ERR_BOOK_UNAVAILABLE
        )
    )
)

;; Return a book
(define-public (return-book (book-id uint))
    (let ((borrow-record-key {book-id: book-id, borrower: tx-sender})
          (borrow-record (unwrap! (map-get? borrowed-books borrow-record-key) ERR_NOT_BORROWED))
          (book-data (unwrap! (map-get? books book-id) ERR_NOT_FOUND))
          (is-overdue (> stacks-block-height (get due-date borrow-record)))
          (days-overdue (if is-overdue 
                           (/ (- stacks-block-height (get due-date borrow-record)) u144) ;; ~144 blocks per day
                           u0))
          (late-fee (if is-overdue (* days-overdue LATE_FEE_PER_DAY) u0)))
        (if (not (get returned borrow-record))
            (begin
                ;; Update book availability
                (map-set books book-id
                    (merge book-data {
                        available-copies: (+ (get available-copies book-data) u1),
                        status: STATUS_AVAILABLE
                    })
                )
                ;; Update borrow record
                (map-set borrowed-books borrow-record-key
                    (merge borrow-record {
                        returned: true,
                        returned-at: stacks-block-height,
                        late-fee: late-fee
                    })
                )
                ;; Update member's borrowed books list
                (let ((current-borrowed (default-to (list) (map-get? member-borrowing tx-sender))))
                    (map-set member-borrowing tx-sender
                        (filter is-not-book-id current-borrowed)
                    )
                )
                ;; Collect late fees if applicable
                (if is-overdue
                    (var-set late-fees-collected (+ (var-get late-fees-collected) late-fee))
                    true
                )
                (ok {returned: true, late-fee: late-fee})
            )
            ERR_NOT_BORROWED
        )
    )
)

;; Reserve a book
(define-public (reserve-book (book-id uint))
    (let ((book-data (unwrap! (map-get? books book-id) ERR_NOT_FOUND))
          (current-reservations (default-to (list) (map-get? book-reservations book-id))))
        (if (and (is-eq (get available-copies book-data) u0)
                 (< (len current-reservations) u5)) ;; Max 5 reservations per book
            (begin
                (map-set book-reservations book-id
                    (unwrap! (as-max-len? (append current-reservations tx-sender) u5) ERR_INVALID_AMOUNT)
                )
                (ok true)
            )
            ERR_BOOK_UNAVAILABLE
        )
    )
)

;; Rate a book
(define-public (rate-book (book-id uint) (rating uint))
    (if (and (>= rating u1) (<= rating u5)) ;; Rating between 1-5
        (let ((book-data (unwrap! (map-get? books book-id) ERR_NOT_FOUND))
              (rating-data (default-to {total-rating: u0, rating-count: u0} 
                                      (map-get? book-ratings book-id))))
            (begin
                (map-set book-ratings book-id {
                    total-rating: (+ (get total-rating rating-data) rating),
                    rating-count: (+ (get rating-count rating-data) u1)
                })
                (ok true)
            )
        )
        ERR_INVALID_AMOUNT
    )
)

;; Read Only Functions

(define-read-only (get-book-info (book-id uint))
    (map-get? books book-id)
)

(define-read-only (get-borrow-record (book-id uint) (borrower principal))
    (map-get? borrowed-books {book-id: book-id, borrower: borrower})
)

(define-read-only (get-member-borrowed-books (member principal))
    (default-to (list) (map-get? member-borrowing member))
)

(define-read-only (get-book-reservations (book-id uint))
    (default-to (list) (map-get? book-reservations book-id))
)

(define-read-only (get-book-rating (book-id uint))
    (let ((rating-data (map-get? book-ratings book-id)))
        (match rating-data
            data (if (> (get rating-count data) u0)
                    (some (/ (get total-rating data) (get rating-count data)))
                    none)
            none
        )
    )
)

(define-read-only (get-total-books)
    (var-get total-books)
)

(define-read-only (get-total-borrows)
    (var-get total-borrows)
)

(define-read-only (get-late-fees-collected)
    (var-get late-fees-collected)
)

(define-read-only (is-book-available (book-id uint))
    (match (map-get? books book-id)
        book-data (and (> (get available-copies book-data) u0)
                      (is-eq (get status book-data) STATUS_AVAILABLE))
        false
    )
)

(define-read-only (get-overdue-books (member principal))
    (let ((member-books (get-member-borrowed-books member)))
        (filter is-overdue-book member-books)
    )
)

;; Private Functions

(define-private (is-not-book-id (book-id uint))
    (not (is-eq book-id book-id)) ;; This will be used with a closure in practice
)

(define-private (is-overdue-book (book-id uint))
    (match (map-get? borrowed-books {book-id: book-id, borrower: tx-sender})
        record (and (not (get returned record))
                   (> stacks-block-height (get due-date record)))
        false
    )
)

(define-private (calculate-late-fee (days-overdue uint))
    (* days-overdue LATE_FEE_PER_DAY)
)

