;; dimensional-curio-registry
;; Provides secure storage, ownership tracking, and access control for quantum artifacts
;; Built with comprehensive validation layers and permission-based viewing controls

;; -----------------------------
;; System Configuration Constants  
;; -----------------------------

;; Primary system administrator principal
(define-constant NEXUS-OVERSEER tx-sender)

;; Operation result codes
(define-constant ERR-ARTIFACT-MISSING (err u301))
(define-constant ERR-DUPLICATE-ARTIFACT (err u302)) 
(define-constant ERR-INVALID-IDENTIFIER (err u303))
(define-constant ERR-DIMENSION-OUT-OF-BOUNDS (err u304))
(define-constant ERR-AUTHORIZATION-FAILED (err u305))
(define-constant ERR-INVALID-RECIPIENT (err u306))
(define-constant ERR-OVERSEER-ONLY (err u307))
(define-constant ERR-ACCESS-DENIED (err u308))

;; -----------------------------
;; Data Storage Layer
;; -----------------------------

;; Global artifact counter for unique identification
(define-data-var nexus-artifact-total uint u0)

;; Core artifact storage with comprehensive metadata
(define-map quantum-artifacts
  { artifact-id: uint }
  {
    identifier: (string-ascii 64),
    creator: principal, 
    quantum-dimension: uint,
    creation-block: uint,
    metadata: (string-ascii 128),
    classification-tags: (list 10 (string-ascii 32))
  }
)

;; Access control mapping for artifact viewing permissions
(define-map viewing-permissions
  { artifact-id: uint, accessor: principal }
  { has-access: bool }
)

;; -----------------------------
;; Internal Validation Logic
;; -----------------------------

;; Verify creator ownership of specific artifact
(define-private (confirm-creator-rights? (artifact-id uint) (creator principal))
  (match (map-get? quantum-artifacts { artifact-id: artifact-id })
    artifact-data (is-eq (get creator artifact-data) creator)
    false
  )
)

;; Retrieve quantum dimension value for artifact
(define-private (get-quantum-dimension (artifact-id uint))
  (default-to u0 
    (get quantum-dimension 
      (map-get? quantum-artifacts { artifact-id: artifact-id })
    )
  )
)

;; String length boundary validation
(define-private (check-string-bounds (text (string-ascii 64)) (min-length uint) (max-length uint))
  (and 
    (>= (len text) min-length)
    (<= (len text) max-length)
  )
)

;; Safe increment of artifact counter with overflow protection
(define-private (advance-artifact-counter)
  (let ((current-count (var-get nexus-artifact-total)))
    (var-set nexus-artifact-total (+ current-count u1))
    (ok current-count)
  )
)

;; Check artifact existence in nexus
(define-private (artifact-exists? (artifact-id uint))
  (is-some (map-get? quantum-artifacts { artifact-id: artifact-id }))
)

;; Single classification tag validation
(define-private (valid-tag? (tag (string-ascii 32)))
  (and 
    (> (len tag) u0)
    (< (len tag) u33)
  )
)

;; Complete tag list validation with length checks
(define-private (validate-tag-collection? (tags (list 10 (string-ascii 32))))
  (and
    (> (len tags) u0)
    (<= (len tags) u10)
    (is-eq (len (filter valid-tag? tags)) (len tags))
  )
)

;; -----------------------------
;; Public Interface Functions
;; -----------------------------

;; Create new quantum artifact with full metadata
(define-public (forge-quantum-artifact (identifier (string-ascii 64)) (quantum-dimension uint) (metadata (string-ascii 128)) (classification-tags (list 10 (string-ascii 32))))
  (let
    (
      (next-artifact-id (+ (var-get nexus-artifact-total) u1))
    )
    ;; Comprehensive input validation layer
    (asserts! (and (> (len identifier) u0) (< (len identifier) u65)) ERR-INVALID-IDENTIFIER)
    (asserts! (and (> quantum-dimension u0) (< quantum-dimension u1000000000)) ERR-DIMENSION-OUT-OF-BOUNDS)
    (asserts! (and (> (len metadata) u0) (< (len metadata) u129)) ERR-INVALID-IDENTIFIER)
    (asserts! (validate-tag-collection? classification-tags) ERR-INVALID-IDENTIFIER)

    ;; Insert artifact record into nexus storage
    (map-insert quantum-artifacts
      { artifact-id: next-artifact-id }
      {
        identifier: identifier,
        creator: tx-sender,
        quantum-dimension: quantum-dimension,
        creation-block: block-height,
        metadata: metadata,
        classification-tags: classification-tags
      }
    )

    ;; Grant initial viewing permissions to creator
    (map-insert viewing-permissions
      { artifact-id: next-artifact-id, accessor: tx-sender }
      { has-access: true }
    )

    ;; Update global counter and return new artifact ID
    (var-set nexus-artifact-total next-artifact-id)
    (ok next-artifact-id)
  )
)

;; Retrieve artifact metadata information
(define-public (retrieve-artifact-metadata (artifact-id uint))
  (let
    (
      (artifact-data (unwrap! (map-get? quantum-artifacts { artifact-id: artifact-id }) ERR-ARTIFACT-MISSING))
    )
    (ok (get metadata artifact-data))
  )
)

;; Validate identifier string format compliance
(define-public (validate-identifier-format (identifier (string-ascii 64)))
  (ok (and (> (len identifier) u0) (<= (len identifier) u64)))
)

;; Transfer artifact ownership to new principal
(define-public (transfer-artifact-ownership (artifact-id uint) (new-creator principal))
  (let
    (
      (artifact-data (unwrap! (map-get? quantum-artifacts { artifact-id: artifact-id }) ERR-ARTIFACT-MISSING))
    )
    (asserts! (artifact-exists? artifact-id) ERR-ARTIFACT-MISSING)
    (asserts! (is-eq (get creator artifact-data) tx-sender) ERR-AUTHORIZATION-FAILED)

    ;; Update artifact record with new creator
    (map-set quantum-artifacts
      { artifact-id: artifact-id }
      (merge artifact-data { creator: new-creator })
    )
    (ok true)
  )
)

;; Check accessor viewing permissions for artifact
(define-public (check-access-permissions (artifact-id uint) (accessor principal))
  (let
    (
      (permission-record (map-get? viewing-permissions { artifact-id: artifact-id, accessor: accessor }))
    )
    (ok (is-some permission-record))
  )
)

;; Calculate total classification tags for artifact
(define-public (get-classification-count (artifact-id uint))
  (let
    (
      (artifact-data (unwrap! (map-get? quantum-artifacts { artifact-id: artifact-id }) ERR-ARTIFACT-MISSING))
    )
    (ok (len (get classification-tags artifact-data)))
  )
)

;; Update existing artifact with new parameters
(define-public (update-quantum-artifact (artifact-id uint) (new-identifier (string-ascii 64)) (new-quantum-dimension uint) (new-metadata (string-ascii 128)) (new-classification-tags (list 10 (string-ascii 32))))
  (let
    (
      (artifact-data (unwrap! (map-get? quantum-artifacts { artifact-id: artifact-id }) ERR-ARTIFACT-MISSING))
    )
    ;; Permission and input validation checks
    (asserts! (artifact-exists? artifact-id) ERR-ARTIFACT-MISSING)
    (asserts! (is-eq (get creator artifact-data) tx-sender) ERR-AUTHORIZATION-FAILED)
    (asserts! (and (> (len new-identifier) u0) (< (len new-identifier) u65)) ERR-INVALID-IDENTIFIER)
    (asserts! (and (> new-quantum-dimension u0) (< new-quantum-dimension u1000000000)) ERR-DIMENSION-OUT-OF-BOUNDS)
    (asserts! (and (> (len new-metadata) u0) (< (len new-metadata) u129)) ERR-INVALID-IDENTIFIER)
    (asserts! (validate-tag-collection? new-classification-tags) ERR-INVALID-IDENTIFIER)

    ;; Apply updates to artifact record
    (map-set quantum-artifacts
      { artifact-id: artifact-id }
      (merge artifact-data { 
        identifier: new-identifier, 
        quantum-dimension: new-quantum-dimension, 
        metadata: new-metadata, 
        classification-tags: new-classification-tags 
      })
    )
    (ok true)
  )
)

;; Permanently delete artifact from nexus
(define-public (destroy-quantum-artifact (artifact-id uint))
  (let
    (
      (artifact-data (unwrap! (map-get? quantum-artifacts { artifact-id: artifact-id }) ERR-ARTIFACT-MISSING))
    )
    (asserts! (artifact-exists? artifact-id) ERR-ARTIFACT-MISSING)
    (asserts! (is-eq (get creator artifact-data) tx-sender) ERR-AUTHORIZATION-FAILED)

    ;; Remove artifact from nexus storage
    (map-delete quantum-artifacts { artifact-id: artifact-id })
    (ok true)
  )
)

