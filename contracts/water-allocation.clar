;; Water Allocation Smart Contract
;; Manages fair distribution of water resources among community members
;; Features: need-based allocation, contribution tracking, emergency management, dynamic pricing

;; Constants
(define-constant CONTRACT-OWNER tx-sender)
(define-constant ERR-NOT-AUTHORIZED (err u401))
(define-constant ERR-INVALID-AMOUNT (err u402))
(define-constant ERR-INSUFFICIENT-WATER (err u403))
(define-constant ERR-MEMBER-NOT-FOUND (err u404))
(define-constant ERR-ALLOCATION-FAILED (err u405))
(define-constant ERR-INVALID-PRIORITY (err u406))
(define-constant ERR-EMERGENCY-ACTIVE (err u407))

;; Emergency priority levels
(define-constant PRIORITY-CRITICAL u1)
(define-constant PRIORITY-HIGH u2)
(define-constant PRIORITY-MEDIUM u3)
(define-constant PRIORITY-LOW u4)

;; Water allocation statuses
(define-constant STATUS-PENDING u0)
(define-constant STATUS-APPROVED u1)
(define-constant STATUS-REJECTED u2)
(define-constant STATUS-DISTRIBUTED u3)

;; Data Variables
(define-data-var total-water-supply uint u100000) ;; Total water in liters
(define-data-var available-water uint u100000)   ;; Available water in liters
(define-data-var base-price-per-liter uint u100) ;; Base price in microSTX
(define-data-var scarcity-multiplier uint u100)  ;; Percentage multiplier for scarcity pricing
(define-data-var emergency-mode bool false)     ;; Emergency status
(define-data-var next-allocation-id uint u1)     ;; Auto-increment for allocations
(define-data-var next-member-id uint u1)         ;; Auto-increment for members

;; Member Registry
(define-map Members
  { member-id: uint }
  {
    address: principal,
    household-size: uint,
    monthly-usage: uint,
    conservation-score: uint,
    emergency-priority: uint,
    is-active: bool,
    registration-block: uint
  }
)

;; Member Address to ID mapping
(define-map MemberAddresses
  { address: principal }
  { member-id: uint }
)

;; Water Allocation Requests
(define-map WaterAllocations
  { allocation-id: uint }
  {
    member-id: uint,
    requested-amount: uint,
    approved-amount: uint,
    price-per-liter: uint,
    total-cost: uint,
    request-block: uint,
    status: uint,
    priority: uint,
    justification: (string-ascii 200)
  }
)

;; Usage History
(define-map UsageHistory
  { member-id: uint, month: uint, year: uint }
  {
    allocated-amount: uint,
    actual-usage: uint,
    efficiency-score: uint,
    conservation-actions: uint
  }
)

;; Emergency Events
(define-map EmergencyEvents
  { event-id: uint }
  {
    start-block: uint,
    end-block: uint,
    severity-level: uint,
    description: (string-ascii 200),
    is-active: bool
  }
)

;; Conservation Activities
(define-map ConservationActivities
  { activity-id: uint }
  {
    member-id: uint,
    activity-type: (string-ascii 50),
    water-saved: uint,
    verification-status: bool,
    reward-points: uint,
    activity-block: uint
  }
)

;; Read-only functions

(define-read-only (get-member-info (member-id uint))
  (map-get? Members { member-id: member-id })
)

(define-read-only (get-member-by-address (address principal))
  (match (map-get? MemberAddresses { address: address })
    member-data (map-get? Members { member-id: (get member-id member-data) })
    none
  )
)

(define-read-only (get-allocation (allocation-id uint))
  (map-get? WaterAllocations { allocation-id: allocation-id })
)

(define-read-only (get-water-supply-info)
  {
    total-supply: (var-get total-water-supply),
    available: (var-get available-water),
    base-price: (var-get base-price-per-liter),
    scarcity-multiplier: (var-get scarcity-multiplier),
    emergency-active: (var-get emergency-mode)
  }
)

(define-read-only (calculate-dynamic-price (amount uint))
  (let (
    (base-price (var-get base-price-per-liter))
    (multiplier (var-get scarcity-multiplier))
    (availability-ratio (/ (* (var-get available-water) u100) (var-get total-water-supply)))
    (scarcity-factor (if (< availability-ratio u30) u200
                        (if (< availability-ratio u50) u150
                           (if (< availability-ratio u70) u120 u100))))
  )
    (/ (* base-price (* multiplier scarcity-factor)) u10000)
  )
)

(define-read-only (get-usage-history (member-id uint) (month uint) (year uint))
  (map-get? UsageHistory { member-id: member-id, month: month, year: year })
)

(define-read-only (is-emergency-active)
  (var-get emergency-mode)
)

;; Public functions

(define-public (register-member (household-size uint) (estimated-usage uint))
  (let (
    (member-id (var-get next-member-id))
    (caller tx-sender)
  )
    (asserts! (is-none (map-get? MemberAddresses { address: caller })) (err u409))
    (asserts! (> household-size u0) (err u410))
    
    (map-set Members
      { member-id: member-id }
      {
        address: caller,
        household-size: household-size,
        monthly-usage: estimated-usage,
        conservation-score: u50,
        emergency-priority: PRIORITY-MEDIUM,
        is-active: true,
        registration-block: stacks-block-height
      }
    )
    
    (map-set MemberAddresses
      { address: caller }
      { member-id: member-id }
    )
    
    (var-set next-member-id (+ member-id u1))
    (ok member-id)
  )
)

(define-public (request-water-allocation (amount uint) (priority uint) (justification (string-ascii 200)))
  (let (
    (caller tx-sender)
    (allocation-id (var-get next-allocation-id))
    (member-data (unwrap! (get-member-by-address caller) ERR-MEMBER-NOT-FOUND))
    (member-id (unwrap! (get member-id (map-get? MemberAddresses { address: caller })) ERR-MEMBER-NOT-FOUND))
    (dynamic-price (calculate-dynamic-price amount))
    (total-cost (* amount dynamic-price))
  )
    (asserts! (> amount u0) ERR-INVALID-AMOUNT)
    (asserts! (<= priority PRIORITY-LOW) ERR-INVALID-PRIORITY)
    (asserts! (>= priority PRIORITY-CRITICAL) ERR-INVALID-PRIORITY)
    (asserts! (get is-active member-data) (err u411))
    
    ;; In emergency mode, only critical and high priority requests allowed
    (if (var-get emergency-mode)
        (asserts! (<= priority PRIORITY-HIGH) ERR-EMERGENCY-ACTIVE)
        true
    )
    
    (map-set WaterAllocations
      { allocation-id: allocation-id }
      {
        member-id: member-id,
        requested-amount: amount,
        approved-amount: u0,
        price-per-liter: dynamic-price,
        total-cost: total-cost,
        request-block: stacks-block-height,
        status: STATUS-PENDING,
        priority: priority,
        justification: justification
      }
    )
    
    (var-set next-allocation-id (+ allocation-id u1))
    (ok allocation-id)
  )
)

(define-public (approve-allocation (allocation-id uint) (approved-amount uint))
  (let (
    (allocation-data (unwrap! (map-get? WaterAllocations { allocation-id: allocation-id }) (err u412)))
    (member-data (unwrap! (map-get? Members { member-id: (get member-id allocation-data) }) ERR-MEMBER-NOT-FOUND))
  )
    (asserts! (or (is-eq tx-sender CONTRACT-OWNER) 
                  (is-authorized-approver tx-sender)) ERR-NOT-AUTHORIZED)
    (asserts! (is-eq (get status allocation-data) STATUS-PENDING) (err u413))
    (asserts! (<= approved-amount (get requested-amount allocation-data)) ERR-INVALID-AMOUNT)
    (asserts! (<= approved-amount (var-get available-water)) ERR-INSUFFICIENT-WATER)
    
    (let (
      (new-total-cost (* approved-amount (get price-per-liter allocation-data)))
    )
      (map-set WaterAllocations
        { allocation-id: allocation-id }
        (merge allocation-data {
          approved-amount: approved-amount,
          total-cost: new-total-cost,
          status: STATUS-APPROVED
        })
      )
      
      (var-set available-water (- (var-get available-water) approved-amount))
      (ok true)
    )
  )
)

(define-public (distribute-water (allocation-id uint))
  (let (
    (allocation-data (unwrap! (map-get? WaterAllocations { allocation-id: allocation-id }) (err u412)))
    (member-data (unwrap! (map-get? Members { member-id: (get member-id allocation-data) }) ERR-MEMBER-NOT-FOUND))
  )
    (asserts! (or (is-eq tx-sender CONTRACT-OWNER)
                  (is-eq tx-sender (get address member-data))) ERR-NOT-AUTHORIZED)
    (asserts! (is-eq (get status allocation-data) STATUS-APPROVED) (err u414))
    
    ;; Process payment (simplified - in practice would involve STX transfer)
    (map-set WaterAllocations
      { allocation-id: allocation-id }
      (merge allocation-data { status: STATUS-DISTRIBUTED })
    )
    
    ;; Update usage tracking
    (update-usage-statistics (get member-id allocation-data) (get approved-amount allocation-data))
    
    (ok true)
  )
)

(define-public (report-usage (member-id uint) (actual-usage uint) (month uint) (year uint))
  (let (
    (caller tx-sender)
    (member-data (unwrap! (map-get? Members { member-id: member-id }) ERR-MEMBER-NOT-FOUND))
    (existing-history (map-get? UsageHistory { member-id: member-id, month: month, year: year }))
  )
    (asserts! (is-eq caller (get address member-data)) ERR-NOT-AUTHORIZED)
    
    (let (
      (allocated-amount (match existing-history
                          some-data (get allocated-amount some-data)
                          u0))
      (efficiency-score (calculate-efficiency-score allocated-amount actual-usage))
    )
      (map-set UsageHistory
        { member-id: member-id, month: month, year: year }
        {
          allocated-amount: allocated-amount,
          actual-usage: actual-usage,
          efficiency-score: efficiency-score,
          conservation-actions: u0
        }
      )
      
      ;; Update member's conservation score
      (update-conservation-score member-id efficiency-score)
      (ok true)
    )
  )
)

(define-public (declare-emergency (severity-level uint) (description (string-ascii 200)))
  (begin
    (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-NOT-AUTHORIZED)
    (asserts! (<= severity-level u3) (err u415))
    (asserts! (>= severity-level u1) (err u415))
    
    (var-set emergency-mode true)
    (var-set scarcity-multiplier (+ (var-get scarcity-multiplier) (* severity-level u50)))
    (ok true)
  )
)

(define-public (end-emergency)
  (begin
    (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-NOT-AUTHORIZED)
    (var-set emergency-mode false)
    (var-set scarcity-multiplier u100)
    (ok true)
  )
)

(define-public (update-water-supply (new-supply uint))
  (begin
    (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-NOT-AUTHORIZED)
    (asserts! (> new-supply u0) ERR-INVALID-AMOUNT)
    
    (let (
      (current-available (var-get available-water))
      (current-total (var-get total-water-supply))
      (supply-difference (if (> new-supply current-total) 
                           (- new-supply current-total)
                           u0))
    )
      (var-set total-water-supply new-supply)
      (var-set available-water (+ current-available supply-difference))
      (ok true)
    )
  )
)

;; Private functions

(define-private (is-authorized-approver (address principal))
  ;; In a real implementation, this would check a list of authorized approvers
  (is-eq address CONTRACT-OWNER)
)

(define-private (calculate-efficiency-score (allocated uint) (used uint))
  (if (is-eq allocated u0)
      u100
      (let (
        (efficiency-ratio (/ (* used u100) allocated))
      )
        (if (<= efficiency-ratio u80) u100
            (if (<= efficiency-ratio u90) u80
                (if (<= efficiency-ratio u100) u60
                    (if (<= efficiency-ratio u110) u40 u20))))
      )
  )
)

(define-private (update-conservation-score (member-id uint) (efficiency-score uint))
  (match (map-get? Members { member-id: member-id })
    member-data
    (let (
      (current-score (get conservation-score member-data))
      (new-score (/ (+ (* current-score u80) (* efficiency-score u20)) u100))
    )
      (map-set Members
        { member-id: member-id }
        (merge member-data { conservation-score: new-score })
      )
    )
    false
  )
)

(define-private (update-usage-statistics (member-id uint) (amount uint))
  ;; Update member's monthly usage statistics
  (match (map-get? Members { member-id: member-id })
    member-data
    (map-set Members
      { member-id: member-id }
      (merge member-data { monthly-usage: (+ (get monthly-usage member-data) amount) })
    )
    false
  )
)

;; title: water-allocation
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

