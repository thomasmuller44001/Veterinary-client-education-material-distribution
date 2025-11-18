;; title: client-education-coordinator
;; version: 1.0.0
;; summary: Smart contract for managing veterinary client education material distribution
;; description: Provides educational handouts, coordinates discharge instructions, and tracks treatment compliance

;; Constants
(define-constant CONTRACT_OWNER tx-sender)
(define-constant ERR_UNAUTHORIZED (err u100))
(define-constant ERR_MATERIAL_NOT_FOUND (err u101))
(define-constant ERR_CLIENT_NOT_FOUND (err u102))
(define-constant ERR_DISTRIBUTION_NOT_FOUND (err u103))
(define-constant ERR_INVALID_CATEGORY (err u104))
(define-constant ERR_STAFF_NOT_FOUND (err u105))
(define-constant ERR_TREATMENT_NOT_FOUND (err u106))

;; Material categories
(define-constant CATEGORY_GENERAL u1)
(define-constant CATEGORY_SURGICAL u2)
(define-constant CATEGORY_MEDICAL u3)
(define-constant CATEGORY_DENTAL u4)
(define-constant CATEGORY_NUTRITION u5)
(define-constant CATEGORY_BEHAVIOR u6)
(define-constant CATEGORY_PREVENTIVE u7)

;; Data Variables
(define-data-var material-id-nonce uint u0)
(define-data-var client-id-nonce uint u0)
(define-data-var distribution-id-nonce uint u0)
(define-data-var staff-id-nonce uint u0)
(define-data-var treatment-id-nonce uint u0)
(define-data-var total-distributions uint u0)

;; Data Maps

;; Educational materials library
(define-map materials
  { material-id: uint }
  {
    title: (string-ascii 200),
    description: (string-ascii 500),
    category: uint,
    content-version: uint,
    language: (string-ascii 20),
    distribution-count: uint,
    active: bool,
    created-at: uint,
    updated-at: uint
  }
)

;; Client profiles
(define-map clients
  { client-id: uint }
  {
    name: (string-ascii 100),
    contact: (string-ascii 100),
    pet-name: (string-ascii 50),
    pet-species: (string-ascii 50),
    materials-received: uint,
    last-visit: uint,
    compliance-score: uint,
    registered-at: uint
  }
)

;; Distribution records
(define-map distributions
  { distribution-id: uint }
  {
    material-id: uint,
    client-id: uint,
    staff-id: uint,
    treatment-id: (optional uint),
    distribution-method: (string-ascii 50),
    notes: (string-ascii 500),
    acknowledged: bool,
    distributed-at: uint
  }
)

;; Staff members
(define-map staff
  { staff-id: uint }
  {
    name: (string-ascii 100),
    role: (string-ascii 50),
    distributions-made: uint,
    active: bool,
    registered-at: uint
  }
)

;; Treatment associations
(define-map treatments
  { treatment-id: uint }
  {
    name: (string-ascii 100),
    description: (string-ascii 200),
    recommended-materials: (list 10 uint),
    created-at: uint
  }
)

;; Material lookup by title
(define-map material-by-title
  { title: (string-ascii 200) }
  { material-id: uint }
)

;; Client statistics
(define-map client-statistics
  { client-id: uint }
  {
    total-materials: uint,
    total-visits: uint,
    compliance-rate: uint,
    last-material-date: uint
  }
)

;; Public Functions

;; Register educational material
(define-public (register-material (title (string-ascii 200)) (description (string-ascii 500)) (category uint) (language (string-ascii 20)))
  (let
    (
      (new-material-id (+ (var-get material-id-nonce) u1))
      (current-time block-height)
    )
    (asserts! (is-eq tx-sender CONTRACT_OWNER) ERR_UNAUTHORIZED)
    (asserts! (<= category CATEGORY_PREVENTIVE) ERR_INVALID_CATEGORY)
    (asserts! (>= category CATEGORY_GENERAL) ERR_INVALID_CATEGORY)
    
    (map-set materials
      { material-id: new-material-id }
      {
        title: title,
        description: description,
        category: category,
        content-version: u1,
        language: language,
        distribution-count: u0,
        active: true,
        created-at: current-time,
        updated-at: current-time
      }
    )
    
    (map-set material-by-title
      { title: title }
      { material-id: new-material-id }
    )
    
    (var-set material-id-nonce new-material-id)
    (ok new-material-id)
  )
)

;; Register client
(define-public (register-client (name (string-ascii 100)) (contact (string-ascii 100)) (pet-name (string-ascii 50)) (pet-species (string-ascii 50)))
  (let
    (
      (new-client-id (+ (var-get client-id-nonce) u1))
      (current-time block-height)
    )
    
    (map-set clients
      { client-id: new-client-id }
      {
        name: name,
        contact: contact,
        pet-name: pet-name,
        pet-species: pet-species,
        materials-received: u0,
        last-visit: current-time,
        compliance-score: u5,
        registered-at: current-time
      }
    )
    
    (map-set client-statistics
      { client-id: new-client-id }
      {
        total-materials: u0,
        total-visits: u1,
        compliance-rate: u100,
        last-material-date: u0
      }
    )
    
    (var-set client-id-nonce new-client-id)
    (ok new-client-id)
  )
)

;; Distribute material to client
(define-public (distribute-material (material-id uint) (client-id uint) (staff-id uint) (treatment-id (optional uint)) (distribution-method (string-ascii 50)) (notes (string-ascii 500)))
  (let
    (
      (new-distribution-id (+ (var-get distribution-id-nonce) u1))
      (current-time block-height)
      (material (unwrap! (map-get? materials { material-id: material-id }) ERR_MATERIAL_NOT_FOUND))
      (client (unwrap! (map-get? clients { client-id: client-id }) ERR_CLIENT_NOT_FOUND))
      (staff-member (unwrap! (map-get? staff { staff-id: staff-id }) ERR_STAFF_NOT_FOUND))
      (stats (unwrap! (map-get? client-statistics { client-id: client-id }) ERR_CLIENT_NOT_FOUND))
    )
    (asserts! (get active material) ERR_MATERIAL_NOT_FOUND)
    (asserts! (get active staff-member) ERR_STAFF_NOT_FOUND)
    
    (map-set distributions
      { distribution-id: new-distribution-id }
      {
        material-id: material-id,
        client-id: client-id,
        staff-id: staff-id,
        treatment-id: treatment-id,
        distribution-method: distribution-method,
        notes: notes,
        acknowledged: false,
        distributed-at: current-time
      }
    )
    
    (map-set materials
      { material-id: material-id }
      (merge material {
        distribution-count: (+ (get distribution-count material) u1),
        updated-at: current-time
      })
    )
    
    (map-set clients
      { client-id: client-id }
      (merge client {
        materials-received: (+ (get materials-received client) u1),
        last-visit: current-time
      })
    )
    
    (map-set staff
      { staff-id: staff-id }
      (merge staff-member {
        distributions-made: (+ (get distributions-made staff-member) u1)
      })
    )
    
    (map-set client-statistics
      { client-id: client-id }
      (merge stats {
        total-materials: (+ (get total-materials stats) u1),
        last-material-date: current-time
      })
    )
    
    (var-set distribution-id-nonce new-distribution-id)
    (var-set total-distributions (+ (var-get total-distributions) u1))
    (ok new-distribution-id)
  )
)

;; Register staff member
(define-public (register-staff (name (string-ascii 100)) (role (string-ascii 50)))
  (let
    (
      (new-staff-id (+ (var-get staff-id-nonce) u1))
      (current-time block-height)
    )
    (asserts! (is-eq tx-sender CONTRACT_OWNER) ERR_UNAUTHORIZED)
    
    (map-set staff
      { staff-id: new-staff-id }
      {
        name: name,
        role: role,
        distributions-made: u0,
        active: true,
        registered-at: current-time
      }
    )
    
    (var-set staff-id-nonce new-staff-id)
    (ok new-staff-id)
  )
)

;; Register treatment type
(define-public (register-treatment (name (string-ascii 100)) (description (string-ascii 200)) (recommended-materials (list 10 uint)))
  (let
    (
      (new-treatment-id (+ (var-get treatment-id-nonce) u1))
      (current-time block-height)
    )
    (asserts! (is-eq tx-sender CONTRACT_OWNER) ERR_UNAUTHORIZED)
    
    (map-set treatments
      { treatment-id: new-treatment-id }
      {
        name: name,
        description: description,
        recommended-materials: recommended-materials,
        created-at: current-time
      }
    )
    
    (var-set treatment-id-nonce new-treatment-id)
    (ok new-treatment-id)
  )
)

;; Acknowledge material receipt
(define-public (acknowledge-material (distribution-id uint))
  (let
    (
      (distribution (unwrap! (map-get? distributions { distribution-id: distribution-id }) ERR_DISTRIBUTION_NOT_FOUND))
    )
    
    (map-set distributions
      { distribution-id: distribution-id }
      (merge distribution {
        acknowledged: true
      })
    )
    (ok true)
  )
)

;; Update material content
(define-public (update-material (material-id uint) (description (string-ascii 500)))
  (let
    (
      (material (unwrap! (map-get? materials { material-id: material-id }) ERR_MATERIAL_NOT_FOUND))
      (current-time block-height)
    )
    (asserts! (is-eq tx-sender CONTRACT_OWNER) ERR_UNAUTHORIZED)
    
    (map-set materials
      { material-id: material-id }
      (merge material {
        description: description,
        content-version: (+ (get content-version material) u1),
        updated-at: current-time
      })
    )
    (ok true)
  )
)

;; Update client compliance score
(define-public (update-compliance-score (client-id uint) (new-score uint))
  (let
    (
      (client (unwrap! (map-get? clients { client-id: client-id }) ERR_CLIENT_NOT_FOUND))
    )
    (asserts! (is-eq tx-sender CONTRACT_OWNER) ERR_UNAUTHORIZED)
    (asserts! (<= new-score u10) ERR_INVALID_CATEGORY)
    
    (map-set clients
      { client-id: client-id }
      (merge client {
        compliance-score: new-score
      })
    )
    (ok true)
  )
)

;; Update staff status
(define-public (update-staff-status (staff-id uint) (active bool))
  (let
    (
      (staff-member (unwrap! (map-get? staff { staff-id: staff-id }) ERR_STAFF_NOT_FOUND))
    )
    (asserts! (is-eq tx-sender CONTRACT_OWNER) ERR_UNAUTHORIZED)
    
    (map-set staff
      { staff-id: staff-id }
      (merge staff-member {
        active: active
      })
    )
    (ok true)
  )
)

;; Update material status
(define-public (update-material-status (material-id uint) (active bool))
  (let
    (
      (material (unwrap! (map-get? materials { material-id: material-id }) ERR_MATERIAL_NOT_FOUND))
      (current-time block-height)
    )
    (asserts! (is-eq tx-sender CONTRACT_OWNER) ERR_UNAUTHORIZED)
    
    (map-set materials
      { material-id: material-id }
      (merge material {
        active: active,
        updated-at: current-time
      })
    )
    (ok true)
  )
)

;; Read-only Functions

;; Get material details
(define-read-only (get-material (material-id uint))
  (ok (map-get? materials { material-id: material-id }))
)

;; Get material by title
(define-read-only (get-material-by-title (title (string-ascii 200)))
  (match (map-get? material-by-title { title: title })
    lookup (ok (map-get? materials { material-id: (get material-id lookup) }))
    (ok none)
  )
)

;; Get client details
(define-read-only (get-client (client-id uint))
  (ok (map-get? clients { client-id: client-id }))
)

;; Get distribution details
(define-read-only (get-distribution (distribution-id uint))
  (ok (map-get? distributions { distribution-id: distribution-id }))
)

;; Get staff details
(define-read-only (get-staff (staff-id uint))
  (ok (map-get? staff { staff-id: staff-id }))
)

;; Get treatment details
(define-read-only (get-treatment (treatment-id uint))
  (ok (map-get? treatments { treatment-id: treatment-id }))
)

;; Get client statistics
(define-read-only (get-client-statistics (client-id uint))
  (ok (map-get? client-statistics { client-id: client-id }))
)

;; Get total distributions
(define-read-only (get-total-distributions)
  (ok (var-get total-distributions))
)

;; Get material count
(define-read-only (get-material-count)
  (ok (var-get material-id-nonce))
)

;; Get client count
(define-read-only (get-client-count)
  (ok (var-get client-id-nonce))
)

;; Get staff count
(define-read-only (get-staff-count)
  (ok (var-get staff-id-nonce))
)

;; Get treatment count
(define-read-only (get-treatment-count)
  (ok (var-get treatment-id-nonce))
)

;; Get distribution count
(define-read-only (get-distribution-count)
  (ok (var-get distribution-id-nonce))
)

