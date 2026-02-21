;; title: bridge_toll_payment_management
;; version: 1.0.0
;; summary: Smart contract for Bridge Toll Payment Management

(define-constant CONTRACT-OWNER tx-sender)
(define-constant ERR-UNAUTHORIZED (err u401))
(define-constant ERR-NOT-FOUND (err u404))
(define-constant ERR-INVALID-AMOUNT (err u400))
(define-constant ERR-INSUFFICIENT-BALANCE (err u402))
(define-constant ERR-BRIDGE-CLOSED (err u403))

(define-data-var total-collected uint u0)
(define-data-var toll-rate uint u1000)
(define-data-var bridge-active bool true)
(define-data-var last-settlement-block uint u0)

(define-map toll-payments
  { vehicle-id: (string-ascii 32) }
  { amount-paid: uint, payment-block: uint, payment-hash: (string-ascii 64) }
)

(define-map bridge-operators
  { operator: principal }
  { authorized: bool, join-block: uint }
)

(define-map daily-revenue
  { day-block: uint }
  { total-amount: uint, transaction-count: uint }
)

(define-map account-balance
  { account: principal }
  { balance: uint }
)

(define-public (register-operator (operator principal))
  (if (is-eq tx-sender CONTRACT-OWNER)
    (begin
      (map-set bridge-operators { operator: operator } { authorized: true, join-block: burn-block-height })
      (ok true)
    )
    ERR-UNAUTHORIZED
  )
)

(define-public (pay-toll (vehicle-id (string-ascii 32)) (payment-hash (string-ascii 64)))
  (if (not (var-get bridge-active))
    ERR-BRIDGE-CLOSED
    (if (< (stx-get-balance tx-sender) (var-get toll-rate))
      ERR-INSUFFICIENT-BALANCE
      (begin
        (try! (stx-transfer? (var-get toll-rate) tx-sender CONTRACT-OWNER))
        (map-set toll-payments { vehicle-id: vehicle-id } { amount-paid: (var-get toll-rate), payment-block: burn-block-height, payment-hash: payment-hash })
        (var-set total-collected (+ (var-get total-collected) (var-get toll-rate)))
        (ok (var-get toll-rate))
      )
    )
  )
)

(define-public (deposit-funds (amount uint))
  (if (<= amount u0)
    ERR-INVALID-AMOUNT
    (begin
      (try! (stx-transfer? amount tx-sender CONTRACT-OWNER))
      (let ((current-balance (default-to u0 (get balance (map-get? account-balance { account: tx-sender })))))
        (map-set account-balance { account: tx-sender } { balance: (+ current-balance amount) })
        (ok true)
      )
    )
  )
)

(define-public (close-bridge)
  (if (is-eq tx-sender CONTRACT-OWNER)
    (begin
      (var-set bridge-active false)
      (ok true)
    )
    ERR-UNAUTHORIZED
  )
)

(define-public (open-bridge)
  (if (is-eq tx-sender CONTRACT-OWNER)
    (begin
      (var-set bridge-active true)
      (ok true)
    )
    ERR-UNAUTHORIZED
  )
)

(define-read-only (get-payment-info (vehicle-id (string-ascii 32)))
  (ok (map-get? toll-payments { vehicle-id: vehicle-id }))
)

(define-read-only (get-total-collected)
  (ok (var-get total-collected))
)

(define-read-only (is-bridge-active)
  (ok (var-get bridge-active))
)

(define-read-only (get-account-balance (account principal))
  (ok (default-to u0 (get balance (map-get? account-balance { account: account }))))
)

(define-read-only (get-current-toll-rate)
  (ok (var-get toll-rate))
)
