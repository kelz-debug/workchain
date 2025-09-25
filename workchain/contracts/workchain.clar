;; WorkChain Smart Contract
;; Theme: Professional work history validation and credentialing
;; Where Experience Meets Verification

;; Define constants
(define-constant ERR-NOT-EMPLOYER (err u100))
(define-constant ERR-POSITION-VERIFIED (err u101))
(define-constant ERR-INSUFFICIENT-CREDITS (err u102))
(define-constant ERR-POSITION-INACTIVE (err u103))
(define-constant ERR-VERIFICATION-NOT-COMPLETE (err u104))
(define-constant ERR-NOT-AUTHORIZED (err u105))
(define-constant ERR-ALREADY-DISPUTED (err u106))
(define-constant ERR-NO-DISPUTE (err u107))
(define-constant ERR-INVALID-INPUT (err u108))
(define-constant ERR-INVALID-AMOUNT (err u109))

;; Input validation constants
(define-constant MAX-VERIFICATION-FEE u1000000)
(define-constant MAX-CREDIBILITY-BOOST u500)
(define-constant MIN-EMPLOYMENT-DURATION u1)
(define-constant MAX-EMPLOYMENT-DURATION u52560) ;; ~1 year in blocks
(define-constant MAX-CREDIT-PURCHASE u10000000)

;; Define data maps
(define-map workchain-positions 
  { position-id: uint }
  {
    employer: principal,
    career-verifier: (optional principal),
    verification-fee: uint,
    credibility-boost: uint,
    employment-duration: uint,
    verification-start: (optional uint),
    position-status: (string-ascii 20),
    job-title: (string-ascii 100),
    company-name: (string-ascii 100)
  }
)

(define-map workchain-credits principal uint)

(define-map position-disputes
  { position-id: uint }
  {
    disputer: principal,
    dispute-reason: (string-ascii 200),
    dispute-block: uint,
    resolved: bool
  }
)

(define-map verifier-ratings
  { verifier: principal }
  {
    total-verifications: uint,
    successful-verifications: uint,
    rating-score: uint
  }
)

;; Initialize WorkChain position counter
(define-data-var workchain-position-counter uint u0)

;; Define functions
(define-public (submit-work-history (verification-fee uint) (credibility-boost uint) (employment-duration uint) (job-title (string-ascii 100)) (company-name (string-ascii 100)))
  (let ((position-id (+ (var-get workchain-position-counter) u1)))
    ;; Validate inputs
    (asserts! (and (<= verification-fee MAX-VERIFICATION-FEE) (> verification-fee u0)) ERR-INVALID-INPUT)
    (asserts! (<= credibility-boost MAX-CREDIBILITY-BOOST) ERR-INVALID-INPUT)
    (asserts! (and (>= employment-duration MIN-EMPLOYMENT-DURATION) 
                   (<= employment-duration MAX-EMPLOYMENT-DURATION)) ERR-INVALID-INPUT)
    (asserts! (> (len job-title) u0) ERR-INVALID-INPUT)
    (asserts! (> (len company-name) u0) ERR-INVALID-INPUT)
    
    (map-set workchain-positions 
      { position-id: position-id }
      {
        employer: tx-sender,
        career-verifier: none,
        verification-fee: verification-fee,
        credibility-boost: credibility-boost,
        employment-duration: employment-duration,
        verification-start: none,
        position-status: "AWAITING_VERIFIER",
        job-title: job-title,
        company-name: company-name
      }
    )
    (var-set workchain-position-counter position-id)
    (ok position-id)
  )
)

(define-public (verify-employment (position-id uint))
  (let (
    (position (unwrap! (map-get? workchain-positions { position-id: position-id }) ERR-POSITION-INACTIVE))
    (verifier-credits (default-to u0 (map-get? workchain-credits tx-sender)))
  )
    ;; Validate position-id
    (asserts! (and (> position-id u0) (<= position-id (var-get workchain-position-counter))) ERR-INVALID-INPUT)
    (asserts! (is-none (get career-verifier position)) ERR-POSITION-VERIFIED)
    (asserts! (>= verifier-credits (get verification-fee position)) ERR-INSUFFICIENT-CREDITS)
    
    (map-set workchain-positions { position-id: position-id }
      (merge position { 
        career-verifier: (some tx-sender),
        verification-start: (some block-height),
        position-status: "UNDER_REVIEW"
      })
    )
    (map-set workchain-credits tx-sender (- verifier-credits (get verification-fee position)))
    (map-set workchain-credits (get employer position) (+ (default-to u0 (map-get? workchain-credits (get employer position))) (get verification-fee position)))
    (ok true)
  )
)

(define-public (finalize-verification (position-id uint))
  (let (
    (position (unwrap! (map-get? workchain-positions { position-id: position-id }) ERR-POSITION-INACTIVE))
    (employer-credits (default-to u0 (map-get? workchain-credits tx-sender)))
    (total-payout (+ (get verification-fee position) (/ (* (get verification-fee position) (get credibility-boost position)) u100)))
    (verifier (unwrap! (get career-verifier position) ERR-POSITION-INACTIVE))
  )
    ;; Validate position-id
    (asserts! (and (> position-id u0) (<= position-id (var-get workchain-position-counter))) ERR-INVALID-INPUT)
    (asserts! (is-eq (get employer position) tx-sender) ERR-NOT-EMPLOYER)
    (asserts! (is-eq (get position-status position) "UNDER_REVIEW") ERR-POSITION-INACTIVE)
    (asserts! (>= (- block-height (unwrap! (get verification-start position) ERR-POSITION-INACTIVE)) (get employment-duration position)) ERR-VERIFICATION-NOT-COMPLETE)
    (asserts! (>= employer-credits total-payout) ERR-INSUFFICIENT-CREDITS)
    
    (map-set workchain-credits tx-sender (- employer-credits total-payout))
    (map-set workchain-credits verifier (+ (default-to u0 (map-get? workchain-credits verifier)) total-payout))
    (map-set workchain-positions { position-id: position-id } (merge position { position-status: "VERIFIED" }))
    
    ;; Update verifier rating
    (update-verifier-rating verifier true)
    (ok true)
  )
)

;; NEW FUNCTION 1: Purchase credits for verification activities
(define-public (purchase-credits (amount uint))
  (let ((current-credits (default-to u0 (map-get? workchain-credits tx-sender))))
    ;; Validate amount
    (asserts! (and (> amount u0) (<= amount MAX-CREDIT-PURCHASE)) ERR-INVALID-AMOUNT)
    ;; In a real implementation, you'd handle STX payment here
    (map-set workchain-credits tx-sender (+ current-credits amount))
    (ok amount)
  )
)

;; NEW FUNCTION 2: Dispute a verification
(define-public (dispute-verification (position-id uint) (reason (string-ascii 200)))
  (let (
    (position (unwrap! (map-get? workchain-positions { position-id: position-id }) ERR-POSITION-INACTIVE))
    (existing-dispute (map-get? position-disputes { position-id: position-id }))
  )
    ;; Validate inputs
    (asserts! (and (> position-id u0) (<= position-id (var-get workchain-position-counter))) ERR-INVALID-INPUT)
    (asserts! (> (len reason) u0) ERR-INVALID-INPUT)
    (asserts! (is-none existing-dispute) ERR-ALREADY-DISPUTED)
    (asserts! (or (is-eq (get employer position) tx-sender) 
                  (is-eq (get career-verifier position) (some tx-sender))) ERR-NOT-AUTHORIZED)
    
    (map-set position-disputes { position-id: position-id }
      {
        disputer: tx-sender,
        dispute-reason: reason,
        dispute-block: block-height,
        resolved: false
      }
    )
    (map-set workchain-positions { position-id: position-id } 
      (merge position { position-status: "DISPUTED" }))
    (ok true)
  )
)

;; NEW FUNCTION 3: Resolve dispute (could be extended with governance)
(define-public (resolve-dispute (position-id uint) (in-favor-of-employer bool))
  (let (
    (position (unwrap! (map-get? workchain-positions { position-id: position-id }) ERR-POSITION-INACTIVE))
    (dispute (unwrap! (map-get? position-disputes { position-id: position-id }) ERR-NO-DISPUTE))
    (verifier (unwrap! (get career-verifier position) ERR-POSITION-INACTIVE))
  )
    ;; Validate position-id
    (asserts! (and (> position-id u0) (<= position-id (var-get workchain-position-counter))) ERR-INVALID-INPUT)
    ;; Simple resolution - in practice you'd want proper governance
    (asserts! (not (get resolved dispute)) ERR-NO-DISPUTE)
    
    (if in-favor-of-employer
      (begin
        (map-set workchain-positions { position-id: position-id } 
          (merge position { position-status: "VERIFIED" }))
        (update-verifier-rating verifier true)
      )
      (begin
        (map-set workchain-positions { position-id: position-id } 
          (merge position { position-status: "REJECTED" }))
        (update-verifier-rating verifier false)
      )
    )
    
    (map-set position-disputes { position-id: position-id }
      (merge dispute { resolved: true }))
    (ok in-favor-of-employer)
  )
)

;; Helper function to update verifier ratings
(define-private (update-verifier-rating (verifier principal) (successful bool))
  (let (
    (current-rating (default-to { total-verifications: u0, successful-verifications: u0, rating-score: u100 } 
                                (map-get? verifier-ratings { verifier: verifier })))
    (new-total (+ (get total-verifications current-rating) u1))
    (new-successful (if successful (+ (get successful-verifications current-rating) u1) (get successful-verifications current-rating)))
    (new-score (if (> new-total u0) (/ (* new-successful u100) new-total) u100))
  )
    (map-set verifier-ratings { verifier: verifier }
      {
        total-verifications: new-total,
        successful-verifications: new-successful,
        rating-score: new-score
      }
    )
    true
  )
)

;; Read-only functions
(define-read-only (get-position-record (position-id uint))
  (map-get? workchain-positions { position-id: position-id })
)

(define-read-only (get-credit-balance (professional principal))
  (default-to u0 (map-get? workchain-credits professional))
)

(define-read-only (get-verifier-rating (verifier principal))
  (map-get? verifier-ratings { verifier: verifier })
)

(define-read-only (get-dispute-info (position-id uint))
  (map-get? position-disputes { position-id: position-id })
)

(define-read-only (get-workchain-analytics)
  {
    total-positions: (var-get workchain-position-counter),
    contract-name: "WorkChain - Where Experience Meets Verification"
  }
)