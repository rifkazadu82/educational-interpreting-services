;; Educational Interpreting Services Coordination
;; Manages interpreter scheduling, qualifications, sessions, and billing

(define-data-var platform-admin principal tx-sender)
(define-data-var session-counter uint u0)
(define-data-var invoice-counter uint u0)

(define-map interpreters
  { interpreter-id: principal }
  {
    name: (string-ascii 100),
    languages: (list 10 (string-ascii 30)),
    certifications: (list 5 (string-ascii 50)),
    hourly-rate: uint,
    verified: bool,
    active: bool
  }
)

(define-map sessions
  { session-id: uint }
  {
    interpreter-id: principal,
    client: (string-ascii 100),
    scheduled-date: uint,
    duration-hours: uint,
    language: (string-ascii 30),
    status: (string-ascii 20),
    location: (string-ascii 150)
  }
)

(define-map invoices
  { invoice-id: uint }
  {
    session-id: uint,
    interpreter-id: principal,
    amount: uint,
    paid: bool,
    payment-date: (optional uint)
  }
)

(define-constant ERR-NOT-AUTHORIZED (err u100))
(define-constant ERR-NOT-FOUND (err u101))
(define-constant ERR-ALREADY-EXISTS (err u102))
(define-constant ERR-NOT-VERIFIED (err u103))
(define-constant ERR-INVALID-STATUS (err u104))

(define-public (register-interpreter 
    (interpreter-id principal) 
    (name (string-ascii 100))
    (languages (list 10 (string-ascii 30)))
    (certifications (list 5 (string-ascii 50)))
    (hourly-rate uint))
  (begin
    (asserts! (is-eq tx-sender (var-get platform-admin)) ERR-NOT-AUTHORIZED)
    (asserts! (is-none (map-get? interpreters { interpreter-id: interpreter-id })) ERR-ALREADY-EXISTS)
    (ok (map-set interpreters
      { interpreter-id: interpreter-id }
      {
        name: name,
        languages: languages,
        certifications: certifications,
        hourly-rate: hourly-rate,
        verified: false,
        active: true
      }
    ))
  )
)

(define-public (verify-interpreter (interpreter-id principal))
  (let
    (
      (interpreter (unwrap! (map-get? interpreters { interpreter-id: interpreter-id }) ERR-NOT-FOUND))
    )
    (asserts! (is-eq tx-sender (var-get platform-admin)) ERR-NOT-AUTHORIZED)
    (ok (map-set interpreters
      { interpreter-id: interpreter-id }
      (merge interpreter { verified: true })
    ))
  )
)

(define-public (schedule-session
    (interpreter-id principal)
    (client (string-ascii 100))
    (scheduled-date uint)
    (duration-hours uint)
    (language (string-ascii 30))
    (location (string-ascii 150)))
  (let
    (
      (interpreter (unwrap! (map-get? interpreters { interpreter-id: interpreter-id }) ERR-NOT-FOUND))
      (session-id (var-get session-counter))
    )
    (asserts! (is-eq tx-sender (var-get platform-admin)) ERR-NOT-AUTHORIZED)
    (asserts! (get verified interpreter) ERR-NOT-VERIFIED)
    (asserts! (get active interpreter) ERR-NOT-FOUND)
    
    (map-set sessions
      { session-id: session-id }
      {
        interpreter-id: interpreter-id,
        client: client,
        scheduled-date: scheduled-date,
        duration-hours: duration-hours,
        language: language,
        status: "scheduled",
        location: location
      }
    )
    
    (var-set session-counter (+ session-id u1))
    (ok session-id)
  )
)

(define-public (update-session-status (session-id uint) (new-status (string-ascii 20)))
  (let
    (
      (session (unwrap! (map-get? sessions { session-id: session-id }) ERR-NOT-FOUND))
    )
    (asserts! (is-eq tx-sender (var-get platform-admin)) ERR-NOT-AUTHORIZED)
    (ok (map-set sessions
      { session-id: session-id }
      (merge session { status: new-status })
    ))
  )
)

(define-public (generate-invoice (session-id uint))
  (let
    (
      (session (unwrap! (map-get? sessions { session-id: session-id }) ERR-NOT-FOUND))
      (interpreter (unwrap! (map-get? interpreters { interpreter-id: (get interpreter-id session) }) ERR-NOT-FOUND))
      (invoice-id (var-get invoice-counter))
      (amount (* (get duration-hours session) (get hourly-rate interpreter)))
    )
    (asserts! (is-eq tx-sender (var-get platform-admin)) ERR-NOT-AUTHORIZED)
    (asserts! (is-eq (get status session) "completed") ERR-INVALID-STATUS)
    
    (map-set invoices
      { invoice-id: invoice-id }
      {
        session-id: session-id,
        interpreter-id: (get interpreter-id session),
        amount: amount,
        paid: false,
        payment-date: none
      }
    )
    
    (var-set invoice-counter (+ invoice-id u1))
    (ok invoice-id)
  )
)

(define-public (mark-invoice-paid (invoice-id uint) (payment-date uint))
  (let
    (
      (invoice (unwrap! (map-get? invoices { invoice-id: invoice-id }) ERR-NOT-FOUND))
    )
    (asserts! (is-eq tx-sender (var-get platform-admin)) ERR-NOT-AUTHORIZED)
    (ok (map-set invoices
      { invoice-id: invoice-id }
      (merge invoice { 
        paid: true,
        payment-date: (some payment-date)
      })
    ))
  )
)

(define-public (deactivate-interpreter (interpreter-id principal))
  (let
    (
      (interpreter (unwrap! (map-get? interpreters { interpreter-id: interpreter-id }) ERR-NOT-FOUND))
    )
    (asserts! (is-eq tx-sender (var-get platform-admin)) ERR-NOT-AUTHORIZED)
    (ok (map-set interpreters
      { interpreter-id: interpreter-id }
      (merge interpreter { active: false })
    ))
  )
)

(define-read-only (get-interpreter (interpreter-id principal))
  (ok (map-get? interpreters { interpreter-id: interpreter-id }))
)

(define-read-only (get-session (session-id uint))
  (ok (map-get? sessions { session-id: session-id }))
)

(define-read-only (get-invoice (invoice-id uint))
  (ok (map-get? invoices { invoice-id: invoice-id }))
)

(define-read-only (get-platform-admin)
  (ok (var-get platform-admin))
)

