;; Crop Monitoring Contract
;; Manages crop health tracking and yield predictions

;; Constants
(define-constant CONTRACT-OWNER tx-sender)
(define-constant ERR-NOT-AUTHORIZED (err u200))
(define-constant ERR-CROP-NOT-FOUND (err u201))
(define-constant ERR-INVALID-DATA (err u202))
(define-constant ERR-INVALID-STAGE (err u203))

;; Data Variables
(define-data-var next-crop-id uint u1)

;; Data Maps
(define-map crops
  { crop-id: uint }
  {
    farmer: principal,
    crop-type: (string-ascii 50),
    field-location: { latitude: int, longitude: int },
    planting-date: uint,
    expected-harvest: uint,
    current-stage: (string-ascii 30),
    area-hectares: uint,
    variety: (string-ascii 50)
  }
)

(define-map crop-health
  { crop-id: uint, assessment-date: uint }
  {
    health-score: uint,
    growth-stage: (string-ascii 30),
    disease-indicators: uint,
    pest-pressure: uint,
    stress-level: uint,
    canopy-coverage: uint,
    leaf-color-index: uint
  }
)

(define-map yield-predictions
  { crop-id: uint }
  {
    predicted-yield: uint,
    confidence-level: uint,
    last-updated: uint,
    factors-considered: (string-ascii 200),
    market-value-estimate: uint
  }
)

(define-map farming-recommendations
  { crop-id: uint, recommendation-id: uint }
  {
    recommendation-type: (string-ascii 50),
    description: (string-ascii 200),
    priority: uint,
    implementation-date: uint,
    status: (string-ascii 20)
  }
)

;; Public Functions

;; Register a new crop
(define-public (register-crop (crop-type (string-ascii 50)) (field-lat int) (field-lon int) (planting-date uint) (expected-harvest uint) (area-hectares uint) (variety (string-ascii 50)))
  (let ((crop-id (var-get next-crop-id)))
    (asserts! (> (len crop-type) u0) ERR-INVALID-DATA)
    (asserts! (> area-hectares u0) ERR-INVALID-DATA)
    (asserts! (> expected-harvest planting-date) ERR-INVALID-DATA)
    (asserts! (and (>= field-lat -90000000) (<= field-lat 90000000)) ERR-INVALID-DATA)
    (asserts! (and (>= field-lon -180000000) (<= field-lon 180000000)) ERR-INVALID-DATA)

    (map-set crops
      { crop-id: crop-id }
      {
        farmer: tx-sender,
        crop-type: crop-type,
        field-location: { latitude: field-lat, longitude: field-lon },
        planting-date: planting-date,
        expected-harvest: expected-harvest,
        current-stage: "planted",
        area-hectares: area-hectares,
        variety: variety
      }
    )

    (var-set next-crop-id (+ crop-id u1))
    (ok crop-id)
  )
)

;; Record crop health assessment
(define-public (record-health-assessment (crop-id uint) (health-score uint) (growth-stage (string-ascii 30)) (disease-indicators uint) (pest-pressure uint) (stress-level uint) (canopy-coverage uint) (leaf-color-index uint))
  (let ((crop (unwrap! (map-get? crops { crop-id: crop-id }) ERR-CROP-NOT-FOUND)))
    (asserts! (is-eq (get farmer crop) tx-sender) ERR-NOT-AUTHORIZED)
    (asserts! (<= health-score u100) ERR-INVALID-DATA)
    (asserts! (<= disease-indicators u100) ERR-INVALID-DATA)
    (asserts! (<= pest-pressure u100) ERR-INVALID-DATA)
    (asserts! (<= stress-level u100) ERR-INVALID-DATA)
    (asserts! (<= canopy-coverage u100) ERR-INVALID-DATA)
    (asserts! (<= leaf-color-index u100) ERR-INVALID-DATA)

    (map-set crop-health
      { crop-id: crop-id, assessment-date: block-height }
      {
        health-score: health-score,
        growth-stage: growth-stage,
        disease-indicators: disease-indicators,
        pest-pressure: pest-pressure,
        stress-level: stress-level,
        canopy-coverage: canopy-coverage,
        leaf-color-index: leaf-color-index
      }
    )

    ;; Update crop stage
    (map-set crops
      { crop-id: crop-id }
      (merge crop { current-stage: growth-stage })
    )

    (ok true)
  )
)

;; Update yield prediction
(define-public (update-yield-prediction (crop-id uint) (predicted-yield uint) (confidence-level uint) (factors (string-ascii 200)) (market-value uint))
  (let ((crop (unwrap! (map-get? crops { crop-id: crop-id }) ERR-CROP-NOT-FOUND)))
    (asserts! (is-eq (get farmer crop) tx-sender) ERR-NOT-AUTHORIZED)
    (asserts! (> predicted-yield u0) ERR-INVALID-DATA)
    (asserts! (<= confidence-level u100) ERR-INVALID-DATA)
    (asserts! (> market-value u0) ERR-INVALID-DATA)

    (map-set yield-predictions
      { crop-id: crop-id }
      {
        predicted-yield: predicted-yield,
        confidence-level: confidence-level,
        last-updated: block-height,
        factors-considered: factors,
        market-value-estimate: market-value
      }
    )
    (ok true)
  )
)

;; Add farming recommendation
(define-public (add-recommendation (crop-id uint) (recommendation-id uint) (rec-type (string-ascii 50)) (description (string-ascii 200)) (priority uint) (implementation-date uint))
  (let ((crop (unwrap! (map-get? crops { crop-id: crop-id }) ERR-CROP-NOT-FOUND)))
    (asserts! (is-eq (get farmer crop) tx-sender) ERR-NOT-AUTHORIZED)
    (asserts! (> (len rec-type) u0) ERR-INVALID-DATA)
    (asserts! (> (len description) u0) ERR-INVALID-DATA)
    (asserts! (and (>= priority u1) (<= priority u5)) ERR-INVALID-DATA)

    (map-set farming-recommendations
      { crop-id: crop-id, recommendation-id: recommendation-id }
      {
        recommendation-type: rec-type,
        description: description,
        priority: priority,
        implementation-date: implementation-date,
        status: "pending"
      }
    )
    (ok true)
  )
)

;; Update recommendation status
(define-public (update-recommendation-status (crop-id uint) (recommendation-id uint) (new-status (string-ascii 20)))
  (let ((crop (unwrap! (map-get? crops { crop-id: crop-id }) ERR-CROP-NOT-FOUND)))
    (asserts! (is-eq (get farmer crop) tx-sender) ERR-NOT-AUTHORIZED)
    (asserts! (or (is-eq new-status "pending") (is-eq new-status "implemented") (is-eq new-status "cancelled")) ERR-INVALID-DATA)

    (let ((recommendation (unwrap! (map-get? farming-recommendations { crop-id: crop-id, recommendation-id: recommendation-id }) ERR-INVALID-DATA)))
      (map-set farming-recommendations
        { crop-id: crop-id, recommendation-id: recommendation-id }
        (merge recommendation { status: new-status })
      )
      (ok true)
    )
  )
)

;; Read-only Functions

;; Get crop information
(define-read-only (get-crop (crop-id uint))
  (map-get? crops { crop-id: crop-id })
)

;; Get crop health assessment
(define-read-only (get-crop-health (crop-id uint) (assessment-date uint))
  (map-get? crop-health { crop-id: crop-id, assessment-date: assessment-date })
)

;; Get yield prediction
(define-read-only (get-yield-prediction (crop-id uint))
  (map-get? yield-predictions { crop-id: crop-id })
)

;; Get farming recommendation
(define-read-only (get-recommendation (crop-id uint) (recommendation-id uint))
  (map-get? farming-recommendations { crop-id: crop-id, recommendation-id: recommendation-id })
)

;; Get next crop ID
(define-read-only (get-next-crop-id)
  (var-get next-crop-id)
)
