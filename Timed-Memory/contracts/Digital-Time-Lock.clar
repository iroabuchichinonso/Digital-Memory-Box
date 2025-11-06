;; TimeLegacy: Decentralized Time-Locked Memory Preservation System Contract
;; 
;; A blockchain-based platform enabling users to create immutable digital time capsules
;; that unlock automatically after a specified period. Supports both public discovery
;; and private encrypted memories with designated recipient access controls.
;;
;; Key Features:
;; - Time-locked content with configurable unlock periods
;; - Public/private capsule visibility modes
;; - Designated viewer access for private capsules
;; - Random discovery mechanism for public capsules
;; - Per-user storage quotas and system-wide configuration
;; - Comprehensive metadata tracking and access logging

;; Administrative authority for system configuration
(define-constant contract-owner tx-sender)

;; Operation failure codes
(define-constant ERR-UNAUTHORIZED (err u100))
(define-constant ERR-CAPSULE-ALREADY-OPENED (err u101))
(define-constant ERR-TIME-LOCK-ACTIVE (err u102))
(define-constant ERR-CAPSULE-NOT-FOUND (err u103))
(define-constant ERR-ACCESS-DENIED (err u104))
(define-constant ERR-INVALID-INPUT (err u105))
(define-constant ERR-NOT-CAPSULE-OWNER (err u106))
(define-constant ERR-NO-DISCOVERABLE-CAPSULES (err u107))
(define-constant ERR-QUOTA-EXCEEDED (err u108))
(define-constant ERR-REQUIRED-FIELD-EMPTY (err u109))
(define-constant ERR-INVALID-RECIPIENT (err u110))
(define-constant ERR-PARAMETER-OUT-OF-RANGE (err u111))

;; System configuration limits
(define-data-var minimum-lock-period uint u1)
(define-data-var maximum-lock-period uint u52560)
(define-data-var capsules-per-user-limit uint u127)

;; Global state tracking
(define-data-var total-capsules-created uint u0)
(define-data-var entropy-seed uint u1)

;; Core capsule properties indexed by capsule ID
(define-map capsule-creator uint principal)
(define-map encrypted-content-reference uint (string-ascii 256))
(define-map unlock-block-height uint uint)
(define-map private-visibility-flag uint bool)
(define-map access-history-flag uint bool)
(define-map designated-recipient uint principal)
(define-map recipient-specified-flag uint bool)
(define-map capsule-active-status uint bool)

;; Extended capsule metadata
(define-map capsule-title uint (string-ascii 256))
(define-map capsule-description uint (string-ascii 1024))
(define-map media-content-type uint (string-ascii 64))
(define-map creation-block-height uint uint)

;; User ownership tracking with bounded list
(define-map user-owned-capsules principal (list 127 uint))

;; Appends a new capsule ID to user's collection with quota enforcement
;; Returns false if user has reached their capsule limit
(define-private (register-capsule-to-user (owner-address principal) (new-capsule-id uint))
  (let (
    (existing-capsules (default-to (list) (map-get? user-owned-capsules owner-address)))
    (quota-limit (var-get capsules-per-user-limit))
  )
    (if (>= (len existing-capsules) quota-limit)
      false
      (begin
        (map-set user-owned-capsules owner-address 
          (unwrap! (as-max-len? (append existing-capsules new-capsule-id) u127) false))
        true
      )
    )
  )
)

;; Generates pseudo-random values for capsule discovery algorithm
;; Uses linear congruential generator with block height entropy
(define-private (generate-random-value)
  (let ((current-entropy (var-get entropy-seed)))
    (var-set entropy-seed (+ (* current-entropy u37) (+ block-height u17)))
    (var-get entropy-seed)
  )
)

;; Determines if a capsule meets criteria for public discovery
;; Must be active, unlocked, and publicly visible
(define-private (is-capsule-discoverable (capsule-id uint))
  (let (
    (is-currently-active (default-to false (map-get? capsule-active-status capsule-id)))
    (scheduled-unlock (default-to u0 (map-get? unlock-block-height capsule-id)))
    (is-private-capsule (default-to true (map-get? private-visibility-flag capsule-id)))
  )
    (and 
      is-currently-active
      (>= block-height scheduled-unlock)
      (not is-private-capsule)
    )
  )
)

;; Assembles core capsule data structure from storage maps
(define-private (assemble-capsule-record (capsule-id uint))
  {
    creator-address: (default-to tx-sender (map-get? capsule-creator capsule-id)),
    content-hash-fingerprint: (default-to "" (map-get? encrypted-content-reference capsule-id)),
    unlock-at-block-height: (default-to u0 (map-get? unlock-block-height capsule-id)),
    is-private-capsule: (default-to false (map-get? private-visibility-flag capsule-id)),
    has-been-accessed: (default-to false (map-get? access-history-flag capsule-id)),
    designated-viewer-address: (default-to tx-sender (map-get? designated-recipient capsule-id)),
    has-designated-viewer-set: (default-to false (map-get? recipient-specified-flag capsule-id)),
    is-active-capsule: (default-to false (map-get? capsule-active-status capsule-id))
  }
)

;; Assembles metadata structure from storage maps
(define-private (assemble-metadata-record (capsule-id uint))
  {
    display-title: (default-to "" (map-get? capsule-title capsule-id)),
    detailed-description: (default-to "" (map-get? capsule-description capsule-id)),
    content-format-type: (default-to "" (map-get? media-content-type capsule-id)),
    created-at-block-height: (default-to u0 (map-get? creation-block-height capsule-id))
  }
)

;; Validates that a text field contains actual content
(define-private (validate-non-empty-string (input-text (string-ascii 1024)))
  (not (is-eq input-text ""))
)

;; Validates recipient address when designated viewer mode is enabled
;; Prevents use of burn address as recipient
(define-private (validate-recipient-address (recipient-address principal) (has-recipient bool))
  (if has-recipient
    (not (is-eq recipient-address 'SP000000000000000000002Q6VF78))
    true
  )
)

;; Creates a new time-locked memory capsule with full metadata
;; Validates all inputs, enforces quotas, and stores complete capsule data
;; Returns the newly created capsule ID on success
(define-public (create-memory-capsule 
  (content-hash (string-ascii 256)) 
  (title (string-ascii 256))
  (description (string-ascii 1024))
  (content-type (string-ascii 64))
  (lock-duration-blocks uint)
  (is-private-mode bool)
  (viewer-address principal)
  (has-designated-viewer bool))
  (begin
    ;; Validate lock duration within system bounds
    (asserts! 
      (and 
        (>= lock-duration-blocks (var-get minimum-lock-period)) 
        (<= lock-duration-blocks (var-get maximum-lock-period))
      ) 
      ERR-INVALID-INPUT
    )
    
    ;; Verify all required fields contain data
    (asserts! (validate-non-empty-string content-hash) ERR-REQUIRED-FIELD-EMPTY)
    (asserts! (validate-non-empty-string title) ERR-REQUIRED-FIELD-EMPTY)
    (asserts! (validate-non-empty-string description) ERR-REQUIRED-FIELD-EMPTY)
    (asserts! (validate-non-empty-string content-type) ERR-REQUIRED-FIELD-EMPTY)
    
    ;; Validate recipient configuration
    (asserts! 
      (validate-recipient-address viewer-address has-designated-viewer) 
      ERR-INVALID-RECIPIENT
    )
    
    (let (
      (new-capsule-id (var-get total-capsules-created))
      (unlock-at-block (+ block-height lock-duration-blocks))
    )
      ;; Store core capsule properties
      (map-set capsule-creator new-capsule-id tx-sender)
      (map-set encrypted-content-reference new-capsule-id content-hash)
      (map-set unlock-block-height new-capsule-id unlock-at-block)
      (map-set private-visibility-flag new-capsule-id is-private-mode)
      (map-set access-history-flag new-capsule-id false)
      (map-set designated-recipient new-capsule-id viewer-address)
      (map-set recipient-specified-flag new-capsule-id has-designated-viewer)
      (map-set capsule-active-status new-capsule-id true)
      
      ;; Store metadata
      (map-set capsule-title new-capsule-id title)
      (map-set capsule-description new-capsule-id description)
      (map-set media-content-type new-capsule-id content-type)
      (map-set creation-block-height new-capsule-id block-height)
      
      ;; Register capsule to user's collection with quota check
      (asserts! 
        (register-capsule-to-user tx-sender new-capsule-id) 
        ERR-QUOTA-EXCEEDED
      )
      
      ;; Increment global counter and return new ID
      (var-set total-capsules-created (+ new-capsule-id u1))
      (ok new-capsule-id)
    )
  )
)

;; Unlocks a time capsule if lock period has elapsed and caller has permission
;; Enforces access control for private capsules and logs access events
(define-public (unlock-memory-capsule (capsule-id uint))
  (let (
    (is-currently-active (default-to false (map-get? capsule-active-status capsule-id)))
    (scheduled-unlock (default-to u0 (map-get? unlock-block-height capsule-id)))
    (is-private-capsule (default-to false (map-get? private-visibility-flag capsule-id)))
    (creator-address (default-to tx-sender (map-get? capsule-creator capsule-id)))
    (has-recipient (default-to false (map-get? recipient-specified-flag capsule-id)))
    (recipient-address (default-to tx-sender (map-get? designated-recipient capsule-id)))
  )
    ;; Verify capsule exists and is active
    (asserts! is-currently-active ERR-CAPSULE-NOT-FOUND)
    
    ;; Check if time lock has expired
    (asserts! (>= block-height scheduled-unlock) ERR-TIME-LOCK-ACTIVE)
    
    ;; Handle access control based on visibility mode
    (if is-private-capsule
      (begin
        ;; Verify caller has permission to access
        (asserts! 
          (or
            (is-eq tx-sender creator-address)
            (and has-recipient (is-eq tx-sender recipient-address))
          )
          ERR-ACCESS-DENIED
        )
        
        ;; Log access by non-creator
        (if (not (is-eq tx-sender creator-address))
          (map-set access-history-flag capsule-id true)
          true
        )
        (ok true)
      )
      
      ;; Public capsule - grant access and log
      (begin
        (map-set access-history-flag capsule-id true)
        (ok true)
      )
    )
  )
)

;; Deactivates a capsule, removing it from discovery
;; Only callable by capsule creator
(define-public (deactivate-capsule (capsule-id uint))
  (let ((creator-address (default-to tx-sender (map-get? capsule-creator capsule-id))))
    ;; Verify caller is creator
    (asserts! (is-eq tx-sender creator-address) ERR-NOT-CAPSULE-OWNER)
    
    ;; Mark as inactive
    (map-set capsule-active-status capsule-id false)
    (ok true)
  )
)

;; Resets the access log for a capsule
;; Only callable by capsule creator
(define-public (reset-access-history (capsule-id uint))
  (let ((creator-address (default-to tx-sender (map-get? capsule-creator capsule-id))))
    ;; Verify caller is creator
    (asserts! (is-eq tx-sender creator-address) ERR-NOT-CAPSULE-OWNER)
    
    ;; Clear access flag
    (map-set access-history-flag capsule-id false)
    (ok true)
  )
)

;; Checks if a specific capsule can be discovered publicly
;; Returns capsule data if discoverable, none otherwise
(define-read-only (get-discoverable-capsule (capsule-id uint))
  (if (is-capsule-discoverable capsule-id)
    (some (assemble-capsule-record capsule-id))
    none
  )
)

;; Attempts to locate a discoverable capsule at a specific search offset
;; Returns capsule ID if found, zero otherwise
(define-private (search-for-capsule (search-offset uint))
  (let (
    (random-value (generate-random-value))
    (candidate-id (mod (+ random-value search-offset) (var-get total-capsules-created)))
  )
    (if (is-capsule-discoverable candidate-id)
      candidate-id
      u0
    )
  )
)

;; Discovers a random publicly accessible capsule using multiple search attempts
;; Tries five different positions to maximize discovery probability
(define-public (discover-random-capsule)
  (let ((total-count (var-get total-capsules-created)))
    ;; Ensure capsules exist in system
    (asserts! (> total-count u0) ERR-CAPSULE-NOT-FOUND)
    
    ;; Execute five search attempts at different offsets
    (let (
      (search-attempt-1 (search-for-capsule u0))
      (search-attempt-2 (search-for-capsule u1))
      (search-attempt-3 (search-for-capsule u2))
      (search-attempt-4 (search-for-capsule u3))
      (search-attempt-5 (search-for-capsule u4))
    )
      ;; Return first successful discovery
      (if (> search-attempt-1 u0)
        (ok search-attempt-1)
        (if (> search-attempt-2 u0)
          (ok search-attempt-2)
          (if (> search-attempt-3 u0)
            (ok search-attempt-3)
            (if (> search-attempt-4 u0)
              (ok search-attempt-4)
              (if (> search-attempt-5 u0)
                (ok search-attempt-5)
                ERR-NO-DISCOVERABLE-CAPSULES
              )
            )
          )
        )
      )
    )
  )
)

;; Retrieves complete capsule information including metadata
;; Enforces time locks and access controls before returning data
(define-read-only (retrieve-capsule-details (capsule-id uint))
  (let (
    (is-currently-active (default-to false (map-get? capsule-active-status capsule-id)))
    (scheduled-unlock (default-to u0 (map-get? unlock-block-height capsule-id)))
    (is-private-capsule (default-to false (map-get? private-visibility-flag capsule-id)))
    (creator-address (default-to tx-sender (map-get? capsule-creator capsule-id)))
    (has-recipient (default-to false (map-get? recipient-specified-flag capsule-id)))
    (recipient-address (default-to tx-sender (map-get? designated-recipient capsule-id)))
  )
    ;; Verify capsule exists and is active
    (asserts! is-currently-active ERR-CAPSULE-NOT-FOUND)
    
    ;; Check if unlocked
    (asserts! (>= block-height scheduled-unlock) ERR-TIME-LOCK-ACTIVE)
    
    ;; Apply access control for private capsules
    (if is-private-capsule
      (if 
        (or
          (is-eq tx-sender creator-address)
          (and has-recipient (is-eq tx-sender recipient-address))
        )
        (ok {
          record-data: (assemble-capsule-record capsule-id),
          metadata-info: (assemble-metadata-record capsule-id)
        })
        ERR-ACCESS-DENIED
      )
      
      ;; Return data for public capsules
      (ok {
        record-data: (assemble-capsule-record capsule-id),
        metadata-info: (assemble-metadata-record capsule-id)
      })
    )
  )
)

;; Returns the total number of capsules created in the system
(define-read-only (query-total-capsules)
  (ok (var-get total-capsules-created))
)

;; Queries the lock status and remaining time for a capsule
;; Returns whether capsule is unlocked and blocks remaining
(define-read-only (query-lock-status (capsule-id uint))
  (let (
    (is-currently-active (default-to false (map-get? capsule-active-status capsule-id)))
    (scheduled-unlock (default-to u0 (map-get? unlock-block-height capsule-id)))
  )
    (if is-currently-active
      (ok {
        is-unlocked: (>= block-height scheduled-unlock),
        blocks-until-unlock: (if (>= block-height scheduled-unlock)
          u0
          (- scheduled-unlock block-height)
        )
      })
      ERR-CAPSULE-NOT-FOUND
    )
  )
)

;; Returns list of all capsule IDs created by a specific user
(define-read-only (query-user-capsule-list (user-address principal))
  (ok (default-to (list) (map-get? user-owned-capsules user-address)))
)

;; Returns the minimum allowed lock duration in blocks
(define-read-only (query-minimum-lock-period)
  (ok (var-get minimum-lock-period))
)

;; Returns the maximum allowed lock duration in blocks
(define-read-only (query-maximum-lock-period)
  (ok (var-get maximum-lock-period))
)

;; Returns the maximum number of capsules allowed per user
(define-read-only (query-user-quota-limit)
  (ok (var-get capsules-per-user-limit))
)

;; Returns all system configuration parameters as a single record
(define-read-only (query-system-configuration)
  (ok {
    minimum-lock-duration: (var-get minimum-lock-period),
    maximum-lock-duration: (var-get maximum-lock-period),
    maximum-capsules-per-user: (var-get capsules-per-user-limit)
  })
)

;; Updates the minimum lock duration
;; Only callable by contract owner, validates against maximum
(define-public (update-minimum-lock-period (new-minimum uint))
  (begin
    (asserts! (is-eq tx-sender contract-owner) ERR-UNAUTHORIZED)
    (asserts! (> new-minimum u0) ERR-PARAMETER-OUT-OF-RANGE)
    (asserts! (<= new-minimum (var-get maximum-lock-period)) ERR-PARAMETER-OUT-OF-RANGE)
    (var-set minimum-lock-period new-minimum)
    (ok true)
  )
)

;; Updates the maximum lock duration
;; Only callable by contract owner, validates against minimum
(define-public (update-maximum-lock-period (new-maximum uint))
  (begin
    (asserts! (is-eq tx-sender contract-owner) ERR-UNAUTHORIZED)
    (asserts! (>= new-maximum (var-get minimum-lock-period)) ERR-PARAMETER-OUT-OF-RANGE)
    (asserts! (> new-maximum u0) ERR-PARAMETER-OUT-OF-RANGE)
    (var-set maximum-lock-period new-maximum)
    (ok true)
  )
)

;; Updates the per-user capsule quota
;; Only callable by contract owner, enforces list size limits
(define-public (update-user-quota-limit (new-quota uint))
  (begin
    (asserts! (is-eq tx-sender contract-owner) ERR-UNAUTHORIZED)
    (asserts! (and (> new-quota u0) (<= new-quota u127)) ERR-PARAMETER-OUT-OF-RANGE)
    (var-set capsules-per-user-limit new-quota)
    (ok true)
  )
)

;; Updates all system parameters atomically
;; Only callable by contract owner, validates parameter relationships
(define-public (configure-system-parameters (new-min uint) (new-max uint) (new-quota uint))
  (begin
    (asserts! (is-eq tx-sender contract-owner) ERR-UNAUTHORIZED)
    
    ;; Validate all parameters before applying
    (asserts! (> new-min u0) ERR-PARAMETER-OUT-OF-RANGE)
    (asserts! (> new-max u0) ERR-PARAMETER-OUT-OF-RANGE)
    (asserts! (<= new-min new-max) ERR-PARAMETER-OUT-OF-RANGE)
    (asserts! (and (> new-quota u0) (<= new-quota u127)) ERR-PARAMETER-OUT-OF-RANGE)
    
    ;; Apply all changes atomically
    (var-set minimum-lock-period new-min)
    (var-set maximum-lock-period new-max)
    (var-set capsules-per-user-limit new-quota)
    (ok true)
  )
)