;; title: kennel_boarding_reservation_system
;; version: 1.0.0
;; summary: Smart contract for Kennel Boarding Reservation System

(define-constant ERR-NOT-FOUND u404)
(define-constant ERR-UNAUTHORIZED u401)
(define-constant ERR-INVALID-DATES u400)
(define-constant ERR-ALREADY-BOOKED u409)
(define-constant ERR-INSUFFICIENT-FUNDS u402)

(define-data-var contract-owner principal tx-sender)
(define-data-var price-per-night uint u50000000)
(define-data-var total-reservations uint u0)

(define-map reservations
  { reservation-id: uint }
  {
    owner: principal,
    dog-name: (string-ascii 50),
    check-in: uint,
    check-out: uint,
    total-cost: uint,
    status: (string-ascii 20),
    created-at: uint
  }
)

(define-map dog-profiles
  { owner: principal }
  {
    dog-name: (string-ascii 50),
    breed: (string-ascii 50),
    age: uint,
    notes: (string-ascii 200)
  }
)

(define-map availability
  { date: uint }
  {
    available-slots: uint,
    reserved-slots: uint
  }
)

(define-read-only (get-reservation (reservation-id uint))
  (map-get? reservations { reservation-id: reservation-id })
)

(define-read-only (get-dog-profile (owner principal))
  (map-get? dog-profiles { owner: owner })
)

(define-read-only (calculate-total-cost (nights uint))
  (ok (* nights (var-get price-per-night)))
)

(define-public (register-dog (dog-name (string-ascii 50)) (breed (string-ascii 50)) (age uint))
  (begin
    (map-set dog-profiles
      { owner: tx-sender }
      {
        dog-name: dog-name,
        breed: breed,
        age: age,
        notes: ""
      }
    )
    (ok true)
  )
)

(define-public (create-reservation (dog-name (string-ascii 50)) (check-in uint) (check-out uint))
  (let
    (
      (reservation-id (+ (var-get total-reservations) u1))
      (nights (- check-out check-in))
      (total-cost (* nights (var-get price-per-night)))
    )
    (if (>= check-in check-out)
      (err ERR-INVALID-DATES)
      (begin
        (map-set reservations
          { reservation-id: reservation-id }
          {
            owner: tx-sender,
            dog-name: dog-name,
            check-in: check-in,
            check-out: check-out,
            total-cost: total-cost,
            status: "confirmed",
            created-at: burn-block-height
          }
        )
        (var-set total-reservations reservation-id)
        (ok reservation-id)
      )
    )
  )
)

(define-public (cancel-reservation (reservation-id uint))
  (let
    (
      (reservation (map-get? reservations { reservation-id: reservation-id }))
    )
    (if (is-none reservation)
      (err ERR-NOT-FOUND)
      (let
        (
          (res (unwrap-panic reservation))
        )
        (if (not (is-eq (get owner res) tx-sender))
          (err ERR-UNAUTHORIZED)
          (begin
            (map-set reservations
              { reservation-id: reservation-id }
              (merge res { status: "cancelled" })
            )
            (ok true)
          )
        )
      )
    )
  )
)

(define-public (update-price-per-night (new-price uint))
  (if (not (is-eq tx-sender (var-get contract-owner)))
    (err ERR-UNAUTHORIZED)
    (begin
      (var-set price-per-night new-price)
      (ok true)
    )
  )
)

(define-public (checkout-reservation (reservation-id uint))
  (let
    (
      (reservation (map-get? reservations { reservation-id: reservation-id }))
    )
    (if (is-none reservation)
      (err ERR-NOT-FOUND)
      (let
        (
          (res (unwrap-panic reservation))
        )
        (if (not (is-eq (get owner res) tx-sender))
          (err ERR-UNAUTHORIZED)
          (begin
            (map-set reservations
              { reservation-id: reservation-id }
              (merge res { status: "completed" })
            )
            (ok true)
          )
        )
      )
    )
  )
)
