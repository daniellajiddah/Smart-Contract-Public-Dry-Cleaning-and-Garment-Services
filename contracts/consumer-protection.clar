;; Consumer Protection Contract
;; Manages liability for damaged or lost clothing items and dispute resolution

;; Constants
(define-constant CONTRACT-OWNER tx-sender)
(define-constant ERR-UNAUTHORIZED (err u101))
(define-constant ERR-NOT-FOUND (err u102))
(define-constant ERR-INVALID-INPUT (err u100))
(define-constant ERR-CLAIM-EXPIRED (err u105))
(define-constant ERR-ALREADY-RESOLVED (err u103))

;; Data Variables
(define-data-var next-claim-id uint u1)
(define-data-var next-case-id uint u1)
(define-data-var max-claim-amount uint u1000000) ;; Maximum claim in microSTX

;; Data Maps
(define-map insurance-claims
  { claim-id: uint }
  {
    facility-id: uint,
    customer: principal,
    ticket-id: uint,
    claim-type: (string-ascii 50),
    item-description: (string-ascii 200),
    claimed-value: uint,
    incident-date: uint,
    claim-date: uint,
    status: (string-ascii 20),
    evidence-hash: (optional (buff 32)),
    adjuster: (optional principal),
    settlement-amount: (optional uint),
    resolution-date: (optional uint)
  }
)

(define-map dispute-cases
  { case-id: uint }
  {
    claim-id: uint,
    customer: principal,
    facility-id: uint,
    dispute-reason: (string-ascii 300),
    customer-evidence: (string-ascii 500),
    facility-response: (optional (string-ascii 500)),
    mediator: (optional principal),
    case-status: (string-ascii 20),
    filing-date: uint,
    resolution-date: (optional uint),
    final-decision: (optional (string-ascii 300))
  }
)

(define-map facility-insurance
  { facility-id: uint }
  {
    insurance-provider: (string-ascii 100),
    policy-number: (string-ascii 50),
    coverage-amount: uint,
    premium-paid: uint,
    policy-start-date: uint,
    policy-end-date: uint,
    is-active: bool,
    claims-count: uint,
    total-payouts: uint
  }
)

(define-map customer-complaints
  { facility-id: uint, complaint-date: uint }
  {
    customer: principal,
    complaint-type: (string-ascii 50),
    description: (string-ascii 400),
    severity-level: uint,
    is-resolved: bool,
    resolution-notes: (optional (string-ascii 300)),
    resolution-date: (optional uint)
  }
)

(define-map compensation-records
  { claim-id: uint }
  {
    compensation-type: (string-ascii 50),
    amount: uint,
    payment-date: uint,
    payment-method: (string-ascii 50),
    recipient: principal,
    transaction-reference: (optional (string-ascii 100))
  }
)

;; Read-only functions
(define-read-only (get-claim (claim-id uint))
  (map-get? insurance-claims { claim-id: claim-id })
)

(define-read-only (get-dispute-case (case-id uint))
  (map-get? dispute-cases { case-id: case-id })
)

(define-read-only (get-facility-insurance (facility-id uint))
  (map-get? facility-insurance { facility-id: facility-id })
)

(define-read-only (get-complaint (facility-id uint) (complaint-date uint))
  (map-get? customer-complaints { facility-id: facility-id, complaint-date: complaint-date })
)

(define-read-only (get-compensation-record (claim-id uint))
  (map-get? compensation-records { claim-id: claim-id })
)

(define-read-only (calculate-claim-value (item-type (string-ascii 50)) (age-in-days uint))
  ;; Simple depreciation calculation
  (let
    (
      (base-value (if (is-eq item-type "suit") u50000
                  (if (is-eq item-type "dress") u30000
                  (if (is-eq item-type "coat") u40000
                  u20000))))
      (depreciation-rate u5) ;; 5% per year
      (years (/ age-in-days u365))
      (depreciation (* base-value (* years depreciation-rate) (/ u1 u100)))
    )
    (if (> depreciation base-value)
      u0
      (- base-value depreciation)
    )
  )
)

;; Public functions
(define-public (file-insurance-claim
  (facility-id uint)
  (ticket-id uint)
  (claim-type (string-ascii 50))
  (item-description (string-ascii 200))
  (claimed-value uint)
  (incident-date uint)
  (evidence-hash (optional (buff 32)))
)
  (let
    (
      (claim-id (var-get next-claim-id))
    )
    (asserts! (<= claimed-value (var-get max-claim-amount)) ERR-INVALID-INPUT)
    (asserts! (> (len claim-type) u0) ERR-INVALID-INPUT)
    (asserts! (> (len item-description) u0) ERR-INVALID-INPUT)
    (asserts! (<= incident-date block-height) ERR-INVALID-INPUT)

    (map-set insurance-claims
      { claim-id: claim-id }
      {
        facility-id: facility-id,
        customer: tx-sender,
        ticket-id: ticket-id,
        claim-type: claim-type,
        item-description: item-description,
        claimed-value: claimed-value,
        incident-date: incident-date,
        claim-date: block-height,
        status: "pending",
        evidence-hash: evidence-hash,
        adjuster: none,
        settlement-amount: none,
        resolution-date: none
      }
    )

    (var-set next-claim-id (+ claim-id u1))
    (ok claim-id)
  )
)

(define-public (assign-claim-adjuster (claim-id uint) (adjuster principal))
  (let
    (
      (claim (unwrap! (map-get? insurance-claims { claim-id: claim-id }) ERR-NOT-FOUND))
    )
    (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-UNAUTHORIZED)
    (asserts! (is-eq (get status claim) "pending") ERR-INVALID-INPUT)

    (map-set insurance-claims
      { claim-id: claim-id }
      (merge claim {
        adjuster: (some adjuster),
        status: "investigating"
      })
    )
    (ok true)
  )
)

(define-public (settle-claim (claim-id uint) (settlement-amount uint))
  (let
    (
      (claim (unwrap! (map-get? insurance-claims { claim-id: claim-id }) ERR-NOT-FOUND))
      (facility-id (get facility-id claim))
      (current-insurance (unwrap!
        (map-get? facility-insurance { facility-id: facility-id })
        ERR-NOT-FOUND
      ))
    )
    (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-UNAUTHORIZED)
    (asserts! (is-eq (get status claim) "investigating") ERR-INVALID-INPUT)
    (asserts! (<= settlement-amount (get claimed-value claim)) ERR-INVALID-INPUT)

    (map-set insurance-claims
      { claim-id: claim-id }
      (merge claim {
        settlement-amount: (some settlement-amount),
        status: "settled",
        resolution-date: (some block-height)
      })
    )

    (map-set facility-insurance
      { facility-id: facility-id }
      (merge current-insurance {
        claims-count: (+ (get claims-count current-insurance) u1),
        total-payouts: (+ (get total-payouts current-insurance) settlement-amount)
      })
    )

    (ok true)
  )
)

(define-public (file-dispute
  (claim-id uint)
  (dispute-reason (string-ascii 300))
  (customer-evidence (string-ascii 500))
)
  (let
    (
      (case-id (var-get next-case-id))
      (claim (unwrap! (map-get? insurance-claims { claim-id: claim-id }) ERR-NOT-FOUND))
    )
    (asserts! (is-eq tx-sender (get customer claim)) ERR-UNAUTHORIZED)
    (asserts! (> (len dispute-reason) u0) ERR-INVALID-INPUT)

    (map-set dispute-cases
      { case-id: case-id }
      {
        claim-id: claim-id,
        customer: tx-sender,
        facility-id: (get facility-id claim),
        dispute-reason: dispute-reason,
        customer-evidence: customer-evidence,
        facility-response: none,
        mediator: none,
        case-status: "open",
        filing-date: block-height,
        resolution-date: none,
        final-decision: none
      }
    )

    (var-set next-case-id (+ case-id u1))
    (ok case-id)
  )
)

(define-public (respond-to-dispute (case-id uint) (facility-response (string-ascii 500)))
  (let
    (
      (dispute (unwrap! (map-get? dispute-cases { case-id: case-id }) ERR-NOT-FOUND))
    )
    (asserts! (is-eq (get case-status dispute) "open") ERR-ALREADY-RESOLVED)
    (asserts! (> (len facility-response) u0) ERR-INVALID-INPUT)

    (map-set dispute-cases
      { case-id: case-id }
      (merge dispute {
        facility-response: (some facility-response),
        case-status: "responded"
      })
    )
    (ok true)
  )
)

(define-public (assign-mediator (case-id uint) (mediator principal))
  (let
    (
      (dispute (unwrap! (map-get? dispute-cases { case-id: case-id }) ERR-NOT-FOUND))
    )
    (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-UNAUTHORIZED)
    (asserts! (is-eq (get case-status dispute) "responded") ERR-INVALID-INPUT)

    (map-set dispute-cases
      { case-id: case-id }
      (merge dispute {
        mediator: (some mediator),
        case-status: "mediation"
      })
    )
    (ok true)
  )
)

(define-public (resolve-dispute (case-id uint) (final-decision (string-ascii 300)))
  (let
    (
      (dispute (unwrap! (map-get? dispute-cases { case-id: case-id }) ERR-NOT-FOUND))
    )
    (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-UNAUTHORIZED)
    (asserts! (is-eq (get case-status dispute) "mediation") ERR-INVALID-INPUT)
    (asserts! (> (len final-decision) u0) ERR-INVALID-INPUT)

    (map-set dispute-cases
      { case-id: case-id }
      (merge dispute {
        final-decision: (some final-decision),
        case-status: "resolved",
        resolution-date: (some block-height)
      })
    )
    (ok true)
  )
)

(define-public (register-facility-insurance
  (facility-id uint)
  (insurance-provider (string-ascii 100))
  (policy-number (string-ascii 50))
  (coverage-amount uint)
  (premium-paid uint)
  (policy-duration uint)
)
  (begin
    (asserts! (> (len insurance-provider) u0) ERR-INVALID-INPUT)
    (asserts! (> (len policy-number) u0) ERR-INVALID-INPUT)
    (asserts! (> coverage-amount u0) ERR-INVALID-INPUT)
    (asserts! (> policy-duration u0) ERR-INVALID-INPUT)

    (map-set facility-insurance
      { facility-id: facility-id }
      {
        insurance-provider: insurance-provider,
        policy-number: policy-number,
        coverage-amount: coverage-amount,
        premium-paid: premium-paid,
        policy-start-date: block-height,
        policy-end-date: (+ block-height policy-duration),
        is-active: true,
        claims-count: u0,
        total-payouts: u0
      }
    )
    (ok true)
  )
)

(define-public (file-complaint
  (facility-id uint)
  (complaint-type (string-ascii 50))
  (description (string-ascii 400))
  (severity-level uint)
)
  (begin
    (asserts! (> (len complaint-type) u0) ERR-INVALID-INPUT)
    (asserts! (> (len description) u0) ERR-INVALID-INPUT)
    (asserts! (<= severity-level u5) ERR-INVALID-INPUT)

    (map-set customer-complaints
      { facility-id: facility-id, complaint-date: block-height }
      {
        customer: tx-sender,
        complaint-type: complaint-type,
        description: description,
        severity-level: severity-level,
        is-resolved: false,
        resolution-notes: none,
        resolution-date: none
      }
    )
    (ok true)
  )
)

(define-public (resolve-complaint
  (facility-id uint)
  (complaint-date uint)
  (resolution-notes (string-ascii 300))
)
  (let
    (
      (complaint (unwrap!
        (map-get? customer-complaints { facility-id: facility-id, complaint-date: complaint-date })
        ERR-NOT-FOUND
      ))
    )
    (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-UNAUTHORIZED)
    (asserts! (not (get is-resolved complaint)) ERR-ALREADY-RESOLVED)

    (map-set customer-complaints
      { facility-id: facility-id, complaint-date: complaint-date }
      (merge complaint {
        is-resolved: true,
        resolution-notes: (some resolution-notes),
        resolution-date: (some block-height)
      })
    )
    (ok true)
  )
)

(define-public (record-compensation
  (claim-id uint)
  (compensation-type (string-ascii 50))
  (amount uint)
  (payment-method (string-ascii 50))
  (transaction-reference (optional (string-ascii 100)))
)
  (let
    (
      (claim (unwrap! (map-get? insurance-claims { claim-id: claim-id }) ERR-NOT-FOUND))
    )
    (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-UNAUTHORIZED)
    (asserts! (is-eq (get status claim) "settled") ERR-INVALID-INPUT)
    (asserts! (> amount u0) ERR-INVALID-INPUT)

    (map-set compensation-records
      { claim-id: claim-id }
      {
        compensation-type: compensation-type,
        amount: amount,
        payment-date: block-height,
        payment-method: payment-method,
        recipient: (get customer claim),
        transaction-reference: transaction-reference
      }
    )
    (ok true)
  )
)
