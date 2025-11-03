;; payroll-oracle
;; Feeds and aggregates off-chain data for payroll

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-authorized (err u101))
(define-constant err-not-found (err u102))
(define-constant err-invalid-rate (err u103))
(define-constant err-stale-data (err u104))
(define-constant err-insufficient-sources (err u105))
(define-constant err-already-exists (err u106))
(define-constant err-source-inactive (err u107))

;; Data Variables
(define-data-var min-sources uint u3)
(define-data-var max-rate-age uint u144) ;; ~1 day in blocks
(define-data-var rate-update-counter uint u0)
(define-data-var base-currency (string-ascii 10) "USD")

;; Data Maps
(define-map authorized-sources
  principal
  { active: bool, reputation: uint, total-updates: uint }
)

(define-map exchange-rates
  { currency-pair: (string-ascii 20) }
  {
    rate: uint,
    last-updated: uint,
    source: principal,
    verified: bool
  }
)

(define-map rate-submissions
  { currency-pair: (string-ascii 20), source: principal, timestamp: uint }
  { rate: uint, submitted-at: uint }
)

(define-map aggregated-rates
  { currency-pair: (string-ascii 20), height: uint }
  {
    median-rate: uint,
    source-count: uint,
    confidence: uint
  }
)

(define-map payroll-periods
  uint
  {
    start-block: uint,
    end-block: uint,
    total-employees: uint,
    total-amount: uint,
    processed: bool
  }
)

(define-map employee-payments
  { period-id: uint, employee: principal }
  {
    amount: uint,
    currency: (string-ascii 10),
    exchange-rate: uint,
    paid: bool,
    payment-block: uint
  }
)

;; Private Functions
(define-private (is-rate-fresh (last-update uint))
  (<= (- stacks-block-height last-update) (var-get max-rate-age))
)

(define-private (calculate-confidence (source-count uint))
  (if (>= source-count (var-get min-sources))
    (if (> (* source-count u20) u100)
      u100
      (* source-count u20)
    )
    u0
  )
)

;; Read Only Functions
(define-read-only (get-exchange-rate (currency-pair (string-ascii 20)))
  (map-get? exchange-rates { currency-pair: currency-pair })
)

(define-read-only (get-source-info (source principal))
  (map-get? authorized-sources source)
)

(define-read-only (get-rate-submission 
  (currency-pair (string-ascii 20))
  (source principal)
  (timestamp uint)
)
  (map-get? rate-submissions {
    currency-pair: currency-pair,
    source: source,
    timestamp: timestamp
  })
)

(define-read-only (get-aggregated-rate (currency-pair (string-ascii 20)) (height uint))
  (map-get? aggregated-rates {
    currency-pair: currency-pair,
    height: height
  })
)

(define-read-only (get-payroll-period (period-id uint))
  (map-get? payroll-periods period-id)
)

(define-read-only (get-employee-payment (period-id uint) (employee principal))
  (map-get? employee-payments {
    period-id: period-id,
    employee: employee
  })
)

(define-read-only (is-source-authorized (source principal))
  (match (get-source-info source)
    source-data (get active source-data)
    false
  )
)

(define-read-only (get-min-sources)
  (var-get min-sources)
)

(define-read-only (get-base-currency)
  (var-get base-currency)
)

(define-read-only (is-rate-verified (currency-pair (string-ascii 20)))
  (match (get-exchange-rate currency-pair)
    rate-data
      (and
        (get verified rate-data)
        (is-rate-fresh (get last-updated rate-data))
      )
    false
  )
)

;; Public Functions
(define-public (add-authorized-source (source principal))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (is-none (get-source-info source)) err-already-exists)
    
    (map-set authorized-sources source {
      active: true,
      reputation: u100,
      total-updates: u0
    })
    
    (ok true)
  )
)

(define-public (deactivate-source (source principal))
  (let
    (
      (source-data (unwrap! (get-source-info source) err-not-found))
    )
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    
    (map-set authorized-sources source
      (merge source-data { active: false })
    )
    
    (ok true)
  )
)

(define-public (submit-exchange-rate
  (currency-pair (string-ascii 20))
  (rate uint)
)
  (let
    (
      (source-data (unwrap! (get-source-info tx-sender) err-not-authorized))
    )
    (asserts! (get active source-data) err-source-inactive)
    (asserts! (> rate u0) err-invalid-rate)
    
    ;; Record submission
    (map-set rate-submissions
      {
        currency-pair: currency-pair,
        source: tx-sender,
        timestamp: stacks-block-height
      }
      {
        rate: rate,
        submitted-at: stacks-block-height
      }
    )
    
    ;; Update exchange rate
    (map-set exchange-rates
      { currency-pair: currency-pair }
      {
        rate: rate,
        last-updated: stacks-block-height,
        source: tx-sender,
        verified: false
      }
    )
    
    ;; Update source stats
    (map-set authorized-sources tx-sender
      (merge source-data {
        total-updates: (+ (get total-updates source-data) u1)
      })
    )
    
    (var-set rate-update-counter (+ (var-get rate-update-counter) u1))
    
    (ok true)
  )
)

(define-public (verify-exchange-rate
  (currency-pair (string-ascii 20))
  (source-count uint)
)
  (let
    (
      (rate-data (unwrap! (get-exchange-rate currency-pair) err-not-found))
    )
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (>= source-count (var-get min-sources)) err-insufficient-sources)
    (asserts! (is-rate-fresh (get last-updated rate-data)) err-stale-data)
    
    (map-set exchange-rates
      { currency-pair: currency-pair }
      (merge rate-data { verified: true })
    )
    
    (ok true)
  )
)

(define-public (aggregate-rates
  (currency-pair (string-ascii 20))
  (median-rate uint)
  (source-count uint)
)
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (>= source-count (var-get min-sources)) err-insufficient-sources)
    
    (map-set aggregated-rates
      {
        currency-pair: currency-pair,
        height: stacks-block-height
      }
      {
        median-rate: median-rate,
        source-count: source-count,
        confidence: (calculate-confidence source-count)
      }
    )
    
    (ok true)
  )
)

(define-public (create-payroll-period
  (period-id uint)
  (duration uint)
  (total-employees uint)
  (total-amount uint)
)
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (is-none (get-payroll-period period-id)) err-already-exists)
    
    (map-set payroll-periods period-id {
      start-block: stacks-block-height,
      end-block: (+ stacks-block-height duration),
      total-employees: total-employees,
      total-amount: total-amount,
      processed: false
    })
    
    (ok true)
  )
)

(define-public (record-payment
  (period-id uint)
  (employee principal)
  (amount uint)
  (currency (string-ascii 10))
  (exchange-rate uint)
)
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    
    (map-set employee-payments
      {
        period-id: period-id,
        employee: employee
      }
      {
        amount: amount,
        currency: currency,
        exchange-rate: exchange-rate,
        paid: true,
        payment-block: stacks-block-height
      }
    )
    
    (ok true)
  )
)

(define-public (finalize-payroll-period (period-id uint))
  (let
    (
      (period-data (unwrap! (get-payroll-period period-id) err-not-found))
    )
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    
    (map-set payroll-periods period-id
      (merge period-data { processed: true })
    )
    
    (ok true)
  )
)

(define-public (update-min-sources (new-min uint))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (> new-min u0) err-invalid-rate)
    (var-set min-sources new-min)
    (ok true)
  )
)

(define-public (update-max-rate-age (new-age uint))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (> new-age u0) err-invalid-rate)
    (var-set max-rate-age new-age)
    (ok true)
  )
)

(define-public (update-source-reputation (source principal) (new-reputation uint))
  (let
    (
      (source-data (unwrap! (get-source-info source) err-not-found))
    )
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (<= new-reputation u100) err-invalid-rate)
    
    (map-set authorized-sources source
      (merge source-data { reputation: new-reputation })
    )
    
    (ok true)
  )
)

;; title: payroll-oracle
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

