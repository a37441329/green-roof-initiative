;; Tokenized Urban Green Roof Initiative
;; A decentralized system to incentivize and track eco-friendly rooftop installations

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-found (err u101))
(define-constant err-already-exists (err u102))
(define-constant err-unauthorized (err u103))
(define-constant err-invalid-input (err u104))
(define-constant err-not-auditor (err u105))
(define-constant err-already-verified (err u106))
(define-constant err-maintenance-not-due (err u107))
(define-constant err-insufficient-balance (err u108))
(define-constant err-building-not-active (err u109))
(define-constant err-installation-not-verified (err u110))

;; Token reward multipliers (in basis points for precision)
(define-constant base-installation-reward u10000)
(define-constant maintenance-bonus u2000)
(define-constant quality-multiplier u150)
(define-constant size-multiplier u100)

;; Time constants (in blocks, ~10 minutes per block)
(define-constant maintenance-interval u13140) ;; ~91 days
(define-constant verification-window u1440) ;; ~10 days

;; Data Variables
(define-data-var total-buildings-registered uint u0)
(define-data-var total-green-roof-area uint u0)
(define-data-var total-rewards-distributed uint u0)
(define-data-var total-auditors uint u0)
(define-data-var contract-active bool true)

;; Data Maps

;; Building registry with comprehensive details
(define-map buildings
  { building-id: uint }
  {
    owner: principal,
    location-hash: (buff 32),
    roof-area: uint,
    registration-height: uint,
    status: (string-ascii 25),
    total-rewards-earned: uint
  }
)

;; Green roof installation details
(define-map installations
  { building-id: uint }
  {
    green-coverage-area: uint,
    vegetation-type: (string-ascii 50),
    water-retention-capacity: uint,
    installation-height: uint,
    verified: bool,
    verified-by: (optional principal),
    verification-height: uint,
    quality-score: uint
  }
)

;; Maintenance tracking
(define-map maintenance-records
  { building-id: uint, maintenance-id: uint }
  {
    submitted-height: uint,
    verified: bool,
    verified-by: (optional principal),
    verification-height: uint,
    maintenance-quality: uint,
    notes-hash: (buff 32)
  }
)

;; Track maintenance count per building
(define-map building-maintenance-count
  { building-id: uint }
  { count: uint }
)

;; Track last maintenance for each building
(define-map last-maintenance
  { building-id: uint }
  { last-maintenance-height: uint }
)

;; Reward balances for building owners
(define-map reward-balances
  { owner: principal }
  { balance: uint }
)

;; Auditor registry
(define-map auditors
  { auditor: principal }
  {
    certified: bool,
    certification-height: uint,
    verifications-completed: uint,
    reputation-score: uint
  }
)

;; Building owner lookup
(define-map owner-buildings
  { owner: principal, index: uint }
  { building-id: uint }
)

;; Track number of buildings per owner
(define-map owner-building-count
  { owner: principal }
  { count: uint }
)

;; Environmental impact tracking
(define-map environmental-impact
  { building-id: uint }
  {
    annual-water-retention: uint,
    temperature-reduction: uint,
    carbon-offset: uint,
    biodiversity-score: uint
  }
)

;; Private Functions

(define-private (calculate-installation-reward (coverage-area uint) (quality-score uint))
  (let
    (
      (base-reward base-installation-reward)
      (size-bonus (/ (* coverage-area size-multiplier) u100))
      (quality-bonus (/ (* base-reward quality-score) u100))
    )
    (+ base-reward (+ size-bonus quality-bonus))
  )
)

(define-private (calculate-maintenance-reward (quality uint) (consecutive-count uint))
  (let
    (
      (base-reward maintenance-bonus)
      (quality-bonus (/ (* base-reward quality) u100))
      (consistency-bonus (* consecutive-count u100))
    )
    (+ base-reward (+ quality-bonus consistency-bonus))
  )
)

(define-private (is-maintenance-due (building-id uint) (current-height uint))
  (match (map-get? last-maintenance { building-id: building-id })
    last-record
      (>= (- current-height (get last-maintenance-height last-record)) maintenance-interval)
    true
  )
)

(define-private (update-environmental-metrics (building-id uint) (coverage-area uint))
  (let
    (
      (water-retention (* coverage-area u50))
      (temp-reduction (/ coverage-area u10))
      (carbon-offset (* coverage-area u2))
      (bio-score (/ coverage-area u20))
    )
    (map-set environmental-impact
      { building-id: building-id }
      {
        annual-water-retention: water-retention,
        temperature-reduction: temp-reduction,
        carbon-offset: carbon-offset,
        biodiversity-score: bio-score
      }
    )
  )
)

;; Read-only Functions

(define-read-only (get-building-info (building-id uint))
  (map-get? buildings { building-id: building-id })
)

(define-read-only (get-installation-details (building-id uint))
  (map-get? installations { building-id: building-id })
)

(define-read-only (get-maintenance-record (building-id uint) (maintenance-id uint))
  (map-get? maintenance-records { building-id: building-id, maintenance-id: maintenance-id })
)

(define-read-only (get-reward-balance (owner principal))
  (default-to 
    { balance: u0 }
    (map-get? reward-balances { owner: owner })
  )
)

(define-read-only (get-auditor-status (auditor principal))
  (map-get? auditors { auditor: auditor })
)

(define-read-only (get-environmental-impact (building-id uint))
  (map-get? environmental-impact { building-id: building-id })
)

(define-read-only (get-total-buildings)
  (var-get total-buildings-registered)
)

(define-read-only (get-total-green-area)
  (var-get total-green-roof-area)
)

(define-read-only (get-total-rewards-distributed)
  (var-get total-rewards-distributed)
)

(define-read-only (is-auditor (address principal))
  (match (map-get? auditors { auditor: address })
    auditor-data (get certified auditor-data)
    false
  )
)

(define-read-only (get-building-maintenance-count (building-id uint))
  (default-to
    { count: u0 }
    (map-get? building-maintenance-count { building-id: building-id })
  )
)

(define-read-only (get-owner-building-count (owner principal))
  (default-to
    { count: u0 }
    (map-get? owner-building-count { owner: owner })
  )
)

(define-read-only (get-owner-building-at-index (owner principal) (index uint))
  (map-get? owner-buildings { owner: owner, index: index })
)

(define-read-only (check-maintenance-due (building-id uint))
  (let
    ((current-height stacks-block-height))
    (is-maintenance-due building-id current-height)
  )
)

(define-read-only (calculate-environmental-impact (building-id uint))
  (match (map-get? installations { building-id: building-id })
    installation
      (let
        (
          (coverage (get green-coverage-area installation))
          (water-capacity (get water-retention-capacity installation))
        )
        (ok {
          estimated-water-retention: (* coverage u50),
          estimated-carbon-offset: (* coverage u2),
          estimated-temp-reduction: (/ coverage u10)
        })
      )
    err-not-found
  )
)

;; Public Functions

(define-public (register-building (location-hash (buff 32)) (roof-area uint))
  (let
    (
      (building-id (+ (var-get total-buildings-registered) u1))
      (owner-count (get count (get-owner-building-count tx-sender)))
    )
    (asserts! (var-get contract-active) err-owner-only)
    (asserts! (> roof-area u0) err-invalid-input)
    (asserts! (is-none (map-get? buildings { building-id: building-id })) err-already-exists)
    
    (map-set buildings
      { building-id: building-id }
      {
        owner: tx-sender,
        location-hash: location-hash,
        roof-area: roof-area,
        registration-height: stacks-block-height,
        status: "registered",
        total-rewards-earned: u0
      }
    )
    
    (map-set owner-buildings
      { owner: tx-sender, index: owner-count }
      { building-id: building-id }
    )
    
    (map-set owner-building-count
      { owner: tx-sender }
      { count: (+ owner-count u1) }
    )
    
    (var-set total-buildings-registered building-id)
    (ok building-id)
  )
)

(define-public (submit-installation 
  (building-id uint)
  (green-coverage-area uint)
  (vegetation-type (string-ascii 50))
  (water-retention-capacity uint))
  (let
    (
      (building (unwrap! (map-get? buildings { building-id: building-id }) err-not-found))
    )
    (asserts! (is-eq tx-sender (get owner building)) err-unauthorized)
    (asserts! (> green-coverage-area u0) err-invalid-input)
    (asserts! (<= green-coverage-area (get roof-area building)) err-invalid-input)
    (asserts! (is-none (map-get? installations { building-id: building-id })) err-already-exists)
    
    (map-set installations
      { building-id: building-id }
      {
        green-coverage-area: green-coverage-area,
        vegetation-type: vegetation-type,
        water-retention-capacity: water-retention-capacity,
        installation-height: stacks-block-height,
        verified: false,
        verified-by: none,
        verification-height: u0,
        quality-score: u0
      }
    )
    
    (map-set buildings
      { building-id: building-id }
      (merge building { status: "installation-submitted" })
    )
    
    (ok true)
  )
)

(define-public (verify-installation (building-id uint) (quality-score uint))
  (let
    (
      (installation (unwrap! (map-get? installations { building-id: building-id }) err-not-found))
      (building (unwrap! (map-get? buildings { building-id: building-id }) err-not-found))
      (auditor-data (unwrap! (map-get? auditors { auditor: tx-sender }) err-not-auditor))
    )
    (asserts! (get certified auditor-data) err-not-auditor)
    (asserts! (not (get verified installation)) err-already-verified)
    (asserts! (<= quality-score u100) err-invalid-input)
    (asserts! (>= quality-score u50) err-invalid-input)
    
    (let
      (
        (coverage-area (get green-coverage-area installation))
        (reward (calculate-installation-reward coverage-area quality-score))
        (current-balance (get balance (get-reward-balance (get owner building))))
      )
      
      (map-set installations
        { building-id: building-id }
        (merge installation {
          verified: true,
          verified-by: (some tx-sender),
          verification-height: stacks-block-height,
          quality-score: quality-score
        })
      )
      
      (map-set buildings
        { building-id: building-id }
        (merge building {
          status: "active",
          total-rewards-earned: reward
        })
      )
      
      (map-set reward-balances
        { owner: (get owner building) }
        { balance: (+ current-balance reward) }
      )
      
      (map-set auditors
        { auditor: tx-sender }
        (merge auditor-data {
          verifications-completed: (+ (get verifications-completed auditor-data) u1),
          reputation-score: (+ (get reputation-score auditor-data) u10)
        })
      )
      
      (update-environmental-metrics building-id coverage-area)
      (var-set total-green-roof-area (+ (var-get total-green-roof-area) coverage-area))
      (var-set total-rewards-distributed (+ (var-get total-rewards-distributed) reward))
      
      (ok reward)
    )
  )
)

(define-public (submit-maintenance (building-id uint) (notes-hash (buff 32)))
  (let
    (
      (building (unwrap! (map-get? buildings { building-id: building-id }) err-not-found))
      (installation (unwrap! (map-get? installations { building-id: building-id }) err-installation-not-verified))
      (maintenance-count (get count (get-building-maintenance-count building-id)))
      (new-maintenance-id (+ maintenance-count u1))
    )
    (asserts! (is-eq tx-sender (get owner building)) err-unauthorized)
    (asserts! (get verified installation) err-installation-not-verified)
    (asserts! (is-eq (get status building) "active") err-building-not-active)
    (asserts! (is-maintenance-due building-id stacks-block-height) err-maintenance-not-due)
    
    (map-set maintenance-records
      { building-id: building-id, maintenance-id: new-maintenance-id }
      {
        submitted-height: stacks-block-height,
        verified: false,
        verified-by: none,
        verification-height: u0,
        maintenance-quality: u0,
        notes-hash: notes-hash
      }
    )
    
    (map-set building-maintenance-count
      { building-id: building-id }
      { count: new-maintenance-id }
    )
    
    (ok new-maintenance-id)
  )
)

(define-public (verify-maintenance (building-id uint) (maintenance-id uint) (quality uint))
  (let
    (
      (maintenance (unwrap! (map-get? maintenance-records { building-id: building-id, maintenance-id: maintenance-id }) err-not-found))
      (building (unwrap! (map-get? buildings { building-id: building-id }) err-not-found))
      (auditor-data (unwrap! (map-get? auditors { auditor: tx-sender }) err-not-auditor))
      (maintenance-count (get count (get-building-maintenance-count building-id)))
    )
    (asserts! (get certified auditor-data) err-not-auditor)
    (asserts! (not (get verified maintenance)) err-already-verified)
    (asserts! (<= quality u100) err-invalid-input)
    (asserts! (>= quality u60) err-invalid-input)
    
    (let
      (
        (reward (calculate-maintenance-reward quality maintenance-count))
        (current-balance (get balance (get-reward-balance (get owner building))))
        (building-total-rewards (get total-rewards-earned building))
      )
      
      (map-set maintenance-records
        { building-id: building-id, maintenance-id: maintenance-id }
        (merge maintenance {
          verified: true,
          verified-by: (some tx-sender),
          verification-height: stacks-block-height,
          maintenance-quality: quality
        })
      )
      
      (map-set last-maintenance
        { building-id: building-id }
        { last-maintenance-height: stacks-block-height }
      )
      
      (map-set reward-balances
        { owner: (get owner building) }
        { balance: (+ current-balance reward) }
      )
      
      (map-set buildings
        { building-id: building-id }
        (merge building {
          total-rewards-earned: (+ building-total-rewards reward)
        })
      )
      
      (map-set auditors
        { auditor: tx-sender }
        (merge auditor-data {
          verifications-completed: (+ (get verifications-completed auditor-data) u1),
          reputation-score: (+ (get reputation-score auditor-data) u5)
        })
      )
      
      (var-set total-rewards-distributed (+ (var-get total-rewards-distributed) reward))
      
      (ok reward)
    )
  )
)

(define-public (claim-rewards)
  (let
    (
      (balance-data (get-reward-balance tx-sender))
      (balance (get balance balance-data))
    )
    (asserts! (> balance u0) err-insufficient-balance)
    
    (map-set reward-balances
      { owner: tx-sender }
      { balance: u0 }
    )
    
    (ok balance)
  )
)

(define-public (register-auditor (auditor principal))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (is-none (map-get? auditors { auditor: auditor })) err-already-exists)
    
    (map-set auditors
      { auditor: auditor }
      {
        certified: true,
        certification-height: stacks-block-height,
        verifications-completed: u0,
        reputation-score: u100
      }
    )
    
    (var-set total-auditors (+ (var-get total-auditors) u1))
    (ok true)
  )
)

(define-public (revoke-auditor (auditor principal))
  (let
    (
      (auditor-data (unwrap! (map-get? auditors { auditor: auditor }) err-not-found))
    )
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    
    (map-set auditors
      { auditor: auditor }
      (merge auditor-data { certified: false })
    )
    
    (ok true)
  )
)

(define-public (update-building-status (building-id uint) (new-status (string-ascii 25)))
  (let
    (
      (building (unwrap! (map-get? buildings { building-id: building-id }) err-not-found))
    )
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    
    (map-set buildings
      { building-id: building-id }
      (merge building { status: new-status })
    )
    
    (ok true)
  )
)

(define-public (toggle-contract-status)
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (var-set contract-active (not (var-get contract-active)))
    (ok (var-get contract-active))
  )
)

;; title: green-roof-registry
;; version:
;; summary:
;; description:

;; traits
;;

;; token definitions
;;

;; constants
;;

;; data vars
;;

;; data maps
;;

;; public functions
;;

;; read only functions
;;

;; private functions
;;

