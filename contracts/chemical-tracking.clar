;; Chemical Tracking Contract
;; Monitors hazardous chemical usage and disposal for dry cleaning operations

;; Constants
(define-constant CONTRACT-OWNER tx-sender)
(define-constant ERR-UNAUTHORIZED (err u101))
(define-constant ERR-NOT-FOUND (err u102))
(define-constant ERR-INVALID-INPUT (err u100))
(define-constant ERR-INSUFFICIENT-INVENTORY (err u104))

;; Data Variables
(define-data-var next-batch-id uint u1)
(define-data-var next-disposal-id uint u1)

;; Data Maps
(define-map chemical-inventory
  { facility-id: uint, chemical-type: (string-ascii 50) }
  {
    current-stock: uint,
    total-purchased: uint,
    total-used: uint,
    total-disposed: uint,
    last-updated: uint
  }
)

(define-map chemical-batches
  { batch-id: uint }
  {
    facility-id: uint,
    chemical-type: (string-ascii 50),
    quantity: uint,
    purchase-date: uint,
    supplier: (string-ascii 100),
    expiry-date: uint,
    is-consumed: bool
  }
)

(define-map chemical-usage
  { facility-id: uint, usage-date: uint }
  {
    chemical-type: (string-ascii 50),
    quantity-used: uint,
    batch-id: uint,
    operator: principal,
    purpose: (string-ascii 100)
  }
)

(define-map disposal-records
  { disposal-id: uint }
  {
    facility-id: uint,
    chemical-type: (string-ascii 50),
    quantity-disposed: uint,
    disposal-date: uint,
    disposal-method: (string-ascii 100),
    waste-handler: (string-ascii 100),
    certificate-number: (string-ascii 50)
  }
)

;; Read-only functions
(define-read-only (get-inventory (facility-id uint) (chemical-type (string-ascii 50)))
  (map-get? chemical-inventory { facility-id: facility-id, chemical-type: chemical-type })
)

(define-read-only (get-batch (batch-id uint))
  (map-get? chemical-batches { batch-id: batch-id })
)

(define-read-only (get-usage-record (facility-id uint) (usage-date uint))
  (map-get? chemical-usage { facility-id: facility-id, usage-date: usage-date })
)

(define-read-only (get-disposal-record (disposal-id uint))
  (map-get? disposal-records { disposal-id: disposal-id })
)

(define-read-only (calculate-usage-rate (facility-id uint) (chemical-type (string-ascii 50)))
  (match (map-get? chemical-inventory { facility-id: facility-id, chemical-type: chemical-type })
    inventory
      (let
        (
          (total-purchased (get total-purchased inventory))
          (total-used (get total-used inventory))
        )
        (if (> total-purchased u0)
          (ok (/ (* total-used u100) total-purchased))
          (ok u0)
        )
      )
    ERR-NOT-FOUND
  )
)

;; Public functions
(define-public (add-chemical-batch
  (facility-id uint)
  (chemical-type (string-ascii 50))
  (quantity uint)
  (supplier (string-ascii 100))
  (expiry-date uint)
)
  (let
    (
      (batch-id (var-get next-batch-id))
      (current-inventory (default-to
        { current-stock: u0, total-purchased: u0, total-used: u0, total-disposed: u0, last-updated: u0 }
        (map-get? chemical-inventory { facility-id: facility-id, chemical-type: chemical-type })
      ))
    )
    (asserts! (> quantity u0) ERR-INVALID-INPUT)
    (asserts! (> (len chemical-type) u0) ERR-INVALID-INPUT)
    (asserts! (> expiry-date block-height) ERR-INVALID-INPUT)

    (map-set chemical-batches
      { batch-id: batch-id }
      {
        facility-id: facility-id,
        chemical-type: chemical-type,
        quantity: quantity,
        purchase-date: block-height,
        supplier: supplier,
        expiry-date: expiry-date,
        is-consumed: false
      }
    )

    (map-set chemical-inventory
      { facility-id: facility-id, chemical-type: chemical-type }
      {
        current-stock: (+ (get current-stock current-inventory) quantity),
        total-purchased: (+ (get total-purchased current-inventory) quantity),
        total-used: (get total-used current-inventory),
        total-disposed: (get total-disposed current-inventory),
        last-updated: block-height
      }
    )

    (var-set next-batch-id (+ batch-id u1))
    (ok batch-id)
  )
)

(define-public (record-chemical-usage
  (facility-id uint)
  (chemical-type (string-ascii 50))
  (quantity-used uint)
  (batch-id uint)
  (purpose (string-ascii 100))
)
  (let
    (
      (current-inventory (unwrap!
        (map-get? chemical-inventory { facility-id: facility-id, chemical-type: chemical-type })
        ERR-NOT-FOUND
      ))
      (batch (unwrap! (map-get? chemical-batches { batch-id: batch-id }) ERR-NOT-FOUND))
    )
    (asserts! (<= (get current-stock current-inventory) quantity-used) ERR-INSUFFICIENT-INVENTORY)
    (asserts! (is-eq (get facility-id batch) facility-id) ERR-INVALID-INPUT)
    (asserts! (is-eq (get chemical-type batch) chemical-type) ERR-INVALID-INPUT)
    (asserts! (> quantity-used u0) ERR-INVALID-INPUT)

    (map-set chemical-usage
      { facility-id: facility-id, usage-date: block-height }
      {
        chemical-type: chemical-type,
        quantity-used: quantity-used,
        batch-id: batch-id,
        operator: tx-sender,
        purpose: purpose
      }
    )

    (map-set chemical-inventory
      { facility-id: facility-id, chemical-type: chemical-type }
      {
        current-stock: (- (get current-stock current-inventory) quantity-used),
        total-purchased: (get total-purchased current-inventory),
        total-used: (+ (get total-used current-inventory) quantity-used),
        total-disposed: (get total-disposed current-inventory),
        last-updated: block-height
      }
    )

    (ok true)
  )
)

(define-public (record-chemical-disposal
  (facility-id uint)
  (chemical-type (string-ascii 50))
  (quantity-disposed uint)
  (disposal-method (string-ascii 100))
  (waste-handler (string-ascii 100))
  (certificate-number (string-ascii 50))
)
  (let
    (
      (disposal-id (var-get next-disposal-id))
      (current-inventory (unwrap!
        (map-get? chemical-inventory { facility-id: facility-id, chemical-type: chemical-type })
        ERR-NOT-FOUND
      ))
    )
    (asserts! (<= (get current-stock current-inventory) quantity-disposed) ERR-INSUFFICIENT-INVENTORY)
    (asserts! (> quantity-disposed u0) ERR-INVALID-INPUT)
    (asserts! (> (len disposal-method) u0) ERR-INVALID-INPUT)

    (map-set disposal-records
      { disposal-id: disposal-id }
      {
        facility-id: facility-id,
        chemical-type: chemical-type,
        quantity-disposed: quantity-disposed,
        disposal-date: block-height,
        disposal-method: disposal-method,
        waste-handler: waste-handler,
        certificate-number: certificate-number
      }
    )

    (map-set chemical-inventory
      { facility-id: facility-id, chemical-type: chemical-type }
      {
        current-stock: (- (get current-stock current-inventory) quantity-disposed),
        total-purchased: (get total-purchased current-inventory),
        total-used: (get total-used current-inventory),
        total-disposed: (+ (get total-disposed current-inventory) quantity-disposed),
        last-updated: block-height
      }
    )

    (var-set next-disposal-id (+ disposal-id u1))
    (ok disposal-id)
  )
)

(define-public (mark-batch-consumed (batch-id uint))
  (let
    (
      (batch (unwrap! (map-get? chemical-batches { batch-id: batch-id }) ERR-NOT-FOUND))
    )
    (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-UNAUTHORIZED)

    (map-set chemical-batches
      { batch-id: batch-id }
      (merge batch { is-consumed: true })
    )
    (ok true)
  )
)
