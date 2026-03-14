;; title: employer_tax_service_registry
;; version: 1.0.0
;; summary: Smart contract for Employer Tax Service Registry

(define-constant ERR-NOT-FOUND u404)
(define-constant ERR-UNAUTHORIZED u401)
(define-constant ERR-INVALID-INPUT u400)
(define-constant ERR-ALREADY-EXISTS u409)
(define-constant ERR-SERVICE-INACTIVE u503)

(define-data-var contract-owner principal tx-sender)
(define-data-var next-service-id uint u0)

(define-map tax-services
  { service-id: uint }
  {
    provider: principal,
    name: (string-ascii 100),
    service-type: (string-ascii 50),
    hourly-rate: uint,
    is-active: bool,
    created-at: uint,
    last-updated: uint
  }
)

(define-map service-registrations
  { registration-id: uint }
  {
    employer: principal,
    service-id: uint,
    registration-date: uint,
    status: (string-ascii 20),
    fee-paid: uint
  }
)

(define-map provider-index
  { provider: principal }
  { service-ids: (list 50 uint) }
)

(define-read-only (get-service (service-id uint))
  (map-get? tax-services { service-id: service-id })
)

(define-read-only (get-service-by-provider (provider principal))
  (map-get? provider-index { provider: provider })
)

(define-read-only (get-registration (registration-id uint))
  (map-get? service-registrations { registration-id: registration-id })
)

(define-public (register-tax-service (name (string-ascii 100)) (service-type (string-ascii 50)) (hourly-rate uint))
  (let
    (
      (service-id (var-get next-service-id))
    )
    (if (is-eq hourly-rate u0)
      (err ERR-INVALID-INPUT)
      (begin
        (map-set tax-services
          { service-id: service-id }
          {
            provider: tx-sender,
            name: name,
            service-type: service-type,
            hourly-rate: hourly-rate,
            is-active: true,
            created-at: burn-block-height,
            last-updated: burn-block-height
          }
        )
        (var-set next-service-id (+ service-id u1))
        (ok service-id)
      )
    )
  )
)

(define-public (deactivate-service (service-id uint))
  (let
    (
      (service (map-get? tax-services { service-id: service-id }))
    )
    (match service
      service-data
        (if (is-eq (get provider service-data) tx-sender)
          (begin
            (map-set tax-services
              { service-id: service-id }
              (merge service-data { is-active: false, last-updated: burn-block-height })
            )
            (ok true)
          )
          (err ERR-UNAUTHORIZED)
        )
      (err ERR-NOT-FOUND)
    )
  )
)

(define-public (enroll-employer (service-id uint) (employer principal) (fee-amount uint))
  (let
    (
      (service (map-get? tax-services { service-id: service-id }))
      (registration-id (var-get next-service-id))
    )
    (match service
      service-data
        (if (not (get is-active service-data))
          (err ERR-SERVICE-INACTIVE)
          (begin
            (map-set service-registrations
              { registration-id: registration-id }
              {
                employer: employer,
                service-id: service-id,
                registration-date: burn-block-height,
                status: "active",
                fee-paid: fee-amount
              }
            )
            (ok registration-id)
          )
        )
      (err ERR-NOT-FOUND)
    )
  )
)

(define-public (update-service-rate (service-id uint) (new-rate uint))
  (let
    (
      (service (map-get? tax-services { service-id: service-id }))
    )
    (match service
      service-data
        (if (is-eq (get provider service-data) tx-sender)
          (begin
            (map-set tax-services
              { service-id: service-id }
              (merge service-data { hourly-rate: new-rate, last-updated: burn-block-height })
            )
            (ok true)
          )
          (err ERR-UNAUTHORIZED)
        )
      (err ERR-NOT-FOUND)
    )
  )
)

(define-public (cancel-registration (registration-id uint))
  (let
    (
      (registration (map-get? service-registrations { registration-id: registration-id }))
    )
    (match registration
      reg-data
        (if (is-eq (get employer reg-data) tx-sender)
          (begin
            (map-set service-registrations
              { registration-id: registration-id }
              (merge reg-data { status: "cancelled" })
            )
            (ok true)
          )
          (err ERR-UNAUTHORIZED)
        )
      (err ERR-NOT-FOUND)
    )
  )
)
