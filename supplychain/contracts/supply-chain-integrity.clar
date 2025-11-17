;; Supply Chain Integrity Monitoring System
;; Blockchain platform for tracking product authenticity through supply chain

;; Renamed from food safety to supply chain with new variable names
(define-constant CHAIN_AUTHORITY tx-sender)
(define-constant ERR_UNAUTHORIZED_ACCESS (err u400))
(define-constant ERR_PRODUCT_NOT_FOUND (err u401))
(define-constant ERR_INVALID_VALIDATOR (err u402))
(define-constant ERR_DATA_VALIDATION_FAILED (err u403))
(define-constant ERR_INTEGRITY_COMPROMISED (err u404))
(define-constant ERR_VERIFICATION_EXPIRED (err u405))
(define-constant ERR_NODE_UNAUTHORIZED (err u406))

(define-data-var next-product-id uint u1)
(define-data-var tracking-enabled bool true)
(define-data-var minimum-integrity-score uint u85)
(define-data-var validator-certification-blocks uint u4380)

(define-map product-registry
  { product-id: uint }
  {
    product-hash: (buff 32),
    product-classification: (string-ascii 90),
    origin-node: principal,
    current-state: (string-ascii 80),
    registration-timestamp: uint,
    latest-verification: uint,
    checkpoint-count: uint,
    integrity-score: uint
  }
)

(define-map verification-checkpoints
  { product-id: uint, checkpoint-id: uint }
  {
    checkpoint-category: (string-ascii 80),
    validating-node: principal,
    node-location: (string-ascii 140),
    verification-timestamp: uint,
    integrity-metric: uint,
    is-verified: bool,
    integrity-hash: (buff 32)
  }
)

(define-map authorized-validators
  { validator: principal }
  {
    validator-entity: (string-ascii 140),
    validation-expertise: (string-ascii 80),
    certification-level: uint,
    is-active: bool,
    validations-performed: uint,
    last-certification-update: uint
  }
)

(define-map product-transfer-history
  { product-id: uint }
  {
    source-location: (string-ascii 140),
    transfer-timestamp: uint,
    destination-node: (string-ascii 140),
    delivery-deadline: uint,
    is-flagged: bool
  }
)

(define-private (validate-ascii-140 (input (string-ascii 140)))
  (and (> (len input) u0) (<= (len input) u140))
)

(define-private (validate-ascii-90 (input (string-ascii 90)))
  (and (> (len input) u0) (<= (len input) u90))
)

(define-private (validate-ascii-80 (input (string-ascii 80)))
  (and (> (len input) u0) (<= (len input) u80))
)

(define-private (validate-integrity-metric (score uint))
  (and (>= score u0) (<= score u100))
)

(define-private (validate-node-principal (node principal))
  (not (is-eq node 'SP000000000000000000002Q6VF78))
)

(define-private (validate-product-registered (product-id uint))
  (is-some (map-get? product-registry { product-id: product-id }))
)

(define-private (validate-tracking-status)
  (var-get tracking-enabled)
)

(define-private (validate-certification-level (level uint))
  (and (>= level u1) (<= level u5))
)

(define-private (validate-hash-integrity (hash (buff 32)))
  (> (len hash) u0)
)

(define-private (validate-delivery-timeline (deadline uint))
  (> deadline stacks-block-height)
)

(define-private (validate-product-id (product-id uint))
  (and (> product-id u0) (< product-id (var-get next-product-id)))
)

(define-public (register-validator 
  (validator principal) 
  (validator-entity (string-ascii 140)) 
  (validation-expertise (string-ascii 80))
  (certification-level uint))
  (begin
    (asserts! (is-eq tx-sender CHAIN_AUTHORITY) ERR_UNAUTHORIZED_ACCESS)
    (asserts! (validate-tracking-status) ERR_UNAUTHORIZED_ACCESS)
    (asserts! (validate-node-principal validator) ERR_DATA_VALIDATION_FAILED)
    (asserts! (validate-ascii-140 validator-entity) ERR_DATA_VALIDATION_FAILED)
    (asserts! (validate-ascii-80 validation-expertise) ERR_DATA_VALIDATION_FAILED)
    (asserts! (validate-certification-level certification-level) ERR_DATA_VALIDATION_FAILED)
    
    (ok (map-set authorized-validators
      { validator: validator }
      { 
        validator-entity: validator-entity, 
        validation-expertise: validation-expertise,
        certification-level: certification-level,
        is-active: true,
        validations-performed: u0,
        last-certification-update: stacks-block-height
      }
    ))
  )
)

(define-public (pause-tracking)
  (begin
    (asserts! (is-eq tx-sender CHAIN_AUTHORITY) ERR_UNAUTHORIZED_ACCESS)
    (var-set tracking-enabled false)
    (ok true)
  )
)

(define-public (resume-tracking)
  (begin
    (asserts! (is-eq tx-sender CHAIN_AUTHORITY) ERR_UNAUTHORIZED_ACCESS)
    (var-set tracking-enabled true)
    (ok true)
  )
)

(define-public (register-product-transfer 
  (product-id uint)
  (source-location (string-ascii 140))
  (destination-node (string-ascii 140))
  (delivery-deadline uint))
  (begin
    (asserts! (validate-tracking-status) ERR_UNAUTHORIZED_ACCESS)
    (asserts! (validate-product-registered product-id) ERR_PRODUCT_NOT_FOUND)
    (asserts! (is-authorized-validator tx-sender) ERR_INVALID_VALIDATOR)
    (asserts! (validate-ascii-140 source-location) ERR_DATA_VALIDATION_FAILED)
    (asserts! (validate-ascii-140 destination-node) ERR_DATA_VALIDATION_FAILED)
    (asserts! (validate-delivery-timeline delivery-deadline) ERR_DATA_VALIDATION_FAILED)
    
    (ok (map-set product-transfer-history
      { product-id: product-id }
      {
        source-location: source-location,
        transfer-timestamp: stacks-block-height,
        destination-node: destination-node,
        delivery-deadline: delivery-deadline,
        is-flagged: false
      }
    ))
  )
)

(define-public (create-product-record 
  (product-hash (buff 32))
  (product-classification (string-ascii 90))
  (integrity-score uint))
  (let ((product-id (var-get next-product-id)))
    (asserts! (validate-tracking-status) ERR_UNAUTHORIZED_ACCESS)
    (asserts! (is-authorized-validator tx-sender) ERR_UNAUTHORIZED_ACCESS)
    (asserts! (validate-hash-integrity product-hash) ERR_DATA_VALIDATION_FAILED)
    (asserts! (validate-ascii-90 product-classification) ERR_DATA_VALIDATION_FAILED)
    (asserts! (validate-integrity-metric integrity-score) ERR_DATA_VALIDATION_FAILED)
    (asserts! (>= integrity-score (var-get minimum-integrity-score)) ERR_INTEGRITY_COMPROMISED)
    
    (map-set product-registry
      { product-id: product-id }
      {
        product-hash: product-hash,
        product-classification: product-classification,
        origin-node: tx-sender,
        current-state: "registered",
        registration-timestamp: stacks-block-height,
        latest-verification: stacks-block-height,
        checkpoint-count: u0,
        integrity-score: integrity-score
      }
    )
    
    (map-set verification-checkpoints
      { product-id: product-id, checkpoint-id: u0 }
      {
        checkpoint-category: "initial-registration",
        validating-node: tx-sender,
        node-location: "Origin Node",
        verification-timestamp: stacks-block-height,
        integrity-metric: integrity-score,
        is-verified: true,
        integrity-hash: product-hash
      }
    )
    
    (var-set next-product-id (+ product-id u1))
    (ok product-id)
  )
)

(define-public (add-verification-checkpoint 
  (product-id uint) 
  (checkpoint-category (string-ascii 80)) 
  (node-location (string-ascii 140)) 
  (integrity-metric uint)
  (integrity-hash (buff 32)))
  (let ((checkpoint-id (+ (get-total-checkpoints product-id) u1))
        (product-data (unwrap! (map-get? product-registry { product-id: product-id }) ERR_PRODUCT_NOT_FOUND)))
    (asserts! (validate-tracking-status) ERR_UNAUTHORIZED_ACCESS)
    (asserts! (is-authorized-validator tx-sender) ERR_UNAUTHORIZED_ACCESS)
    (asserts! (validate-product-id product-id) ERR_DATA_VALIDATION_FAILED)
    (asserts! (validate-ascii-80 checkpoint-category) ERR_DATA_VALIDATION_FAILED)
    (asserts! (validate-ascii-140 node-location) ERR_DATA_VALIDATION_FAILED)
    (asserts! (validate-integrity-metric integrity-metric) ERR_DATA_VALIDATION_FAILED)
    (asserts! (>= integrity-metric (var-get minimum-integrity-score)) ERR_INTEGRITY_COMPROMISED)
    (asserts! (validate-hash-integrity integrity-hash) ERR_DATA_VALIDATION_FAILED)
    
    (map-set verification-checkpoints
      { product-id: product-id, checkpoint-id: checkpoint-id }
      {
        checkpoint-category: checkpoint-category,
        validating-node: tx-sender,
        node-location: node-location,
        verification-timestamp: stacks-block-height,
        integrity-metric: integrity-metric,
        is-verified: (>= integrity-metric (var-get minimum-integrity-score)),
        integrity-hash: integrity-hash
      }
    )
    
    (map-set product-registry
      { product-id: product-id }
      (merge product-data
             { 
               current-state: checkpoint-category,
               latest-verification: stacks-block-height,
               checkpoint-count: (+ (get checkpoint-count product-data) u1),
               integrity-score: integrity-metric
             })
    )
    
    (map-set authorized-validators
      { validator: tx-sender }
      (merge (unwrap-panic (map-get? authorized-validators { validator: tx-sender }))
             { validations-performed: (+ (get validations-performed (unwrap-panic (map-get? authorized-validators { validator: tx-sender }))) u1) })
    )
    
    (ok checkpoint-id)
  )
)

(define-public (initiate-product-recall (product-id uint) (recall-justification (string-ascii 140)))
  (let ((product-data (unwrap! (map-get? product-registry { product-id: product-id }) ERR_PRODUCT_NOT_FOUND)))
    (asserts! (validate-tracking-status) ERR_UNAUTHORIZED_ACCESS)
    (asserts! (or (is-eq tx-sender CHAIN_AUTHORITY) 
                  (is-eq tx-sender (get origin-node product-data))) ERR_UNAUTHORIZED_ACCESS)
    (asserts! (validate-product-id product-id) ERR_DATA_VALIDATION_FAILED)
    (asserts! (validate-ascii-140 recall-justification) ERR_DATA_VALIDATION_FAILED)
    
    (map-set product-transfer-history
      { product-id: product-id }
      (merge (default-to 
               { source-location: "Unknown", transfer-timestamp: u0, destination-node: "Unknown", delivery-deadline: u0, is-flagged: false }
               (map-get? product-transfer-history { product-id: product-id }))
             { is-flagged: true })
    )
    
    (map-set product-registry
      { product-id: product-id }
      (merge product-data { current-state: "recalled" })
    )
    
    (ok true)
  )
)

(define-read-only (get-product-record (product-id uint))
  (map-get? product-registry { product-id: product-id })
)

(define-read-only (get-checkpoint-verification (product-id uint) (checkpoint-id uint))
  (map-get? verification-checkpoints { product-id: product-id, checkpoint-id: checkpoint-id })
)

(define-read-only (get-product-transfer (product-id uint))
  (map-get? product-transfer-history { product-id: product-id })
)

(define-read-only (is-authorized-validator (validator principal))
  (match (map-get? authorized-validators { validator: validator })
    validator-data (and (get is-active validator-data) 
                       (< (- stacks-block-height (get last-certification-update validator-data)) (var-get validator-certification-blocks)))
    false
  )
)

(define-read-only (get-validator-profile (validator principal))
  (map-get? authorized-validators { validator: validator })
)

(define-read-only (get-total-checkpoints (product-id uint))
  (match (map-get? product-registry { product-id: product-id })
    product-data (get checkpoint-count product-data)
    u0
  )
)

(define-read-only (get-tracking-configuration)
  {
    is-enabled: (var-get tracking-enabled),
    next-product-id: (var-get next-product-id),
    minimum-integrity-score: (var-get minimum-integrity-score),
    validator-certification-period: (var-get validator-certification-blocks)
  }
)

(define-read-only (verify-product-integrity (product-id uint))
  (let ((product-data (map-get? product-registry { product-id: product-id }))
        (transfer-data (map-get? product-transfer-history { product-id: product-id })))
    (match product-data
      product (and (>= (get integrity-score product) (var-get minimum-integrity-score))
                (> (get checkpoint-count product) u0)
                (< (- stacks-block-height (get latest-verification product)) (var-get validator-certification-blocks))
                (match transfer-data
                  transfer (not (get is-flagged transfer))
                  true))
      false
    )
  )
)

(define-read-only (assess-integrity-status (product-id uint))
  (let ((product-data (map-get? product-registry { product-id: product-id })))
    (match product-data
      product (< (get integrity-score product) (var-get minimum-integrity-score))
      true
    )
  )
)

(define-read-only (get-product-recall-flag (product-id uint))
  (match (map-get? product-transfer-history { product-id: product-id })
    transfer-data (get is-flagged transfer-data)
    false
  )
)
