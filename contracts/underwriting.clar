;; Insurance Underwriting Services Smart Contract
;; Risk evaluation platform with application review, information gathering,
;; risk scoring, and pricing recommendation

(define-constant CONTRACT_OWNER tx-sender)
(define-constant ERR_UNAUTHORIZED (err u100))
(define-constant ERR_INVALID_APPLICATION (err u101))
(define-constant ERR_APPLICATION_NOT_FOUND (err u102))
(define-constant ERR_ALREADY_PROCESSED (err u103))

(define-data-var application-counter uint u0)

(define-map underwriting-applications
  { application-id: uint }
  {
    applicant: principal,
    risk-category: (string-ascii 50),
    coverage-amount: uint,
    premium-estimate: uint,
    risk-score: uint,
    status: (string-ascii 20),
    submission-time: uint,
    processed-time: (optional uint),
    underwriter: (optional principal)
  }
)

(define-map applicant-history
  { applicant: principal }
  { application-count: uint, total-coverage: uint }
)

(define-public (submit-application (risk-category (string-ascii 50)) (coverage-amount uint))
  (let ((application-id (+ (var-get application-counter) u1)))
    (asserts! (> coverage-amount u0) ERR_INVALID_APPLICATION)
    (asserts! (> (len risk-category) u0) ERR_INVALID_APPLICATION)
    
    (map-set underwriting-applications
      { application-id: application-id }
      {
        applicant: tx-sender,
        risk-category: risk-category,
        coverage-amount: coverage-amount,
        premium-estimate: u0,
        risk-score: u0,
        status: "submitted",
        submission-time: stacks-block-height,
        processed-time: none,
        underwriter: none
      }
    )
    
    (map-set applicant-history
      { applicant: tx-sender }
      (merge
        (default-to { application-count: u0, total-coverage: u0 }
                   (map-get? applicant-history { applicant: tx-sender }))
        { application-count: (+ (get application-count
                                   (default-to { application-count: u0, total-coverage: u0 }
                                             (map-get? applicant-history { applicant: tx-sender }))) u1),
          total-coverage: (+ (get total-coverage
                                (default-to { application-count: u0, total-coverage: u0 }
                                          (map-get? applicant-history { applicant: tx-sender })))
                           coverage-amount) }
      )
    )
    
    (var-set application-counter application-id)
    (ok application-id)
  )
)

(define-public (process-underwriting (application-id uint) (risk-score uint) (premium-estimate uint))
  (let ((application (unwrap! (map-get? underwriting-applications { application-id: application-id })
                              ERR_APPLICATION_NOT_FOUND)))
    (asserts! (is-eq (get status application) "submitted") ERR_ALREADY_PROCESSED)
    (asserts! (<= risk-score u100) ERR_INVALID_APPLICATION)
    
    (map-set underwriting-applications
      { application-id: application-id }
      (merge application {
        risk-score: risk-score,
        premium-estimate: premium-estimate,
        status: (if (<= risk-score u70) "approved" "declined"),
        processed-time: (some stacks-block-height),
        underwriter: (some tx-sender)
      })
    )
    
    (ok (if (<= risk-score u70) "approved" "declined"))
  )
)

(define-read-only (get-application (application-id uint))
  (map-get? underwriting-applications { application-id: application-id })
)

(define-read-only (get-applicant-history (applicant principal))
  (map-get? applicant-history { applicant: applicant })
)

(define-read-only (get-application-count)
  (var-get application-counter)
)
