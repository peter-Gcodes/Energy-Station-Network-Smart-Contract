;; Energy Station Network Smart Contract
;; Manages energy stations, power transactions, payments, and reward points

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-required (err u100))
(define-constant err-not-found (err u101))
(define-constant err-unauthorized (err u102))
(define-constant err-insufficient-funds (err u103))
(define-constant err-station-active (err u104))
(define-constant err-invalid-input (err u105))
(define-constant err-session-active (err u106))
(define-constant err-station-offline (err u107))

;; Data Variables
(define-data-var station-counter uint u0)
(define-data-var session-counter uint u0)
(define-data-var reward-rate uint u10)
(define-data-var platform-fee uint u5)

;; Data Maps
(define-map energy-stations
  uint
  {
    owner: principal,
    location: (string-ascii 100),
    price-per-unit: uint,
    max-capacity: uint,
    is-active: bool,
    total-revenue: uint
  }
)

(define-map power-sessions
  uint
  {
    station-id: uint,
    user: principal,
    start-time: uint,
    end-time: (optional uint),
    units-consumed: uint,
    total-cost: uint,
    is-active: bool
  }
)

(define-map user-balances principal uint)
(define-map user-rewards principal uint)
(define-map station-ratings uint { total-score: uint, rating-count: uint })

;; Private Functions
(define-private (calculate-cost (units uint) (price-per-unit uint))
  (* units price-per-unit)
)

(define-private (calculate-rewards (amount uint))
  (/ (* amount (var-get reward-rate)) u100)
)

(define-private (calculate-platform-fee (amount uint))
  (/ (* amount (var-get platform-fee)) u100)
)

;; Read-Only Functions
(define-read-only (get-station (station-id uint))
  (map-get? energy-stations station-id)
)

(define-read-only (get-session (session-id uint))
  (map-get? power-sessions session-id)
)

(define-read-only (get-user-balance (user principal))
  (default-to u0 (map-get? user-balances user))
)

(define-read-only (get-reward-points (user principal))
  (default-to u0 (map-get? user-rewards user))
)

(define-read-only (get-station-rating (station-id uint))
  (match (map-get? station-ratings station-id)
    rating (ok { 
      average: (if (> (get rating-count rating) u0)
                  (/ (get total-score rating) (get rating-count rating))
                  u0),
      count: (get rating-count rating)
    })
    (ok { average: u0, count: u0 })
  )
)

(define-read-only (get-station-count)
  (var-get station-counter)
)

(define-read-only (get-session-count)
  (var-get session-counter)
)

;; Public Functions

(define-public (register-station (location (string-ascii 100)) (price-per-unit uint) (max-capacity uint))
  (let
    (
      (station-id (+ (var-get station-counter) u1))
    )
    (asserts! (> price-per-unit u0) err-invalid-input)
    (asserts! (> max-capacity u0) err-invalid-input)
    (map-set energy-stations station-id {
      owner: tx-sender,
      location: location,
      price-per-unit: price-per-unit,
      max-capacity: max-capacity,
      is-active: true,
      total-revenue: u0
    })
    (var-set station-counter station-id)
    (ok station-id)
  )
)

(define-public (update-station-price (station-id uint) (new-price uint))
  (let
    (
      (station (unwrap! (map-get? energy-stations station-id) err-not-found))
    )
    (asserts! (is-eq tx-sender (get owner station)) err-unauthorized)
    (asserts! (> new-price u0) err-invalid-input)
    (map-set energy-stations station-id (merge station { price-per-unit: new-price }))
    (ok true)
  )
)

(define-public (toggle-station-status (station-id uint))
  (let
    (
      (station (unwrap! (map-get? energy-stations station-id) err-not-found))
    )
    (asserts! (is-eq tx-sender (get owner station)) err-unauthorized)
    (map-set energy-stations station-id 
      (merge station { is-active: (not (get is-active station)) }))
    (ok true)
  )
)

(define-public (deposit-funds (amount uint))
  (begin
    (asserts! (> amount u0) err-invalid-input)
    (try! (stx-transfer? amount tx-sender (as-contract tx-sender)))
    (map-set user-balances tx-sender 
      (+ (get-user-balance tx-sender) amount))
    (ok true)
  )
)

(define-public (start-session (station-id uint))
  (let
    (
      (station (unwrap! (map-get? energy-stations station-id) err-not-found))
      (session-id (+ (var-get session-counter) u1))
    )
    (asserts! (get is-active station) err-station-offline)
    (map-set power-sessions session-id {
      station-id: station-id,
      user: tx-sender,
      start-time: block-height,
      end-time: none,
      units-consumed: u0,
      total-cost: u0,
      is-active: true
    })
    (var-set session-counter session-id)
    (ok session-id)
  )
)

(define-public (end-session (session-id uint) (units-consumed uint))
  (let
    (
      (session (unwrap! (map-get? power-sessions session-id) err-not-found))
      (station (unwrap! (map-get? energy-stations (get station-id session)) err-not-found))
      (total-cost (calculate-cost units-consumed (get price-per-unit station)))
      (user-balance (get-user-balance (get user session)))
      (fee-amount (calculate-platform-fee total-cost))
      (station-revenue (- total-cost fee-amount))
      (rewards (calculate-rewards total-cost))
    )
    (asserts! (is-eq tx-sender (get user session)) err-unauthorized)
    (asserts! (get is-active session) err-not-found)
    (asserts! (>= user-balance total-cost) err-insufficient-funds)
    (asserts! (> units-consumed u0) err-invalid-input)
    (map-set user-balances (get user session) (- user-balance total-cost))
    (try! (as-contract (stx-transfer? station-revenue tx-sender (get owner station))))
    (map-set energy-stations (get station-id session)
      (merge station { total-revenue: (+ (get total-revenue station) station-revenue) }))
    (map-set user-rewards (get user session)
      (+ (get-reward-points (get user session)) rewards))
    (map-set power-sessions session-id
      (merge session {
        end-time: (some block-height),
        units-consumed: units-consumed,
        total-cost: total-cost,
        is-active: false
      }))
    (ok total-cost)
  )
)

(define-public (rate-station (station-id uint) (stars uint))
  (let
    (
      (station (unwrap! (map-get? energy-stations station-id) err-not-found))
      (current-rating (default-to { total-score: u0, rating-count: u0 } 
        (map-get? station-ratings station-id)))
    )
    (asserts! (and (>= stars u1) (<= stars u5)) err-invalid-input)
    (map-set station-ratings station-id {
      total-score: (+ (get total-score current-rating) stars),
      rating-count: (+ (get rating-count current-rating) u1)
    })
    (ok true)
  )
)

(define-public (redeem-rewards (points uint))
  (let
    (
      (user-points (get-reward-points tx-sender))
    )
    (asserts! (>= user-points points) err-insufficient-funds)
    (asserts! (> points u0) err-invalid-input)
    (map-set user-rewards tx-sender (- user-points points))
    (map-set user-balances tx-sender (+ (get-user-balance tx-sender) points))
    (ok true)
  )
)

(define-public (withdraw-revenue (station-id uint) (amount uint))
  (let
    (
      (station (unwrap! (map-get? energy-stations station-id) err-not-found))
    )
    (asserts! (is-eq tx-sender (get owner station)) err-unauthorized)
    (asserts! (>= (get total-revenue station) amount) err-insufficient-funds)
    (asserts! (> amount u0) err-invalid-input)
    (map-set energy-stations station-id
      (merge station { total-revenue: (- (get total-revenue station) amount) }))
    (ok true)
  )
)

(define-public (set-reward-rate (new-rate uint))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-required)
    (asserts! (<= new-rate u100) err-invalid-input)
    (var-set reward-rate new-rate)
    (ok true)
  )
)

(define-public (set-platform-fee (new-fee uint))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-required)
    (asserts! (<= new-fee u100) err-invalid-input)
    (var-set platform-fee new-fee)
    (ok true)
  )
)